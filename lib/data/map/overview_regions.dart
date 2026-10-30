// lib/data/map/overview_regions.dart
//
// 보물지도 V2 메인 허브(overview.png)의 7개 카르투쉬 영역.
// 좌표는 assets/images/maps/overview.png 기준 0~1 정규화 (해상도 독립).
//
// ※ 좌표는 이미지 시각 검토 기준 추정치. 실기기 테스트 후 미세 조정 필요.

import 'package:flutter/material.dart';

class OverviewRegion {
  /// 라우트/데이터 조회용 ID (예: 'greece_rome').
  final String id;

  /// 지도 위 번호 라벨 ('1'~'7').
  final String number;

  /// 지도에 표시된 영문명 (카르투쉬 텍스트와 일치).
  final String displayName;

  /// 한글명 (UI 라벨/접근성용).
  final String displayNameKo;

  /// 카르투쉬 중심 좌표 (0~1 정규화).
  final Offset position;

  /// 탭 가능 영역 (0~1 정규화, Rect.fromLTWH).
  /// position보다 여유 있게 잡음 — 실기기 테스트 시 손가락 크기 고려.
  final Rect tapArea;

  /// 탭 시 이동할 라우트 (Phase 7에서 통합 라우팅과 연결).
  final String routeName;

  /// 연관 성경 시대 (UI 라벨 / 시대 토글 매칭용).
  final List<String> bibleEras;

  /// 탭 가능 여부. false면 이미지엔 보이되 탭 영역/디버그 박스 생략 + 진행률 제외.
  /// (예: Arabia는 성경 배경에 등장은 하지만 상세 페이지 콘텐츠 없음)
  final bool isActive;

  const OverviewRegion({
    required this.id,
    required this.number,
    required this.displayName,
    required this.displayNameKo,
    required this.position,
    required this.tapArea,
    required this.routeName,
    required this.bibleEras,
    this.isActive = true,
  });

  /// 탭 가능한 카르투쉬만. UI 순회 기본값.
  static List<OverviewRegion> get active =>
      all.where((r) => r.isActive).toList();

  static const List<OverviewRegion> all = [
    OverviewRegion(
      id: 'greece_rome',
      number: '1',
      displayName: 'Greece & Rome',
      displayNameKo: '그리스·로마',
      position: Offset(0.10, 0.20),
      tapArea: Rect.fromLTWH(0.03, 0.13, 0.14, 0.16),
      routeName: '/region/greece_rome',
      bibleEras: ['신약', '사도시대'],
    ),
    OverviewRegion(
      id: 'asia_minor',
      number: '2',
      displayName: 'Asia Minor',
      displayNameKo: '소아시아',
      position: Offset(0.30, 0.27),
      tapArea: Rect.fromLTWH(0.23, 0.20, 0.14, 0.14),
      routeName: '/region/asia_minor',
      bibleEras: ['신약', '사도시대'],
    ),
    OverviewRegion(
      id: 'canaan',
      number: '3',
      displayName: 'The Holy Land',
      displayNameKo: '성지(가나안)',
      position: Offset(0.48, 0.36),
      tapArea: Rect.fromLTWH(0.41, 0.29, 0.14, 0.18),
      routeName: '/region/canaan',
      bibleEras: [
        '창세기',
        '출애굽',
        '사사기',
        '왕국',
        '포로기',
        '신약',
      ],
    ),
    OverviewRegion(
      id: 'egypt_sinai',
      number: '4',
      displayName: 'Egypt',
      displayNameKo: '이집트·시내',
      position: Offset(0.20, 0.62),
      tapArea: Rect.fromLTWH(0.12, 0.55, 0.15, 0.14),
      routeName: '/region/egypt_sinai',
      bibleEras: ['창세기', '출애굽'],
    ),
    OverviewRegion(
      id: 'mesopotamia',
      number: '5',
      displayName: 'Mesopotamia',
      displayNameKo: '메소포타미아',
      position: Offset(0.62, 0.37),
      tapArea: Rect.fromLTWH(0.54, 0.30, 0.16, 0.14),
      routeName: '/region/mesopotamia',
      bibleEras: ['창세기', '포로기'],
    ),
    OverviewRegion(
      id: 'persia',
      number: '6',
      displayName: 'Persia',
      displayNameKo: '페르시아',
      position: Offset(0.82, 0.32),
      tapArea: Rect.fromLTWH(0.74, 0.24, 0.16, 0.16),
      routeName: '/region/persia',
      bibleEras: ['포로기'],
    ),
    OverviewRegion(
      id: 'arabia',
      number: '7',
      displayName: 'Arabia',
      displayNameKo: '아라비아',
      position: Offset(0.55, 0.70),
      tapArea: Rect.fromLTWH(0.47, 0.63, 0.16, 0.14),
      routeName: '/region/arabia',
      bibleEras: ['출애굽', '신약'],
      // 전용 베이스맵/콘텐츠 없음 → 탭 비활성 (이미지엔 보임).
      isActive: false,
    ),
  ];

  /// id로 조회.
  static OverviewRegion? byId(String id) {
    for (final r in all) {
      if (r.id == id) return r;
    }
    return null;
  }
}
