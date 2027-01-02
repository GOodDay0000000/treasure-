# 보물 (Treasure) - 성경 앱 Claude Code 컨텍스트
> 마지막 업데이트: 2026-12-18

---

## 앱 정체성
- **앱 이름**: 보물 (Treasure)
- **컨셉**: "말씀이라는 보물을 찾아 항해합니다"
- **슬로건**: "말씀을 읽는 것이 아니라, 보물을 발견하는 항해"
- **플랫폼**: Flutter (Android/iOS/Web)
- **웹 배포**: https://goodday0000000.github.io/treasure-/
- **GitHub**: https://github.com/GOodDay0000000/treasure-.git

---

## 🧭 핵심 목표 (2026-11-28 확정)
> **"내 손에 있는 성경 한 권"** — 성경을 편하게 읽는 기본기가 탄탄하고,
> 실물 성경을 가진 것 같은 느낌을 주어 사용자가 애정을 갖게 되는 앱.

판단 기준 (새 기능·변경마다 이 순서로 묻는다)
1. 성경을 **펴고 · 찾고 · 읽는 일**이 더 쉬워지는가? (기본기)
2. **종이 성경**처럼 느껴지는가? (펼친 자리 그대로, 책 같은 글꼴·여백, 손때)
3. 쓸수록 **내 성경**이 되는가? (말씀메모·읽은 흔적이 쌓임)
4. 위에 해당하지 않으면 뒤로 미룬다 (활동 탭의 부가 기능, CCM·그룹·설교 등)

## 디자인 시스템

### 색상
```
다크모드 (딥오션):
  배경: #0D1B2A / 카드: #1B2D3F
  포인트: #C9A84C (골드) / 텍스트: #E8E3D8 / 보조: #7A90A4

라이트모드:
  배경: #F7F9FC / 카드: #FFFFFF
  포인트: #1B4F72 (네이비) / 텍스트: #1A1A1A

성경 읽기 화면: 라이트 #FFFFFF 흰 종이(옅은 섬유 결 + 오른쪽 금박, sheets/paper_background.dart) / 다크 #1A2535
활동/마이페이지: 라이트 #F8F6F2 / 다크 #1A1A2E
```

### 로고
- 폰트: Google Fonts Dancing Script (필기체)
- 아이콘: Icons.anchor_rounded
- "Treasure" + 닻 아이콘 조합

---

## 파일 구조
```
lib/
├── l10n/app_strings.dart         (15개 언어, BibleBookNames 66권)
├── data/
│   └── bible_timeline.dart       (40개 연대기 이벤트)
├── main.dart
├── pages/
│   ├── main_navigation_page.dart (4탭: 성경|찾기|나눔|마이, 떠 있는 알약 막대)
│   │   MainNavigationPageState.goToTab(index) → 탭전환 공용 API
│   ├── book_select_page.dart     (메인 홈)
│   ├── bible_read_page.dart      (성경 읽기)
│   ├── search_page.dart          (통합 검색 — 말씀·사전·원어·찬송/이야기·내 메모, 어디서든 openSearch())
│   ├── lab_page.dart             (찾기 탭 - 도우미 물음 칸 + 책장, 옛 사전·연구소)
│   ├── helper_page.dart          (보물 도우미 대화 화면 — 답은 services/helper_service.dart)
│   ├── dictionary_catalog.dart   (사전 자료 검색과 시트 - 검색 화면과 책장이 함께 씀)
│   ├── book_info_page.dart       (성경 66권 상세 + 책 머리말 시트 showBookInfoSheet)
│   ├── my_page.dart              (마이페이지)
│   ├── verse_memo_page.dart      (말씀메모 목록 - 표시·의미·글 메모 통합)
│   ├── memo_detail_page.dart     (글 메모 편집)
│   ├── share_page.dart           (나눔 탭 - 오늘의 말씀·말씀 카드 만들기·소식·새 찬양)
│   ├── profile_page.dart         (마이 탭 - 인스타 내 페이지처럼: 숫자 셋·내 말씀 카드 격자·내 기록)
│   ├── verse_card_page.dart      (말씀 카드 만들기)
│   ├── activity_page.dart        (MyRecordsSection - 마이 탭 아래의 내 기록·도구·설정, 옛 활동 탭)
│   └── dictionary_page.dart      (원어사전 - 4탭)
└── services/
    ├── bookmark_service.dart / highlight_service.dart / memo_service.dart
    ├── commentary_service.dart   (교부 주석)
    ├── cross_reference_service.dart
    └── book_info_service.dart
```

---

## 에셋 구조
```
assets/
├── bible/{version}/{bookKey}/{chapter}.json  (korv, kjv, chiun · 폴더명은 bookKey 전체 이름)
├── data/
│   ├── hebrew_dict.json      (1.9MB - 8,270항목)
│   ├── greek_dict.json       (1.3MB - 5,689항목, 번호 116개 없음)
│   ├── hebrew_alphabet.json  (22자)
│   ├── greek_alphabet.json   (24자)
│   ├── cross_references.json (5.5MB - OpenBible.info CC BY 4.0, 29,321절·338,605참조, tools/build_cross_ref.py)
│   ├── book_info.json        (66권 메타 + 머리말: 이 책은·내용 구분(장 범위)·그리스도와 이 책·저자 견해 — tools/book_intro/merge.py, 직접 쓴 글)
│   ├── topics.json           (30주제(2026-12-26 +10): 뜻·낱말 풀이·성경 속 흐름·말씀 모음·견해 차이 — 원고 tools/topics/topics_src.py, build_topics.py가 구절·인용·원어 번호 검사. 직접 고치지 말 것)
│   ├── background.json       (49항목 — 2026-12-31 전 항목을 본문·사료와 대조해 고침, 확인 안 되는 '재미있는 사실'은 뺌. test/content_background_test.dart가 인용·구절 검사)
│   ├── bible_stats.json      (개역한글 본문에서 직접 센 통계 — tools/stats/build_stats.py + words.json. 본문 고치면 다시 실행)
│   ├── bible_dictionary_ko.json (성경 사전 636항목 - 이스턴 1897 공개도메인 요약 번역, 편집 주 포함.
│   │                          2026-12-12 +149: 도량형·화폐·동식물·물건·옷·절기·제사·풍습·직분·지형, tools/bible_dictionary/add_terms.py + terms2/,
│   │                          감수 메모 20건은 terms2/out_*.json review_note)
│   │                          2026-12-12 +150: 신앙 낱말·영의 세계·성경 말(아멘·셀라·마라나타)·예배·정결·우상·직분·생활·무기, terms3/ (감수 메모 30여 건),
│   │                          구절 표시 검사 tools/bible_dictionary/check_refs.py (있는 장·절인지)
│   ├── bible_names_ko.json   (인물 152·지명 86 - STEPBible TIPNR CC BY 4.0, 이스턴에 없고 본문 10회 이상 나오는 이름,
│   │                          한글 이름은 개역한글 표기(본문 대조 검사), 가족·처음 나오는 구절. tools/names/)
│   ├── commentary/index.json (주석 있는 장 목록 - tools/build_commentary_index.py, 주석 바꾸면 다시 실행)
│   └── commentary/{bookKey}/{chapter}.json (1,181장 / 전체 1,189장, 모두 한글 요약 korean_verses)
│         - 교부 주석 750장: 19세기 공개도메인 영역본, 편집 주 16건 (tools/build_commentary.py + merge_commentary_ko.py)
│         - 매튜 헨리 주석 431장 (2026-11-27): 교부 주석이 없던 장만, 1706–1721 공개 도메인, bible.helloao.org API
│           단락별 영문 발췌 + 한글 요약 1,318항목, 편집 주 6건 (tools/build_commentary_mh.py)
│         - 아직 없음 8장: 욘 4, 아 3 (원본에 없음), 민 32–35, 수 22–23 (원본이 한 장씩 밀려 있어 뺌)
└── images/ (스플래시)
```

