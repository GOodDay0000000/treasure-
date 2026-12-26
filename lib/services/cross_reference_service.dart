// lib/services/cross_reference_service.dart
//
// 구절 교차참조 서비스.
// 에셋: assets/data/cross_references.json
//   OpenBible.info 교차참조 (CC BY 4.0) → tools/build_cross_ref.py로 변환
// 포맷: {"genesis:1:1": ["exodus:20:11", ...], ...}

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'verse_numbering.dart';

/// compute()에서 호출되므로 top-level.
Map<String, List<String>> _parseIndex(String raw) {
  final obj = jsonDecode(raw) as Map<String, dynamic>;
  return {
    for (final e in obj.entries) e.key: (e.value as List).cast<String>(),
  };
}

class CrossRef {
  final String bookKey;
  final int chapter;
  final int verse;

  /// 범위의 끝 절 (한 절이면 verse와 같다). 번역본에 따라 KJV 한 절이 두 절에 걸칠 때.
  final int verseEnd;

  const CrossRef({
    required this.bookKey,
    required this.chapter,
    required this.verse,
    int? verseEnd,
  }) : verseEnd = verseEnd ?? verse;

  /// "matthew:1:1" → CrossRef
  static CrossRef? parse(String raw) {
    final parts = raw.split(':');
    if (parts.length != 3) return null;
    final c = int.tryParse(parts[1]);
    final v = int.tryParse(parts[2]);
    if (c == null || v == null) return null;
    return CrossRef(bookKey: parts[0], chapter: c, verse: v);
  }

  String get key => '$bookKey:$chapter:$verse';
  String get label => '$bookKey $chapter:$verse';

  /// '13' 또는 '14–15'
  String get verseLabel => verse == verseEnd ? '$verse' : '$verse–$verseEnd';
}

/// 화면에 보일 참조 한 장: 참조 + 그 번역본의 본문.
class CrossRefCard {
  final CrossRef ref;

  /// 저장된 본문 그대로. 장을 불러오지 못했으면 null ([failed]가 true).
  final String? text;
  final bool failed;

  const CrossRefCard(this.ref, this.text, {this.failed = false});
}

class CrossReferenceService {
  static final CrossReferenceService _i = CrossReferenceService._();
  factory CrossReferenceService() => _i;
  CrossReferenceService._();

  Map<String, List<String>>? _index;
  bool _loading = false;

  /// 앱 시작 시 fire-and-forget으로 호출 가능 (main isolate 백그라운드 로드).
  /// 이미 로드됐거나 로드 중이면 즉시 반환.
  Future<void> preload() => _ensureLoaded();

  Future<void> _ensureLoaded() async {
    if (_index != null) return;
    // 동시 호출 시 한 번만 로드
    while (_loading) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    if (_index != null) return;
    _loading = true;
    try {
      final raw = await rootBundle.loadString('assets/data/cross_references.json');
      // 5MB 넘는 JSON 해석은 isolate에서 — 앱 시작 직후 화면 멈춤(ANR) 방지
      _index = await compute(_parseIndex, raw);
    } catch (_) {
      _index = {};
    } finally {
      _loading = false;
    }
  }

  /// 특정 구절의 교차참조. 없으면 빈 리스트.
  ///
  /// 자료는 KJV 절 번호다. [version]을 주면 그 번역본의 절 번호로 맞춘다 (verse_numbering.dart):
  /// 고른 절에 든 KJV 절들의 참조를 모으고, 가리키는 절도 그 번역본 번호로 바꾸며,
  /// 그 번역본 본문에 없는 절을 가리키는 참조는 뺀다. [version]이 없으면 자료 그대로.
  Future<List<CrossRef>> getReferences(String bookKey, int chapter, int verse,
      {String? version}) async {
    await _ensureLoaded();
    final sources = version == null
        ? [verse]
        : VerseNumbering.toKjv(version, bookKey, chapter, verse);
    final out = <CrossRef>[];
    final seen = <String>{};
    for (final v in sources) {
      for (final raw in _index?['$bookKey:$chapter:$v'] ?? const <String>[]) {
        var r = CrossRef.parse(raw);
        if (r == null) continue;
        if (version != null) {
          final span =
              VerseNumbering.fromKjv(version, r.bookKey, r.chapter, r.verse);
          if (span == null) continue; // 이 번역본 본문에 없는 절
          r = CrossRef(
              bookKey: r.bookKey,
              chapter: r.chapter,
              verse: span.lo,
              verseEnd: span.hi);
          // 합쳐진 절끼리의 참조는 자기 자신을 가리키게 된다
          if (r.bookKey == bookKey && r.chapter == chapter && span.covers(verse)) {
            continue;
          }
        }
        if (seen.add('${r.key}-${r.verseEnd}')) out.add(r);
      }
    }
    return out;
  }

  /// 참조마다 [version] 본문을 붙여 돌려준다.
  /// 보여 줄 말씀이 없는 참조(빈 절 · 없는 절)는 빈 카드로 두지 않고 뺀다.
  /// 장을 불러오지 못한 참조는 failed로 남긴다 (화면에서 '불러올 수 없어요').
  /// [loadChapter]는 검사용 — 없으면 앱에 든 본문을 읽는다.
  Future<List<CrossRefCard>> getCards(
      String version, String bookKey, int chapter, int verse,
      {Future<List<String>?> Function(String bookKey, int chapter)?
          loadChapter}) async {
    final refs =
        await getReferences(bookKey, chapter, verse, version: version);
    return attachTexts(refs,
        loadChapter ?? (b, c) => _loadChapterText(version, b, c));
  }

  /// [refs]에 본문을 붙인다. [loadChapter]가 null을 주면 그 장은 불러오지 못한 것.
  static Future<List<CrossRefCard>> attachTexts(List<CrossRef> refs,
      Future<List<String>?> Function(String bookKey, int chapter)
          loadChapter) async {
    final chapters = <String, Future<List<String>?>>{};
    Future<List<String>?> chapterOf(CrossRef r) =>
        chapters['${r.bookKey}:${r.chapter}'] ??=
            loadChapter(r.bookKey, r.chapter).catchError((_) => null);
    await Future.wait(refs.map(chapterOf));
    final out = <CrossRefCard>[];
    for (final r in refs) {
      final list = await chapterOf(r);
      if (list == null) {
        out.add(CrossRefCard(r, null, failed: true));
        continue;
      }
      // 범위 안에서 글이 있는 절만 — 저장된 글 그대로, 순서대로
      final parts = <String>[
        for (var v = r.verse; v <= r.verseEnd; v++)
          if (v >= 1 && v <= list.length && !VerseNumbering.isBlankText(list[v - 1]))
            list[v - 1],
      ];
      if (parts.isEmpty) continue; // 보여 줄 말씀이 없음 → 카드를 내지 않는다
      out.add(CrossRefCard(r, parts.join(' ')));
    }
    return out;
  }

  static Future<List<String>?> _loadChapterText(
      String version, String bookKey, int chapter) async {
    try {
      final raw = await rootBundle
          .loadString('assets/bible/$version/$bookKey/$chapter.json');
      return [for (final v in jsonDecode(raw) as List) v.toString()];
    } catch (_) {
      return null;
    }
  }
}
