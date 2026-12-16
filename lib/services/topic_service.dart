// 주제별 탐구 · 성경 통계 데이터 (tools/topics, tools/stats에서 만든다)
import 'dart:convert';
import 'package:flutter/services.dart';

class TopicWord {
  final String code, lemma, korean, desc; // code = H160 / G26
  final bool inDict;
  const TopicWord(this.code, this.lemma, this.korean, this.desc, this.inDict);
  bool get isHebrew => code.startsWith('H');
}

class TopicSection {
  final String title, text;
  final List<String> refs; // 'book:ch:v'
  const TopicSection(this.title, this.text, this.refs);
}

class Topic {
  final String id, title, define, intro, views;
  final String? stat; // 통계에서 센 낱말
  final List<TopicWord> words;
  final List<TopicSection> flow, groups;
  final List<String> read, related; // read = 'book:ch'
  const Topic({
    required this.id, required this.title, required this.define,
    required this.intro, required this.views, required this.stat,
    required this.words, required this.flow, required this.groups,
    required this.read, required this.related,
  });

  int get verseCount =>
      {for (final s in [...flow, ...groups]) ...s.refs}.length;

  factory Topic.fromJson(Map<String, dynamic> m) {
    List<TopicSection> sections(String k) => [
          for (final s in m[k] as List)
            TopicSection(s['t'] as String, s['text'] as String? ?? '',
                (s['refs'] as List).cast<String>()),
        ];
    return Topic(
      id: m['id'] as String,
      title: m['title'] as String,
      define: m['define'] as String,
      intro: m['intro'] as String,
      views: m['views'] as String? ?? '',
      stat: m['stat'] as String?,
      words: [
        for (final w in m['words'] as List)
          TopicWord(w['n'] as String, w['lemma'] as String, w['kr'] as String,
              w['desc'] as String, w['inDict'] as bool),
      ],
      flow: sections('flow'),
      groups: sections('groups'),
      read: (m['read'] as List).cast<String>(),
      related: (m['related'] as List).cast<String>(),
    );
  }

  static Future<List<Topic>>? _cache;
  static Future<List<Topic>> loadAll() => _cache ??= () async {
        final m = jsonDecode(await rootBundle.loadString('assets/data/topics.json'))
            as Map<String, dynamic>;
        return [for (final t in m.values) Topic.fromJson(t as Map<String, dynamic>)];
      }();
}

typedef RefCount = ({String ref, int n});

class BookSize {
  final String key;
  final int chapters, verses, minutes;
  const BookSize(this.key, this.chapters, this.verses, this.minutes);
}

class WordCount {
  final String word, note;
  final List<int> byBook; // 66권 순서, 그 낱말이 들어 있는 절의 수
  const WordCount(this.word, this.note, this.byBook);
  int get total => byBook.fold(0, (a, b) => a + b);
  int get ot => byBook.take(39).fold(0, (a, b) => a + b);

  /// 많이 나오는 책 순서 (66권 번호, 절 수)
  List<(int, int)> top(int n) {
    final l = [for (final (i, c) in byBook.indexed) if (c > 0) (i, c)]
      ..sort((a, b) => b.$2 != a.$2 ? b.$2 - a.$2 : a.$1 - b.$1);
    return l.take(n).toList();
  }
}

class BibleStats {
  final List<BookSize> books;
  final int chapters, verses, minutes, links;
  final List<List<int>> linkGrid; // [구약|신약에서][구약|신약으로]
  final List<RefCount> longChapters, shortChapters, longVerses, shortVerses, linked;
  final List<WordCount> words;
  final String middle;
  const BibleStats._(this.books, this.chapters, this.verses, this.minutes, this.links,
      this.linkGrid, this.longChapters, this.shortChapters, this.longVerses,
      this.shortVerses, this.linked, this.words, this.middle);

  WordCount? word(String? w) =>
      w == null ? null : words.where((x) => x.word == w).firstOrNull;

  static Future<BibleStats>? _cache;
  static Future<BibleStats> load() => _cache ??= () async {
        final m = jsonDecode(await rootBundle.loadString('assets/data/bible_stats.json'))
            as Map<String, dynamic>;
        List<RefCount> refs(String k) => [
              for (final x in m[k] as List) (ref: x['ref'] as String, n: x['n'] as int),
            ];
        final t = m['total'] as Map<String, dynamic>;
        final l = m['links'] as Map<String, dynamic>;
        return BibleStats._(
          [
            for (final b in m['books'] as List)
              BookSize(b['k'] as String, b['c'] as int, b['v'] as int, b['m'] as int),
          ],
          t['chapters'] as int, t['verses'] as int, t['minutes'] as int, l['total'] as int,
          [for (final r in l['grid'] as List) (r as List).cast<int>()],
          refs('longChapters'), refs('shortChapters'), refs('longVerses'),
          refs('shortVerses'), refs('linked'),
          [
            for (final w in m['words'] as List)
              WordCount(w['w'] as String, w['note'] as String? ?? '',
                  (w['n'] as List).cast<int>()),
          ],
          m['middle'] as String,
        );
      }();
}

/// 31070 → '31,070'
String comma(int n) =>
    '$n'.replaceAllMapped(RegExp(r'(?<=\d)(?=(\d{3})+$)'), (_) => ',');

/// 받침에 맞는 '이/가'
String iGa(String w) => (w.codeUnitAt(w.length - 1) - 0xAC00) % 28 == 0 ? '가' : '이';