---

## 완료된 기능

### 성경 읽기 (bible_read_page.dart)
- 장 스와이프 + 절 탭 토글 on/off
- 다중 절 선택 (탭 토글 누적, _anchorVerse 없음)
- 절 액션바: 복사 / 말씀메모 / 참조 / 닫기
- 교차참조: 1절만 선택 시 활성화
- 클래식 모드 / 폰트 크기 (SharedPreferences)
- AppBar: 절탭토글(고정) + T±T + ⋮(클래식/주석)
- 주석: CommentarySheet (교부 공개도메인)
  - AppBar 주석 버튼에 이 장 주석 개수 배지 (없으면 흐리게)
  - 주석 있는 절 오른쪽에 작은 책 아이콘 → 누르면 그 절 주석 (보기 설정에서 끄기 가능, 'show_commentary_marks')
  - 절 선택 액션바에 주석 버튼, 시트는 고른 절 주석을 맨 위에
  - 장 고르기(본문·홈) 격자에 주석 있는 장 금색 점 + '주석 있는 장 n / 전체'
  - 주석 없는 장은 같은 책의 가까운 주석 있는 장으로 이동하는 칩
- 펼친 자리 그대로 (2026-11-28): 화면 맨 위 절을 'last_read_verse'로 저장, 홈 이어읽기가 그 절로 열림 (resumeVerse, 하이라이트 없이)
- 보기 방식 (보기 설정, 'reading_layout'): 클래식(기본, 아래 문단 보기) | 절마다(예전 모습, 한 절씩 카드)
  - 예전 '클래식 모드'(이어진 글 + 꾹 눌러 복사, 'classic_mode')는 없앰 — 새 클래식에 합침
  - 필기 레이아웃 키에 '|lines' 꼬리표 → 보기 방식마다 따로
- 실물 성경 고증 (2026-12-10):
  - 본문은 문단으로 이어 쓰기 + 작은 위첨자 절 번호(1절은 큰 장 숫자가 대신), 왼쪽 맞춤(양쪽 맞춤은 한글 간격이 깨짐)
    문단 위치: assets/data/paragraphs.json (World English Bible 공개 도메인 USFM의 \p·\q 표시, tools/paragraphs/)
  - 절 탭은 TextSpan 인식기, 절 위치는 각 절 첫머리 0폭 표지(_verseKeys)로 계산
  - 주석 있는 절은 관주 표시처럼 위첨자 금빛 점, 선택·의미는 글자 위 형광/밑줄
  - 쪽 머리: AppBar 제목이 지금 보이는 범위 '창세기 1:1–8' + 가는 겹줄
- 본문 펜 (2026-12-10, sheets/page_ink.dart, services/page_ink_service.dart): AppBar 펜 아이콘
  - 도구 막대 두 줄: 윗줄 색, 아랫줄 도구·되돌리기·완료 (좁은 폰에서 색과 되돌리기가 겹치던 것)
  - 펜(잉크 4색) · 형광펜(4색, 거의 수평이면 곧게 폄) · 지우개(획 단위) · 되돌리기, 한 손가락=쓰기, 두 손가락=넘기기
  - SharedPreferences 'page_ink:{book}:{ch}', 획마다 쓸 때의 보기(글씨 크기|글꼴|폭) 저장 → 같은 보기에서만 그림,
    다르면 '그 보기로' 안내. 여백 노트는 ⋮ 메뉴·오른쪽 끝 밀기로 옮김
- 책 머리말 (2026-12-12): 장 머리의 권 이름(ⓘ)을 누르면 이 책 소개 시트 — 이 책은 · 내용 구분(누르면 그 장, 읽는 곳 표시) · 그리스도와 이 책 ·
  저자·연대 견해가 갈리면 한 줄(전통 견해 + 다른 견해). 장 머리 높이는 그대로 (필기 위치 보존). test/book_info_test.dart
- 종이 성경 느낌: 본문 명조 글꼴 NanumMyeongjo (OFL, assets/fonts, 보기 설정에서 명조/고딕 'reading_font'), 장 머리(권 이름 + 큰 장 숫자 + 닻 장식선)
- 여백 노트 (sheets/margin_note_panel.dart): AppBar 펜 아이콘 또는 오른쪽 끝을 밀면 오른쪽에서 열리는 필기 패널
  - 글 / 손글씨(공책 줄, 잉크 4색, 되돌리기) → 말씀메모(MemoService, 손글씨는 drawing 블록)로 절과 함께 저장
  - 적을 곳 = 선택한 절, 없으면 읽던 절 / 아래에 이 장의 필기 목록 (누르면 편집, 절 누르면 본문 그 절로)
- 한 절씩 묵상 (meditation_scroll_page.dart): ⋮ 메뉴, 한 화면 한 절 세로 넘기기, 표시·메모·복사·본문으로, 장 끝에서 다음 장 이어 불러옴
- 여백 노트 잉크는 라이트/다크 짝 색(memo.dart kInkPairs)으로 저장값 그대로 두고 화면 밝기에 맞춰 그림
- 읽은 흔적 (손때): 펼친 장(ExperienceService 'voyager_read_chapters')을 장 고르기 격자에 작은 ✓ + '읽은 장 n',
  홈 권 목록에 'n/전체장' + 얇은 금색 진행 줄 (loadChapterMarks / readChaptersOf, sheets/commentary_sheet.dart)
- 주석은 오른쪽 옆 패널 (2026-12-10, sheets/commentary_sheet.dart showCommentaryPanel): 바깥 탭·오른쪽으로 밀기·닫기 버튼으로 닫음
- 뒤로 가기 (2026-12-10, services/reading_history.dart): 참조·성경 전체·책갈피·주석 장 이동으로 건너뛰기 직전 자리를 쌓고
  왼쪽 아래 '← 창세기 1:29' 칩으로 돌아감. 좌우 넘김은 기록 안 함. 메모리에만, 바깥에서 본문을 새로 열면 비움 (BibleReadPage.keepHistory)
  - 폰 뒤로 버튼(PopScope)도 기록이 있으면 먼저 이전 자리로, AppBar ←는 늘 본문을 닫음
- 책갈피 (2026-12-10, services/ribbon_service.dart): 가름끈 세 가닥(빨강·금색·파랑), 하단 바 '책갈피' → 꽂기/옮기기/빼기/바로 넘어가기,
  끈 꽂힌 절 옆에 끈 색 표시. SharedPreferences 'reading_ribbons'. 말씀메모 '표시만'(BookmarkService)과는 별개
- 성경 전체 보기 (2026-12-10 정리): 홈 '전체 보기'와 본문 '성경 전체'가 같은 BiblePickerSheet(book_select_page.dart) 사용
  - '성경 전체' 제목 + '절까지 고르기' 토글(본문에서 열면 켜진 채), 탭 이름이 권 › 책 이름 › n장으로 바뀜
  - 권 목록엔 이어 읽기 줄 없음 (기능이 많아 보여서 뺌 — 이어 읽기는 홈 카드에만)
  - 장·절 격자: 책 이름 제목 줄, 둥근 카드 칸, 읽던 장 테두리, 읽은 장 옅은 초록, 모든 장에 주석 있으면 점 숨김
  - test/bible_picker_test.dart
