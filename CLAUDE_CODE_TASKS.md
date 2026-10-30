# 보물 Treasure - 본문(bible_read_page) 버그 수정 + UI 재배치

## 🎯 작업 배경

**버그 2개** + **UI 재배치**를 함께 진행. 본문 페이지를 만지는 김에 UX 전반 정리.
보물지도 작업 완료했고, 이제 성경 본문 쪽 손봄.

**대상 파일**: `lib/pages/bible_read_page.dart` (그리고 관련 위젯)

---

## 🐛 작업 1: 클래식 모드에서 장 슬라이드 안 됨

### 증상
사용자 스크린샷 확인:
- 시편 35장을 보고 있는데 상단 AppBar는 "시편 35장" 표시
- 본문 첫 머리에 "23장"으로 표시 (잘못된 장 번호)
- 클래식 모드에서 좌우 스와이프해도 장이 안 바뀜

### 추정 원인
- 클래식 모드 렌더링 경로가 PageView 스와이프 이벤트를 소비 안 함
- 또는 클래식 모드가 현재 장 상태와 별도의 캐시/변수를 보고 있어서 sync 안 됨
- AppBar 타이틀은 외부 상태(`_currentChapter`)를 쓰고, 본문은 내부 캐시를 쓰는 불일치

### 진단 요청

1. **클래식 모드 렌더링 위치** 찾기
   - `bible_read_page.dart`에 classicMode 플래그 있는지
   - 켜져 있을 때 어떤 위젯 트리가 그려지는지
   
2. **PageView 구조** 확인
   - 일반 모드와 클래식 모드가 같은 PageView 안에 있는지
   - 아니면 클래식 모드가 별도 위젯으로 교체되는지
   
3. **장 번호 소스** 확인
   - AppBar 타이틀은 어느 변수 읽는지
   - 본문 첫머리 "23장" 표시는 어디서 오는지
   - 이 둘 간 sync 상태

4. 진단 결과 보고 → 수정 방향 제안 → 승인 받고 수정

### 예상 해결 방향 (진단 결과에 따라 조정)

```dart
// 클래식 모드도 PageView.builder 안에 들어가도록 통일
// onPageChanged에서 _currentChapter 업데이트
// 본문 장 번호 표시는 _currentChapter를 참조
```

---

## 🐛 작업 2: 텍스트 꾹 누르기로 복사 안 됨

### 증상
본문 텍스트를 꾹 눌러도 `SelectableText`의 복사 메뉴가 안 뜸.

### 추정 원인
- `SelectableText` 대신 `Text` 위젯 사용 중
- 또는 `GestureDetector`가 long press를 가로채서 selection 이벤트 소비
- 또는 `RichText`/`Text.rich`에서 selectable 옵션 꺼져 있음

### 수정 방향

**A. 본문 텍스트 위젯 교체**
```dart
// 기존
Text(verse.text, style: ...)

// 수정
SelectableText(
  verse.text,
  style: ...,
  enableInteractiveSelection: true,
  contextMenuBuilder: (context, editableTextState) {
    return AdaptiveTextSelectionToolbar.editableText(
      editableTextState: editableTextState,
    );
  },
)
```

**B. 만약 `Text.rich`로 여러 절을 한 줄에 이어 그리고 있다면**
→ `SelectableText.rich` 사용

```dart
SelectableText.rich(
  TextSpan(children: [
    TextSpan(text: '1 ', style: versNumberStyle),
    TextSpan(text: verse1.text, style: versTextStyle),
    TextSpan(text: ' 2 ', style: versNumberStyle),
    TextSpan(text: verse2.text, style: versTextStyle),
    ...
  ]),
)
```

**C. 절 탭 선택 기능과 충돌 주의**
- 현재 절 탭하면 선택/해제 토글 동작이 있음
- SelectableText로 바꿀 때 이 탭 이벤트와 충돌 가능성
- → `enableInteractiveSelection`을 절 탭 모드 on/off 상태에 따라 분기
  - 절 탭 모드 ON → GestureDetector 우선 (선택 기능)
  - 절 탭 모드 OFF → SelectableText의 기본 long press 선택 동작

### 주의
- Flutter 3.x 이상은 `contextMenuBuilder` 필수
- 다크모드에서 선택 하이라이트 색 확인

---

## 🎨 작업 3: 본문 UI 재배치

### 현재 문제 (CLAUDE.md 중기 작업 목록에서)
1. 클래식모드/주석 버튼 분리 (현재 `⋮` 메뉴에 같이 있음)
2. 형광펜/북마크 UI 아이덴티티 재해석 (보물/항해 컨셉에 맞게)
3. 주석 버튼 실제 작동 확인 (준비중 표시 제거)

### 재배치 방향

**AppBar 레이아웃 제안:**

