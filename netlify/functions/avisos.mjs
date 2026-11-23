// GET: la clave pública. POST: guarda los próximos avisos de este navegador
// (con la lista vacía, los borra).
import { getStore } from '@netlify/blobs';
import { clean, keyOf } from '../lib/avisos.mjs';

export default async (req) => {
  const key = process.env.VAPID_PUBLIC_KEY;
  if (!key) return new Response('Sin configurar', { status: 503 });
  if (req.method === 'GET') return Response.json({ key });
  if (req.method !== 'POST') return new Response(null, { status: 405 });
  const raw = await req.text();
  if (raw.length > 60_000) return new Response(null, { status: 413 });
  let record = null;
  try { record = clean(JSON.parse(raw)); } catch { /* no es JSON */ }
  if (!record) return new Response(null, { status: 400 });
  const data = getStore({ name: 'avisos', consistency: 'strong' });
  const id = keyOf(record.subscription.endpoint);
  if (record.items.length === 0) await data.delete(id);
  else await data.setJSON(id, record);
  return new Response(null, { status: 204 });
};