- 본문 버튼 배치 (2026-12-10 새 배치, sheets/reading_chrome.dart): 성경 앱이 아닌 앱에서 따옴 (애플 북스 읽기 메뉴 · iOS 26 떠 있는 막대 · 스포티파이 가사 카드 · 유튜브 댓글 미리보기)
  - 상단 = ← + 쪽 머리 제목(누르면 성경 전체)만. 아래 가운데 떠 있는 막대 [성경] [듣기] [주석(개수)] [책갈피] [더 보기] (2026-12-11, 아이콘 위·글자 아래)
  - 듣기 = 막대 바로 위에 뜨는 재생목록 (ListenPlaylist, 2026-12-11), 위 두 칸 [말씀] [찬양]
    - 말씀: 이 장부터 다음 4장까지(절 수), 누르면 그 장으로 넘기며 재생(_playFrom), '○절부터'는 읽던 절부터
    - 찬양: 이 장 말씀으로 지은 찬송(누르면 유튜브) + '근거 말씀 · 원곡 자세히'(찬송 패널) + CCM 한 줄(유튜브 검색 '{책} {장}장 CCM')
    - 찬송이 있으면 듣기·찬양 칸에 금색 점. 찬송·CCM 녹음은 앱에 넣지 않음 (저작권)
    - 앱 안에서 듣기 (2026-12-11): 찬송을 누르면 창 안에서 유튜브 공식 임베드 플레이어로 재생 (youtube_player_iframe, sheets/hymn_video_player.dart).
      영상 id = assets/data/hymn_videos.json (181/181곡, tools/hymns/videos_part*.json 검토용 원본 + merge_videos.py). oEmbed로 임베드 허용 확인한 것만.
      2026-12-12 운영자·소속 확인된 채널만 (157곡 '성악가 이동명', 나머지 C채널·서울모테트·람원교회(합동) 등, tools/hymns/channel_review.md).
      들어 볼 곡(반주만·영어·성가대 등): 131 · 538 · 112 · 123 · 371 · 615. 화면 끄면 멈춤(유튜브 약관)
    - CCM 새 곡 (2026-12-11, services/ccm_service.dart): 마커스워십·어노인팅·제이어스·위러브·예수전도단 채널 RSS를 GitHub Actions가 매일 모음
      (tools/ccm/build_ccm_feed.py, .github/workflows/ccm_feed.yml → ccm-feed 브랜치 ccm_feed.json). 예배 실황 전체·쇼츠·잡담·임베드 막힌 영상은 거름.
      영상 설명의 성경 구절('시편 139편', '사 40:31')을 찾아 그 장 [찬양] 칸에 'CCM · 이 장 말씀으로 만든 곡', 아래 '새로 올라온 찬양'.
      앱은 raw.githubusercontent 주소 → 지난번 받은 것 → 앱에 든 assets/data/ccm_feed.json 순서. 팀 바꾸려면 스크립트 CHANNELS
  - 더 보기 = 아래에서 올라오는 시트: 위 큰 칸 펜 · 검색 · 보기 설정 · 말씀메모 / 아래 목록 여백 노트 · 한 절씩 묵상 · 도움말 (showReadingMenuSheet)
  - 읽으며 손으로 내려가면 위 쪽 머리도 함께 위로 숨고 막대는 '29:14' 자리 알약으로 접힘 (UserScrollNotification — 앱이 펼친 자리로 옮기는 스크롤엔 반응 안 함).
    되올리거나 여백 탭(절 아닌 곳)·알약 탭으로 위아래 함께 펼침. 쪽 머리는 Scaffold appBar가 아니라 본문 위에 겹쳐 떠 있음(_pagePadding 위쪽 = 머리 높이). 첫 실행 안내 'reading_chrome_hint'
  - 막대 뒤 본문은 아래쪽을 종이색으로 흐리게 (애플 북스처럼)
  - 장 끝: '이 장과 함께'(찬송 첫 곡 · 주석 첫 줄 미리보기 카드) + 'n장 계속 읽기' 카드 + ← 앞 장. 듣는 중엔 막대 대신 플레이어
- 성경 그림 (2026-12-12, services/illustration_service.dart, sheets/illustration_view.dart): 귀스타브 도레 성경 판화(1866, 공개 도메인) 219점을 장·절에 이음
  - 주석 패널 맨 위 '그림 n' 가로 줄(고른 절 그림 먼저) → 누르면 크게 보기(두 손가락 확대, 제목·구절·출처), 장 끝 '이 장과 함께'에 그림 카드
  - assets/data/illustrations.json (tools/illustrations/: 위키백과 표 → Commons 라이선스 확인, 한글 제목 dore_ko.json). 외경 20점·CC 표시 1점 뺌
  - 그림은 앱에 넣지 않고 Commons 주소(목록 330px, 크게 960px)로 불러옴 → 인터넷 필요
- 찬송 (2026-12-10, services/hymn_service.dart, sheets/hymn_panel.dart): 이 장 말씀에 바탕을 둔 새찬송가를 주석처럼 오른쪽 옆 패널로.
  장 번호·제목·근거 구절·영어 원곡(공개 도메인)만, 한글 가사·악보·녹음은 저작권 때문에 넣지 않음 → '유튜브에서 듣기'(검색 링크, url_launcher)
  근거 범위 첫 절에 음표 표시 (보기 설정 'show_hymn_marks'). assets/data/hymns.json 181곡 (tools/hymns/, 장 번호는 GitHub 목차 3곳 대조, 630장 이후 뺌)
  사람 감수 필요: 영어 원곡 확인 안 된 34곡·느슨한 연결 6곡 (tools/hymns/hymns_draft.json src). CCM은 나중에 같은 틀로
- 침례/세례 (2026-12-10 대조): 1961 개역한글판은 대부분 '침례'이고 행 2:38 · 고전 1:14–17만 '세례' (위키문헌 개역한글판과 88절 대조).
  우리 korv는 그 5절까지 '침례'로 되어 있어서 바로잡음.
- 오타 하나 더 (2026-12-18): 빌 4:19 '영광 가운게' → '가운데'
- 오타 더 (2026-12-31): 행 8:28 '아사야' → '이사야' (30절·KJV 대조), 에 4:9 '모드드개' → '모르드개', '궁휼' 3곳 → '긍휼'
- 오타 하나 더 (2026-12-26): 수 1:5 '너의 함께' → '너와 함께' (수 3:7·1:9·KJV·和合本 대조). 시 16:11은 KJV·和合本의 '주의 앞에는 기쁨이…' 구절이 우리 본문에 없음(위키문헌도 같음) — 종이 성경 대조 필요, 그때까지 오늘의 말씀·도우미에서 뺌
- 오타 하나 더 (2026-12-24): 렘 49:38 '엘림' → '엘람' (앞뒤 절·KJV·和合本 대조)
- 두 번째 검토에서 고친 것 (2026-12-24, 본문·홈·검색·듣기·트래커·메모 — 여러 검토자 + 재검토, test/review2_*_test.dart):
  - 합쳐진 절(빈 절)은 verses에 빈 글 그대로 두고 안내 글은 그릴 때만 넣는다 → 안내 글이 복사·카드·말씀메모·여백 노트·묵상·듣기에 말씀처럼 들어가지 않음
  - 읽던 자리: 옮겨 주는 줄(_jumpLine)과 맨 위 절을 세는 줄(_topLine)을 맞춤 (열 때마다 한 절씩 앞으로 밀리던 것). 쪽 머리는 화면 맨 위 절(_headVerse)
  - 다른 보기에서 쓴 필기 안내는 장 머리 오른쪽 작은 칩(본문을 밀지 않음) · 떨어진 절을 고르면 '1:3 외 1절' · ReadingHistory는 본문 화면마다 따로
  - 검색: '요 3:16-18'·'시 23:1,2'·'Psalm 23'·'유 5'를 알아듣고, 없는 절은 바로 가기를 안 보임 (VerseSearch.resolve, 읽던 번역본 기준)
  - 듣기: 완료 신호는 말하기 시작한 때의 세대로 확인(웹에서 다음 절·빠르기가 엉뚱한 절로 가던 것), 빈 절은 읽지도 기다리지도 않음, 날짜 셈은 달력 날로(서머타임)
  - 홈은 다른 화면에서 돌아올 때 번역본·읽던 자리를 다시 읽음 · 마이 탭 숫자는 탭이 보일 때 다시 셈 · 말씀메모 찾기는 글 전체에서
  - 웹에서는 메모에 사진 넣기 단추를 숨김 (저장되지 않던 것). 폰에서 사진을 앱 폴더로 옮겨 두는 일은 남음 (path_provider 필요)
