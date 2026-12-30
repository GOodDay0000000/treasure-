import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 배경 백과(assets/data/background.json) 내용 검사.
///
/// 적는 약속:
///  - 큰따옴표("…") 안은 개역한글 본문 그대로만 쓴다. 성경 밖의 말은 작은따옴표로.
///  - 큰따옴표의 말은 바로 뒤에 붙은 (출 20:8), 없으면 같은 문장의 구절 표시,
///    그것도 없으면 같은 항목의 구절 표시가 가리키는 절에 있어야 한다.
///  - 글 안의 (책 장:절) 표시와 relatedVerses는 실제로 있고 글이 든 절이어야 한다.
void main() {
  final items = (jsonDecode(File('assets/data/background.json').readAsStringSync()) as List)
      .cast<Map<String, dynamic>>();

  const abbr = {
    '창': 'genesis', '출': 'exodus', '레': 'leviticus', '민': 'numbers', '신': 'deuteronomy',
    '수': 'joshua', '삿': 'judges', '삼상': '1samuel', '삼하': '2samuel', '왕상': '1kings',
    '왕하': '2kings', '대상': '1chronicles', '대하': '2chronicles', '스': 'ezra', '느': 'nehemiah',
    '에': 'esther', '시': 'psalms', '사': 'isaiah', '렘': 'jeremiah', '겔': 'ezekiel',
    '단': 'daniel', '욘': 'jonah', '학': 'haggai', '말': 'malachi', '마': 'matthew',
    '막': 'mark', '눅': 'luke', '요': 'john', '행': 'acts', '롬': 'romans',
    '고전': '1corinthians', '고후': '2corinthians', '갈': 'galatians', '엡': 'ephesians',
    '빌': 'philippians', '골': 'colossians', '딤전': '1timothy', '딤후': '2timothy',
    '몬': 'philemon', '히': 'hebrews', '벧전': '1peter', '계': 'revelation',
  };

  final chapters = <String, List<String>?>{};
  List<String>? chapter(String book, int ch) => chapters.putIfAbsent('$book/$ch', () {
        final f = File('assets/bible/korv/$book/$ch.json');
        if (!f.existsSync()) return null;
        return [for (final v in jsonDecode(f.readAsStringSync()) as List) v.toString()];
      });
  String? verse(String book, int ch, int v) {
    final c = chapter(book, ch);
    return (c == null || v < 1 || v > c.length) ? null : c[v - 1];
  }

  /// '출 23:14-17, 신 16:16' · '행 13:14, 17:2' · '눅 2:42, 46-47' → (책, 장, 절)들.
  /// 구절 표시가 아니면 null.
  List<(String, int, int)>? parseRefs(String s) {
    final out = <(String, int, int)>[];
    String? book;
    int? ch;
    for (final part in s.split(',').map((p) => p.trim())) {
      int a, b;
      var m = RegExp(r'^([가-힣]+)\s+(\d+):(\d+)(?:-(\d+))?$').firstMatch(part);
      if (m != null) {
        book = abbr[m.group(1)];
        if (book == null) return null;
        ch = int.parse(m.group(2)!);
        a = int.parse(m.group(3)!);
        b = int.parse(m.group(4) ?? m.group(3)!);
      } else if ((m = RegExp(r'^(\d+):(\d+)(?:-(\d+))?$').firstMatch(part)) != null && book != null) {
        ch = int.parse(m!.group(1)!);
        a = int.parse(m.group(2)!);
        b = int.parse(m.group(3) ?? m.group(2)!);
      } else if ((m = RegExp(r'^(\d+)(?:-(\d+))?$').firstMatch(part)) != null && book != null && ch != null) {
        a = int.parse(m!.group(1)!);
        b = int.parse(m.group(2) ?? m.group(1)!);
      } else {
        return null;
      }
      for (var v = a; v <= b; v++) {
        out.add((book, ch, v));
      }
    }
    return out;
  }

  const textFields = ['summary', 'content', 'significance', 'funFact'];

  test('49항목, id 겹침 없음, 화면이 읽는 칸이 모두 차 있다', () {
    expect(items.length, 49);
    expect(items.map((e) => e['id']).toSet().length, 49);
    for (final e in items) {
      for (final k in ['id', 'category', 'categoryTitle', 'title', 'emoji', ...textFields]) {
        expect(e[k], isA<String>(), reason: '${e['id']} $k');
        expect((e[k] as String).trim(), isNotEmpty, reason: '${e['id']} $k');
      }
      expect(e['relatedVerses'], isA<List>(), reason: '${e['id']}');
      expect((e['relatedVerses'] as List).length, greaterThanOrEqualTo(3), reason: '${e['id']}');
    }
  });

  test('relatedVerses는 화면이 읽는 꼴이고, 개역한글에 있는 글이 든 절이다', () {
    // dictionary_catalog.dart 가 칩을 그릴 때 쓰는 꼴
    final shape = RegExp(r'^([a-z0-9]+):(\d+):(\d+)$');
    for (final e in items) {
      final refs = (e['relatedVerses'] as List).cast<String>();
      expect(refs.toSet().length, refs.length, reason: '${e['id']} 겹친 구절');
      for (final ref in refs) {
        final m = shape.firstMatch(ref);
        expect(m, isNotNull, reason: '${e['id']} $ref');
        final t = verse(m!.group(1)!, int.parse(m.group(2)!), int.parse(m.group(3)!));
        expect(t, isNotNull, reason: '${e['id']} $ref — 없는 절');
        expect(t!.trim(), isNotEmpty, reason: '${e['id']} $ref — 빈 절(합쳐진 절)');
      }
    }
  });

  test('글 안의 (책 장:절) 표시는 실제로 있고 글이 든 절이다', () {
    var count = 0;
    for (final e in items) {
      for (final k in textFields) {
        for (final m in RegExp(r'\(([^()]*\d[^()]*)\)').allMatches(e[k] as String)) {
          final inside = m.group(1)!;
          if (inside.contains('–')) continue; // '레 4:1–5:13'처럼 장을 넘는 범위
          final refs = parseRefs(inside);
          if (refs == null) {
            expect(RegExp(r'[가-힣]+ \d+:\d+').hasMatch(inside), isFalse,
                reason: '${e['id']} $k — 못 읽은 구절 표시 ($inside)');
            continue;
          }
          for (final (book, ch, v) in refs) {
            count++;
            final t = verse(book, ch, v);
            expect(t, isNotNull, reason: '${e['id']} $k ($inside) — $book $ch:$v 없음');
            expect(t!.trim(), isNotEmpty, reason: '${e['id']} $k ($inside) — $book $ch:$v 빈 절(합쳐진 절)');
          }
        }
      }
    }
    expect(count, greaterThan(400));
  });

  /// 마침표(물음표·느낌표) 뒤가 빈칸이거나 끝인 곳에서 끊는다. 큰따옴표·괄호 안에서는 끊지 않는다.
  List<String> sentences(String text) {
    final out = <String>[];
    var start = 0, depth = 0;
    var inQuote = false;
    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (c == '"') {
        inQuote = !inQuote;
      } else if (c == '(') {
        depth++;
      } else if (c == ')') {
        if (depth > 0) depth--;
      } else if ('.?!'.contains(c) && !inQuote && depth == 0 && (i + 1 == text.length || text[i + 1] == ' ')) {
        out.add(text.substring(start, i + 1));
        start = i + 1;
      }
    }
    if (start < text.length) out.add(text.substring(start));
    return out;
  }

  /// 글 안의 구절 표시가 가리키는 절들.
  List<(String, int, int)> refsIn(String text) => [
        for (final m in RegExp(r'\(([^()]*\d[^()]*)\)').allMatches(text)) ...?parseRefs(m.group(1)!),
      ];

  test('큰따옴표 안의 말은 개역한글 본문 그대로이고, 그 자리의 절에 있다', () {
    // 인용이 어디서 왔는지 찾는 차례:
    //  1) 바로 뒤에 붙은 (출 20:8)
    //  2) 같은 문장 안의 구절 표시
    //  3) 그 문장에 구절 표시가 없으면 같은 항목의 다른 구절 표시
    // 성경 어디엔가 있기만 하면 되는 것이 아니다 — 자리를 댈 수 없는 인용은 쓰지 않는다.
    bool inAny(List<(String, int, int)> refs, String q) =>
        refs.any((r) => (verse(r.$1, r.$2, r.$3) ?? '').contains(q));

    var count = 0;
    for (final e in items) {
      final itemRefs = [for (final k in textFields) ...refsIn(e[k] as String)];
      for (final k in textFields) {
        final text = e[k] as String;
        expect('"'.allMatches(text).length.isEven, isTrue, reason: '${e['id']} $k — 따옴표 짝');
        for (final s in sentences(text)) {
          final sentenceRefs = refsIn(s);
          for (final m in RegExp(r'"([^"]+)"(?:\(([^()]+)\))?').allMatches(s)) {
            count++;
            final quote = m.group(1)!;
            expect(quote.trim(), isNotEmpty, reason: '${e['id']} $k — 빈 인용');
            final direct = m.group(2) == null ? null : parseRefs(m.group(2)!);
            if (direct != null) {
              expect(inAny(direct, quote), isTrue, reason: '${e['id']} $k — "$quote" 가 (${m.group(2)})에 없음');
            } else if (sentenceRefs.isNotEmpty) {
              expect(inAny(sentenceRefs, quote), isTrue,
                  reason: '${e['id']} $k — "$quote" 가 같은 문장의 구절 표시에 없음');
            } else {
              expect(inAny(itemRefs, quote), isTrue,
                  reason: '${e['id']} $k — "$quote" 의 자리를 알 수 없음 (구절 표시를 붙일 것)');
            }
          }
        }
      }
    }
    expect(count, greaterThan(150));
  });

  test('구원의 조건처럼 읽힐 수 있는 항목에는 바로잡는 문장이 있다', () {
    String all(String id) {
      final e = items.firstWhere((x) => x['id'] == id);
      return textFields.map((k) => e[k]).join(' ');
    }

    // 안식일·절기·유월절: 지켜야 구원받는다는 가르침으로 읽히지 않게 (CONTENT_POLICY 4)
    expect(all('sabbath'), contains('구원은 어떤 날을 지켜서가 아니라'));
    expect(all('feasts'), contains('구원의 조건으로 지키지 않고'));
    expect(all('seder'), contains('유월절 절기를 지켜야 구원받는다고 가르치지 않아요'));
    expect(all('kosher'), contains('구원이나 거룩함의 조건으로 삼지 않아요'));
    expect(all('jerusalem_topo'), contains('오늘날의 어느 단체나 그 단체가 있는 곳을 가리키는 말이 아니에요'));
    // 뒷날 유대 전통을 성경 규정처럼 적지 않는다
    for (final id in ['sabbath', 'kosher', 'marriage_hebrew', 'rabbi', 'synagogue']) {
      expect(all(id), contains('뒷날'), reason: id);
    }
    expect(all('seder'), contains('순서는 성경에 없어요'));
    // 성찬을 세우신 때는 '잡히시던 밤'이다 (고전 11:23)
    expect(all('seder'), isNot(contains('잡히시기 전날')));
    // 히 4:9는 풀이가 갈리는 절이라 글에서 풀지 않은 채 칩으로만 걸어 두지 않는다
    final sabbath = items.firstWhere((x) => x['id'] == 'sabbath');
    if ((sabbath['relatedVerses'] as List).contains('hebrews:4:9')) {
      expect(all('sabbath'), contains('히 4:9'));
    }
  });

  test('겹치는 항목은 서로를 가리키고 같은 말을 한다', () {
    Map<String, dynamic> of(String id) => items.firstWhere((x) => x['id'] == id);
    expect(of('sacrifices')['content'], contains("'${of('five_sacrifices')['title']}'"));
    expect(of('five_sacrifices')['content'], contains("'${of('sacrifices')['title']}'"));
    expect(of('second_temple')['content'], contains("'${of('temple_comparison')['title']}'"));
    expect(of('temple_comparison')['content'], contains("'${of('first_temple')['title']}'"));
    expect(of('temple_comparison')['content'], contains("'${of('second_temple')['title']}'"));
    for (final id in ['sacrifices', 'five_sacrifices']) {
      expect(of(id)['content'], contains('5분의 1'), reason: id);
      expect(of(id)['content'], contains('모르고 죄를 지었을 때'), reason: id);
    }
  });
}
