// 본문 낱말 찾기 + '요 3:16' 같은 구절 이름 알아듣기
import 'dart:convert';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../pages/book_select_page.dart';

class VerseHit {
  final String bookKey;
  final int chapter, verse;
  final String text;
  const VerseHit(this.bookKey, this.chapter, this.verse, this.text);
  String get ref => '$bookKey:$chapter:$verse';
}

/// 바로 갈 자리. 절이 없으면 장 처음.
class SpokenRef {
  final String bookKey;
  final int chapter;
  final int? verse;
  /// '16-18'처럼 이어진 절을 적었을 때의 끝 절. 한 절이면 null.
  final int? endVerse;
  /// 적은 절 가운데 가장 뒤의 것 ('1,3,5'면 5) — 그 장에 있는 절인지 볼 때 쓴다.
  final int? lastVerse;
  const SpokenRef(this.bookKey, this.chapter, this.verse, {this.endVerse, int? lastVerse})
      : lastVerse = lastVerse ?? endVerse ?? verse;
  /// 여는 자리 (이어진 절이면 첫 절)
  String get ref => verse == null ? '$bookKey:$chapter' : '$bookKey:$chapter:$verse';
}

class VerseSearch {
  // 번역본 하나만 들고 있는다 (한 벌에 글 3만 절)
  static String? _version;
  static Future<Map<String, List<List<String>>>>? _text;

  static Future<Map<String, List<List<String>>>> load(String version) {
    if (_version == version && _text != null) return _text!;
    _version = version;
    return _text = () async {
      final out = <String, List<List<String>>>{};
      for (final b in BookSelectPage.allBooks) {
        final key = b['key'] as String;
        out[key] = await Future.wait([
          for (var ch = 1; ch <= (b['chapters'] as int); ch++) _chapter(version, key, ch),
        ]);
      }
      return out;
    }();
  }

  static Future<List<String>> _chapter(String version, String key, int ch) async {
    try {
      final raw = await rootBundle
          .loadString('assets/bible/$version/$key/$ch.json', cache: false);
      return [for (final v in jsonDecode(raw) as List) v.toString()];
    } catch (_) {
      return const [];
    }
  }

  /// 적은 말 그대로 나오는 절이 먼저, 그다음 낱말이 모두 들어 있는 절. 저마다 성경 순서.
  static Future<List<VerseHit>> search(String version, String query) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final words = q.split(RegExp(r'\s+'));
    final bible = await load(version);
    final exact = <VerseHit>[], loose = <VerseHit>[];
    for (final b in BookSelectPage.allBooks) {
      final key = b['key'] as String;
      final chapters = bible[key]!;
      for (var c = 0; c < chapters.length; c++) {
        for (var v = 0; v < chapters[c].length; v++) {
          final t = chapters[c][v], low = t.toLowerCase();
          if (low.contains(q)) {
            exact.add(VerseHit(key, c + 1, v + 1, t));
          } else if (words.length > 1 && words.every(low.contains)) {
            loose.add(VerseHit(key, c + 1, v + 1, t));
          }
        }
      }
    }
    return [...exact, ...loose];
  }

  /// 장 하나의 절 글 (없는 장이면 빈 목록)
  static Future<List<String>> chapterText(String version, String key, int ch) =>
      _chapter(version, key, ch);

  /// [parse]에 더해, 그 번역본의 그 장에 정말 있는 절인지까지 본다. 없는 절이면 null.
  static Future<SpokenRef?> resolve(String version, String query) async {
    final r = parse(query);
    if (r == null) return null;
    final verses = await _chapter(version, r.bookKey, r.chapter);
    if (verses.isEmpty) return null;
    if (r.verse != null && (r.verse! < 1 || r.lastVerse! > verses.length)) return null;
    return r;
  }

  /// '요 3:16' · '요한복음 3장 16절' · '시편 23' · '롬8' · 'John 3:16' · '창세기'
  /// 이어진 절 '요 3:16-18' · '요 3:16~18' · '시 23:1,2' (첫 절로 간다),
  /// 한 장뿐인 책은 절만 적어도 된다 '유 5' · '몬 10' · '유다서 5절'.
  /// 장이 있는지만 본다 — 절이 그 장에 있는지는 본문을 읽어야 알 수 있어 [resolve]가 본다.
  static SpokenRef? parse(String query) {
    final m = RegExp(r'^((?:[1-3]\s*)?[^\d:]+?)\s*(?:(\d{1,3})\s*(장|편|절)?\s*[:.\s]?\s*(?:(\d{1,3})\s*절?)?'
            r'((?:\s*[-~–,]\s*\d{1,3}\s*절?)*))?$')
        .firstMatch(query.trim().replaceAll('1서', '일서').replaceAll('2서', '이서').replaceAll('3서', '삼서'));
    if (m == null) return null;
    String norm(String s) => s.replaceAll(RegExp(r'\s'), '').toLowerCase();
    final name = norm(m[1]!);
    for (final b in BookSelectPage.allBooks) {
      final key = b['key'] as String;
      final names = {
        norm(b['name'] as String), key,
        norm(BibleBookNames.get(key, AppLanguage.en)),
        norm(BibleBookNames.get(key, AppLocale.current)),
        if (key == 'psalms') 'psalm',
        if (m[2] != null) b['abbr'] as String, // '시'·'수'만 적으면 낱말일 수 있다
        if (m[2] != null && key == 'psalms') ...['시편', 'ps'],
      };
      if (!names.contains(name)) continue;
      final chapters = b['chapters'] as int;
      final tail = [
        for (final t in RegExp(r'([-~–,])\s*(\d{1,3})').allMatches(m[5] ?? ''))
          (t[1] == ',', int.parse(t[2]!)),
      ];
      var ch = int.parse(m[2] ?? '1');
      var verse = m[4] == null ? null : int.parse(m[4]!);
      if (m[3] == '절') {
        // '유다서 5절' — 한 장뿐인 책만. '요 3절'은 어느 장인지 알 수 없다
        if (chapters != 1 || verse != null) return null;
        verse = ch;
        ch = 1;
      } else if (chapters == 1 && verse == null && m[2] != null && (ch > 1 || tail.isNotEmpty)) {
        // 한 장뿐인 책은 흔히 절만 적는다 ('유 5' = 유다서 1:5)
        verse = ch;
        ch = 1;
      }
      if (ch < 1 || ch > chapters) return null;
      if (verse == null) return tail.isEmpty ? SpokenRef(key, ch, null) : null; // '창 1-3'
      if (verse < 1) return null;
      if (tail.isEmpty) return SpokenRef(key, ch, verse);
      // 뒤로 갈수록 큰 절이어야 한다 ('16-3' 같은 것은 구절 이름이 아니다)
      var last = verse;
      var joined = true; // 빠진 절 없이 이어지는가
      var run = verse;   // 첫 절부터 빠짐없이 이어진 데까지 ('16-18, 20'이면 18)
      for (final (comma, n) in tail) {
        if (n <= last) return null;
        if (comma && n != last + 1) joined = false;
        if (joined) run = n;
        last = n;
      }
      return SpokenRef(key, ch, verse, endVerse: run > verse ? run : null, lastVerse: last);
    }
    return null;
  }
}
