// lib/data/map/main_map_regions.dart
//
// 메인 보물지도의 7개 대분류 영역.
// 각 영역은 탭하면 상세 지도 페이지로 진입 (region_detail_page).
// 좌표는 assets/images/bible_map.png 기준 0~1 정규화.

import 'package:flutter/material.dart';
import 'eras.dart';

class MainMapRegion {
  final String id;
  final String nameKo;
  final String shortDesc;
  final IconData icon;
  final Rect bounds;               // 0~1 정규화 영역
  /// 라벨 전용 중심 좌표. null이면 bounds.center로 fallback.
  /// bounds는 사각형 추상이라 일러스트의 시각적 중심과 어긋날 수 있어 분리.
  final Offset? labelCenter;
  final Color themeColor;
  final List<BiblicalEra> relevantEras;
  final String detailMapRoute;     // Navigator name route (사용 여부는 page에서 결정)
  final bool detailImplemented;    // 상세 페이지 구현 여부 (이번엔 canaan만 true)

  const MainMapRegion({
    required this.id,
    required this.nameKo,
    required this.shortDesc,
    required this.icon,
    required this.bounds,
    this.labelCenter,
    required this.themeColor,
    required this.relevantEras,
    this.detailMapRoute = '',
    this.detailImplemented = false,
  });

  Offset get center => labelCenter ?? bounds.center;

  // 좌표는 assets/images/treasure_map_main.png (4:5) 기준 0~1 정규화
  static const List<MainMapRegion> all = [
    MainMapRegion(
      id: 'egypt',
      nameKo: '이집트',
      shortDesc: '노예살이 400년 · 출애굽',
      icon: Icons.account_balance_rounded,
      bounds: Rect.fromLTRB(0.05, 0.62, 0.32, 0.92),
      labelCenter: Offset(0.18, 0.75),
      themeColor: Color(0xFFE67E22),
      relevantEras: [
        BiblicalEra.patriarchs,
        BiblicalEra.exodus,
      ],
    ),
    MainMapRegion(
      id: 'sinai',
      nameKo: '시내반도',
      shortDesc: '광야 40년 · 시내산 · 십계명',
      icon: Icons.landscape_rounded,
      // 진짜 시내반도 삼각형 (홍해 Y자 분기점 위쪽).
      // 이미지 실측 기준 재조정.
      bounds: Rect.fromLTRB(0.33, 0.52, 0.51, 0.68),
      labelCenter: Offset(0.42, 0.60),
      themeColor: Color(0xFFD35400),
      relevantEras: [BiblicalEra.exodus],
    ),
    MainMapRegion(
      id: 'canaan',
      nameKo: '가나안',
      shortDesc: '12지파의 약속의 땅',
      icon: Icons.park_rounded,
      bounds: Rect.fromLTRB(0.36, 0.36, 0.55, 0.62),
      labelCenter: Offset(0.45, 0.48),
      themeColor: Color(0xFF27AE60),
      // 가나안은 거의 모든 시대의 무대 — 출애굽(진입), 포로(귀환 스토리),
      // 사도시대(예루살렘 초대교회)까지 포함.
      relevantEras: [
        BiblicalEra.patriarchs,
        BiblicalEra.exodus,
        BiblicalEra.judges,
        BiblicalEra.unitedKingdom,
        BiblicalEra.dividedKingdom,
        BiblicalEra.exile,
        BiblicalEra.jesus,
        BiblicalEra.apostles,
      ],
      detailMapRoute: '/treasure/canaan',
      detailImplemented: true,
    ),
    MainMapRegion(
      id: 'mesopotamia',
      nameKo: '메소포타미아',
      shortDesc: '인류 시작 · 바벨론 포로',
      icon: Icons.auto_awesome_rounded,
      bounds: Rect.fromLTRB(0.55, 0.28, 0.82, 0.55),
      labelCenter: Offset(0.65, 0.35),
      themeColor: Color(0xFFC9A84C),
      // 분열왕국 시대 앗수르·바벨론 위협 추가.
      relevantEras: [
        BiblicalEra.patriarchs,
        BiblicalEra.dividedKingdom,
        BiblicalEra.exile,
      ],
    ),
    MainMapRegion(
      id: 'persia',
      nameKo: '페르시아',
      shortDesc: '포로 귀환 · 에스더',
      icon: Icons.public_rounded,
      bounds: Rect.fromLTRB(0.82, 0.18, 1.00, 0.55),
      labelCenter: Offset(0.90, 0.30),
      themeColor: Color(0xFF8E44AD),
      relevantEras: [BiblicalEra.exile],
    ),
    MainMapRegion(
      id: 'asiaMinor',
      nameKo: '소아시아',
      shortDesc: '바울의 전도여행',
      icon: Icons.directions_boat_rounded,
      bounds: Rect.fromLTRB(0.20, 0.10, 0.62, 0.30),
      labelCenter: Offset(0.40, 0.18),
      themeColor: Color(0xFF2980B9),
      relevantEras: [BiblicalEra.apostles],
    ),
    MainMapRegion(
      id: 'romeGreece',
      nameKo: '그리스·로마',
      shortDesc: '복음이 땅끝으로',
      icon: Icons.temple_hindu_rounded,
      bounds: Rect.fromLTRB(0.02, 0.08, 0.30, 0.36),
      labelCenter: Offset(0.13, 0.20),
      themeColor: Color(0xFF16A085),
      relevantEras: [BiblicalEra.apostles],
    ),
  ];

  static MainMapRegion? byId(String id) {
    for (final r in all) {
      if (r.id == id) return r;
    }
    return null;
  }
}
