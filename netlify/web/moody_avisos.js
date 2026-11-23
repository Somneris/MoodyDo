// Avisos en la web: guarda los próximos en este navegador y los envía a la
// función de Netlify, que los entrega aunque la app esté cerrada.
const API = './.netlify/functions/avisos';
const STORE = 'moodydo.avisos';
let timer = null, onTap = null;

const read = () => { try { return JSON.parse(localStorage.getItem(STORE)) || {}; } catch { return {}; } };
const write = (items) => { try { localStorage.setItem(STORE, JSON.stringify(items)); } catch { /* sin espacio */ } };
const supported = () => 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window;
const installed = () => navigator.standalone === true || matchMedia('(display-mode: standalone)').matches;
const isIos = () => /iPhone|iPad|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
const registration = () => navigator.serviceWorker.getRegistration('./avisos/');
const subscription = async () => (supported() ? (await (await registration())?.pushManager.getSubscription()) ?? null : null);

const key = async () => {
  try {
    const r = await fetch(API);
    return r.ok && (r.headers.get('content-type') || '').includes('json') ? (await r.json()).key : null;
  } catch { return null; }
};
const bytes = (b64) => Uint8Array.from(atob(b64.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));

async function push() {
  clearTimeout(timer); timer = null;
  const sub = await subscription();
  if (!sub || Notification.permission !== 'granted') return;
  const now = Date.now();
  const all = read();
  for (const id of Object.keys(all)) if (all[id].at < now - 3600_000) delete all[id];
  write(all);
  const items = Object.values(all).filter((i) => i.at > now).sort((a, b) => a.at - b.at).slice(0, 64);
  try {
    await fetch(API, { method: 'POST', keepalive: true, headers: { 'content-type': 'application/json' }, body: JSON.stringify({ subscription: sub.toJSON(), items }) });
  } catch { /* sin conexión: se envía en el próximo cambio o al abrir */ }
}
const later = () => { clearTimeout(timer); timer = setTimeout(push, 1500); };
addEventListener('pagehide', () => { if (timer) push(); });
addEventListener('online', later);

globalThis.moodyAvisos = {
  async state() {
    if (isIos() && !installed()) return 'instalar';
    if (!supported()) return 'no-disponible';
    if (Notification.permission === 'denied') return 'bloqueado';
    if (Notification.permission === 'granted' && await subscription()) return 'activo';
    return 'apagado';
  },
  // El permiso va primero: el navegador solo lo pide dentro del toque.
  async activate() {
    if (!supported()) return this.state();
    if (await Notification.requestPermission() !== 'granted') return this.state();
    const publicKey = await key();
    if (!publicKey) return 'sin-servidor';
    const reg = await navigator.serviceWorker.register('./moody_avisos_sw.js', { scope: './avisos/' });
    for (let i = 0; i < 50 && !reg.active; i++) await new Promise((r) => setTimeout(r, 100));
    await reg.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: bytes(publicKey) });
    await push();
    return this.state();
  },
  async deactivate() {
    const sub = await subscription();
    if (sub) {
      try { await fetch(API, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ subscription: sub.toJSON(), items: [] }) }); } catch { /* */ }
      await sub.unsubscribe();
    }
    return this.state();
  },
  schedule(id, title, body, at, payload) { const all = read(); all[id] = { id, title, body, at, payload }; write(all); later(); },
  cancel(id) { const all = read(); if (all[id]) { delete all[id]; write(all); later(); } },
  async cancelAll() { write({}); await push(); },
  async show(id, title, body, payload) {
    if (!supported() || Notification.permission !== 'granted') return;
    await (await registration())?.showNotification(title, { body, tag: String(id), icon: 'icons/Icon-192.png', data: { payload } });
  },
  listen(callback) { onTap = callback; },
  launch() {
    const url = new URL(location.href);
    const payload = url.searchParams.get('aviso');
    if (payload !== null) { url.searchParams.delete('aviso'); history.replaceState(null, '', url); }
    return payload;
  },
};
if ('serviceWorker' in navigator) navigator.serviceWorker.addEventListener('message', (e) => { if (e.data?.moodyAviso !== undefined) onTap?.(e.data.moodyAviso); });
later();
