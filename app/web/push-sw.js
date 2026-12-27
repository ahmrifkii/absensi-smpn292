// Stub migrasi untuk membersihkan service worker lama di scope '/' agar tidak bentrok
// dengan flutter_service_worker.js. Push aktif kini berada di /push/sw.js (scope: '/push/').
self.addEventListener('install', () => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(self.registration.unregister());
});
