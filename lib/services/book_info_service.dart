// lib/services/book_info_service.dart
//
// 66권 메타정보 (저자/연대/주제/핵심구절/요약/태그) + 책 머리말(소개·내용 구분·그리스도와 이 책).
// 에셋: assets/data/book_info.json (머리말은 tools/book_intro/ 에서 합침)

import 'dart:convert';
import 'package:flutter/services.dart';

/// 내용 구분 한 칸 — [from]장부터 [to]장까지 '[title]'
class BookSection {
  final int from, to;
  final String title;
  const BookSection(this.from, this.to, this.title);

  String get range => from == to ? '$from장' : '$from–$to장';

  factory BookSection.fromJson(Map<String, dynamic> m) =>
      BookSection(m['from'] as int, m['to'] as int, m['title'] as String);
}

class BookInfo {
  final String key;        // 'genesis' 등
  final String author;
  final String period;
  final String writtenAt;
  final String theme;
  final List<String> keyVerses; // ['1:1', '12:1-3']
  final String summary;
  final int chapters;
  final String testament;  // 'old' | 'new'
  final String region;
  final String originalLang;
  final List<String> tags;
  final String intro;      // 이 책은 — 받는 사람·배경·목적
  final String christ;     // 그리스도와 이 책
  final String authorNote; // 저자·연대에 견해가 갈릴 때 한 줄
  final List<BookSection> outline;

  const BookInfo({
    required this.key,
    required this.author,
    required this.period,
    required this.writtenAt,
    required this.theme,
    required this.keyVerses,
    required this.summary,
    required this.chapters,
    required this.testament,
    required this.region,
    required this.originalLang,
    required this.tags,
    this.intro = '',
    this.christ = '',
    this.authorNote = '',
    this.outline = const [],
  });

  factory BookInfo.fromJson(String key, Map<String, dynamic> m) => BookInfo(
        key: key,
        author: m['author'] as String? ?? '',
        period: m['period'] as String? ?? '',
        writtenAt: m['writtenAt'] as String? ?? '',
        theme: m['theme'] as String? ?? '',
        keyVerses:
            (m['keyVerses'] as List?)?.cast<String>() ?? const <String>[],
        summary: m['summary'] as String? ?? '',
        chapters: m['chapters'] as int? ?? 0,
        testament: m['testament'] as String? ?? '',
        region: m['region'] as String? ?? '',
        originalLang: m['originalLang'] as String? ?? '',
        tags: (m['tags'] as List?)?.cast<String>() ?? const <String>[],
        intro: m['intro'] as String? ?? '',
        christ: m['christ'] as String? ?? '',
        authorNote: m['authorNote'] as String? ?? '',
        outline: [
          for (final o in (m['outline'] as List? ?? const []))
            BookSection.fromJson(o as Map<String, dynamic>),
        ],
      );

  /// [chapter]가 들어 있는 내용 구분
  BookSection? sectionOf(int chapter) {
    for (final s in outline) {
      if (chapter >= s.from && chapter <= s.to) return s;
    }
    return null;
  }
}

class BookInfoService {
  static final BookInfoService _i = BookInfoService._();
  factory BookInfoService() => _i;
  BookInfoService._();

  Map<String, BookInfo>? _cache;

  Future<Map<String, BookInfo>> loadAll() async {
    if (_cache != null) return _cache!;
    final raw = await rootBundle.loadString('assets/data/book_info.json');
    final obj = jsonDecode(raw) as Map<String, dynamic>;
    _cache = {
      for (final e in obj.entries)
        e.key: BookInfo.fromJson(e.key, e.value as Map<String, dynamic>),
    };
    return _cache!;
  }

  Future<BookInfo?> get(String bookKey) async {
    final all = await loadAll();
    return all[bookKey];
  }
}
