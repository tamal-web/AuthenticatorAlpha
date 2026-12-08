import test from 'node:test';
import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { createHandler, validBackup } from '../src/app.js';

const payload = Buffer.alloc(64, 42).toString('base64');
async function fixture(t) {
  const data = new Map();
  const server = createServer(createHandler({
    authenticate: async token => { if (!['alice', 'bob'].includes(token)) throw Error(); return token; },
    repository: {
      get: async id => data.get(id),
      put: async (id, payload, revision) => {
        if ((data.get(id)?.revision ?? 0) !== revision) return null;
        const value = { payload, revision: revision + 1 }; data.set(id, value); return value;
      },
    },
  }));
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  t.after(() => { server.closeAllConnections(); return new Promise(resolve => server.close(resolve)); });
  return async (token, method = 'GET', body) => fetch(`http://127.0.0.1:${server.address().port}/v1/vault`, {
    method, headers: { ...(token ? { Authorization: `Bearer ${token}` } : {}), 'Content-Type': 'application/json' },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
}
test('rejects unauthenticated and invalid sessions', async t => {
  const call = await fixture(t);
  assert.equal((await call()).status, 401);
  assert.equal((await call('bad')).status, 401);
});
test('isolates users and ignores caller-supplied ownership', async t => {
  const call = await fixture(t);
  assert.equal((await call('alice', 'PUT', { payload, revision: 0, userId: 'bob' })).status, 200);
  assert.deepEqual(await (await call('bob')).json(), { payload: null, revision: 0 });
  assert.deepEqual(await (await call('alice')).json(), { payload, revision: 1 });
});
test('rejects stale writes without losing the latest backup', async t => {
  const call = await fixture(t);
  await call('alice', 'PUT', { payload, revision: 0 });
  assert.equal((await call('alice', 'PUT', { payload, revision: 0 })).status, 409);
  assert.equal((await call('alice', 'PUT', { payload, revision: 1 })).status, 200);
  assert.equal((await call('alice', 'PUT', { payload, revision: 1 })).status, 409);
  assert.equal((await (await call('alice')).json()).revision, 2);
});
test('validates revision and ciphertext envelope', () => {
  assert.ok(validBackup({ payload, revision: 0 }));
  for (const body of [{ payload: 'plaintext', revision: 0 }, { payload, revision: -1 }, { payload, revision: 1.5 }, { payload, revision: '0' }, { payload: 'a'.repeat(1_800_001), revision: 0 }]) assert.equal(validBackup(body), false);
});
test('rejects malformed bodies', async t => {
  const call = await fixture(t);
  assert.equal((await call('alice', 'PUT', { payload: 'secret', revision: 0 })).status, 400);
});
