// lib/models/highlight.dart

import 'package:flutter/material.dart';
import 'verse_ref.dart';

/// 형광펜 색상 정의
class HighlightColor {
  final String key;       // 저장 키 ('yellow', 'green' 등)
  final Color color;      // 배경색
  final Color textColor;  // 글자색 (가독성용)
  final String label;     // 묵상 의미 (말씀메모에서 고르는 이름)

  const HighlightColor({
    required this.key,
    required this.color,
    required this.textColor,
    required this.label,
  });

  // 양피지 톤 팔레트: 기존 대비 채도 ~12% 낮춰 본문 배경과 조화.
  // 저장된 하이라이트는 key로 매핑되므로 값만 변경해도 자동 재렌더.
  static const List<HighlightColor> values = [
    HighlightColor(
      key: 'yellow',
      color: Color(0xFFF0D45A), // 금빛 노랑
      textColor: Color(0xFF1A1A1A),
      label: '핵심',
    ),
    HighlightColor(
      key: 'green',
      color: Color(0xFFA8D89F), // 이끼 연두
      textColor: Color(0xFF1A1A1A),
      label: '적용',
    ),
    HighlightColor(
      key: 'blue',
      color: Color(0xFF9EC5D9), // 차분한 하늘
      textColor: Color(0xFF1A1A1A),
      label: '질문',
    ),
    HighlightColor(
      key: 'pink',
      color: Color(0xFFE8A8B0), // 빛바랜 분홍
      textColor: Color(0xFF1A1A1A),
      label: '감동',
    ),
    HighlightColor(
      key: 'orange',
      color: Color(0xFFE8B878), // 황토 주황
      textColor: Color(0xFF1A1A1A),
      label: '기도',
    ),
  ];

  /// key로 HighlightColor 찾기
  static HighlightColor fromKey(String key) {
    return values.firstWhere(
      (c) => c.key == key,
      orElse: () => values.first,
    );
  }
}

/// 형광펜 데이터 모델
class Highlight {
  final String id;
  final VerseRef verseRef;
  final String colorKey;   // 'yellow', 'green', 'blue', 'pink', 'orange'
  final DateTime createdAt;
  DateTime updatedAt;

  Highlight({
    required this.id,
    required this.verseRef,
    required this.colorKey,
    required this.createdAt,
    required this.updatedAt,
  });

  HighlightColor get highlightColor => HighlightColor.fromKey(colorKey);

  Map<String, dynamic> toJson() => {
        'id': id,
        'verseRef': verseRef.toJson(),
        'colorKey': colorKey,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Highlight.fromJson(Map<String, dynamic> json) => Highlight(
        id: json['id'] as String,
        verseRef:
            VerseRef.fromJson(json['verseRef'] as Map<String, dynamic>),
        colorKey: json['colorKey'] as String? ?? 'yellow',
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );
}
