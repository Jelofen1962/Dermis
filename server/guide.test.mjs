import assert from 'node:assert/strict';
import { once } from 'node:events';
import { test } from 'node:test';

import { createGuideServer } from './guide.mjs';

test('relay pins the model, forwards an optional image and enforces its quota', async t => {
  const key = 'test-key-not-a-real-credential';
  const guide = { explanation: { summary: 'نمونه' }, products: [], routine: [] };
  let calls = 0;
  const server = createGuideServer({
    key,
    dailyLimit: 2,
    async request(url, options) {
      calls++;
      assert.equal(url, 'https://genai.aimony.ir/v1/ask');
      assert.equal(options.headers.authorization, 'Bearer ' + key);
      assert.equal(options.body.get('model'), 'gemini-4-hydrogen-medium');
      assert.equal(options.body.get('prompt'), 'نمونه');
      if (calls === 2) assert.equal(options.body.get('image').type, 'image/png');
      else assert.equal(options.body.get('image'), null);
      return Response.json({ text: JSON.stringify(guide) });
    },
  });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(() => server.close());
  const url = 'http://127.0.0.1:' + server.address().port + '/v1/guide';
  const post = body => fetch(url, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify(body),
  });

  assert.equal((await post({ prompt: 'نمونه', image: 'YmFkIQ==' })).status, 400);
  assert.deepEqual(await (await post({ prompt: 'نمونه', model: 'override' })).json(), guide);
  assert.equal((await post({ prompt: 'نمونه', image: 'iVBORw0KGgo=' })).status, 200);
  assert.equal((await post({ prompt: 'نمونه' })).status, 429);
  assert.equal(calls, 2);
});
