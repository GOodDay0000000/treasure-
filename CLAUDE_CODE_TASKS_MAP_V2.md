# 🗺️ Claude Code 작업 지시서: 보물지도 V2 (11장 통합)

> 작성일: 2026-04-23
> 총 작업: 11장 지도 페이지 + 메인 라우팅 + 도시 데이터 시스템
> 예상 기간: 5-7일
> 단계: 7단계 (각각 독립 실행 가능)

---

## 🎯 전체 목표

기존 보물지도 시스템을 새로 뽑은 11장 양피지 지도 기반으로 전면 재구축.

```
[기존]
  treasure_map_main.png + canaan_detail.png (2장)
  + 7개 영역 좌표 (옛날 메인 기준)
  + 가나안 50+ 도시 좌표 (옛날 가나안 기준)

[목표]
  11장 지도 기반 새 시스템
  - 메인 허브 (overview.png)
  - 8개 지역 상세 페이지 (가나안/메소포타미아/이집트+시내/소아시아/예루살렘/그리스/페르시아 + α)
  - 3개 인물 여정 지도 (예수/바울/출애굽)
```

---

## 📂 파일 정리

### Step 0: 에셋 정리 (먼저 해야 함)

```
1. assets/images/maps/ 폴더 생성

2. 11장 이동:
   - overview.png
   - canaan.png
   - mesopotamia.png
   - egypt_sinai.png
   - asia_minor.png
   - jerusalem.png
   - greece_rome.png
   - persia.png
   - ministry_of_jesus.png
   - exodus.png
   - paul_journeys.png

3. 옛날 파일 백업 폴더로:
   - assets/images/_archive/maps_old/
   - 기존 treasure_map_main.png 등 이동

4. pubspec.yaml 업데이트:
   assets:
     - assets/images/maps/
```

---

## 🚀 단계별 작업 계획

```
Phase 1 (1-2일): 메인 허브 재구축
Phase 2 (1-2일): 가나안 페이지 재매핑  
Phase 3 (1일): 페이지 인프라 공용 컴포넌트화
Phase 4 (1일): 6개 지역 페이지 빠른 복제
Phase 5 (1일): 인물 여정 페이지 3개
Phase 6 (1일): 도시 데이터 시스템 + 콘텐츠
Phase 7 (반나절): 통합 테스트 + 라우팅 마무리
```

---

## 📍 Phase 1: 메인 허브 재구축

### 목표
새 `overview.png` 기반으로 메인 보물지도 페이지 재매핑.

### 작업

#### 1-1. 새 메인 지도 좌표 측정

`assets/images/maps/overview.png`를 기준으로 7개 카르투쉬 좌표 측정 (정규화 0.0~1.0):

```dart
// lib/data/map/overview_regions.dart 신규 생성

class OverviewRegion {
  final String id;          // 'greece_rome', 'asia_minor', ...
  final String number;      // '1', '2', '3', ...
  final String displayName; // 'Greece & Rome', '그리스/로마'
  final String displayNameKo;
  final Offset position;    // 카르투쉬 중심 좌표 (정규화)
  final Rect tapArea;       // 탭 가능 영역
  final String routeName;   // '/region/greece_rome'
  final List<String> bibleEras; // ['신약', '사도시대']
}

const overviewRegions = [
  OverviewRegion(
    id: 'greece_rome',
    number: '1',
    displayName: 'Greece & Rome',
    displayNameKo: '그리스/로마',
    position: Offset(0.13, 0.27),  // ★ 측정 필요
    tapArea: Rect.fromLTWH(0.05, 0.18, 0.18, 0.20), // ★ 측정 필요
    routeName: '/region/greece_rome',
    bibleEras: ['신약', '사도시대'],
  ),
  // ... 7개
];
```

