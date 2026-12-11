'use strict';
// 예전 빌드가 등록한 서비스 워커를 지우고 화면을 새로 연다 (이 앱은 서비스 워커를 쓰지 않음).
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    try { for (const k of await caches.keys()) await caches.delete(k); } catch (e) {}
    try { await self.registration.unregister(); } catch (e) {}
    try {
      for (const c of await self.clients.matchAll({ type: 'window' })) {
        if (c.url && 'navigate' in c) c.navigate(c.url);
      }
    } catch (e) {}
  })());
});
