# 보물 (Treasure) 성경 앱 — 이어받는 사람(에이전트)을 위한 안내

> 2026-12-12 정리. 이 파일은 짧은 안내이고, **자세한 내용은 [CLAUDE.md](CLAUDE.md)** 에 있다 (기능·파일·데이터 전부).
> 자료 기준은 [CONTENT_POLICY.md](CONTENT_POLICY.md), 큰 순서는 [ROADMAP.md](ROADMAP.md).
> 작업을 마치면 이 파일의 '지금 상태'와 '다음에 할 일', 그리고 CLAUDE.md의 해당 줄을 함께 고친다.

## 1. 꼭 지킬 것

1. **사용자에게는 늘 한국어로, 쉬운 말로 답한다.** (영어로 물어도 한국어)
2. **GitHub에 올리는 일(push)도 에이전트가 한다** (2026-12-12 사용자가 맡김). 테스트 통과 → 커밋 → 웹 빌드 → 커밋 뒤에 올리고, 사이트에서 확인한다.
   `git push origin restart/baseline:main` (강제 올리기 `--force` 는 하지 않는다)
3. **`.claude/settings.local.json` 은 고치지도 커밋하지도 않는다.** (늘 '수정됨'으로 보이는 게 정상)
4. **잘못된 정보·이단 자료 금지 (가장 중요).** 새 자료(영상·채널·주석·사전·글)를 넣기 전에 만든 곳부터 확인한다.
   기준은 CONTENT_POLICY.md의 네 단계:
   - A 정통 교회 공통 → 그대로 씀
   - B 교단 사이 견해 차이 → 쓰되 '견해'로 표시하고 다른 견해도 한 줄
   - C 한 교단만 경계 → 내용을 보고 판단
   - D 이단(여러 주요 교단이 결의) → 절대 안 씀
   애매하면 넣지 말고 '사람 감수'로 남긴다. 교단이 다르다는 이유만으로 맞는 자료를 버리지 않는다.
5. **저작권 있는 것은 넣지 않는다.** 개역개정, 찬송가 한글 가사·악보·녹음, CCM 녹음, 한국어 웹 사전·스터디 성경 글.
   공개 도메인·오픈 라이선스만 쓰고 출처를 적는다.
6. `flutter analyze` **에러 0건** (info·warning 170여 건은 예전부터 있는 것, 그대로 둠). `flutter test` 전부 통과.
7. 다크 모드와 라이트 모드를 둘 다 본다.
8. 계정 만들기, 비밀번호·결제 정보·API 키 입력은 하지 않는다. 큰 파일 내려받기는 먼저 묻는다.
9. 본문 화면의 **장 머리 높이를 바꾸지 않는다** (본문 펜 필기 위치가 그 높이에 맞춰 저장돼 있음).

## 2. 환경과 명령 (Windows, PowerShell 5.1)

```powershell
$env:Path += ";C:\Program Files\Git\cmd;C:\flutter\bin"; cd D:\bible_new\bible_app
flutter analyze
flutter test
```

- 브랜치: `restart/baseline` (여기서 작업). 사이트는 `main` 브랜치의 `docs/` 폴더.
- 사이트: https://goodday0000000.github.io/treasure-/
- PowerShell 5.1에는 `&&` 가 없다. `A; if ($?) { B }` 로 쓴다.

**커밋** (설정 파일 빼고):

```powershell
git add -A -- . ':!.claude/settings.local.json'
git commit -m "무엇을 했는지 영어 한 줄"
```

**웹 빌드** (5분쯤 걸림. 빌드 도는 동안 코드를 고치지 말 것 — 반쯤 고친 코드가 섞여 들어감):

```powershell
flutter build web --release --base-href /treasure-/ --pwa-strategy=none
python tools/web/stamp_build.py build/web
robocopy build\web docs /MIR /NFL /NDL /NJH /NJS /NP
git add docs
git commit -m "Rebuild the web site in docs"
```

**올린 뒤 확인**: `git ls-remote origin main` 이 로컬 커밋과 같은지, 사이트 첫 화면 소스의
`flutter_bootstrap.js?v=숫자` 가 `stamp_build.py` 가 찍은 빌드 번호와 같은지 본다. 사이트는 처음 열 때 10~20초 빈 화면일 수 있다.

## 3. 지금 상태 (2026-12-12)

- 로컬 커밋은 모두 사이트에 올라가 있다 (2026-12-12, 66권 머리말·찬송 영상 교체·자료 기준까지. 빌드 번호 20261212153541).
- 테스트 26개 통과, analyze 에러 0.
- 머리말 화면은 실제 사이트에서 라이트·다크 모두 확인함 (장 머리 ⓘ → 시트 → 내용 구분 누르면 그 장으로).

## 4. 이번에 만든 것과 다시 돌리는 도구

| 일 | 데이터 | 도구 |
|---|---|---|
| 성경 사전 636항목 (이스턴 1897 요약 번역) | `assets/data/bible_dictionary_ko.json` | `tools/bible_dictionary/add_terms.py <묶음 폴더> [--write]`, 묶음은 `terms2/` `terms3/` |
| 사전 구절 표시가 실제 있는 장·절인지 | — | `python tools/bible_dictionary/check_refs.py` (인자 없으면 사전 전체) |
| 이단이 뜻을 바꿔 쓰는 낱말 10개 편집 주 | 사전의 `note` 칸 | `tools/bible_dictionary/orthodoxy_notes.py` (다시 돌려도 안전) |
| 찬송 영상 181곡 | `assets/data/hymn_videos.json` | `tools/hymns/videos_part*.json` + `merge_videos.py` (막은 채널 `BLOCKED`), 채널 조사 `channel_review.md` |
| 66권 머리말 | `assets/data/book_info.json` | `tools/book_intro/out_1..3.json` + `merge.py [--write]` (구간이 1장~끝 장 이어지는지, 구절 검사) |
| 성경 그림 219점 (도레 판화) | `assets/data/illustrations.json` | `tools/illustrations/` |

