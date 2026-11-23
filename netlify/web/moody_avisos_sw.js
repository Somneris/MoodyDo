// Recibe los avisos aunque la app esté cerrada y abre la actividad al tocarlos.
self.addEventListener('push', (event) => {
  const item = event.data ? event.data.json() : { title: 'MoodyDo' };
  event.waitUntil(self.registration.showNotification(item.title, {
    body: item.body || '', tag: String(item.id ?? 'moodydo'), icon: 'icons/Icon-192.png', data: { payload: item.payload || '' },
  }));
});
self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const payload = event.notification.data?.payload || '';
  event.waitUntil((async () => {
    const open = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    if (open.length) {
      open[0].postMessage({ moodyAviso: payload });
      return open[0].focus();
    }
    return self.clients.openWindow('./?aviso=' + encodeURIComponent(payload));
  })());
});
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));