```
┌─────────────────────────────────────────┐
│ ← [책 이름] [장]     ⚓  T± ⋯            │
│    (뒤로)   (제목)    (절탭)(폰트)(메뉴) │
└─────────────────────────────────────────┘
```

- **⚓ 절 탭 토글**: 현재 "손가락 아이콘" → 닻(anchor) 아이콘으로 (보물지도 컨셉)
- **T±**: 폰트 크기 조절 (유지)
- **⋯ 메뉴**: 더 많은 옵션 접근점

**⋯ 메뉴 안에 들어갈 것:**
- 📜 클래식 모드 토글 (독립 항목)
- 📝 주석 보기 (독립 항목, "준비중" 제거)
- 🗺️ 교차참조 (1절 선택 시만 활성)
- ⭐ 북마크 관리
- 🖍️ 형광펜 관리
- 📌 메모

**하단 플로팅 액션 (절 선택 시 뜨는 바):**
```
┌─────────────────────────────────────┐
│ 선택됨: 2절     📋  🖍️  ⭐  📌  ×   │
│         복사  하이라이트 북마크 메모 취소│
└─────────────────────────────────────┘
```

### 형광펜/북마크 아이덴티티 재해석

보물/항해 컨셉 적용:
- 🖍️ 형광펜 → **"보물 표시"** (아이콘: 보물/보석 핀)
- ⭐ 북마크 → **"항해 일지"** (아이콘: 닻 또는 책갈피+파도)
- 📌 메모 → **"항해사 노트"** (깃털펜 아이콘)

색상도 양피지 톤으로:
- 형광펜 기본 팔레트: 골드(#C9A84C), 바다(#1B4F72), 산호(#D47458), 이끼(#7A9B6E)
- 다크모드에서도 잘 보이게

### 구현 순서

1. AppBar 구조 정리 (절 탭 토글 + 폰트 + ⋯)
2. ⋯ 메뉴 재설계 (클래식/주석 분리, 준비중 제거)
3. 선택 시 플로팅 액션 바 구현
4. 형광펜 색상 팔레트 양피지 톤으로
5. 아이콘만이라도 Icons.anchor_rounded, Icons.diamond_outlined 등으로 교체

### 아이덴티티 작업은 단계적으로
- **이번 작업**: 구조 재배치 + 아이콘/색상 교체 정도
- **나중에 여유 있을 때**: 커스텀 일러스트 아이콘

---

## 📋 작업 진행 순서

```
Step 1: 작업 1 진단 (클래식 모드 렌더링 구조 파악)
  → 사용자 승인 후 수정
  
Step 2: 작업 2 구현 (SelectableText 적용)
  → 절 탭 모드와의 충돌 테스트
  
Step 3: 작업 3 UI 재배치
  → AppBar, ⋯ 메뉴, 플로팅 액션 바
  → 아이콘/색상 양피지 톤으로
  
Step 4: 통합 테스트
  → 클래식/일반 모드 모두
  → 다크/라이트 모드 모두
  → 선택 기능 + 복사 + 형광펜 + 북마크 정상 동작
  
Step 5: flutter analyze 에러 0건 확인
  → 각 Step 마다 체크
```

---

## ✅ 완료 체크리스트

- [ ] 클래식 모드에서 장 스와이프 정상 동작
- [ ] 본문 장 번호 표시와 AppBar 타이틀 일치
- [ ] 꾹 누르기 복사 동작 (SelectableText)
- [ ] 절 탭 선택 기능과 복사 기능 공존
- [ ] AppBar 구조 정리 (절탭 아이콘/폰트/메뉴 분리)
- [ ] ⋯ 메뉴에 클래식/주석 독립 항목
- [ ] 주석 "준비중" 표시 제거 (실제 작동 확인)
- [ ] 선택 시 플로팅 액션 바 표시 (복사/형광펜/북마크/메모)
- [ ] 형광펜 색상 양피지 팔레트 적용
- [ ] 다크/라이트 모드 모두 정상
- [ ] flutter analyze 에러 0건

---

## 🛡️ 주의사항 (이전 작업에서 배운 것)

1. **Positioned는 Stack 직계 자식 필수**
   - 헬퍼 함수가 Positioned 반환 시 호출부에서 감싸지 말 것
   
2. **GestureDetector 중첩 시 GestureArena**
   - 외부 탭 필요하면 콜백 방식 사용
   - 특히 SelectableText + GestureDetector 중첩 시 이벤트 충돌 주의
   
3. **SharedPreferences 키 이름 유지**
   - 기존 `verse_tap_enabled`, `classic_mode`, `font_size_level` 등 키 변경 금지
   - 사용자 설정 날아가면 안 됨

4. **각 단계마다 flutter analyze**
   - 작업 후 미수정 warning은 괜찮지만 error는 0건