**좌표 측정 방법:**
1. overview.png를 이미지 뷰어로 열기
2. 각 카르투쉬 중심 픽셀 좌표 확인
3. 이미지 가로/세로로 나눠서 0.0~1.0 정규화
4. 위 7개 카르투쉬:
   - 1. Greece & Rome (좌상)
   - 2. Asia Minor (중상)
   - 3. The Holy Land (중앙, 골든)
   - 4. Egypt (좌하)
   - 5. Mesopotamia (중우)
   - 6. Persia (우상)
   - 7. Arabia (중하)

#### 1-2. 메인 페이지 리팩토링

`lib/pages/treasure_map_page.dart`:

```dart
class TreasureMapPage extends StatefulWidget {
  // 기존 코드 백업: treasure_map_page_old.dart로 이동
  
  // 새로운 구현:
  // - parchment_base_map.dart 재사용 (베이스맵 위젯은 OK)
  // - 새 좌표 데이터 (overview_regions.dart)
  // - 카르투쉬 탭 → 라우팅
  // - 시대 토글은 일단 유지 (나중에 시대별 강조 다시)
}
```

#### 1-3. 라우팅 구조

`lib/router/map_routes.dart` 신규 생성:

```dart
final mapRoutes = {
  '/treasure-map': (context) => TreasureMapPage(),
  '/region/canaan': (context) => CanaanPage(),
  '/region/mesopotamia': (context) => MesopotamiaPage(),
  '/region/egypt_sinai': (context) => EgyptSinaiPage(),
  '/region/asia_minor': (context) => AsiaMinorPage(),
  '/region/jerusalem': (context) => JerusalemPage(),
  '/region/greece_rome': (context) => GreeceRomePage(),
  '/region/persia': (context) => PersiaPage(),
  '/region/arabia': (context) => ArabiaPage(),  // 베이스맵 없으면 placeholder
  '/journey/jesus': (context) => MinistryOfJesusPage(),
  '/journey/paul': (context) => PaulJourneysPage(),
  '/journey/exodus': (context) => ExodusPage(),
};
```

### 완료 조건
- [ ] overview.png 표시됨
- [ ] 7개 카르투쉬 탭 가능
- [ ] 각 탭 → 해당 지역 페이지로 이동 (페이지 자체는 placeholder OK)
- [ ] 줌/팬 동작 정상
- [ ] 다크모드 톤 OK

### 보고 사항
- 7개 카르투쉬 좌표 데이터 출력
- 메인 페이지 스크린샷
- 탭 → placeholder 페이지 이동 확인

---

## 📍 Phase 2: 가나안 페이지 재매핑

### 목표
새 `canaan.png` 기반으로 가나안 페이지 도시 좌표 전면 재매핑.

### 작업

#### 2-1. 새 가나안 도시 좌표 측정

새 `canaan.png` 기준으로 50+ 도시 좌표 측정.

```dart
// lib/data/map/canaan_cities.dart 신규 생성 (또는 기존 업데이트)

class CityData {
  final String id;
  final String nameEn;       // 영어 (지도 라벨과 일치)
  final String nameKo;       // 한글
  final String nameHebrew;   // 히브리어 (선택)
  final Offset position;     // 정규화 좌표
  final CityRegion region;   // 북부/사마리아/유대/해안/요단동편
  final List<String> bibleEras; // 시대별
  final List<String> tribes; // 12지파 영역
  final IconLevel iconLevel; // 도시 아이콘 크기 (도시/대도시/성소)
}

enum CityRegion { north, samaria, judah, coast, transjordan }
enum IconLevel { city, majorCity, philistineCity, holySite }

const canaanCities = [
  // 북부 (Galilee/Dan)
  CityData(
    id: 'dan',
    nameEn: 'Dan',
    nameKo: '단',
    nameHebrew: 'דן',
    position: Offset(0.50, 0.06),  // ★ 측정 필요
    region: CityRegion.north,
    bibleEras: ['사사기', '왕국'],
    tribes: ['Dan'],
    iconLevel: IconLevel.city,
  ),
  // ... 50+ 개
];
```

