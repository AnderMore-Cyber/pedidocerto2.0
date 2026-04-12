/* Push + clique: usado pelo Macro Sigma-H (Flutter Web). */
'use strict';

self.addEventListener('install', (event) => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(self.clients.claim());
});

self.addEventListener('push', (event) => {
  let data = { title: 'Macro Sigma-H', body: '', url: '/' };
  try {
    if (event.data) {
      const t = event.data.text();
      if (t) {
        const j = JSON.parse(t);
        if (j.title) data.title = String(j.title);
        if (j.body) data.body = String(j.body);
        if (j.url) data.url = String(j.url);
      }
    }
  } catch (_) {}

  event.waitUntil(
    self.registration.showNotification(data.title, {
      body: data.body || undefined,
      /* Raiz do site: evita path errado quando o SW está sob subpasta (base href). */
      icon: '/icons/icon-192.png',
      badge: '/icons/icon-192.png',
      data: { url: data.url },
      tag: 'pedido-certo',
      renotify: true,
    }),
  );
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const raw = (event.notification.data && event.notification.data.url)
    ? event.notification.data.url
    : '/';
  const targetUrl = new URL(raw, self.location.origin).href;
  event.waitUntil(
    self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then((clientList) => {
      for (const c of clientList) {
        if (c.url === targetUrl && 'focus' in c) {
          return c.focus();
        }
      }
      for (const c of clientList) {
        if ('focus' in c) {
          return c.focus();
        }
      }
      if (self.clients.openWindow) {
        return self.clients.openWindow(targetUrl);
      }
    }),
  );
});