머리말 관련 코드: `lib/services/book_info_service.dart` (BookSection, sectionOf),
`lib/pages/book_info_page.dart` (`showBookInfoSheet`), `lib/pages/bible_read_page.dart` (`_chapterHeading` 의 ⓘ),
검사 `test/book_info_test.dart`.

## 5. 다음에 할 일

**바로 할 것**
1. 실제 휴대폰에서 손가락으로 장 넘길 때 본문이 비지 않는지 (웹에서는 확인 못 함).

**이어서 만들 만한 것** (사용자가 '본문 말고 다른 기능·자료 강화'를 원함 — 하나 고르게 묻기)
- 성경 지도: `assets/data/bible_names_ko.json` 지명 86곳에 좌표(coords)가 이미 있음 → 지명 항목에 작은 지도, 바울 전도 여행 같은 길.
- 어린이 성경 48편에 도레 판화 이어 붙이기 (새 자료 없이 가능).
- 사전 용어 더 늘리기 (같은 방법: 이스턴에서 고르기 → 요약 번역 → add_terms → check_refs).
- 그 밖의 목록은 CLAUDE.md '다음 작업 목록'.

**사람이 읽어 봐야 하는 것** (에이전트가 결정하지 말고 사용자에게 알리기)
- 머리말 '그리스도와 이 책' 연결이 다소 느슨한 권: 에스더, 느헤미야, 사사기, 스바냐, 학개, 오바댜, 예레미야애가, 빌레몬서, 요한삼서, 아가.
- 사전 감수 메모: `tools/bible_dictionary/terms2/out_*.json`, `terms3/out_*.json` 의 `review_note`
  (특히 포도주·이혼·나실인·힌놈, 성도의 견인·전가·정경과 외경).
- 사전 제목 표기 하나: 개역한글이 구약 '유다인', 신약 '유대인' → 지금 제목은 '유다인'.
- 찬송 영상 중 들어 볼 곡: 131 · 538 · 112 · 123 · 371 · 615 (반주만·영어·성가대 등).
- 어린이 성경 48편, 주석 한글 요약은 사람 감수 아직.

## 6. 자주 걸리는 것

- 웹 빌드와 코드 수정을 동시에 하지 않는다. 빌드가 끝난 뒤에 고친다.
- 본문 화면 확인은 로컬 서버로: `build/web` 을 `/treasure-/` 경로로 띄워야 한다 (base-href 때문).
- 사전·머리말 글을 여러 묶음으로 나눠 쓸 때는 합친 뒤 반드시 검사 도구를 돌린다 (겹친 제목, 없는 구절).
- 유튜브 영상은 oEmbed (`https://www.youtube.com/oembed?url=...&format=json`) 로 제목·채널·임베드 허용을 확인한 것만 넣는다.

## 7. AI 낭독 음성 올리기 (2026-12-16 결정: Cloudflare R2 + 내 도메인)

- 개역한글 M5·F1 각 1,189장 완성 (`D:\bible_new\audio_out\M5`, `F1`, 합쳐 3.69GB). 개역개정(krv) → KJV 순서로 만드는 중 (`tools/audio_bible/run_more.ps1`, 끊기면 다시 실행).
- **개역개정 음성은 저작권 허락 전에는 올리지 않는다.** `upload_r2.py` 가 korv·kjv 만 받게 막아 둠.
- 사용자가 할 일: Cloudflare 가입, R2 신청, 도메인 연결, 버킷과 API 토큰 만들기. 키는 사용자가 자기 터미널에 직접 넣는다 (에이전트가 받거나 저장하지 않음).
- 버킷 CORS에 사이트 주소(`https://goodday0000000.github.io`)의 GET·HEAD 허용이 있어야 웹에서 재생된다.
- 올리기: `D:\bible_new\upload_env\Scripts\python.exe tools\audio_bible\upload_r2.py --bucket <이름>` (이어 올리기 됨, `--dry-run` 있음)
- 앱 연결: 웹 빌드 명령에 `--dart-define=AUDIO_BASE_URL=https://<음성 도메인>/korv` 를 더한다.
- Supertonic 3 사용 조건(OpenRAIL-M): AI가 만든 음성임을 분명히 알려야 함 → 목소리 고르기 창과 재생 막대의 'AI 낭독' 표시를 지우지 말 것.

- **지금은 시험 연결 중 (2026-12-16)**: Cloudflare 가입이 막혀서("You are unable to sign up at this time") 우선 이 저장소의 `audio-test` 브랜치에 요한복음·룻기 전체, 창 1–3, 시 1·23만 올림 (M5·F1, 122MB).
  웹 빌드에 `--dart-define=AUDIO_BASE_URL=https://raw.githubusercontent.com/GOodDay0000000/treasure-/audio-test/korv` 를 **꼭 넣어야** AI 낭독이 나온다. 빼면 기기 목소리만 나온다.
  시험용이라 전체를 여기 올리지 말 것. R2로 옮기면 주소를 바꾸고 이 브랜치를 지운다. 올린 파일 원본 폴더는 `D:\bible_new\audio_test_branch`.