**필수 도시 목록:**
```
북부 (8): Dan, Hazor, Caesarea Philippi, Capernaum, Bethsaida, Cana, Nazareth, Mount Hermon
갈릴리 호수 (3): Tiberias, Magdala, Gennesaret
사마리아 (5): Shechem, Shiloh, Bethel, Samaria, Dothan
해안 (4): Joppa, Caesarea Maritima, Lydda, Dor
예루살렘 권 (5): Jerusalem, Bethlehem, Jericho, Bethany, Emmaus
유다 남부 (8): Hebron, Beersheba, Mount Carmel, Mount Tabor, Mount Ebal, Mount Gerizim, Mount of Olives, Valley of Elah
블레셋 (5): Gaza, Ashkelon, Ashdod, Ekron, Gath
요단동편 (7): Heshbon, Rabbah, Mahanaim, Penuel, Dibon, Kir-hareseth, Petra
지역 라벨 (10): Asher, Naphtali, Manasseh, Gad, Reuben, Judah, Ephraim, Samaria, Philistia, Edom
```

#### 2-2. 가나안 페이지 재구축

`lib/pages/region/canaan_page.dart`:

```dart
class CanaanPage extends StatefulWidget {
  // 기존 가나안 페이지 백업 → canaan_page_old.dart
  
  // 새 구현:
  // 1. ParchmentBaseMap (canaan.png 표시)
  // 2. 50+ 도시 마커 (CustomPaint 또는 Positioned)
  // 3. 도시 탭 → CityDetailPanel 표시
  // 4. 시대 토글 (창세기/출애굽/사사기/왕국/포로기/신약)
  //    - 시대별 도시 강조 (gold glow)
  //    - 비시대 도시는 흐리게
  // 5. 12지파 토글 (on/off)
  //    - 지파 영역 색 오버레이
  // 6. 줌/팬 (가나안은 디테일 많아서 줌 필수)
}
```

#### 2-3. CityDetailPanel 위젯

`lib/widgets/city_detail_panel.dart` 신규:

```dart
class CityDetailPanel extends StatelessWidget {
  final CityData city;
  final List<CityEvent> events;
  
  // BottomSheet 또는 사이드 패널 형태
  // - 도시 이름 (한/영/히브리어)
  // - 지역 + 시대
  // - 관련 인물 (있으면)
  // - 주요 사건 2-3개 (성경 구절 포함)
  // - "성경 본문 읽기" 버튼 → bible_read_page로 이동
}
```

### 완료 조건
- [ ] canaan.png 표시됨
- [ ] 50+ 도시 마커 정확한 위치
- [ ] 도시 탭 → 상세 패널 표시
- [ ] 시대 토글 동작
- [ ] 12지파 토글 동작
- [ ] 줌/팬 동작

### 보고 사항
- 50+ 도시 좌표 데이터 (스크린샷에 마커 오버레이로 검증)
- 도시 탭 → 패널 표시 영상 또는 스크린샷
- flutter analyze 결과

---

## 📍 Phase 3: 페이지 인프라 공용 컴포넌트화

### 목표
가나안 페이지에서 검증된 패턴을 **재사용 가능한 위젯으로 추출**.
이후 6개 지역 페이지 빠르게 복제하기 위함.

### 작업

#### 3-1. RegionMapPage 추상 클래스

`lib/widgets/region/region_map_page.dart` 신규:

```dart
abstract class RegionMapPage extends StatefulWidget {
  // 모든 지역 페이지의 베이스
  String get regionId;
  String get regionTitle;
  String get backgroundImagePath;  // assets/images/maps/xxx.png
  List<CityData> get cities;
  List<EraInfo> get availableEras;
  List<RegionLayer> get availableLayers;  // 12지파, 경로 등 토글
}

class RegionMapPageState extends State<RegionMapPage> {
  // 공용 로직:
  // - 줌/팬 컨트롤러
  // - 시대 토글 상태
  // - 레이어 토글 상태
  // - 선택된 도시 상태
  // - 도시 탭 핸들러
  // - 패널 표시 로직
  
  // build():
  // - AppBar (지역 제목 + 시대 토글)
  // - Stack:
  //   - InteractiveViewer
  //     - ParchmentBaseMap (배경)
  //     - 도시 마커 레이어
  //     - 추가 레이어 (지파, 경로 등)
  //   - 우측 패널 (선택된 도시)
  //   - 하단 도구 (줌 버튼, 시대 토글)
}
```