- 세 번째 검토에서 고친 것 (2026-12-26, 주석·참조·사전·소식·앱 뼈대 — 여러 검토자 + 재검토, test/review3_*_test.dart):
  - 절 번호 맞춤 (services/verse_numbering.dart): 교차참조·주석은 KJV 절 번호 → 읽는 번역본의 절로 옮김 (고후 13:12–14, 요삼 14–15, 막 7:16, 행 24:7–8, 요일 5:7, 합쳐진 절).
    두 본문을 나란히 읽어 확인한 것만. 개역한글에 없는 절(마 17:21 등 7곳)의 한 절짜리 주석은 숨김 — 막 9:44 주석(48절에 같은 말이 있음)은 사람 감수
  - 참조 카드: 합쳐진 절은 글이 든 절과 묶어 '시편 105:5–6', 글이 없으면 카드를 안 만듦
  - 원어 사전 (tools/dict/fix_dict.py, removed_for_review.json): 헬라어 같은 번호 둘(32a·32b) 가운데 다른 낱말 181항목에서 잘못 붙은 헬라어 글자·풀이를 뺌(한글 뜻은 남김),
    히브리어 360항목의 뜻에 붙어 있던 다음 항목 글을 잘라 냄, 겹친 4항목 뺌 → 히브리어 8,270. 'H430'·'G26'으로 찾기
  - 인물·지명 (tools/names/fix_refs.py — build_names.dart merge 뒤에 돌림): 이름이 본문에 없는 절·다른 사람/곳의 절을 칩에서 뺌. 뺀 기사는 refCount -1 = '모두 n절'을 말하지 않음.
    삼하 17:20 '아히마하스'는 위키문헌·다른 개역한글 사이트도 같아서 본문 그대로 둠
  - 새 찬양 구절 찾기 (tools/ccm/build_ccm_feed.py, test_refs.py 60가지): 낱말 경계, 시각·곡 길이 거르기, 실제 있는 장·절만, 요일·흔한 낱말과 같은 약어는 홀로 있으면 안 받음
  - 소식·새 찬양은 손에 든 것을 바로 보여 주고 30분(못 받았으면 2분) 지나면 뒤에서 다시 받음, 나눔 탭 당겨서 새로 고침
  - 안드로이드 뒤로: 다른 탭에서는 성경 탭으로 먼저 · 장을 못 불러오면 오류 화면 + '다시 시도'(오류 글을 1절처럼 보이지 않음)
  - 예전 저장분의 안내 글은 읽을 때 빈 글로 (VerseRef.fromJson storedVerseText, 말씀 카드) · 도우미·카드 찾기는 없는 절을 '○절까지 있어요'로 답함
  - 和合本 자리 표시 71곳('a' 69 + '併入上節' 2)을 빈 절로 바꿈 (2026-12-26, tools/bible_check/fix_chiun_placeholders.py, verse_numbering.dart _chiun 표, test/content_chiun_test.dart)
- 본문 점검 (2026-12-10): 1,189장 구조 검사(빈 절·절 수·이상한 글자) + 한 글자 오타 후보 검사 → 오타 28곳 고침(롬 8:11 '가운게서' 등,
  위키문헌도 같은 오타라 같은 디지털 원본에서 온 것). 합쳐진 절 표시('8절과 같음' 등)는 빈 절로 통일 → 화면에 '앞뒤 절에 포함' 안내.
  6장(창1·시23·사53·요3·롬8·계21)은 위키문헌과 대조해 차이 없음. 전체 낱말 대조는 아직 안 함. 和合本 요 7:53이 8:1에 붙어 있던 것 나눔
- 홈 단축 버튼 (2026-12-10): 4칸 × 두 줄, 최대 8개 ('main_shortcuts', 'main_shortcuts_v'=2). 기본 = 검색·말씀메모·원어사전·트래커 / 듣기·어린이·성경사전(사전 탭)·마이
- 성경 색인 색 (2026-12-16): 권 고르기에서 구약 = 검정, 신약 = 빨강 가죽에 금박 명조 글씨 (실물 성경 옆면 색인처럼, 사용자 요청).
  구약/신약 버튼·갈래 색인·권마다 약자 표(창·출·마·막)에 같은 색, 갈래마다 다르던 무지개색은 없앰. kOtLeather/kNtLeather/kGoldLeaf (sheets/leather_index.dart)
- 홈 '펼친 성경' (2026-12-16, sheets/open_bible_home.dart, services/home_style.dart): 읽던 절부터 펼쳐진 종이 한 쪽 + 본문 위 '○절부터 이어서 읽기' + 꽂아 둔 가름끈(누르면 그 자리) +
  옆면 색인(누르면 그 갈래로 성경 전체) + 아래 번역본 고르기/성경 전체. 예전 카드 홈은 남겨 둠 — 홈 '홈 화면 편집' 또는 마이페이지 '홈 화면 모양'에서 바꿈
  ('home_style' = open|classic). 시안 1~3은 design/home_src.html (2번 '가죽 표지'는 다음 후보). test/home_style_test.dart
- 다크모드 (2026-12-16, 사용자 피드백 '찾기 힘들다'): 홈 맨 위 달/해 아이콘 + 본문 보기 설정 '화면 색' + 마이페이지 (sheets/theme_toggle.dart)
- 앱 아이콘 (2026-12-16): 원본 tools/icon/source.png에서 흰 카드를 걷어 내고 tools/icon/make_icon.py로 안드로이드 적응형·iOS·웹 아이콘을 한꺼번에 만듦 (직접 고치지 말 것)
- '← 이전 자리' 칩은 듣기 창이 열리면 숨고, 재생 중에는 플레이어 위에 쌓임 (높이를 숫자로 고정하지 않음)
- 시험용 APK: 이 PC엔 안드로이드 SDK가 없음 → GitHub Actions '.github/workflows/android_apk.yml' (gh workflow run android_apk.yml --ref main, 시험용 서명)
- 엄지 색인: 홈 권 목록 위 갈래 탭(구약 율법서·역사서·시가서·대선지서·소선지서 / 신약 복음서·역사서·바울 서신·일반 서신·예언서),
  누르면 그 갈래로 넘어감 (갈래 머리 높이로 위치 계산, book_select_page _jumpToGroup)
