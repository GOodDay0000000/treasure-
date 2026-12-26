// lib/services/commentary_service.dart
//
// 장별 주석 JSON을 lazy-load + 메모리 캐시.
// 에셋: assets/data/commentary/{bookKey}/{chapter}.json
// 빌드 스크립트: tools/build_commentary.py (교부 주석, 19세기 공개 도메인 영역본만)

import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/verse_ref.dart';
import 'verse_numbering.dart';

class ChapterCommentary {
  final String book;
  final int chapter;
  final String source;
  // key: 절 번호 문자열 (예: "1") 또는 범위 ("1-5") → 영문 원본
  final Map<String, String> verses;
  // 동일 key → 한글 번역 (있는 entry만)
  final Map<String, String> koreanVerses;
  // 동일 key → "교부 이름|작품 제목" (출처 표시용)
  final Map<String, String> attributions;
  // 동일 key → 편집 주 (사실 오류·정통 교회와 다른 견해 안내)
  final Map<String, String> notes;
  // 이 번역본에서 글이 빈 절 (합쳐진 절·없는 절) — 주석 표시를 달지 않는다
  final Set<int> blankVerses;

  const ChapterCommentary({
    required this.book,
    required this.chapter,
    required this.source,
    required this.verses,
    this.koreanVerses = const {},
    this.attributions = const {},
    this.notes = const {},
    this.blankVerses = const {},
  });

  /// 주석 자료의 절 번호는 영어 원전(KJV) 것이다. [version]의 절 번호로 바꾼 사본을 준다
  /// (verse_numbering.dart에 읽어서 확인해 둔 자리만).
  ///  - 번호가 다른 절: 고후 13장 '14' → 개역한글 '13'
  ///  - 앞 절에 합쳐진 절: 사 7장 '9' → '8-9' (말씀은 8절에 있고 9절은 빈 절)
  ///  - 그 번역본 본문에 없는 절만 다루는 항목(행 28:29 등)은 뺀다 — 읽는 이가 볼 수 없는 말씀이라
  ///    엉뚱한 절에 붙어 보이게 됨. 범위 항목('25-26')은 그대로 둔다.
  ///  - 옮긴 번호가 다른 항목과 겹치면 옮긴 쪽을 뺀다 (잘못 붙이느니 안 보임. 지금 자료엔 없음 — test/review3_refs_test.dart)
  ChapterCommentary forVersion(String version, String bookKey) {
    if (!VerseNumbering.hasTable(version, bookKey, chapter)) return this;
    VerseSpan? at(int v) =>
        VerseNumbering.fromKjv(version, bookKey, chapter, v);
    // 옛 key → 새 key (null = 뺌)
    String? mapKey(String k) {
      final dash = k.indexOf('-');
      final lo = int.tryParse(dash < 0 ? k : k.substring(0, dash));
      final hi = dash < 0 ? lo : int.tryParse(k.substring(dash + 1));
      if (lo == null || hi == null) return k;
      final a = at(lo), b = at(hi);
      if (dash < 0) {
        if (a == null) return null;
        return a.lo == a.hi ? '${a.lo}' : '${a.lo}-${a.hi}';
      }
      if (a == null || b == null) return k; // 범위의 끝이 없는 절 → 그대로
      return a.lo == b.hi ? '${a.lo}' : '${a.lo}-${b.hi}';
    }

    final keys = {
      ...verses.keys, ...koreanVerses.keys, ...attributions.keys, ...notes.keys,
    };
    final moved = <String, String?>{for (final k in keys) k: mapKey(k)};
    final stay = {
      for (final e in moved.entries)
        if (e.value == e.key) e.key,
    };
    final count = <String, int>{};
    for (final e in moved.entries) {
      final n = e.value;
      if (n != null && n != e.key) count[n] = (count[n] ?? 0) + 1;
    }
    String? finalKey(String k) {
      final n = moved[k];
      if (n == null || n == k) return n;
      if (stay.contains(n) || (count[n] ?? 0) > 1) return null; // 겹침
      return n;
    }

    Map<String, String> remap(Map<String, String> m) => {
          for (final e in m.entries)
            if (finalKey(e.key) != null) finalKey(e.key)!: e.value,
        };
    return ChapterCommentary(
      book: book,
      chapter: chapter,
      source: source,
      verses: remap(verses),
      koreanVerses: remap(koreanVerses),
      attributions: remap(attributions),
      notes: remap(notes),
      blankVerses: VerseNumbering.blankVerses(version, bookKey, chapter),
    );
  }

  factory ChapterCommentary.fromJson(Map<String, dynamic> m) =>
      ChapterCommentary(
        book: m['book'] as String,
        chapter: m['chapter'] as int,
        source: m['source'] as String? ?? '',
        verses: {
          for (final e in (m['verses'] as Map<String, dynamic>).entries)
            e.key: e.value as String,
        },
        koreanVerses: {
          if (m['korean_verses'] != null)
            for (final e in (m['korean_verses'] as Map<String, dynamic>).entries)
              e.key: e.value as String,
        },
        attributions: {
          if (m['attributions'] != null)
            for (final e in (m['attributions'] as Map<String, dynamic>).entries)
              e.key: e.value as String,
        },
        notes: {
          if (m['notes'] != null)
            for (final e in (m['notes'] as Map<String, dynamic>).entries)
              e.key: e.value as String,
        },
      );

  bool get hasKorean => koreanVerses.isNotEmpty;

