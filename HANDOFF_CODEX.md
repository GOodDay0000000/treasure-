# Codex 인수인계 (2026-12-11)

먼저 읽을 것: `CLAUDE.md`(앱 전체 설명·규칙), `ROADMAP.md`.

## 사용자 규칙
- 늘 **한국어**로 답하기 (영어로 답하면 싫어함). 쉬운 말로.
- GitHub 올리기(push)는 사용자가 직접: `git push origin restart/baseline:main`
- `.claude/settings.local.json`은 커밋하지 않기.
- 작업 브랜치 `restart/baseline`. 웹 사이트는 `main`의 `docs/` (https://goodday0000000.github.io/treasure-/)
- 커밋 전: `flutter analyze` 에러 0건 (showClipboard 관련 경고만 허용), `flutter test` 통과 (지금 22개).
- 저작권 있는 데이터(가사·악보·녹음 등)는 앱에 넣지 않음.

## 환경 (Windows)
- Flutter `C:\flutter\bin`, Git `C:\Program Files\Git\cmd` → PowerShell에서 `$env:Path += ";C:\Program Files\Git\cmd;C:\flutter\bin"`
- 웹 빌드 (2026-12-11부터 이 순서):
  ```
  flutter build web --release --base-href /treasure-/ --pwa-strategy=none
  python tools/web/stamp_build.py build/web
  robocopy build\web docs /MIR
  ```
  그다음 커밋 "Rebuild the web site in docs". (빌드 번호를 붙여 올린 직후 예전·새 파일이 섞여 본문이 비어 보이던 일 막음)

## 오늘 한 일 (모두 커밋됨, 마지막 `71b165d`)
- 본문 화면 아래 막대: [성경][듣기][주석][책갈피][더 보기]. 듣기 = 막대 위 재생목록, 위 두 칸 [말씀][찬양].
- 찬송 181곡 모두 앱 안 유튜브 플레이어로 재생 (`assets/data/hymn_videos.json`, `lib/pages/sheets/hymn_video_player.dart`).
- CCM 새 곡: 마커스워십·어노인팅·제이어스·위러브·예수전도단 채널 RSS를 GitHub Actions가 매일 한국 6시에 모음
  - `tools/ccm/build_ccm_feed.py`, `.github/workflows/ccm_feed.yml` → `ccm-feed` 브랜치 `ccm_feed.json`
  - 앱: `lib/services/ccm_service.dart` (온라인 → 지난번 받은 것 → 앱에 든 `assets/data/ccm_feed.json` 26곡)
  - 영상 설명의 성경 구절을 찾아 그 장 [찬양] 칸에 'CCM · 이 장 말씀으로 만든 곡'

## 확인 안 된 것 / 남은 일
- **`71b165d` 아직 push 안 했을 수 있음** → 사용자에게 물어보기. 올린 뒤 사이트에서 본문이 잘 나오는지 확인.
- CCM 자동 모으기 첫 실행 전 (`ccm-feed` 브랜치 없음, 사이트에 404 하나 보이는 건 이것). GitHub Actions → CCM feed → Run workflow 로 바로 돌릴 수 있음.
- '창세기 본문이 비어 보임'은 다시 열자 나옴 → 캐시 섞임으로 판단, 위 빌드 순서로 막음. 폰에서 장 넘기기(스와이프) 뒤 빈 화면이 또 나오면 `bible_read_page.dart`의 `_commitPageChange`부터 볼 것 (웹에선 마우스로 넘김 확인 불가).
- 찬송 영상 들어 볼 곡: 131 · 538 · 535 · 112 · 123 · 150 · 371 · 615.
- 새 재생목록 다크 모드는 다시 확인 안 함.
- 다음 계획: 본문 화면 UI 한 번 더 다듬기 (성경 앱이 아닌 앱을 참고).

## AI 낭독 음성 만들기 (컴퓨터에서 계속 돌아가는 중)
- 2026-12-11 오후 기준 출애굽기 37장 (남성 M5 87장 · 여성 F1 86장 / 1,189장). 한 장 2~3분, 며칠 더 걸림.
- 기록: `D:\bible_new\audio_out\generate.log`, 결과 `D:\bible_new\audio_out\M5`, `F1`
- 컴퓨터를 껐다면 다시 시작: `powershell -ExecutionPolicy Bypass -File D:\bible_new\bible_app\tools\audio_bible\run_all.ps1`
- 올려 둘 곳(호스팅)은 아직 안 정함.