- 음성 성경 (2026-12-10, services/audio_bible_service.dart AudioBible, sheets/audio_player_bar.dart): 본문 하단 바 '듣기' · ⋮ '들려주기' · 홈 단축 '듣기'(이어읽기 자리에서 바로 읽기, BibleReadPage.autoListen)
  - 기기 음성 합성(flutter_tts)으로 한 절씩 → 녹음 저작권 없음, 오프라인. 읽는 절 표시·따라 스크롤(손으로 스크롤하면 4초 쉼)
  - 플레이어 두 줄 (2026-12-16): 윗줄 재생, 아랫줄 [절 고르기][1.0배][목소리][타이머] — 이름·지금 값을 글자로, 누르면 하나씩 고르는 시트 (AudioOptionsRow, 듣기 목록 아래에도 같은 줄)
  - 절부터 듣기: 본문 절 선택 → '여기부터 듣기' / 듣기 목록 '절 골라 듣기' / 플레이어 '절 고르기'
  - 빠르기 0.7~2.0 ('audio_rate'), 잠들기 타이머(15/30/60분·장 끝), 장 끝 → 다음 장 이어 읽기
  - 안드로이드 매니페스트 queries에 TTS_SERVICE 필요 (넣어 둠)
  - 목소리 고르기 (플레이어 ⚙): 기기 목소리 중 사람 목소리에 가까운 것(Natural·향상됨·Google·network)을 자동으로 먼저, 'audio_voice_{언어}'
  - AI 낭독 (2026-12-10): Supertonic 3(Supertone, 모델 OpenRAIL-M) 목소리 M5(차분한 남성)·F1(여성)로 미리 만든 장별 mp3+절 시각 json
    (tools/audio_bible/generate.py, 결과 D:\bible_new\audio_out, venv D:\bible_new\tts_env2). 빌드 때 --dart-define=AUDIO_BASE_URL=... 로 주소를 주면
    개역한글 장은 녹음으로 재생(just_audio), 파일 없으면 기기 목소리. 'audio_source' = M5|F1|device. 올려 둘 곳(호스팅)은 아직 안 정함

### 바이블 트래커 (2026-12-10 강화, bible_tracker_page.dart)
- 읽기 기록: 본문에서 장을 펼치면 날짜별로 자동 기록 (services/reading_log_service.dart 'reading_log')
- 플랜 (services/reading_plan_service.dart): 1년 통독 · 1년 구약·신약 함께 · 90일 핵심 · 90일 신약 · 30일 신약 · 40일 사복음서 · 60일 시편·잠언 · 직접 만들기(범위+일수)
  - 장을 날마다 고르게 나눔, 오늘 분량 칩(누르면 본문, 꾹 누르면 읽음 표시), 밀린 분량, 앞섬/밀림, 전체 일정 시트
- 연속·최장 연속·이번 주·성경 전체 %, 월 달력(읽은 장 수만큼 진하게), 퀘스트 9개
- 켜기/끄기: 활동 탭 설정 '바이블 트래커 사용' (TrackerSettings 'tracker_enabled'). 끄면 홈 단축·활동 타일이 숨고 날짜별 기록도 멈춤 (쌓인 기록·플랜은 그대로)
- test/reading_plan_test.dart

### 어린이 성경 (2026-12-10, kids_bible_page.dart): 활동 탭 · 홈 단축 '어린이'
- 64편 (구약 34 · 신약 30, 2026-12-31 +16: tools/kids_bible/out_5.json + check_new.py, 있던 48편도 본문 대조해 38곳 고침. 진도는 id로 저장하므로 id는 바꾸지 말 것), assets/data/kids_bible.json — 성경 본문을 바탕으로 새로 쓴 이야기 (다른 어린이 성경을 옮기지 않음, 초안 tools/kids_bible/)
- 이야기 + 성경에서 읽기 + '성경은 이렇게 말해요' 핵심 구절 2~3절(tools/kids_bible/key_verses.json, 개역한글 본문 그대로) + 외울 말씀(개역한글 본문에서 불러옴) + 이야기 나눠요 + 기도, 들려주기(AudioBible), 다 읽음 별 'kids_read'
- 새 화면·그림 (2027-01-02, 사용자 요청 'ui·아이콘 다 바꾸기'): 이모지를 없애고 이야기마다 앱이 직접 그린 그림 한 장 (sheets/kids_art.dart 도구·KidsScene(id) + kids_scenes_1~4.dart, 120×90 그림판, 그림 파일·인터넷 없음).
  그림 규칙: 하나님·예수님·성령님·천사를 사람으로 그리지 않음(빛·빈 십자가·열린 무덤·떡과 물고기 등 본문에 나오는 것으로), 예수님 자리에 홀로 선 사람도 두지 않음, 다른 사람은 얼굴 없는 단순한 모습, 본문에 있는 것만, 글자 없음.
  그림 보기: KIDS_ART_SHEET=1|2|3|4|all flutter test test/kids_art_sheet_test.dart → build/kids_art/sheet_*.png, 화면 보기: KIDS_PAGE_SHOT=1 flutter test test/kids_bible_page_test.dart
  목록 = 이어서 읽기 큰 카드 + 별 n/64 + 구약|신약 + 그림 카드 두 줄, 이야기 = 큰 그림 + 아래 막대 [앞 이야기][들려주기][다음 이야기] + 끝에 다음 이야기 카드. 단추는 TIcon (TG.star·heart·talk·pray·play·pause 등). json의 emoji 칸은 남겨 두되 화면에서 안 씀
- 사람 감수 아직 (교회 교사·부모가 한 번 읽어 보면 좋음 — 이야기 글과 그림 64장). test/kids_bible_test.dart · kids_bible_page_test.dart · kids_art_test.dart

### 말씀메모 (2026-11-26 북마크·형광펜·묵상 노트 통합)
- 이름은 앱 전체에서 '말씀메모' 하나 (본문 액션바, ⋮ 메뉴, 홈 단축, 활동 내 기록, 사전 탭 아이콘)
- 저장소는 그대로 셋 — 화면에서만 묶음 (데이터 이전 없음)
  - 의미 고름 → HighlightService (핵심/적용/질문/감동/기도 = yellow/green/blue/pink/orange)
  - 글 씀 → MemoService (자세히 쓰기 → MemoDetailPage)
  - 둘 다 없이 저장 → BookmarkService ('표시만')
- 말씀메모 시트(_VerseMemoSheet): 의미 칩 + 짧은 메모 + 자세히 쓰기 + 표시 지우기(글 메모는 남김)
- 목록(VerseMemoPage): 검색 + 필터(전체/글 메모/의미별/표시만), 밀어서 삭제(글 메모만 확인)

### 통합 검색 (2026-12-16, search_page.dart) — 사전 검색과 구절 검색을 하나로 (사용자 요청)
- 홈·본문·찾기 탭이 모두 같은 화면을 연다. 칸: 전체 | 말씀 | 사전 | 원어 | 찬송·이야기 | 내 메모 (결과 있는 칸만)
- '요 3:16'·'시편 23편'·'John 3:16' → 맨 위 바로 가기 카드 (services/verse_search_service.dart parse)
- 본문 찾기: 적은 말 그대로 먼저, 그다음 낱말이 모두 든 절. 번역본·범위 고르기는 '말씀' 칸. test/search_test.dart
### 나눔 탭 (2026-12-18, share_page.dart) — 활동 탭을 대신함 (사용자 결정)
- 공개 피드는 '소식'뿐: 보물이 확인한 글만, 댓글 없음. 아무나 올리는 공개 커뮤니티는 만들지 않는다 (이단 포교·관리 부담)
- 오늘의 말씀: assets/data/daily_verses.json 365절이 날마다 하나씩 (2026-12-26 174→365. tools/news/build_daily_verses.py가 장·절·빈 절·겹침·문장 끝·세 번역본 절 번호 맞춤 검사, 뺀 절은 REMOVED에 까닭과 함께, 풀이 없이 본문 그대로)
- 소식: assets/data/news.json을 고쳐 main에 올리면 앱이 raw.githubusercontent 주소로 받아 옴 → 지난번 받은 것 → 앱에 든 파일 (services/news_service.dart)
  바깥 분 글은 by·church(교회·교단)를 적고 사람이 읽은 뒤에만 넣음 → 화면에 '확인됨' 표시. 지어낸 글·사람은 넣지 않는다
