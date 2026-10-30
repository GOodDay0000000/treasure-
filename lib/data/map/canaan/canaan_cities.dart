// lib/data/map/canaan/canaan_cities.dart
//
// 가나안 상세 지도의 도시 데이터 — Phase 1 완성판.
// 20개 도시 · 좌표는 assets/images/canaan_detail.png (4:5) 기준 0~1 정규화.
// nameHe / meaning은 선택(일부 유명 도시만 제공).

import 'package:flutter/material.dart';
import 'canaan_eras.dart';

enum CityImportance {
  capital, // 수도급
  major,   // 주요 도시
  medium,  // 중요 도시
  minor,   // 작은 마을
}

class CanaanCity {
  final String id;
  final String nameKo;
  final String? nameHe;      // 히브리어 (주요 도시만)
  final String? meaning;     // 이름의 뜻
  final Offset position;     // 0~1 정규화
  final CityImportance importance;
  final List<CanaanEra> relevantEras;
  final String shortDesc;
  final List<String> biblicalEvents;
  final List<String> relatedBookKeys;

  /// 라벨을 마커 위치에서 얼마만큼 오프셋할지 (0~1 정규화).
  /// 기본: dy 0.018 (마커 아래) / dx 0 (중앙 정렬).
  /// 인접 도시와 라벨이 겹칠 때만 수동 조정.
  final Offset labelOffset;

  const CanaanCity({
    required this.id,
    required this.nameKo,
    this.nameHe,
    this.meaning,
    required this.position,
    required this.importance,
    required this.relevantEras,
    required this.shortDesc,
    this.biblicalEvents = const [],
    this.relatedBookKeys = const [],
    this.labelOffset = const Offset(0, 0.018),
  });

