"""웹 빌드 뒤에 한 번 돌린다: 올린 직후 예전 파일과 새 파일이 섞이지 않게.

GitHub Pages는 파일을 브라우저에 10분 기억하게 해서, 올린 직후엔 새 index.html이
예전 main.dart.js를 쓰는 일이 생긴다 (2026-12-11 창세기 본문이 비어 보임).
- flutter_bootstrap.js · main.dart.js 주소에 빌드 번호(?v=...)를 붙여 빌드마다 새로 받게 한다.
- 예전 서비스 워커가 남은 브라우저를 위해 스스로 지우는 워커 파일을 둔다.

실행: python tools/web/stamp_build.py build/web
"""
import os
import re
import sys
import time

CLEANUP_WORKER = """'use strict';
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
"""


def main():
    web = sys.argv[1] if len(sys.argv) > 1 else os.path.join('build', 'web')
    v = time.strftime('%Y%m%d%H%M%S')

    p = os.path.join(web, 'index.html')
    s = open(p, encoding='utf-8').read()
    s, n1 = re.subn(r'flutter_bootstrap\.js(\?v=\w+)?', f'flutter_bootstrap.js?v={v}', s)
    open(p, 'w', encoding='utf-8', newline='\n').write(s)

    p = os.path.join(web, 'flutter_bootstrap.js')
    s = open(p, encoding='utf-8').read()
    s, n2 = re.subn(r'"mainJsPath":"main\.dart\.js(\?v=\w+)?"', f'"mainJsPath":"main.dart.js?v={v}"', s)
    open(p, 'w', encoding='utf-8', newline='\n').write(s)

    open(os.path.join(web, 'flutter_service_worker.js'), 'w', encoding='utf-8', newline='\n').write(CLEANUP_WORKER)
    print(f'build {v}: index.html {n1}, bootstrap {n2}')
    if not (n1 and n2):
        sys.exit('stamp failed')


if __name__ == '__main__':
    main()
