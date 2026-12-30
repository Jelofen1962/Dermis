import { createServer } from 'node:http';
import { pathToFileURL } from 'node:url';

const upstream = 'https://genai.aimony.ir/v1/ask';
const model = 'gemini-4-hydrogen-medium';
const maxPhoto = 8 * 1024 * 1024;
const maxInput = 12 * 1024 * 1024;
const maxOutput = 128 * 1024;

async function readLimited(stream, limit) {
  const chunks = [];
  let length = 0;
  for await (const chunk of stream) {
    length += chunk.length;
    if (length > limit) throw new RangeError('payload');
    chunks.push(chunk);
  }
  return Buffer.concat(chunks, length).toString('utf8');
}

function appendImage(form, encoded) {
  if (typeof encoded !== 'string' ||
      !/^[A-Za-z0-9+/]+={0,2}$/.test(encoded) ||
      encoded.length % 4 !== 0) throw new TypeError('image');
  const bytes = Buffer.from(encoded, 'base64');
  if (bytes.length > maxPhoto) throw new RangeError('image');
  let format;
  if (bytes.subarray(0, 3).equals(Buffer.from([255, 216, 255]))) format = 'jpeg';
  if (bytes.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]))) format = 'png';
  if (bytes.toString('ascii', 0, 4) === 'RIFF' &&
      bytes.toString('ascii', 8, 12) === 'WEBP') format = 'webp';
  if (!format) throw new TypeError('image');
  form.append('image', new Blob([bytes], { type: 'image/' + format }), 'scan.' + format);
}

function unpack(body) {
  const outer = JSON.parse(body);
  let payload = outer;
  if (!outer?.explanation && !outer?.changes && outer?.retake !== true) {
    const result = outer?.text ?? outer?.answer ?? outer?.response ??
      outer?.candidates?.[0]?.content?.parts
        ?.filter(part => !part.thought).map(part => part.text ?? '').join('');
    if (typeof result !== 'string') throw new TypeError('response');
    payload = JSON.parse(result.trim().replace(/^```(?:json)?\s*|\s*```$/gi, ''));
  }
  if (payload?.retake === true) return { retake: true };
  if (typeof payload?.summary === 'string' && payload.changes &&
      ['tone', 'texture', 'redness', 'spots'].every(key =>
        ['improved', 'unchanged', 'worse', 'uncertain'].includes(payload.changes[key]?.trend) &&
        typeof payload.changes[key].note === 'string')) return payload;
  if (!payload || typeof payload.explanation !== 'object' ||
      !Array.isArray(payload.products) || !Array.isArray(payload.routine)) {
    throw new TypeError('guide');
  }
  return payload;
}

export function createGuideHandler({ key, dailyLimit = 100, request = fetch }) {
  if (typeof key !== 'string' || !/^[!-~]{8,512}$/.test(key)) {
    throw new Error('AIMONY_API_KEY is required');
  }
  if (!Number.isSafeInteger(dailyLimit) || dailyLimit < 1) {
    throw new Error('GUIDE_DAILY_LIMIT must be a positive integer');
  }
  let active = 0;
  let used = 0;
  let day = 0;
  function send(response, status, body) {
    if (response.destroyed) return;
    response.writeHead(status, { 'content-type': 'application/json', 'cache-control': 'no-store' });
    response.end(JSON.stringify(body));
  }
  return async (incoming, response) => {
    if (incoming.url !== '/v1/guide' || incoming.method !== 'POST') {
      return send(response, 404, { error: 'not_found' });
    }
    if ((incoming.headers['content-type'] ?? '').split(';')[0] !== 'application/json') {
      return send(response, 415, { error: 'content_type' });
    }
    if (Number(incoming.headers['content-length']) > maxInput) {
      return send(response, 413, { error: 'too_large' });
    }
    if (active >= 3) return send(response, 429, { error: 'busy' });
    active++;
    const abort = new AbortController();
    response.once('close', () => abort.abort());
    try {
      let form;
      try {
        const data = JSON.parse(await readLimited(incoming, maxInput));
        if (typeof data?.prompt !== 'string' || !data.prompt.trim() ||
            data.prompt.length > 16000) throw new TypeError('prompt');
        form = new FormData();
        form.set('prompt', data.prompt);
        form.set('model', model);
        if (data.image !== undefined) appendImage(form, data.image);
      } catch (error) {
        return send(response, error instanceof RangeError ? 413 : 400, { error: 'invalid_input' });
      }

      const today = Math.floor(Date.now() / 86400000);
      if (today !== day) { day = today; used = 0; }
      if (used >= dailyLimit) return send(response, 429, { error: 'daily_limit' });
      used++;
      const result = await request(upstream, {
        method: 'POST',
        headers: { authorization: 'Bearer ' + key },
        body: form,
        redirect: 'error',
        signal: AbortSignal.any([abort.signal, AbortSignal.timeout(75000)]),
      });
      if (!result.ok || !result.body) {
        await result.body?.cancel();
        return send(response, result.status === 429 ? 429 : 502, { error: 'provider_unavailable' });
      }
      const body = await readLimited(result.body, maxOutput);
      const guide = unpack(body);
      if (JSON.stringify(guide).includes(key)) throw new TypeError('response');
      return send(response, 200, guide);
    } catch {
      return send(response, 502, { error: 'provider_unavailable' });
    } finally {
      active--;
    }
  };
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const handler = createGuideHandler({
    key: process.env.AIMONY_API_KEY,
    dailyLimit: Number(process.env.GUIDE_DAILY_LIMIT ?? 100),
  });
  createServer({ requestTimeout: 95000 }, handler).listen(Number(process.env.PORT ?? 8787), process.env.HOST ?? '127.0.0.1');
}
