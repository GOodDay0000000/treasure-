// lib/data/map/overlays/judges_era.dart
//
// 정복-사사기 시대 오버레이 (BC 1400~1050).
// 12지파 + 레위 — 여호수아 13~19장의 영토 분할 기준.
//
// 좌표는 assets/images/bible_map.png 기준 0~1 비율 (대략값).
// 지리적 대략 배치:
//   - 요단 동편: 르우벤(남) / 갓(중) / 므낫세 동반(북)
//   - 남부:      유다(큰), 시므온(유다 남부 안)
//   - 중부 산지: 베냐민(좁음), 에브라임, 므낫세 서반, 단(처음엔 서해안, 후에 북쪽 이주)
//   - 갈릴리:    잇사갈, 스불론, 납달리, 아셀(북서 해안)
//   - 레위:      영토 없음. 48성읍 분산

import 'package:flutter/material.dart';
import '../eras.dart';
import '../era_overlay_data.dart';

// ── 12지파 색상 팔레트 ──────────────────────────────────────
const Color _asher     = Color(0xFFFFB347); // 주황
const Color _naphtali  = Color(0xFFFFE66D); // 노랑
const Color _zebulun   = Color(0xFFC5E86C); // 연두
const Color _issachar  = Color(0xFF6BCB77); // 초록
const Color _manWest   = Color(0xFF4ECDC4); // 청록
const Color _manEast   = Color(0xFF5DADE2); // 하늘
const Color _ephraim   = Color(0xFF4A90E2); // 파랑
const Color _dan       = Color(0xFF7B68EE); // 남색
const Color _benjamin  = Color(0xFFBB8FCE); // 보라
const Color _gad       = Color(0xFFD66BA0); // 자홍
const Color _reuben    = Color(0xFFB68A5E); // 갈색
const Color _judah     = Color(0xFFFF6B6B); // 빨강
const Color _simeon    = Color(0xFFE6946B); // 살구