#### 3-2. CityMarkerLayer 위젯

`lib/widgets/region/city_marker_layer.dart`:

```dart
class CityMarkerLayer extends StatelessWidget {
  final List<CityData> cities;
  final String? selectedCityId;
  final String activeEra;
  final ValueChanged<CityData> onCityTap;
  
  // CustomPaint로 마커 그리기 (성능 최적화)
  // 또는 Stack + Positioned (수가 적으면)
  
  // 시대에 따라 도시 강조:
  // - 활성 시대 도시: 원래 그대로 (또는 골드 글로우)
  // - 비활성 시대 도시: opacity 0.3
  
  // 선택된 도시: 펄스 애니메이션
}
```

#### 3-3. EraToggle 위젯

`lib/widgets/region/era_toggle.dart`:

```dart
class EraToggle extends StatelessWidget {
  final List<EraInfo> eras;
  final String activeEra;
  final ValueChanged<String> onEraChanged;
  
  // 가로 스크롤 가능한 chip 리스트
  // 또는 드롭다운
}
```

### 완료 조건
- [ ] 가나안 페이지가 RegionMapPage 사용하도록 리팩토링
- [ ] 공용 컴포넌트 3개 (RegionMapPage, CityMarkerLayer, EraToggle)
- [ ] 가나안 페이지 동작 변화 없음

### 보고 사항
- 컴포넌트 구조 다이어그램
- 가나안 페이지 리팩토링 후 코드 라인 수 비교

---

## 📍 Phase 4: 6개 지역 페이지 빠른 복제

### 목표
RegionMapPage 패턴 사용해 6개 지역 페이지 빠르게 구현.

### 작업

각 지역마다 동일 패턴:

```dart
// lib/pages/region/mesopotamia_page.dart
class MesopotamiaPage extends RegionMapPage {
  String get regionId => 'mesopotamia';
  String get regionTitle => '메소포타미아';
  String get backgroundImagePath => 'assets/images/maps/mesopotamia.png';
  List<CityData> get cities => mesopotamiaCities;
  List<EraInfo> get availableEras => [
    EraInfo('genesis', '창세기'),
    EraInfo('exile', '포로기'),
  ];
  List<RegionLayer> get availableLayers => [];
}
```

#### 4-1. 메소포타미아 (mesopotamia.png)

도시 데이터 (`lib/data/map/mesopotamia_cities.dart`):
```
- Mount Ararat (창세기, 노아)
- Haran (창세기, 아브라함)
- Nineveh (포로기, 요나)
- Babel (창세기, 바벨탑)
- Babylon (포로기, 다니엘)
- Ur (창세기, 아브라함 출생)
- Susa (포로기, 에스더)
- Ecbatana (포로기)
```

#### 4-2. 이집트+시내 (egypt_sinai.png)

```
- Memphis, Goshen, Rameses, On/Heliopolis
- Succoth, Pi-hahiroth
- Marah, Elim, Rephidim
- Mount Sinai (★ 강조), Kadesh-barnea, Mount Hor
```

#### 4-3. 소아시아 (asia_minor.png)

```
- 7교회: Ephesus, Smyrna, Pergamum, Thyatira, Sardis, Philadelphia, Laodicea
- 바울: Tarsus, Antioch of Syria, Pisidian Antioch, Iconium, Lystra, Derbe
- Troas, Miletus, Patmos
```

#### 4-4. 예루살렘 인셋 (jerusalem.png)

```
- Temple, Praetorium, Caiaphas's House, Herod's Palace
- Golgotha, Garden Tomb, Mount of Olives, Gethsemane
- Bethany, 성문들
```

