self.addEventListener('install', () => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(self.clients.claim());
});

self.addEventListener('push', (event) => {
  let payload = {
    title: 'MyAbsensi 292 • Laporan Baru',
    body: 'Ada pengajuan atau laporan baru dari siswa yang perlu ditinjau.',
    url: '/#/wali',
    tag: 'myabsensi-notif',
    timestamp: Date.now(),
    referensiTipe: null,
    referensiId: null,
  };

  if (event.data) {
    try {
      const parsed = event.data.json();
      payload = Object.assign(payload, parsed);
    } catch (_) {
      payload.body = event.data.text() || payload.body;
    }
  }

  event.waitUntil(
    self.registration.showNotification(payload.title, {
      body: payload.body,
      icon: '/icons/Icon-192.png',
      badge: '/favicon.png',
      tag: payload.tag || 'myabsensi-notif',
      renotify: true,
      requireInteraction: true,
      silent: false,
      vibrate: [250, 100, 250, 100, 250],
      timestamp: payload.timestamp || Date.now(),
      actions: [{ action: 'review', title: 'Tinjau Sekarang' }],
      data: {
        url: payload.url || '/#/wali',
        referensiTipe: payload.referensiTipe || null,
        referensiId: payload.referensiId || null,
      },
    })
  );
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const targetUrl = (event.notification.data && event.notification.data.url) || '/#/wali';
  const fullUrl = new URL(targetUrl, self.location.origin).href;

  event.waitUntil(
    self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then((clientList) => {
      for (const client of clientList) {
        if (client.url && client.url.startsWith(self.location.origin)) {
          try {
            client.postMessage({ type: 'MYABSENSI_OPEN_URL', url: targetUrl });
          } catch (_) {}
          if ('focus' in client) {
            return client.focus();
          }
        }
      }
      if (self.clients.openWindow) {
        return self.clients.openWindow(fullUrl);
      }
    })
  );
});
