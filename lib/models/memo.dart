// lib/models/memo.dart

import 'dart:convert';
import 'dart:ui';
import 'verse_ref.dart';

// ─────────────────────────────────────────
// DrawStroke
// ─────────────────────────────────────────
class DrawStroke {
  final List<Offset> points;
  final int colorValue;
  final double width;

  Color get color => Color(colorValue);

  /// 화면 밝기에 맞춘 잉크 색. 다크 모드에서 쓴 밝은 잉크가 라이트 모드 종이에서
  /// 사라지지 않도록(반대도 마찬가지) 짝이 되는 색으로 바꿔 그린다. 저장값은 그대로.
  Color colorFor(bool isDark) => inkFor(color, isDark);

  DrawStroke({
    required this.points,
    required this.colorValue,
    required this.width,
  });

  Map<String, dynamic> toJson() => {
        'points': points.map((o) => {'dx': o.dx, 'dy': o.dy}).toList(),
        'colorValue': colorValue,
        'width': width,
      };

  factory DrawStroke.fromJson(Map<String, dynamic> json) => DrawStroke(
        points: (json['points'] as List)
            .map((p) => Offset(
                  (p['dx'] as num).toDouble(),
                  (p['dy'] as num).toDouble(),
                ))
            .toList(),
        colorValue: (json['colorValue'] as num).toInt(),
        width: (json['width'] as num).toDouble(),
      );
}

/// 여백 노트 잉크 짝 (라이트 ↔ 다크).
const List<(int, int)> kInkPairs = [
  (0xFF2B2B2B, 0xFFE8E3D8), // 먹
  (0xFFB03A2E, 0xFFE57B6F), // 빨강
  (0xFF1B4F72, 0xFF8FB8D8), // 파랑
  (0xFFB8902F, 0xFFC9A84C), // 금
];

/// 저장된 잉크를 지금 화면(라이트/다크)에서 잘 보이는 짝 색으로.
/// 말씀메모 편집기의 첫 펜(라이트에선 검정, 다크에선 흰색)도 서로 짝이다 —
/// 검은 바탕에 검은 글씨, 흰 바탕에 흰 글씨가 되지 않게.
/// 짝이 없는 색(편집기의 빨강·초록 등)은 그대로 둔다.
Color inkFor(Color c, bool isDark) {
  final v = c.toARGB32();
  for (final (light, dark) in kInkPairs) {
    if (v == light || v == dark) return Color(isDark ? dark : light);
  }
  if (v == 0xFF000000 || v == 0xFFFFFFFF) {
    return Color(isDark ? 0xFFFFFFFF : 0xFF000000);
  }
  return c;
}


// ─────────────────────────────────────────
// MemoBlock
// ─────────────────────────────────────────
enum MemoBlockType { text, verse, drawing }

class MemoBlock {
  final String id;
  final MemoBlockType type;
  String textContent;
  VerseRef? verseRef;
  List<DrawStroke> strokes;

  MemoBlock({
    required this.id,
    required this.type,
    this.textContent = '',
    this.verseRef,
    List<DrawStroke>? strokes,
  }) : strokes = strokes ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'textContent': textContent,
        'verseRef': verseRef?.toJson(),
        'strokes': strokes.map((s) => s.toJson()).toList(),
      };

  factory MemoBlock.fromJson(Map<String, dynamic> json) {
    final typeStr = json['type'] as String? ?? 'text';
    final type = MemoBlockType.values.firstWhere(
      (t) => t.name == typeStr,
      orElse: () => MemoBlockType.text,
    );
    return MemoBlock(
      id: json['id'] as String,
      type: type,
      textContent: json['textContent'] as String? ?? '',
      verseRef: json['verseRef'] != null
          ? VerseRef.fromJson(json['verseRef'] as Map<String, dynamic>)
          : null,
      strokes: (json['strokes'] as List? ?? [])
          .map((s) => DrawStroke.fromJson(s as Map<String, dynamic>))
          .toList(),
    );
  }
}

// ─────────────────────────────────────────
// Memo
// ─────────────────────────────────────────
class Memo {
  final String id;
  String title;
  List<MemoBlock> blocks;

  // QuillEditor delta JSON (rich text)
  // null이면 blocks의 plain text 사용
  String? quillDelta;

  final DateTime createdAt;
  DateTime updatedAt;

  Memo({
    required this.id,
    required this.title,
    required this.blocks,
    this.quillDelta,
    required this.createdAt,
    required this.updatedAt,
  });

  // ── 하위 호환 접근자
  String get content => blocks
      .where((b) =>
          b.type == MemoBlockType.text &&
          !b.textContent.startsWith('__IMAGE__:') &&
          !b.textContent.startsWith('__QUILL__:'))
      .map((b) => b.textContent)
      .join('\n')
      .trim();