const EraOverlay judgesEraOverlay = EraOverlay(
  era: BiblicalEra.judges,
  territories: [
    // ── 북부 ─────────────────────────────────────────
    TerritoryRegion(
      name: '아셀',
      fillColor: _asher,
      hebrew: 'אָשֵׁר',
      meaning: '행복',
      shortDesc: '지중해 북서 해안. 기름진 땅과 페니키아 교역.',
      cities: ['악고', '므깃도 북쪽', '두로 인접'],
      bookKey: 'joshua',
      polygon: [
        Offset(0.478, 0.305), Offset(0.515, 0.305),
        Offset(0.515, 0.370), Offset(0.478, 0.370),
      ],
      labelPosition: Offset(0.496, 0.338),
    ),
    TerritoryRegion(
      name: '납달리',
      fillColor: _naphtali,
      hebrew: 'נַפְתָּלִי',
      meaning: '싸움',
      shortDesc: '갈릴리 서북. 후에 예수 사역의 중심 지역.',
      cities: ['하솔', '가데스 납달리', '벧 아낫'],
      bookKey: 'joshua',
      polygon: [
        Offset(0.515, 0.305), Offset(0.555, 0.305),
        Offset(0.555, 0.378), Offset(0.515, 0.378),
      ],
      labelPosition: Offset(0.535, 0.340),
    ),

    // ── 중북부 ───────────────────────────────────────
    TerritoryRegion(
      name: '스불론',
      fillColor: _zebulun,
      hebrew: 'זְבוּלוּן',
      meaning: '거함',
      shortDesc: '갈릴리 남서. "바다로 향해 열린" 땅 (창 49:13).',
      cities: ['벳레헴(갈릴리)', '가드 헤벨'],
      bookKey: 'joshua',
      polygon: [
        Offset(0.498, 0.370), Offset(0.535, 0.370),
        Offset(0.535, 0.408), Offset(0.498, 0.408),
      ],
      labelPosition: Offset(0.516, 0.390),
    ),
    TerritoryRegion(
      name: '잇사갈',
      fillColor: _issachar,
      hebrew: 'יִשָּׂשכָר',
      meaning: '삯',
      shortDesc: '이스르엘 평원. 전략 요충지, 비옥한 곡창.',
      cities: ['이스르엘', '수넴', '엔돌'],
      bookKey: 'joshua',
      polygon: [
        Offset(0.535, 0.378), Offset(0.562, 0.378),
        Offset(0.562, 0.420), Offset(0.535, 0.420),
      ],
      labelPosition: Offset(0.548, 0.400),
    ),

    // ── 중부 (요단 서) ───────────────────────────────
    TerritoryRegion(
      name: '므낫세 서반',
      fillColor: _manWest,
      hebrew: 'מְנַשֶּׁה',
      meaning: '잊게 하심',
      shortDesc: '요셉의 장자 지파. 요단 서편 중부.',
      cities: ['도단', '다아낙', '이블르암'],
      bookKey: 'joshua',
      polygon: [
        Offset(0.495, 0.408), Offset(0.558, 0.408),
        Offset(0.558, 0.452), Offset(0.495, 0.452),
      ],
      labelPosition: Offset(0.525, 0.430),
    ),
    TerritoryRegion(
      name: '에브라임',
      fillColor: _ephraim,
      hebrew: 'אֶפְרַיִם',
      meaning: '두 열매',
      shortDesc: '중부 산지. 여호수아·사무엘의 땅. 실로 성막.',
      cities: ['세겜', '실로', '벧엘'],
      capitalCity: '실로',
      bookKey: 'joshua',
      polygon: [
        Offset(0.500, 0.452), Offset(0.550, 0.452),
        Offset(0.550, 0.492), Offset(0.500, 0.492),
      ],
      labelPosition: Offset(0.525, 0.472),
    ),
    TerritoryRegion(
      name: '단',
      fillColor: _dan,
      hebrew: 'דָּן',
      meaning: '심판자',
      shortDesc: '처음 서쪽 해안, 블레셋 압박으로 북쪽 단으로 이주.',
      cities: ['에스다올', '소라', '단(라이스)'],
      bookKey: 'judges',
      polygon: [
        Offset(0.482, 0.452), Offset(0.500, 0.452),
        Offset(0.500, 0.492), Offset(0.482, 0.492),
      ],
      labelPosition: Offset(0.491, 0.472),
    ),
    TerritoryRegion(
      name: '베냐민',
      fillColor: _benjamin,
      hebrew: 'בִּנְיָמִין',
      meaning: '오른손의 아들',
      shortDesc: '작지만 중요. 예루살렘·기브아 포함. 사울의 지파.',
      cities: ['기브아', '예루살렘', '여리고'],
      bookKey: 'joshua',
      polygon: [
        Offset(0.518, 0.492), Offset(0.548, 0.492),
        Offset(0.548, 0.512), Offset(0.518, 0.512),
      ],
      labelPosition: Offset(0.533, 0.502),
    ),

    // ── 요단 동 ──────────────────────────────────────
    TerritoryRegion(
      name: '므낫세 동반',
      fillColor: _manEast,
      hebrew: 'מְנַשֶּׁה',
      meaning: '잊게 하심',
      shortDesc: '요단 동편 북부. 바산 지역.',
      cities: ['라못 길르앗', '바산 골란'],
      bookKey: 'numbers',
      polygon: [
        Offset(0.562, 0.382), Offset(0.610, 0.382),
        Offset(0.610, 0.442), Offset(0.562, 0.442),
      ],
      labelPosition: Offset(0.585, 0.412),
    ),
    TerritoryRegion(
      name: '갓',
      fillColor: _gad,
      hebrew: 'גָּד',
      meaning: '복',
      shortDesc: '요단 동편 중부. 길르앗 산지의 목축 지파.',
      cities: ['야셀', '마하나임', '숙곳'],
      bookKey: 'numbers',
      polygon: [
        Offset(0.560, 0.442), Offset(0.610, 0.442),
        Offset(0.610, 0.512), Offset(0.560, 0.512),
      ],
      labelPosition: Offset(0.585, 0.477),
    ),
    TerritoryRegion(
      name: '르우벤',
      fillColor: _reuben,
      hebrew: 'רְאוּבֵן',
      meaning: '보라, 아들이다',
      shortDesc: '야곱의 장자. 요단 동편 남부, 사해 동쪽.',
      cities: ['헤스본', '디본', '아로엘'],
      bookKey: 'numbers',
      polygon: [
        Offset(0.558, 0.512), Offset(0.615, 0.512),
        Offset(0.615, 0.578), Offset(0.558, 0.578),
      ],
      labelPosition: Offset(0.585, 0.545),
    ),

    // ── 남부 ─────────────────────────────────────────
    TerritoryRegion(
      name: '유다',
      fillColor: _judah,
      hebrew: 'יְהוּדָה',
      meaning: '찬양',
      shortDesc: '가장 큰 영토. 다윗 왕조의 지파. 메시아 혈통.',
      cities: ['예루살렘', '헤브론', '베들레헴', '라기스'],
      capitalCity: '헤브론',
      bookKey: 'joshua',
      polygon: [
        Offset(0.488, 0.512), Offset(0.558, 0.512),
        Offset(0.558, 0.575), Offset(0.488, 0.575),
      ],
      labelPosition: Offset(0.523, 0.543),
    ),
    TerritoryRegion(
      name: '시므온',
      fillColor: _simeon,
      hebrew: 'שִׁמְעוֹן',
      meaning: '들으심',
      shortDesc: '유다 영토 안에 흡수됨. 남쪽 네게브 지역.',
      cities: ['브엘세바', '시글락', '몰라다'],
      bookKey: 'joshua',
      polygon: [
        Offset(0.486, 0.558), Offset(0.528, 0.558),
        Offset(0.528, 0.595), Offset(0.486, 0.595),
      ],
      labelPosition: Offset(0.507, 0.576),
    ),
  ],

  // ── 주요 도시 · 성읍 (LOD 3.5+) ───────────────────────
  places: [
    PlaceLabel(name: '단', position: Offset(0.535, 0.322), type: PlaceType.city),
    PlaceLabel(name: '하솔', position: Offset(0.540, 0.352), type: PlaceType.city),
    PlaceLabel(name: '세겜', position: Offset(0.530, 0.430), type: PlaceType.city),
    PlaceLabel(name: '실로', position: Offset(0.530, 0.470), type: PlaceType.city),
    PlaceLabel(name: '벧엘', position: Offset(0.533, 0.490), type: PlaceType.city),
    PlaceLabel(
      name: '예루살렘',
      position: Offset(0.538, 0.508),
      type: PlaceType.capital,
    ),
    PlaceLabel(name: '헤브론', position: Offset(0.527, 0.550), type: PlaceType.city),
    PlaceLabel(name: '브엘세바', position: Offset(0.510, 0.585), type: PlaceType.city),
    PlaceLabel(name: '길갈', position: Offset(0.555, 0.498), type: PlaceType.town),
    PlaceLabel(name: '여리고', position: Offset(0.550, 0.505), type: PlaceType.town),
  ],
);
