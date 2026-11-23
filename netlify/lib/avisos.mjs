// Reglas de los avisos de la web, sin dependencias: qué se acepta y qué toca
// enviar. Las usan las dos funciones y las pruebas.
import { createHash } from 'node:crypto';

// Solo servicios de avisos conocidos: así la función no llama a cualquier URL.
const HOSTS = [/^fcm\.googleapis\.com$/, /(^|\.)push\.apple\.com$/, /(^|\.)push\.services\.mozilla\.com$/, /(^|\.)notify\.windows\.com$/];
const MAX_ITEMS = 64;
const HOUR = 3600_000;

export const keyOf = (endpoint) => createHash('sha256').update(endpoint).digest('hex');

const text = (value, max) => (typeof value === 'string' ? value.slice(0, max) : '');

// Devuelve lo que se guarda, o null si el pedido no es válido.
export function clean(body) {
  const sub = body?.subscription;
  let url;
  try { url = new URL(sub?.endpoint); } catch { return null; }
  if (url.protocol !== 'https:' || !HOSTS.some((h) => h.test(url.hostname)) || sub.endpoint.length > 1000) return null;
  if (typeof sub.keys?.p256dh !== 'string' || typeof sub.keys?.auth !== 'string' || !Array.isArray(body.items)) return null;
  const items = body.items
    .filter((i) => Number.isInteger(i?.id) && Number.isFinite(i?.at) && text(i.title, 1))
    .sort((a, b) => a.at - b.at)
    .slice(0, MAX_ITEMS)
    .map((i) => ({ id: i.id, at: i.at, title: text(i.title, 120), body: text(i.body, 200), payload: text(i.payload, 80) }));
  return { subscription: { endpoint: sub.endpoint, keys: { p256dh: sub.keys.p256dh.slice(0, 200), auth: sub.keys.auth.slice(0, 100) } }, items };
}

// Lo que cae en (last, now]; nunca algo de hace más de una hora.
export const due = (items, last, now) => items.filter((i) => i.at > Math.max(last ?? 0, now - HOUR) && i.at <= now);

// Envía lo que toca de todos. «mark» guarda hasta cuándo se envió, aparte de
// los datos, para no pisar una lista nueva que llegue a la vez.
export async function deliver({ data, mark, send, now }) {
  let sent = 0;
  const { blobs } = await data.list();
  for (const { key } of blobs) {
    const record = await data.get(key, { type: 'json' });
    if (!record) continue;
    const last = Number(await mark.get(key)) || now - 5 * 60_000;
    const items = due(record.items, last, now);
    let gone = false;
    for (const item of items) {
      try {
        await send(record.subscription, JSON.stringify(item));
        sent++;
      } catch (error) {
        // 404 y 410: la persona quitó el permiso o desinstaló.
        if (error?.statusCode === 404 || error?.statusCode === 410) { gone = true; break; }
        console.error('Aviso no enviado', error?.statusCode ?? error?.message);
      }
    }
    if (gone || record.items.every((i) => i.at <= now)) {
      // Nada por enviar: no se guarda nada de esta persona.
      await data.delete(key);
      await mark.delete(key);
    } else {
      await mark.set(key, String(now));
    }
  }
  return sent;
}