특수: 수난주간 타임라인 토글
- 일요일: 종려주일
- 월요일: 성전 청결
- 화요일: 성전 강론
- 수요일: 베다니
- 목요일: 최후 만찬
- 금요일: 십자가
- 일요일: 부활

#### 4-5. 그리스/로마 (greece_rome.png)

```
- 그리스: Philippi, Thessalonica, Berea, Athens, Corinth
- 이탈리아: Rome, Puteoli
- 항해: Crete, Malta, Syracuse, Rhegium
```

#### 4-6. 페르시아 (persia.png)

```
- Babylon, Susa, Persepolis, Ecbatana
- Jerusalem (귀환 목적지)
- 영역: Bactria, Sogdiana, India, Gedrosia
```

### 완료 조건
- [ ] 6개 페이지 모두 메인에서 진입 가능
- [ ] 각 페이지 도시 마커 정상 표시
- [ ] 도시 탭 → 패널 표시
- [ ] 페이지 간 동일한 UX

### 보고 사항
- 6개 페이지 스크린샷
- 도시 데이터 통계 (각 페이지 도시 수)

---

## 📍 Phase 5: 인물 여정 페이지 3개

### 목표
3개 인물 여정 지도 별도 페이지로 구현.

### 작업

#### 5-1. 예수 사역 페이지 (`/journey/jesus`)

`ministry_of_jesus.png` 기반:

```dart
class MinistryOfJesusPage extends RegionMapPage {
  // 기본 RegionMapPage 패턴
  // + 추가 기능:
  //   - 4가지 경로 토글 (Early/Samaria/Final/Post-Resurrection)
  //   - 각 사건 마커 (★ 표시)
  //   - 사건 탭 → 사건 상세 (성경 구절)
}
```

도시/사건 데이터 (`lib/data/map/jesus_ministry.dart`):
```
- Capernaum (사역 본부)
- Nazareth, Cana, Bethlehem
- Mount of Beatitudes (산상수훈)
- Tabgha (오병이어)
- Caesarea Philippi (베드로의 고백)
- Mount Hermon/Tabor (변화산)
- Sychar (사마리아 여인)
- Bethabara (세례)
- Jericho (삭개오, 바디매오)
- Bethany (나사로 부활)
- Jerusalem (수난)
- Decapolis/Gadara (귀신들린 자)
- Sidon (가나안 여인)
- 약 20개 사건
```

#### 5-2. 바울 여행 페이지 (`/journey/paul`)

`paul_journeys.png` 기반:

```dart
class PaulJourneysPage extends RegionMapPage {
  // + 추가 기능:
  //   - 4여행 토글 (1차/2차/3차/로마행)
  //   - 각 여행 색 구분 (빨강/파랑/초록/보라)
  //   - 여행별 도시 강조
  //   - 도시 탭 → 사건 + 행전 구절
}
```

도시/이벤트 데이터 (`lib/data/map/paul_journeys.dart`):
```
1차 여행: Antioch → Cyprus → Pisidian Antioch → ...
2차 여행: + Macedonian Vision, Philippi (유럽 진출!)
3차 여행: + Ephesus 3년
로마행: + Malta 난파, Rome 도착
```

#### 5-3. 출애굽 페이지 (`/journey/exodus`)

`exodus.png` 기반:

```dart
class ExodusPage extends RegionMapPage {
  // + 특수 기능:
  //   - 32개 정거장 번호 표시
  //   - 정거장 순서대로 진행 모드 (다음 정거장으로 카메라 이동)
  //   - 핵심 사건 ★★★ 강조 (홍해, 시내산, 정복)
  //   - "출애굽 따라가기" 버튼 → 자동 진행
}
```

데이터 (`lib/data/map/exodus_route.dart`):
```
[출애굽 32정거장]
1. Rameses (출발)
2. Succoth
...
5. Red Sea Crossing ★★★
10. Mount Sinai ★★★
14. Kadesh-barnea ★
22. Mount Nebo ★★★ (모세 죽음)
24. Jordan River Crossing ★★
[정복 25-32]
26. Jericho ★★ (성벽 무너짐)
...
```