- 새 찬양: CcmService 최신 3곡, 누르면 앱 안 유튜브 플레이어
- 말씀 카드 (2026-12-18, 사용자 요청: 성도들이 와닿은 말씀을 예쁜 바탕에 적어 카톡 프로필·지인에게 보냄)
  verse_card_page.dart + sheets/verse_card_view.dart + services/verse_card_service.dart ('verse_cards', 최대 60장, 모양만 저장하고 볼 때 다시 그림)
  바탕 10가지는 코드로 그린 것과 앱의 바다 그림 2장(저작권 걱정 없음) + 내 사진(image_picker, 사진은 앱에 남기지 않음 → 목록에 안 들어감)
  정사각/세로, 명조/고딕, 글씨 크기. 본문은 고치지 못함(성경 그대로). 1080px PNG → share_plus (폰은 공유 창, 웹은 내려받기)
  들어오는 길: 나눔 탭 · 오늘의 말씀 '카드' · 본문 절 선택 막대 '카드'(이어진 절, 260자까지) · 마이 탭. test/verse_card_test.dart
- 마이 탭 (profile_page.dart): 이름('profile_name') · 읽은 장/말씀메모/말씀 카드 수 · 내 말씀 카드 격자(꾹 누르면 지우기) · 내 기록(MyRecordsSection) · 톱니 = 설정(MyPage)
- 나눔 탭 새 모습 (2026-12-18, 사용자 요청 '트렌드하게'): 맨 위 동그란 바로 가기 넷(나의 오늘·말씀 카드·내 글 카드·물어보기) →
  오늘의 말씀(날마다 다른 풍경 위에 본문, 아래 단추 줄: 본문 펴기·오늘에 남기기·카드·복사) → 나의 오늘 → 새 찬양(옆으로 넘기는 큰 그림 줄) → 소식(둥근 카드)
- 나의 오늘 (2026-12-18, daily_note_page.dart + sheets/daily_leaf.dart + services/daily_note_service.dart 'daily_notes'):
  하루에 말씀 한 절 + 한 줄 느낌(60자) + 종이 색 넷 = 색종이 한 장. 하루 한 장(다시 적으면 바꿔 씀), 본문은 못 고침.
  나눔 탭 칸(오늘 한 장 또는 빈 자리 + 지난 이레) · 모아 보기(달력 + 그 달 종이, 이어 적은 날 수) · 마이 탭 줄.
  혼자 쓰는 기록(폰 안에만) — '우리 방'이 생기면 같은 한 장을 방에도 올린다. test/daily_note_test.dart
  '오늘'은 화면에 묶어 두지 않는다 (FreshToday: 앱으로 돌아올 때·자정·누를 때 다시 읽음 — 켜 둔 채 날이 바뀌면 어제 종이에 덮어쓰던 것, 2026-12-22).
  저장된 값은 하나씩 읽고 못 읽는 것은 그대로 남김 (한 장이 깨져도 나머지를 지우지 않음)
- 말씀 카드 더하기 (2026-12-18, 사용자 요청): [마이에 저장]과 [보내기]를 따로 · '내 글' 카드(VerseCardSpec.own, book이 빈 값, 200자,
  구절 표시를 달지 않음 — 말씀과 헷갈리지 않게) · 내 사진은 찍기/사진첩 고르기 · '말로 만들기' 바탕(sheets/card_scene.dart):
  AI 그림이 아니라 적은 말에서 아는 낱말(노을·새벽·밤·바다·산·언덕·숲·별·달·구름·눈·꽃·십자가)을 찾아 앱이 직접 그림,
  'made:{모양 번호}:{적은 말}'만 저장. 진짜 AI 그림은 서버·비용이 들어 안 넣음
- 다음: 초대받은 사람끼리 하루 한 절을 나누는 '우리 방'(셋로그처럼) — 로그인·서버를 정한 뒤. 시안 design/share_drafts.html. test/share_test.dart
### 보물 도우미 1단계 (2026-12-18, services/helper_service.dart + helper_page.dart) — 사용자 결정
- AI 모델이 아니다. 묻는 말을 규칙으로 알아듣고 **앱에 든 자료에서만** 찾아 대화처럼 답한다. 지어내지 않고, 답마다 찾은 곳을 밝히고, 못 찾으면 못 찾았다고 한다
- 알아듣는 것: 구절('요 3:16 보여 줘') · 책('로마서는 어떤 책', '시편은 몇 편') · 뜻·사람·곳('은혜가 뭐예요' → 사전 + 본문에 나오는 절) ·
  마음·형편('두려울 때 읽을 말씀' → kHelperMoods 30여 가지, 풀이 없이 본문 그대로. 낱말 조각(cue)은 다른 낱말 속에 안 걸리게 길게. 맞음·폭력·유산·난임·죽고 싶다는 말(_notForMoods)에는 형편별 말씀으로 답하지 않음 — 따로 돌보는 답은 사람 감수 뒤에) · 그 밖의 낱말
- 찾기 탭 물음 칸이 도우미를 연다 (홈·본문의 돋보기는 통합 검색 그대로). 답 안에 '자세히 보기'·'찾은 것 모두 보기'·말씀 카드 만들기
- 낱말 뽑기는 띄어 쓴 낱말 단위 ('요한'의 '요', 사람 이름 '에서'를 지우지 않게). test/helper_test.dart
- 더 똑똑하게 (2026-12-20): 주석('요 3:16 주석')·찬송('시편 23편 찬송')·어린이 이야기·내 메모('내 메모에서 은혜 찾아 줘')도 찾고,
  구절 답에는 그 절의 주석·찬송·이야기를 곁들임(HelperExtra, 누르면 그 패널·쪽이 열림). 주석은 한글 요약을 그대로 끊어 보여 줄 뿐 새로 풀어 쓰지 않고 편집 주를 함께 보여 줌
- 이어 묻기: 바로 앞 답(HelperContext)에 기대어 '다음 절'·'앞 절'·'17절은?'·'주석 보여 줘'·'찬송 있어요?'·'이 책은?'·'더 보여 줘'를 알아들음 (followUpOf — 알맹이 낱말이 있으면 이어 묻기가 아님).
  앞 답이 없으면 '어느 말씀인지 먼저' 되물음. 첫 물음은 성경 전체 읽기보다 먼저 답함 (전체 읽기는 첫 답 뒤에 시작)
- 검토에서 고친 것 (2026-12-22): 합쳐진 절(빈 절)은 '없다'가 아니라 '앞뒤 절에 포함'으로 답하고 다음 절로 건너뜀 · 곳 답은 곳 이름 바로 뒤에 어디/위치/지도가 올 때만
  (흔한 낱말과 같은 이름 _commonWordPlaces는 첫 낱말 + 자리를 묻는 꼴만) · 책 이름은 낱말 단위(bookIn: '요나단'은 요나서가 아님) · '16~18절' · 물음은 차례로 답함(겹치지 않게)
