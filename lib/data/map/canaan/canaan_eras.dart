// lib/data/map/canaan/canaan_eras.dart
//
// 가나안 상세 지도에서 사용하는 3단계 시대 enum + 메타.
// 메인 지도의 BiblicalEra보다 축약된 상세 페이지 전용 시대 구분.

import 'package:flutter/material.dart';

enum CanaanEra {
  judges,        // 사사기 시대 (12지파)
  unitedKingdom, // 통일왕국 (다윗·솔로몬)
  newTestament,  // 신약 시대 (6개 행정구역)
}

class CanaanEraInfo {
  final CanaanEra era;
  final String nameKo;
  final String periodKo;
  final String shortDesc;
  final Color accentColor;

  const CanaanEraInfo({
    required this.era,
    required this.nameKo,
    required this.periodKo,
    required this.shortDesc,
    required this.accentColor,
  });

  static const List<CanaanEraInfo> all = [
    CanaanEraInfo(
      era: CanaanEra.judges,
      nameKo: '사사기 시대',
      periodKo: 'BC 1400~1050',
      shortDesc: '12지파 정착',
      accentColor: Color(0xFF27AE60),
    ),
    CanaanEraInfo(
      era: CanaanEra.unitedKingdom,
      nameKo: '통일왕국',
      periodKo: 'BC 1050~930',
      shortDesc: '다윗·솔로몬',
      accentColor: Color(0xFF8E44AD),
    ),
    CanaanEraInfo(
      era: CanaanEra.newTestament,
      nameKo: '신약 시대',
      periodKo: 'AD 1~100',
      shortDesc: '복음서의 무대',
      accentColor: Color(0xFF2980B9),
    ),
  ];

  static CanaanEraInfo byEra(CanaanEra e) =>
      all.firstWhere((x) => x.era == e);
}
