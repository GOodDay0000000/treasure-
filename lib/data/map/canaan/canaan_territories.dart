// lib/data/map/canaan/canaan_territories.dart
//
// 가나안 상세 지도의 영토 데이터.
// Phase 1: 사사기 시대 3개 지파(유다·베냐민·에브라임) placeholder만.
// 나머지 9지파, 통일왕국, 신약 행정구역은 Phase 2에서 추가.

import 'package:flutter/material.dart';
import 'canaan_eras.dart';

class TerritoryData {
  final String id;
  final String nameKo;
  final Color fillColor;
  final List<Offset> polygon; // 0~1 정규화
  final CanaanEra era;
  final String? ruler;
  final String? description;

  /// true면 좌표가 확정되지 않은 placeholder. 렌더에서 제외됨.
  /// 좌표 보정 끝난 지파부터 false로 바꿔 개별 활성화 가능.
  final bool isPlaceholder;

  const TerritoryData({
    required this.id,
    required this.nameKo,
    required this.fillColor,
    required this.polygon,
    required this.era,
    this.ruler,
    this.description,
    this.isPlaceholder = true,
  });

  Offset get centroid {
    if (polygon.isEmpty) return const Offset(0.5, 0.5);
    double x = 0, y = 0;
    for (final p in polygon) {
      x += p.dx;
      y += p.dy;
    }
    return Offset(x / polygon.length, y / polygon.length);
  }

  // 현재 3개 지파 영토 polygon은 실제 가나안 지리와 맞지 않는 placeholder.
  // 정확한 좌표로 보정할 때까지 임시 숨김. 플래그만 true로 바꾸면 복원됨.
  static const bool _showPlaceholderTerritories = false;

  static const List<TerritoryData> all = [
    // ── 사사기 시대 (3개 placeholder) ──────────────────
    TerritoryData(
      id: 'judah',
      nameKo: '유다',
      fillColor: Color(0xFFFF6B6B),
      polygon: [
        Offset(0.38, 0.72), Offset(0.58, 0.72),
        Offset(0.58, 0.92), Offset(0.38, 0.92),
      ],
      era: CanaanEra.judges,
      ruler: '유다 지파',
      description: '가장 큰 영토. 다윗 왕조의 지파. 메시아 혈통.',
    ),
    TerritoryData(
      id: 'benjamin',
      nameKo: '베냐민',
      fillColor: Color(0xFFBB8FCE),
      polygon: [
        Offset(0.45, 0.66), Offset(0.58, 0.66),
        Offset(0.58, 0.72), Offset(0.45, 0.72),
      ],
      era: CanaanEra.judges,
      ruler: '베냐민 지파',
      description: '작지만 중요. 예루살렘·기브아 포함. 사울의 지파.',
    ),
    TerritoryData(
      id: 'ephraim',
      nameKo: '에브라임',
      fillColor: Color(0xFF4A90E2),
      polygon: [
        Offset(0.42, 0.50), Offset(0.58, 0.50),
        Offset(0.58, 0.66), Offset(0.42, 0.66),
      ],
      era: CanaanEra.judges,
      ruler: '에브라임 지파',
      description: '중부 산지. 여호수아의 지파. 실로 성막.',
    ),
  ];

  static List<TerritoryData> forEra(CanaanEra era) {
    // 전체 플래그가 false면 모두 숨김.
    // 활성화한 경우에도 isPlaceholder=true인 항목은 여전히 제외.
    if (!_showPlaceholderTerritories) return const [];
    return all
        .where((t) => t.era == era && !t.isPlaceholder)
        .toList();
  }
}