  List<MemoBlock> get verses =>
      blocks.where((b) => b.type == MemoBlockType.verse).toList();

  // ── Quill delta에서 plain text 추출 (미리보기용)
  static String extractPlainText(String quillDeltaJson) {
    try {
      final ops = jsonDecode(quillDeltaJson) as List;
      return ops
          .where((op) => op is Map && op['insert'] is String)
          .map((op) => op['insert'] as String)
          .join('')
          .replaceAll('\n', ' ')
          .trim();
    } catch (_) {
      return '';
    }
  }

  // ── 목록 미리보기
  String get previewTitle {
    if (title.isNotEmpty) return title;
    // quill delta에서 추출
    if (quillDelta != null && quillDelta!.isNotEmpty) {
      final text = extractPlainText(quillDelta!);
      if (text.isNotEmpty) {
        return text.split('\n').first.trim();
      }
    }
    // plain text blocks
    final firstText = blocks
        .where((b) =>
            b.type == MemoBlockType.text &&
            b.textContent.isNotEmpty &&
            !b.textContent.startsWith('__'))
        .map((b) => b.textContent.trim().split('\n').first)
        .firstOrNull;
    if (firstText != null) return firstText;
    final firstVerse = verses.firstOrNull;
    if (firstVerse != null) return firstVerse.verseRef?.label ?? '새 메모';
    return '새 메모';
  }

  String get previewContent {
    if (quillDelta != null && quillDelta!.isNotEmpty) {
      final text = extractPlainText(quillDelta!);
      if (text.isNotEmpty) {
        return text.length > 60 ? '${text.substring(0, 60)}...' : text;
      }
    }
    final textContent = content;
    if (textContent.isNotEmpty) {
      return textContent.length > 60
          ? '${textContent.substring(0, 60)}...'
          : textContent;
    }
    final hasImage = blocks.any((b) =>
        b.type == MemoBlockType.text &&
        b.textContent.startsWith('__IMAGE__:'));
    if (hasImage) return '📷 사진';
    final verseLabels = verses
        .map((b) => b.verseRef?.label ?? '')
        .where((s) => s.isNotEmpty)
        .join(' · ');
    if (verseLabels.isNotEmpty) return verseLabels;
    return '내용 없음';
  }

  /// 목록에서 찾을 때 보는 글 — 제목 + 적은 글 전체 + 달린 절마다 표시와 본문, 모두 소문자로.
  /// (미리보기는 60자에서 끊기고 첫 절만 보여서 찾기에 쓰면 뒤쪽 글·둘째 절을 놓친다)
  String get searchText {
    final delta = quillDelta;
    return [
      title,
      if (delta != null && delta.isNotEmpty) extractPlainText(delta),
      content,
      for (final b in verses)
        if (b.verseRef != null) ...[b.verseRef!.label, b.verseRef!.verseText],
    ].join(' ').toLowerCase();
  }

  // 첫 구절 + 나머지 개수 (예: '창세기 1:2 외 2절')
  String get versesLabel {
    final refs = verses.map((b) => b.verseRef).whereType<VerseRef>().toList();
    if (refs.isEmpty) return verses.isEmpty ? '' : '구절 ${verses.length}개';
    final first = refs.first.label;
    return refs.length == 1 ? first : '$first 외 ${refs.length - 1}절';
  }

  // ── 직렬화
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'blocks': blocks.map((b) => b.toJson()).toList(),
        'quillDelta': quillDelta,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Memo.fromJson(Map<String, dynamic> json) {
    // 구버전 호환
    if (json.containsKey('content') && !json.containsKey('blocks')) {
      return _fromLegacyJson(json);
    }
    return Memo(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      blocks: (json['blocks'] as List? ?? [])
          .map((b) => MemoBlock.fromJson(b as Map<String, dynamic>))
          .toList(),
      quillDelta: json['quillDelta'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }

  static Memo _fromLegacyJson(Map<String, dynamic> json) {
    final blocks = <MemoBlock>[];
    final content = json['content'] as String? ?? '';
    if (content.isNotEmpty) {
      blocks.add(MemoBlock(
        id: 'legacy-text',
        type: MemoBlockType.text,
        textContent: content,
      ));
    }
    return Memo(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      blocks: blocks,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }

  Memo copyWith({
    String? title,
    List<MemoBlock>? blocks,
    String? quillDelta,
    DateTime? updatedAt,
  }) =>
      Memo(
        id: id,
        title: title ?? this.title,
        blocks: blocks ?? this.blocks,
        quillDelta: quillDelta ?? this.quillDelta,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}
