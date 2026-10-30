# 오늘 작업 목록

아래 작업들 순서대로 해줘.

━━━━━━━━━━━━━━━━━━━━━━━━━━━
[작업 1] 네이티브 스플래시 화면
━━━━━━━━━━━━━━━━━━━━━━━━━━━

앱 아이콘 클릭 후 검은 배경 + 아이콘 뜨는 화면
→ flutter_native_splash 패키지로 교체

pubspec.yaml에 추가:
```yaml
dev_dependencies:
  flutter_native_splash: ^2.4.0

flutter_native_splash:
  color: "#0D1B2A"          # 다크 배경색
  color_dark: "#0D1B2A"
  image: assets/images/splash_dark.png
  android_12:
    color: "#0D1B2A"
    image: assets/images/splash_dark.png
```

실행:
dart run flutter_native_splash:create

━━━━━━━━━━━━━━━━━━━━━━━━━━━
[작업 2] 하단 탭 순서 변경
━━━━━━━━━━━━━━━━━━━━━━━━━━━

main_navigation_page.dart 탭 순서:
현재: 성경 | 보물지도 | 연구소 | 활동
변경: 성경 | 연구소 | 보물지도 | 활동

index 매핑 전체 수정:
- 연구소: index 1
- 보물지도: index 2
- goToTab() 호출하는 곳 전부 업데이트
  (lab_page.dart RegionSheet 등)

━━━━━━━━━━━━━━━━━━━━━━━━━━━
[작업 3] 마이페이지 등급 UI 강화
━━━━━━━━━━━━━━━━━━━━━━━━━━━

my_page.dart 항해자 카드에
전체 등급 로드맵 추가:

```
🛶 돗단배    0
⛵ 범선    100
🚤 쾌속선  300
🛥️ 요트    600
🚢 방주   1000
```

UI:
- 현재 등급 강조 (골드 테두리)
- 완료 등급 골드 색상
- 미완료 등급 회색
- 각 등급 사이 점선 연결
- "다음 등급까지 N 경험치" 표시

━━━━━━━━━━━━━━━━━━━━━━━━━━━
[작업 4] 보물지도 개편
━━━━━━━━━━━━━━━━━━━━━━━━━━━

4-1. 안개 효과 제거
FogPainter 완전 제거.
대신 미점령 지역 마커만 흐리게 표시.

4-2. 지도 이미지 교체 준비
현재: assets/images/bible_map.png (GPT 생성)
사용자가 더 정확한 지도 이미지 제공 예정.
이미지 교체만 하면 되도록 구조 유지.

4-3. 보물지도 퀘스트 시스템
바이블 트래커와 별개로
보물지도만의 퀘스트 추가:

지역별 퀘스트:
- 메소포타미아: "창세기 완독" → 지역 점령
- 이집트: "출애굽기 완독" → 점령
- 예루살렘: "시편 완독" → 점령
- 갈릴리: "복음서 1권 완독" → 점령
등 15개 지역 각각 퀘스트

점령 조건:
- 해당 지역 bookKeys 중 하나 이상 완독
- ExperienceService.markChapterRead() 기록 기반

지역 상세 패널에:
- 퀘스트 목록 표시
- 진행률 (N/총장수 읽음)
- 완료 시 "지역 점령!" 애니메이션

4-4. 지역 마커 개선
점령: 골드 마커 + 펄스
진행중: 파란 마커 (일부 읽음)
미시작: 희미한 닻 opacity 0.3

━━━━━━━━━━━━━━━━━━━━━━━━━━━
[작업 5] 앱 성능 개선
━━━━━━━━━━━━━━━━━━━━━━━━━━━

버벅거림 원인: 무거운 JSON 파일들
- cross_references.json 6.2MB
- commentary 14MB
- 사전 3.2MB

해결:

5-1. 앱 시작 시 백그라운드 프리로드
main.dart에서 앱 초기화 시:
compute() 함수로 별도 isolate에서
무거운 JSON 미리 로드

5-2. Lazy Loading 강화
연구소 각 섹션:
- 화면에 보일 때만 로드
- ScrollController로 viewport 진입 감지

5-3. 교차참조 인덱스 최적화
cross_reference_service.dart:
- 앱 시작 시 한번만 로드
- 이후 메모리 캐시 사용
- Map 구조로 O(1) 조회

5-4. 이미지 캐시
bible_read_page 장 전환:
기존 _chapterCache 유지하되
캐시 범위 ±3장으로 확대

━━━━━━━━━━━━━━━━━━━━━━━━━━━
flutter analyze 에러 0건 확인.
