import test from 'node:test';
import assert from 'node:assert/strict';
import { clean, deliver, due, keyOf } from '../lib/avisos.mjs';

const sub = (endpoint = 'https://web.push.apple.com/abc') => ({ endpoint, keys: { p256dh: 'p', auth: 'a' } });
const item = (id, at) => ({ id, at, title: 'Gimnasio', body: '18:00', payload: 't1' });
const store = (init = {}) => {
  const m = new Map(Object.entries(init));
  return { m, list: async () => ({ blobs: [...m.keys()].map((key) => ({ key })) }), get: async (k) => m.get(k) ?? null, set: async (k, v) => m.set(k, v), delete: async (k) => m.delete(k) };
};

test('solo acepta servicios de avisos conocidos y recorta los textos', () => {
  assert.equal(clean({ subscription: sub('https://interno.local/x'), items: [] }), null);
  assert.equal(clean({ subscription: sub('https://push.apple.com.malo.co/x'), items: [] }), null);
  assert.equal(clean({ subscription: sub('http://web.push.apple.com/x'), items: [] }), null);
  const ok = clean({ subscription: sub(), items: [{ ...item(1, 5), title: 'x'.repeat(500), extra: 1 }, { id: 'no' }] });
  assert.equal(ok.items.length, 1);
  assert.equal(ok.items[0].title.length, 120);
  assert.equal('extra' in ok.items[0], false);
});

test('cada aviso se envía una sola vez y los futuros esperan', async () => {
  const now = 100 * 3600_000;
  const k = keyOf('e');
  const data = store({ [k]: { subscription: sub(), items: [item(1, now), item(2, now + 600_000)] } });
  const mark = store();
  const sent = [];
  const send = async (_, p) => sent.push(JSON.parse(p).id);
  await deliver({ data, mark, send, now });
  await deliver({ data, mark, send, now: now + 300_000 });
  assert.deepEqual(sent, [1]);
  await deliver({ data, mark, send, now: now + 600_000 });
  assert.deepEqual(sent, [1, 2]);
  assert.equal(data.m.size, 0, 'al terminar no queda nada guardado');
});

test('no envía lo de hace más de una hora y borra a quien quitó el permiso', async () => {
  const now = 100 * 3600_000;
  assert.deepEqual(due([item(1, now - 7200_000)], 0, now), []);
  const data = store({ a: { subscription: sub(), items: [item(1, now), item(2, now + 1e6)] } });
  await deliver({ data, mark: store(), now, send: async () => { throw Object.assign(new Error('x'), { statusCode: 410 }); } });
  assert.equal(data.m.size, 0);
});