  /// key("3" 또는 "3-5")가 [verse]를 덮는지.
  static bool keyCovers(String key, int verse) {
    final dash = key.indexOf('-');
    if (dash < 0) return int.tryParse(key) == verse;
    final lo = int.tryParse(key.substring(0, dash));
    final hi = int.tryParse(key.substring(dash + 1));
    return lo != null && hi != null && verse >= lo && verse <= hi;
  }

  /// 주석이 붙은 절 번호 전체 (범위 키는 펼쳐서).
  Set<int> coveredVerses() {
    final out = <int>{};
    for (final k in {...verses.keys, ...koreanVerses.keys}) {
      final dash = k.indexOf('-');
      final lo = int.tryParse(dash < 0 ? k : k.substring(0, dash));
      final hi = dash < 0 ? lo : int.tryParse(k.substring(dash + 1));
      if (lo == null || hi == null) continue;
      for (var v = lo; v <= hi; v++) {
        if (!blankVerses.contains(v)) out.add(v);
      }
    }
    return out;
  }

  /// 주석 항목 수 (한 key = 한 항목).
  int get entryCount => {...verses.keys, ...koreanVerses.keys}.length;

  /// 한글 우선, 없으면 영문. 단일 절 + 범위 키 모두 검색.
  String? textForVerse(int verse) => _pickBestForVerse(verse, prefer: true);

  /// 영문만.
  String? englishForVerse(int verse) =>
      _pickBestForVerse(verse, prefer: false);

  String? _pickBestForVerse(int verse, {required bool prefer}) {
    String? fromMap(Map<String, String> m) {
      if (m.containsKey('$verse')) return m['$verse'];
      for (final e in m.entries) {
        final dash = e.key.indexOf('-');
        if (dash < 0) continue;
        final lo = int.tryParse(e.key.substring(0, dash));
        final hi = int.tryParse(e.key.substring(dash + 1));
        if (lo != null && hi != null && verse >= lo && verse <= hi) {
          return e.value;
        }
      }
      return null;
    }
    if (prefer) return fromMap(koreanVerses) ?? fromMap(verses);
    return fromMap(verses);
  }

  /// 정렬된 (라벨, 한글_or_영문) 리스트 — UI 표시용. 한글이 있는 키는 한글, 없으면 영문.
  List<MapEntry<String, String>> sortedEntries() {
    int startOf(String k) {
      final dash = k.indexOf('-');
      return int.tryParse(dash < 0 ? k : k.substring(0, dash)) ?? 0;
    }
    final merged = <String, String>{
      ...verses,
      ...koreanVerses, // 한글이 있으면 덮어쓰기
    };
    final list = merged.entries.toList()
      ..sort((a, b) => startOf(a.key).compareTo(startOf(b.key)));
    return list;
  }

  /// 특정 key가 한글 번역이 있는지.
  bool isKorean(String key) => koreanVerses.containsKey(key);
}

class CommentaryService {
  static final CommentaryService _i = CommentaryService._();
  factory CommentaryService() => _i;
  CommentaryService._();

  final Map<String, ChapterCommentary?> _cache = {};
  Future<Map<String, Set<int>>>? _index;

  /// 주석이 있는 장 목록 (assets/data/commentary/index.json, tools/build_commentary_index.py).
  Future<Map<String, Set<int>>> loadIndex() => _index ??= _readIndex();

  Future<Map<String, Set<int>>> _readIndex() async {
    try {
      final raw = await rootBundle.loadString('assets/data/commentary/index.json');
      final obj = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final e in obj.entries)
          e.key: {for (final c in e.value as List) c as int},
      };
    } catch (_) {
      return <String, Set<int>>{};
    }
  }

  String _cacheKey(String bookKey, int chapter) => '$bookKey:$chapter';

  /// 지금 읽는 번역본 (본문 화면이 'last_version'에 적어 둔다).
  Future<String> _readingVersion() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return resolveVersion(prefs.getString('last_version'));
    } catch (_) {
      return kDefaultVersion;
    }
  }

  /// 장 전체 주석 로드. 없으면 null.
  /// 절 번호는 [version](없으면 지금 읽는 번역본)의 것으로 맞춰서 준다 — ChapterCommentary.forVersion.
  Future<ChapterCommentary?> getChapter(String bookKey, int chapter,
      {String? version}) async {
    // 번호가 다른 장은 몇 안 된다 — 그런 장에서만 번역본을 따진다
    if (VerseNumbering.chapterDiffers(bookKey, chapter)) {
      final v = version ?? await _readingVersion();
      if (VerseNumbering.hasTable(v, bookKey, chapter)) {
        final key = '$v:${_cacheKey(bookKey, chapter)}';
        if (_cache.containsKey(key)) return _cache[key];
        final raw = await _loadRaw(bookKey, chapter);
        return _cache[key] = raw?.forVersion(v, bookKey);
      }
    }
    return _loadRaw(bookKey, chapter);
  }

  /// 자료 그대로 (KJV 절 번호).
  Future<ChapterCommentary?> _loadRaw(String bookKey, int chapter) async {
    final key = _cacheKey(bookKey, chapter);
    if (_cache.containsKey(key)) return _cache[key];
    try {
      final path = 'assets/data/commentary/$bookKey/$chapter.json';
      final raw = await rootBundle.loadString(path);
      final obj = jsonDecode(raw) as Map<String, dynamic>;
      final parsed = ChapterCommentary.fromJson(obj);
      _cache[key] = parsed;
      return parsed;
    } catch (_) {
      _cache[key] = null;
      return null;
    }
  }

  /// 특정 구절 주석만 (해당 장이 없으면 null).
  Future<String?> getVerse(String bookKey, int chapter, int verse) async {
    final ch = await getChapter(bookKey, chapter);
    return ch?.textForVerse(verse);
  }
}