### 완료 조건
- [ ] 3개 여정 페이지 동작
- [ ] 각자 특수 기능 (4여행 토글 / 32정거장 / 4경로 등)
- [ ] 메인 지도에서 진입 가능 (어떻게? Q5 참고)

### 추가 결정 필요
**Q5. 인물 여정 페이지는 메인에서 어떻게 접근?**
- A. 메인 지도 별도 버튼 ("인물 여정" 메뉴)
- B. 각 지역 페이지 내부에서 (예: 가나안 페이지에 "예수의 여정" 버튼)
- C. 연구소(Lab) 탭에 "인물 여정" 섹션 추가

추천: **A + C 동시** (메인에서도, 연구소에서도 접근 가능)

### 보고 사항
- 3개 여정 페이지 스크린샷
- 각 특수 기능 데모

---

## 📍 Phase 6: 도시 데이터 시스템 + 콘텐츠

### 목표
모든 지역의 도시에 **보통 수준 콘텐츠** 채우기.

### 작업

#### 6-1. 도시 콘텐츠 모델

```dart
class CityContent {
  final String cityId;
  final String summary;        // 2-3줄 요약
  final List<KeyFigure> figures;  // 관련 인물
  final List<KeyEvent> events;    // 주요 사건
  final List<BibleReference> verses;  // 성경 구절
  final String era;            // 시대
}

class KeyEvent {
  final String title;          // "다윗과 골리앗"
  final String description;    // "다윗이 블레셋 거인 골리앗을 물리침"
  final BibleReference verse;  // 삼상 17장
}
```

#### 6-2. 콘텐츠 데이터 (JSON)

`assets/data/cities_content.json`:
```json
{
  "jerusalem": {
    "summary": "이스라엘의 수도이자 성전이 있던 거룩한 도시. 다윗이 정복하여 수도로 삼았고, 솔로몬이 성전을 건축. 예수께서 십자가에 달리시고 부활하신 곳.",
    "figures": ["다윗", "솔로몬", "예수", "베드로"],
    "events": [
      {
        "title": "성전 건축",
        "description": "솔로몬이 7년에 걸쳐 성전을 건축",
        "verse": {"book": "1kg", "chapter": 6, "verses": "1-38"}
      }
    ],
    "verses": [
      {"book": "psa", "chapter": 122, "verses": "6-9"}
    ],
    "era": "통일왕국"
  },
  // ... 100+ 도시
}
```

#### 6-3. 콘텐츠 작성 우선순위

```
P0 (필수, 즉시): 핵심 도시 30개
  - Jerusalem, Bethlehem, Nazareth, Capernaum
  - Babylon, Ur, Nineveh, Susa
  - Mount Sinai, Mount Ararat
  - Ephesus, Antioch (Syria), Rome
  - Galgal, Jericho, Hebron
  - 등...

P1 (권장): 그 외 도시 70개
P2 (선택): 지역 라벨, 산, 강 등
```

### 완료 조건
- [ ] cities_content.json P0 30개 작성
- [ ] CityDetailPanel에서 콘텐츠 표시
- [ ] 성경 구절 클릭 → 본문 읽기 페이지로 이동

### 보고 사항
- 작성된 콘텐츠 통계
- 샘플 도시 (예루살렘) 콘텐츠 표시 스크린샷

---

## 📍 Phase 7: 통합 테스트 + 라우팅 마무리

### 목표
전체 시스템 연결 + UX 다듬기.

### 작업

#### 7-1. 라우팅 통합

```
메인 네비게이션:
  탭3 (보물지도) → /treasure-map (overview)
  
overview에서:
  → 카르투쉬 1 (Greece & Rome) → /region/greece_rome
  → 카르투쉬 2 (Asia Minor) → /region/asia_minor
  → ...
  
+ 추가 메뉴 (overview 우상단):
  → "인물 여정" 버튼 → 3개 여정 선택
  → "예루살렘" 버튼 → /region/jerusalem (인셋)
```