- 2단계(폰 안에서 도는 진짜 AI 모델)는 아직 안 함: 파일 1~2GB, 교리를 지어낼 위험 → 넣더라도 우리 자료를 읽어 풀어 주는 일만
### 보물 아이콘 (2026-12-16, sheets/treasure_icons.dart)
- 이모지 없앰 (2027-01-02): 앱 화면 어디에도 이모지를 쓰지 않는다 (웹에서 네모로 보이고 폰마다 달라서). 트래커 플랜·퀘스트, 본문 도움말, 배경 백과(갈래별 아이콘), 메모를 TIcon으로, 언어 고르기는 국기 대신 글자 딱지(sheets/lang_badge.dart — 언어는 나라가 아님). test/no_emoji_test.dart가 lib 전체를 검사, 아이콘 모아 보기: TICON_SHEET=1 flutter test test/treasure_icons_test.dart → build/ticons/. 자료 파일의 emoji 칸은 남아 있으나 화면에 안 씀
- 화면 글자 고딕 (2027-01-02): 웹에서만 NanumGothic(OFL, assets/fonts, google/fonts 저장소)을 글자 대신 쓰는 글꼴로 (main.dart _uiFallback) — 처음 몇 초 한글이 네모로 보이던 것 막음. 폰은 기기 글꼴 그대로
- TIcon(TG.이름): 둥근 선 + 금빛 한 획, 직접 그린 벡터. 새 버튼은 Material 아이콘 대신 이것을 쓴다 (닫기·화살표 같은 기본 기호만 Icons)
### 성경 지도 (2026-12-21, bible_map_page.dart + services/map_service.dart) — 찾기 탭 책장 '성경지도'
- 바깥 지도(타일) 없이 앱에 든 땅 모양으로 직접 그림 → 인터넷 없이 됨. 두 손가락으로 당기면 이름이 더 보임(단계 1~3), 겹치면 이름은 빼고 점만
- 곳 152(추정 17): assets/data/map_places.json — OpenBible.info Bible Geocoding Data(CC BY 4.0)의 으뜸 후보 자리 그대로 (땅 이름표 애굽·갈릴리만 자리를 옮김).
  점수 700 미만은 '추정 위치'(빈 동그라미 + 안내), 400 미만은 안 넣음(엠마오·소돔·소알 등). 한글 이름은 그 곳이 나오는 절 본문에 실제로 있는지 검사
- 땅 모양: assets/data/map_land.json — Natural Earth(공개 도메인) 해안선·호수·강(요단·나일·유브라데·티그리스)
- 곳을 누르면 설명 글 없이 그 곳이 나오는 절을 본문 그대로(VerseQuote) + '더 찾아보기'(통합 검색). 범위 단추: 이스라엘 땅·성경의 세계·애굽과 광야, '곳 찾기' 목록
- 둘 다 tools/map/build_map.py가 만듦 (원본은 받아서 폴더를 넘겨 줌, 앱·저장소에 안 넣음). 직접 고치지 말 것. test/bible_map_test.dart
- 이어 둔 곳 (2026-12-21): 사전의 지명 기사에 '지도에서 보기'(한글 이름과 영어 이름이 모두 맞는 70곳만), 도우미가 '베들레헴이 어디예요?'·'에베소 지도'에 지도로 답함(HelperExtra type map, 지도에 있는 곳 이름일 때만)
- 바울의 길 (2026-12-21): '바울의 길' 단추 → 1차·2차·3차 전도 여행·로마로 가는 길. assets/data/map_routes.json (tools/map/build_routes.py — 받아 둘 것 없이 돌아감).
  근거는 사도행전 본문뿐: 이름이 나오는 순서대로, 지도에 있는 곳만, 곳마다 그 이름이 나오는 절(본문에 있는지 검사). 선은 점선이고 '실제 길 모양은 아님'을 화면에 알림.
  '들른 곳' = 차례 + 그 절 본문 그대로. 범위 단추는 이스라엘 땅·성경의 세계·애굽과 광야 셋으로
- 본문에서 지도로 (2026-12-22): 장 끝 '이 장과 함께'에 '지도 · 곳 n' 카드 → 이 장에 나오는 곳 목록(처음 나오는 절) → 누르면 지도가 그 곳에서 열림.
  assets/data/map_chapters.json (708장, build_map.py가 함께 만듦 — 자료가 그 절이라 하고 본문에도 그 이름이 있는 절만). MapChapters.of(book, ch)
- 검토에서 고친 것 (2026-12-22, 여러 검토자 + 재검토): build_map.py EXCLUDE(그 이름이 그 곳이 아닌 절 — 창 49:10 실로, 겔 27:19 워단, 새 예루살렘 등) ·
  한두 글자 이름은 다른 낱말의 꼬리가 아니어야 함(ALLOW로 되살림) · count = 본문에서 확인된 절 수 · note(놉·립나: 같은 이름의 다른 곳이 있음, 곳 창과 도우미 답에 표시) ·
  한두 글자 이름은 '더 찾아보기' 숨김 · 지도 맞추기 계산 오류(clamp)·최대 배율. 계 1:11 '빌라멜비아' → '빌라델비아' 오타 고침
- 성경 속 길 (2026-12-22): 단추 이름 '바울의 길' → '성경 속 길', 길마다 basis(화면 아래 '점선은 ○○ 순서')·note. 출애굽 길 12곳 = 민수기 33장 순서 + 길갈(수 4:19),
  라암셋·엘림·기브롯핫다아와·하세롯·부논·이예아바림·벧여시못·아벨싯딤을 지도에 더함(kind camp = '진 친 곳'). 홍해 건넌 자리는 견해가 갈려 점을 찍지 않고 note로 알림.
  느보 산은 뺌(민 33:47의 느보는 성읍). 로마로 가는 길 범위는 '행 25:4–28:16'
- 길 더함 (2026-12-26): 아브라함의 길(창 11:31–13:18)·야곱의 길(창 28–35)·엘리야의 길(왕상 17–19)·요한복음 2–4장의 길 → 길 9개·들른 곳 84. 한 본문이 순서를 말해 주는 길만, 복음서끼리 맞춰 잇지 않음
- 같은 이름의 다른 곳 (2026-12-24): 베들레헴·베다니·이스르엘·하솔·미스바·라마·벧세메스·디본·고센에 note (build_map.py NOTES, 본문이 말하는 것만).
  사전의 '지도에서 보기'는 기사의 구절이 지도 그 곳의 구절과 겹칠 때만 (유다 이스르엘 기사가 잇사갈 이스르엘을 열던 것)
