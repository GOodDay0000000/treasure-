// lib/data/map/eras.dart
//
// 성경 시대 정의 — 보물지도 시대 레이어 시스템의 기반.
// Phase 2: 9개 시대 중 judges(정복-사사기) 1개만 실제 데이터.

import 'package:flutter/material.dart';

enum BiblicalEra {
  patriarchs,       // 족장시대
  exodus,           // 출애굽
  judges,           // 정복-사사기 ★ Phase 2 POC
  unitedKingdom,    // 통일왕국
  dividedKingdom,   // 분열왕국
  exile,            // 포로귀환
  intertestamental, // 신구약중간기
  jesus,            // 예수시대
  apostles,         // 사도시대
}

class EraInfo {
  final BiblicalEra era;
  final String nameKo;
  final String periodKo;
  final List<String> bookKeys; // 이 시대가 다루는 성경 책 (bible_read_page와 자동 매칭용)
  final String shortDesc;
  final Color accentColor;
  final bool implemented;      // false면 시대 선택기에서 '준비중' 뱃지

  const EraInfo({
    required this.era,
    required this.nameKo,
    required this.periodKo,
    required this.bookKeys,
    required this.shortDesc,
    required this.accentColor,
    this.implemented = false,
  });

  static const List<EraInfo> all = [
    EraInfo(
      era: BiblicalEra.patriarchs,
      nameKo: '족장시대',
      periodKo: 'BC ~1800',
      bookKeys: ['genesis'],
      shortDesc: '아브라함·이삭·야곱',
      accentColor: Color(0xFFC9A84C),
    ),
    EraInfo(
      era: BiblicalEra.exodus,
      nameKo: '출애굽',
      periodKo: 'BC 1446~1406',
      bookKeys: ['exodus', 'leviticus', 'numbers', 'deuteronomy'],
      shortDesc: '애굽 탈출과 광야 40년',
      accentColor: Color(0xFFE67E22),
    ),
    EraInfo(
      era: BiblicalEra.judges,
      nameKo: '정복-사사기',
      periodKo: 'BC 1400~1050',
      bookKeys: ['joshua', 'judges', 'ruth'],
      shortDesc: '12지파가 가나안에 정착한 시대',
      accentColor: Color(0xFF27AE60),
      implemented: true,
    ),
    EraInfo(
      era: BiblicalEra.unitedKingdom,
      nameKo: '통일왕국',
      periodKo: 'BC 1050~930',
      bookKeys: [
        '1samuel', '2samuel', '1kings',
        '1chronicles', '2chronicles',
        'psalms', 'proverbs', 'ecclesiastes', 'songofsolomon',
      ],
      shortDesc: '사울·다윗·솔로몬',
      accentColor: Color(0xFF8E44AD),
    ),
    EraInfo(
      era: BiblicalEra.dividedKingdom,
      nameKo: '분열왕국',
      periodKo: 'BC 930~586',
      bookKeys: [
        '2kings', 'isaiah', 'jeremiah', 'lamentations',
        'hosea', 'joel', 'amos', 'obadiah', 'jonah',
        'micah', 'nahum', 'habakkuk', 'zephaniah',
      ],
      shortDesc: '북이스라엘·남유다 분열',
      accentColor: Color(0xFFC0392B),
    ),
    EraInfo(
      era: BiblicalEra.exile,
      nameKo: '포로귀환',
      periodKo: 'BC 586~430',
      bookKeys: [
        'ezra', 'nehemiah', 'esther', 'daniel',
        'ezekiel', 'haggai', 'zechariah', 'malachi',
      ],
      shortDesc: '바벨론 포로와 귀환',
      accentColor: Color(0xFF2C3E50),
    ),
    EraInfo(
      era: BiblicalEra.intertestamental,
      nameKo: '신구약중간기',
      periodKo: 'BC 430~AD 1',
      bookKeys: [],
      shortDesc: '헬라와 로마의 지배',
      accentColor: Color(0xFF7F8C8D),
    ),
    EraInfo(
      era: BiblicalEra.jesus,
      nameKo: '예수시대',
      periodKo: 'AD 1~33',
      bookKeys: ['matthew', 'mark', 'luke', 'john'],
      shortDesc: '복음서의 무대',
      accentColor: Color(0xFF2980B9),
    ),
    EraInfo(
      era: BiblicalEra.apostles,
      nameKo: '사도시대',
      periodKo: 'AD 33~100',
      bookKeys: [
        'acts', 'romans', '1corinthians', '2corinthians',
        'galatians', 'ephesians', 'philippians', 'colossians',
        '1thessalonians', '2thessalonians',
        '1timothy', '2timothy', 'titus', 'philemon',
        'hebrews', 'james', '1peter', '2peter',
        '1john', '2john', '3john', 'jude', 'revelation',
      ],
      shortDesc: '복음이 땅끝까지',
      accentColor: Color(0xFF16A085),
    ),
  ];

  static EraInfo byEra(BiblicalEra e) =>
      all.firstWhere((x) => x.era == e);

  /// bookKey로 시대 추정. 여러 시대가 같은 책을 포함하면 첫 매칭.
  /// (예: 1kings는 통일·분열 둘 다 관련 — 통일왕국 우선)
  static BiblicalEra? matchBookKey(String bookKey) {
    for (final info in all) {
      if (info.bookKeys.contains(bookKey)) return info.era;
    }
    return null;
  }
}
