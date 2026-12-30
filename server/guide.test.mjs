import assert from 'node:assert/strict';
import { EventEmitter } from 'node:events';
import { Readable } from 'node:stream';
import { test } from 'node:test';

import { createGuideHandler } from './guide.mjs';

test('relay pins the model, forwards an optional image and enforces its quota', async () => {
  const key = 'test-key-not-a-real-credential';
  const guide = { explanation: { summary: 'نمونه' }, products: [], routine: [] };
  const comparison = {summary:'تغییرات', changes:Object.fromEntries(
    ['tone','texture','redness','spots'].map(key => [key, {trend:'uncertain',note:'نور متفاوت است'}]))};
  let calls = 0;
  const handle = createGuideHandler({
    key,
    dailyLimit: 3,
    async request(url, options) {
      calls++;
      assert.equal(url, 'https://genai.aimony.ir/v1/ask');
      assert.equal(options.headers.authorization, 'Bearer ' + key);
      assert.equal(options.body.get('model'), 'gemini-4-hydrogen-medium');
      assert.equal(options.body.get('prompt'), 'نمونه');
      if (calls === 2) assert.equal(options.body.get('image').type, 'image/png');
      else assert.equal(options.body.get('image'), null);
      if (calls === 3) return Response.json(comparison);
      return Response.json({ text: JSON.stringify(guide) });
    },
  });
  async function post(body) {
    const request = Readable.from([Buffer.from(JSON.stringify(body))]);
    request.url = '/v1/guide';
    request.method = 'POST';
    request.headers = { 'content-type': 'application/json' };
    const response = new EventEmitter();
    response.writeHead = status => { response.status = status; };
    response.end = json => { response.json = JSON.parse(json); };
    await handle(request, response);
    return response;
  }

  assert.equal((await post({ prompt: 'نمونه', image: 'YmFkIQ==' })).status, 400);
  assert.deepEqual((await post({ prompt: 'نمونه', model: 'override' })).json, guide);
  assert.equal((await post({ prompt: 'نمونه', image: 'iVBORw0KGgo=' })).status, 200);
  assert.deepEqual((await post({ prompt: 'نمونه' })).json, comparison);
  assert.equal((await post({ prompt: 'نمونه' })).status, 429);
  assert.equal(calls, 3);
});