- 사람 감수로 남긴 것: 같은 이름의 다른 곳이 있을 수 있는 이름(갈멜·라마·미스바·길갈·하솔·베다니·벳새다·이스르엘·느보·가드 등 — 지도의 절은 맞고, 도우미·낱말 찾기에서 헷갈릴 수 있음)
- 날마다 알림은 아직: flutter_local_notifications가 compileSdk 37·desugaring·매니페스트 receiver·단색 아이콘을 요구 → APK를 만들어 확인할 수 있을 때 함께
### 찾기 탭 (lab_page.dart, 옛 사전 탭)
- 검색 대상: 66권 · 성경 사전 636 · 주제 20 · 배경 백과 49 · 원어 사전(H/G Strong's 번호 지원) · 연대기 40 · 통계 22
- 성경 사전 데이터 원칙 (tools/bible_dictionary/ 참고)
  - 출처 허용 목록만 사용: 공개 도메인·오픈 라이선스 (이스턴 1897, OpenBible.info CC BY 등). 웹을 넓게 긁지 않음
  - 한국어 웹 사전은 저작권 때문에 사용 안 함 → 영어 원전을 요약 번역 (인명·지명은 개역한글 표기)
  - 원문 오류·근거 없는 추측은 editorial.py REPLACE로 정리, 교파별 견해는 NOTES('편집 주')로 표시
  - 1897년 기준 연대·지명은 dated 표시 → 화면에 안내
- 순위: 이름 정확히 일치 3점 > 이름 포함 2점 > 본문만 포함 1점, 동점은 분류 순서
- 첫 화면: 가운데 큰 물음 칸 + 최근 물은 말(없으면 추천) + 아래 책장(책등 7권 = 분류별 목록). 물음 칸을 누르면 보물 도우미가 열림 (2026-12-18)
- 찾은 말: SharedPreferences 'dictionary_chat_history' 최근 30개.
- 주제별 탐구(topic_page.dart)·통계(bible_stats_page.dart)는 시트가 아니라 온전한 쪽, 공통 모양은 sheets/study_style.dart (종이·명조·금색 선, 이모지 없음).
  통계는 근거를 댈 수 있는 숫자만 (365번 '두려워 말라' 같은 떠도는 말은 뺌, 실제 103절)
- 실제 AI 답변은 없음 (로컬 데이터 검색). AI 연동은 API 키·서버·비용 결정 후
- 주석·교차참조는 구절에 딸린 기능이라 본문 화면에만 둠

### 원어 사전 (dictionary_page.dart)
- 4탭: 히브리어 / 헬라어 / 히브리알파벳 / 헬라알파벳
- 원어 32sp + 음역 + 한글뜻 + 정의 + KJV 용례
- 카드 탭 → 확장, 알파벳 탭 → 96sp 상세

---

## 다음 작업 목록

### 🔴 즉시 처리
```
1. (2026-12-10 1차 개선) 본문 슬라이드 후 로딩 느림
   - 원래 ±2장 프리로드는 있었음. 원인은 반쯤 넘긴 순간(onPageChanged) 화면 전체 재빌드 +
     이웃→현재 페이지 220ms 페이드 + 떠나는 장 맨 위로 튐
   - 장 전환은 넘김이 멈춘 뒤(가로 ScrollEnd → _commitPageChange) 반영, 페이드 제거(같은 키 'ready-$ch'),
     앞뒤 장 주석도 미리 로드
   - 실제 폰에서 체감 확인 필요 (웹은 마우스 끌기 넘김이 안 돼 '다음 장' 버튼으로만 확인)

2. 사전 탭
   - (2026-12-10) 인물·지명 238개 추가 (TIPNR). 기사에 가족·나오는 구절 칩(누르면 본문)
   - (2026-12-21) 지도는 따로 만듦(성경 지도). bible_names_ko.json의 coords는 땅 이름 자리가 어긋난 것이 있어(블레셋 등) 지도에 쓰지 않음
   - 남은 것: 동명이인 구별 표시 다듬기, 한글 설명 사람 감수

(2026-11-26 정리 완료: 말씀메모 통합, 온보딩 알림 단계·그룹·어린이 성경 타일·NIV/ESV 준비 중·
 활동 빠른 실행·중복 다크모드 토글(마이페이지 하나만) 제거, 안 쓰는 페이지 삭제 — git 기록에 남아 있음.
 초성 검색·주석 시트·클래식 모드는 이미 완료)
```

### 🟡 중기
```
4. 스플래시 화면
   이미지: assets/images/splash_dark.png / splash_light.png
   (사용자가 GPT로 생성 예정)
   - 다크: 야간바다 + 별 + 골드 Treasure
   - 라이트: 새벽바다 + 햇살 + 네이비 Treasure
   - 하단: 닻 + "Treasure" + "말씀이라는 보물을 찾아 항해합니다"
   - 다크/라이트 선택 버튼

5. 온보딩 (첫 설치 이벤트)
   스플래시 → 환영 → 언어선택 → 번역본선택 → 읽기 편하게 → 시작 (알림 단계는 실제 알림 구현 때 다시)
   - 읽기 편하게 (2026-12-20, onboarding_page.dart _ReadingStep): 고른 번역본의 시편 23:1–2를 종이 위에 미리 보며
     화면 색 · 글씨 크기(17/20/23/26) · 글꼴(명조/고딕)을 고름 → 본문과 같은 키 'font_size'·'reading_font'. test/onboarding_test.dart
   SharedPreferences 'onboarding_done' 키로 재진입 방지

6. (2026-12-16 없앰) 항해자 등급·경험치 — 사용자 요청. 다시 넣지 않는다. 읽은 장 기록(ExperienceService)만 남김

7. 바이블 트래커 (2026-12-10 플랜·기록·달력 완료) — 남은 것: 알림

9. 활동 탭 기능 구현
   - 그룹 기능
   - CCM 플레이리스트 (심플 UI, 유튜브뮤직 참고)
   - 바이블 트래커 연동
   - 설교 → 추후 유튜브 채널 연동

10. 어린이 성경 (2026-12-10 48편 완료) — 남은 것: 그림(공개 도메인), 이야기 더, 사람 감수
```

### 🟢 추후
```
- 오디오 성경: 기기 음성 읽기는 완료 (2026-12-10). 사람 낭독 녹음은 저작권 확인 뒤
- CCM 인기차트 연동
- 주석 한글 요약 사람 감수 (2026-11-24 자동 요약 번역 11,914항목 완료)
- 다국어 UI 최종 완성
- 구글/카카오 계정 연동
- 설교 유튜브 채널 연동
```

---

## 로드맵

전체 로드맵 및 단기/중기/장기 작업 우선순위는 [ROADMAP.md](ROADMAP.md) 참조.

주요 포인트:
- **결정 대기**: 사전 한글 뜻 출처, 공개 저장소 노출 (교차참조·주석 라이선스·주석 한글 요약은 2026-11-24 해결)
- **단기**: 본문 UI 재배치 + 연구소 정리 + 데이터 품질(주석 누락, 사전 결번)
- **중기**: 번역본 확장 시스템 — 번들(korv/kjv/chiun) + 다운로드(CDN) 이중 경로 로더, 허가 받은 저작권 번역본은 데이터만 추가
- **장기**: STEPBible 방식 원어 매핑 — 히브리어/헬라어 원문 + Strong's 구절단위 연결

작업 순서 변경이나 우선순위 조정은 ROADMAP.md를 업데이트한 뒤 이 섹션 요약도 함께 갱신.

---

## 작업 규칙
- flutter analyze 에러 0건 필수
- 다크모드 항상 고려
- 모든 데이터는 GitHub 오픈소스 우선 활용
- **잘못된 정보·이단 자료 금지 (2026-12-12, 가장 중요)** — 기준은 [CONTENT_POLICY.md](CONTENT_POLICY.md):
  A 정통 공통·B 교단 간 견해 차이(쓰되 견해로 표시)·C 한 교단만 경계(내용으로 판단)·D 이단(절대 안 씀). 자료·영상·채널·주석·사전은 역사적 정통 교회 출처만.
  새 자료를 넣을 때 만든 곳(채널·교회·저자)이 이단·사이비(주요 교단 결의 기준)와 관련 없는지 먼저 확인.
  이단이 뜻을 바꿔 쓰는 낱말(보혜사·비유·유월절·엘로힘·시온·인·추수·천사·삼위일체·성경)은 사전에 편집 주로 바른 뜻을 적어 둠
  (tools/bible_dictionary/orthodoxy_notes.py). 애매하면 넣지 말고 사람 감수로 남김
- 저작권 있는 데이터는 정식 출시 전까지 넣지 않음 (보물지도, 개역개정, 思高本, 찬송가, CCM은 2026-10-30 제거)
- 기본 번역본은 lib/models/verse_ref.dart의 kDefaultVersion 한 곳에서 관리
- Google Fonts Dancing Script 로고 유지

## 웹 배포
```
flutter build web --release --base-href /treasure-/ --pwa-strategy=none
python tools/web/stamp_build.py build/web
robocopy build\web docs /MIR
(서비스 워커 안 씀 + 주소에 빌드 번호 → 올린 직후 예전·새 파일이 섞여 본문이 비어 보이던 일 막음, 2026-12-11)
git add docs && git commit -m "update" && git push
```