#### 7-2. 연구소 연동

`lab_page.dart`의 "지도 탐험" 섹션 업데이트:
- 새 메인 지도로 진입
- "인물 여정" 미리보기 카드 추가

#### 7-3. 뒤로가기 + 네비게이션 일관성

- 각 지역 페이지 뒤로가기 → 메인으로
- 인물 여정 페이지 뒤로가기 → 메인으로
- 도시 패널에서 "본문 읽기" → 본문 페이지로 + 뒤로 돌아오기 가능

#### 7-4. 다국어 (l10n)

`lib/l10n/app_strings.dart`에 추가:
```dart
// 보물지도 V2
String get treasureMapTitle => '보물지도';
String get regionGreeceRome => '그리스/로마';
String get regionAsiaMinor => '소아시아';
String get regionHolyLand => '성지';
String get regionEgypt => '이집트';
String get regionMesopotamia => '메소포타미아';
String get regionPersia => '페르시아';
String get regionArabia => '아라비아';

String get journeyJesus => '예수의 사역';
String get journeyPaul => '바울의 전도여행';
String get journeyExodus => '출애굽 경로';

// 시대
String get eraGenesis => '창세기';
String get eraExodus => '출애굽';
String get eraJudges => '사사기';
String get eraKingdom => '왕국';
String get eraExile => '포로기';
String get eraNewTestament => '신약';
String get eraApostles => '사도시대';
```

### 완료 조건
- [ ] 모든 페이지 진입/탈출 가능
- [ ] 다국어 적용
- [ ] flutter analyze 0 에러
- [ ] CLAUDE.md 업데이트

### 보고 사항
- 전체 흐름 데모 영상 또는 스크린샷 시리즈
- 최종 코드 통계 (총 라인 수, 파일 수)

---

## 🎯 작업 진행 방식

### 추천 순서
```
Day 1: Phase 0 + Phase 1 (정리 + 메인)
Day 2: Phase 2 (가나안 - 가장 복잡)
Day 3: Phase 3 (인프라)
Day 4: Phase 4 (6개 지역)
Day 5: Phase 5 (인물 여정 3개)
Day 6: Phase 6 (콘텐츠)
Day 7: Phase 7 (통합)
```

### 각 Phase 완료 후 보고
- 스크린샷
- 코드 변경 요약
- 다음 Phase 진입 전 확인 요청

### 막힐 때
- 좌표 측정 어려우면: 스크린샷에 마커 표시한 이미지 보내주세요
- 데이터 누락 발견하면: 어떤 도시 누락됐는지 보고
- 디자인 결정 필요하면: 옵션 제시하고 선택 요청

---

## 📋 작업 시작 전 확인사항

```
✅ 11장 지도 파일 정리 완료 (assets/images/maps/)
✅ 옛날 파일 백업 (assets/images/_archive/)
✅ pubspec.yaml asset 경로 추가
✅ 기존 보물지도 코드 백업 (treasure_map_page_old.dart)

⚠️ 결정 사항 (작업 중 발생 시 사용자에게 확인):
- 인물 여정 메인 진입 방식 (Phase 5 - Q5)
- 12지파 영역 표시 방식 (색? 점선? 불투명도?)
- 시대 토글 디자인 (chip? 드롭다운? 가로 슬라이드?)

✅ 우선순위:
1. 동작 우선 (UI 다듬기는 나중)
2. 가나안 + 메인 먼저 완성 (다른 지역은 복제)
3. 콘텐츠는 P0 30개만 먼저
```

---

## 🚀 시작 명령

Claude Code에 이 파일 첨부하고:

```
"CLAUDE_CODE_TASKS_MAP_V2.md 봐줘.
Phase 0 + Phase 1부터 시작."
```

각 Phase 완료 후:
```
"Phase X 완료 확인. Phase X+1 진행."
```

---

*작성일: 2026-04-23*
*예상 총 기간: 5-7일*
*총 11장 지도 → 11개 페이지 + 메인 허브*
