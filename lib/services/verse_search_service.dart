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
  const SpokenRef(this.bookKey, this.chapter, this.verse);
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

  /// '요 3:16' · '요한복음 3장 16절' · '시편 23' · '롬8' · 'John 3:16' · '창세기'
  static SpokenRef? parse(String query) {
    final m = RegExp(r'^((?:[1-3]\s*)?[^\d:]+?)\s*(?:(\d{1,3})\s*(?:장|편)?\s*[:.\s]?\s*(?:(\d{1,3})\s*절?)?)?$')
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
        if (m[2] != null) b['abbr'] as String, // '시'·'수'만 적으면 낱말일 수 있다
        if (m[2] != null && key == 'psalms') '시편',
      };
      if (!names.contains(name)) continue;
      final ch = int.parse(m[2] ?? '1');
      if (ch < 1 || ch > (b['chapters'] as int)) return null;
      return SpokenRef(key, ch, m[3] == null ? null : int.parse(m[3]!));
    }
    return null;
  }
}