  static const List<CanaanCity> all = [
    // ── 북쪽 ─────────────────────────────────────────
    CanaanCity(
      id: 'dan',
      nameKo: '단',
      position: Offset(0.55, 0.19),
      importance: CityImportance.major,
      relevantEras: [CanaanEra.judges, CanaanEra.unitedKingdom],
      shortDesc: '이스라엘 북쪽 경계 도시',
      biblicalEvents: ['단 지파의 정착', '금송아지 제단'],
      relatedBookKeys: ['judges', '1kings'],
    ),
    CanaanCity(
      id: 'hazor',
      nameKo: '하솔',
      position: Offset(0.53, 0.22),
      importance: CityImportance.medium,
      relevantEras: [CanaanEra.judges],
      shortDesc: '가나안 북부 최대 도시, 여호수아에게 정복됨',
      biblicalEvents: ['여호수아의 북방 정복', '사사기 야빈왕'],
      relatedBookKeys: ['joshua', 'judges'],
      // 단(위), 가이사랴 빌립보(오른쪽)와 겹치므로 왼쪽 아래로
      labelOffset: Offset(-0.035, 0.012),
    ),
    CanaanCity(
      id: 'caesarea_philippi',
      nameKo: '가이사랴 빌립보',
      position: Offset(0.58, 0.19),
      importance: CityImportance.medium,
      relevantEras: [CanaanEra.newTestament],
      shortDesc: '베드로의 신앙 고백 장소',
      biblicalEvents: ['베드로의 "주는 그리스도시니이다" 고백'],
      relatedBookKeys: ['matthew', 'mark'],
      // 단과 가까움 — 오른쪽으로
      labelOffset: Offset(0.020, 0.018),
    ),

    // ── 갈릴리 지역 ──────────────────────────────────
    CanaanCity(
      id: 'capernaum',
      nameKo: '가버나움',
      nameHe: 'כְּפַר נַחוּם',
      meaning: '나훔의 마을',
      position: Offset(0.55, 0.24),
      importance: CityImportance.major,
      relevantEras: [CanaanEra.newTestament],
      shortDesc: '예수님의 갈릴리 사역 본부',
      biblicalEvents: ['베드로의 집', '많은 기적', '백부장의 종 고침'],
      relatedBookKeys: ['matthew', 'mark', 'luke', 'john'],
    ),
    CanaanCity(
      id: 'bethsaida',
      nameKo: '벳새다',
      position: Offset(0.57, 0.23),
      importance: CityImportance.medium,
      relevantEras: [CanaanEra.newTestament],
      shortDesc: '베드로·안드레·빌립의 고향',
      biblicalEvents: ['오병이어의 기적', '맹인 치유'],
      relatedBookKeys: ['matthew', 'mark', 'john'],
      // 가버나움(0.55, 0.24)과 인접 → 오른쪽 위로 비킴
      labelOffset: Offset(0.030, -0.015),
    ),
    CanaanCity(
      id: 'nazareth',
      nameKo: '나사렛',
      nameHe: 'נָצְרַת',
      meaning: '싹이 나는 곳',
      position: Offset(0.48, 0.27),
      importance: CityImportance.major,
      relevantEras: [CanaanEra.newTestament],
      shortDesc: '예수님이 자라신 고향',
      biblicalEvents: ['수태고지', '예수의 유년기', '회당에서 배척받음'],
      relatedBookKeys: ['matthew', 'luke', 'john'],
    ),
    CanaanCity(
      id: 'cana',
      nameKo: '가나',
      position: Offset(0.51, 0.26),
      importance: CityImportance.medium,
      relevantEras: [CanaanEra.newTestament],
      shortDesc: '예수님의 첫 기적 장소',
      biblicalEvents: ['물을 포도주로 만듦'],
      relatedBookKeys: ['john'],
    ),

    // ── 해안 ─────────────────────────────────────────
    CanaanCity(
      id: 'acco',
      nameKo: '악고',
      position: Offset(0.34, 0.25),
      importance: CityImportance.medium,
      relevantEras: [CanaanEra.judges, CanaanEra.newTestament],
      shortDesc: '아셀 지파 해안 도시',
      biblicalEvents: ['아셀 지파 영토', '바울이 거쳐간 곳'],
      relatedBookKeys: ['judges', 'acts'],
    ),
    CanaanCity(
      id: 'caesarea',
      nameKo: '가이사랴',
      position: Offset(0.32, 0.35),
      importance: CityImportance.major,
      relevantEras: [CanaanEra.newTestament],
      shortDesc: '로마 속주 수도 항구',
      biblicalEvents: ['고넬료의 회심', '바울의 2년 투옥'],
      relatedBookKeys: ['acts'],
    ),
    CanaanCity(
      id: 'joppa',
      nameKo: '욥바',
      position: Offset(0.27, 0.46),
      importance: CityImportance.major,
      relevantEras: [
        CanaanEra.judges,
        CanaanEra.unitedKingdom,
        CanaanEra.newTestament,
      ],
      shortDesc: '고대 항구 도시',
      biblicalEvents: ['요나의 도주 출발지', '베드로가 도르가를 살림'],
      relatedBookKeys: ['jonah', 'acts'],
    ),

    // ── 중부 ─────────────────────────────────────────
    CanaanCity(
      id: 'megiddo',
      nameKo: '므깃도',
      position: Offset(0.41, 0.33),
      importance: CityImportance.major,
      relevantEras: [CanaanEra.judges, CanaanEra.unitedKingdom],
      shortDesc: '역사적 전투 요충지',
      biblicalEvents: ['솔로몬의 요새', '요시야 왕의 전사'],
      relatedBookKeys: ['joshua', '1kings', '2kings'],
    ),
    CanaanCity(
      id: 'shechem',
      nameKo: '세겜',
      position: Offset(0.43, 0.43),
      importance: CityImportance.major,
      relevantEras: [
        CanaanEra.judges,
        CanaanEra.unitedKingdom,
        CanaanEra.newTestament,
      ],
      shortDesc: '여호수아의 유언 장소',
      biblicalEvents: ['아브라함 제단', '야곱의 우물', '여호수아 24장 유언'],
      relatedBookKeys: ['genesis', 'joshua', 'john'],
    ),
    CanaanCity(
      id: 'shiloh',
      nameKo: '실로',
      position: Offset(0.45, 0.48),
      importance: CityImportance.major,
      relevantEras: [CanaanEra.judges],
      shortDesc: '성막이 있던 종교 중심지',
      biblicalEvents: ['성막 안치', '사무엘의 부름', '언약궤 빼앗김'],
      relatedBookKeys: ['joshua', '1samuel'],
      // 중부 세로 병목 (세겜-벧엘-예루살렘 라인) 지그재그 분산 — 오른쪽
      labelOffset: Offset(0.025, 0.0),
    ),
    CanaanCity(
      id: 'bethel',
      nameKo: '벧엘',
      position: Offset(0.44, 0.53),
      importance: CityImportance.major,
      relevantEras: [CanaanEra.judges, CanaanEra.unitedKingdom],
      shortDesc: '야곱의 사다리 장소',
      biblicalEvents: ['야곱의 꿈', '여로보암의 금송아지'],
      relatedBookKeys: ['genesis', '1kings'],
      // 실로(오른쪽)와 반대 방향 — 왼쪽으로 빼서 지그재그
      labelOffset: Offset(-0.025, 0.0),
    ),

    // ── 유다 ─────────────────────────────────────────
    CanaanCity(
      id: 'jerusalem',
      nameKo: '예루살렘',
      nameHe: 'יְרוּשָׁלַיִם',
      meaning: '평화의 도시',
      position: Offset(0.42, 0.57),
      importance: CityImportance.capital,
      relevantEras: [
        CanaanEra.judges,
        CanaanEra.unitedKingdom,
        CanaanEra.newTestament,
      ],
      shortDesc: '이스라엘의 성스러운 수도',
      biblicalEvents: [
        '다윗의 수도 점령',
        '솔로몬 성전 건축',
        '예수의 십자가와 부활',
        '오순절 성령 강림',
      ],
      relatedBookKeys: [
        '2samuel',
        '1kings',
        'matthew',
        'mark',
        'luke',
        'john',
        'acts',
      ],
    ),
    CanaanCity(
      id: 'jericho',
      nameKo: '여리고',
      position: Offset(0.49, 0.58),
      importance: CityImportance.major,
      relevantEras: [
        CanaanEra.judges,
        CanaanEra.unitedKingdom,
        CanaanEra.newTestament,
      ],
      shortDesc: '종려나무의 도시, 최초 정복지',
      biblicalEvents: ['여호수아의 성벽 함락', '삭개오 사건', '바디매오 치유'],
      relatedBookKeys: ['joshua', 'matthew', 'luke'],
      // 예루살렘(0.42, 0.57)과 가까워 기본 오프셋 유지 시 라벨 겹침.
      // 마커 우측으로 빼서 라벨 중심이 마커 오른쪽에 놓이도록.
      labelOffset: Offset(0.045, 0.0),
    ),
    CanaanCity(
      id: 'bethlehem',
      nameKo: '베들레헴',
      nameHe: 'בֵּית לֶחֶם',
      meaning: '빵의 집',
      position: Offset(0.42, 0.62),
      importance: CityImportance.major,
      relevantEras: [
        CanaanEra.judges,
        CanaanEra.unitedKingdom,
        CanaanEra.newTestament,
      ],
      shortDesc: '다윗과 예수의 탄생지',
      biblicalEvents: ['룻기의 무대', '다윗의 출생', '예수 탄생'],
      relatedBookKeys: ['ruth', '1samuel', 'matthew', 'luke'],
    ),
    CanaanCity(
      id: 'hebron',
      nameKo: '헤브론',
      position: Offset(0.40, 0.70),
      importance: CityImportance.major,
      relevantEras: [CanaanEra.judges, CanaanEra.unitedKingdom],
      shortDesc: '족장들의 무덤, 다윗의 첫 수도',
      biblicalEvents: [
        '아브라함 거주',
        '막벨라 굴 무덤',
        '다윗의 7년 6개월 통치',
      ],
      relatedBookKeys: ['genesis', '2samuel'],
    ),

    // ── 남쪽 ─────────────────────────────────────────
    CanaanCity(
      id: 'beersheba',
      nameKo: '브엘세바',
      position: Offset(0.33, 0.82),
      importance: CityImportance.major,
      relevantEras: [CanaanEra.judges, CanaanEra.unitedKingdom],
      shortDesc: '남쪽 경계, 족장들의 거주지',
      biblicalEvents: ['아브라함의 맹세 우물', '이삭의 거주'],
      relatedBookKeys: ['genesis'],
    ),

    // ── 트랜스요단 ───────────────────────────────────
    CanaanCity(
      id: 'damascus',
      nameKo: '다메섹',
      position: Offset(0.80, 0.14),
      importance: CityImportance.major,
      relevantEras: [
        CanaanEra.judges,
        CanaanEra.unitedKingdom,
        CanaanEra.newTestament,
      ],
      shortDesc: '시리아의 수도, 바울 회심지',
      biblicalEvents: ['아람 왕국 수도', '바울의 회심'],
      relatedBookKeys: ['2samuel', 'acts'],
    ),
  ];

  static CanaanCity? byId(String id) {
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }
}
