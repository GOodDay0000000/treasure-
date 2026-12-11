// lib/services/hymn_service.dart
//
// 성경 구절에 바탕을 둔 찬송가 (assets/data/hymns.json).
// 저작권 때문에 한글 가사·악보·녹음은 넣지 않는다 — 장 번호, 제목, 근거 구절,
// 그리고 1929년 이전 영어 원곡(공개 도메인)의 첫 절만. 듣기는 유튜브 검색 링크로.

import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;

class HymnRef {
  final String book;
  final int chapter, v1, v2;
  const HymnRef(this.book, this.chapter, this.v1, this.v2);

  bool covers(int verse) => verse >= v1 && verse <= v2;
}

class Hymn {
  final int number;          // 새찬송가 장 번호
  final String title;        // 한글 제목
  final String? enTitle, author, enLyrics;
  final int? year;
  final List<HymnRef> refs;

  const Hymn({
    required this.number,
    required this.title,
    required this.refs,
    this.enTitle,
    this.author,
    this.year,
    this.enLyrics,
  });

  factory Hymn.fromJson(Map<String, dynamic> j) => Hymn(
        number: j['n'] as int,
        title: j['ko'] as String,
        enTitle: j['en'] as String?,
        author: j['author'] as String?,
        year: j['year'] as int?,
        enLyrics: j['en_lyrics'] as String?,
        refs: [
          for (final r in (j['refs'] as List? ?? const []))
            HymnRef(
              r['book'] as String,
              r['ch'] as int,
              r['v1'] as int,
              (r['v2'] ?? r['v1']) as int,
            ),
        ],
      );

  /// 유튜브에서 이 곡 찾기 (녹음은 앱에 넣지 않고 바깥에서 듣는다).
  Uri get listenUri => Uri.https('www.youtube.com', '/results',
      {'search_query': '새찬송가 $number장 $title'});
}

/// 한 장에 이어진 찬송 하나 — 이 장에서 근거가 되는 절 범위와 함께.
class ChapterHymn {
  final Hymn hymn;
  final HymnRef ref;
  const ChapterHymn(this.hymn, this.ref);
}

class HymnService {
  static final HymnService _instance = HymnService._();
  factory HymnService() => _instance;
  HymnService._();

  List<Hymn>? _all;
  // 'book:chapter' → 그 장의 찬송
  Map<String, List<ChapterHymn>>? _byChapter;

  Future<List<Hymn>> all() async {
    if (_all != null) return _all!;
    try {
      final raw = await rootBundle.loadString('assets/data/hymns.json');
      load(raw);
    } catch (_) {
      load('[]');
    }
    return _all!;
  }

  // 찬송 번호 → 앱 안에서 틀 유튜브 영상 id (assets/data/hymn_videos.json, tools/hymns/)
  Map<int, String>? _videos;

  /// 앱 안 유튜브 플레이어로 틀 영상 id. 없으면 null → 유튜브 검색으로 연다.
  Future<String?> videoFor(int number) async {
    if (_videos == null) {
      try {
        final raw = await rootBundle.loadString('assets/data/hymn_videos.json');
        loadVideos(raw);
      } catch (_) {
        _videos = {};
      }
    }
    return _videos![number];
  }

  void loadVideos(String raw) {
    final m = jsonDecode(raw) as Map<String, dynamic>;
    _videos = {
      for (final e in m.entries)
        if (e.value is String && (e.value as String).isNotEmpty) int.parse(e.key): e.value as String,
    };
  }

  /// 테스트에서도 쓰려고 문자열로 받는다.
  void load(String raw) {
    final list = (jsonDecode(raw) as List)
        .map((e) => Hymn.fromJson(e as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.number.compareTo(b.number));
    final idx = <String, List<ChapterHymn>>{};
    for (final h in list) {
      for (final r in h.refs) {
        idx.putIfAbsent('${r.book}:${r.chapter}', () => []).add(ChapterHymn(h, r));
      }
    }
    for (final l in idx.values) {
      l.sort((a, b) => a.ref.v1 != b.ref.v1
          ? a.ref.v1.compareTo(b.ref.v1)
          : a.hymn.number.compareTo(b.hymn.number));
    }
    _all = list;
    _byChapter = idx;
  }

  Future<List<ChapterHymn>> forChapter(String bookKey, int chapter) async {
    await all();
    return _byChapter!['$bookKey:$chapter'] ?? const [];
  }

  /// 이 책에서 찬송이 이어진 장들 (빈 장에서 가까운 장으로 안내할 때).
  Future<List<int>> chaptersOf(String bookKey) async {
    await all();
    final p = '$bookKey:';
    return [
      for (final k in _byChapter!.keys)
        if (k.startsWith(p)) int.parse(k.substring(p.length)),
    ]..sort();
  }

  /// 절 옆 음표 표시: 근거 범위의 첫 절에만 (범위 전체에 찍으면 본문이 어지러워서).
  static Set<int> markVerses(List<ChapterHymn> list) =>
      {for (final c in list) c.ref.v1};
}
