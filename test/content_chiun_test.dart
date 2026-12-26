// 和合本(chiun) 자료에서 말씀 대신 자리 표시만 들어 있던 절 71곳 ('a' 69곳 + '併入上節' 2곳).
// - 본문: 한자가 없는 절·자리 표시 글은 없고 빈 절('')뿐이며, 빈 절은 고친 표(tools/bible_check/fix_chiun_placeholders.py)와 똑같다
// - 빈 절마다 그 말씀이 든 앞 절에 근거 구절이 실제로 있다
// - 절 번호 표(verse_numbering.dart)가 같은 자리를 가리켜, 참조·주석이 빈 절에 떨어지지 않는다
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:bible_app/services/commentary_service.dart';
import 'package:bible_app/services/verse_numbering.dart';

/// 고친 표의 한 줄.
class _Fix {
  final String book;
  final int chapter;
  final int verse; // 빈 절
  final int host; // 그 말씀이 든 절
  final String proof; // host 절에 있는 和合本 구절
  const _Fix(this.book, this.chapter, this.verse, this.host, this.proof);
  String get id => '$book $chapter:$verse';
}

/// 스크립트의 FIXES 표를 그대로 읽는다 (표를 두 군데 적지 않으려고).
List<_Fix> _readFixes() {
  final src =
      File('tools/bible_check/fix_chiun_placeholders.py').readAsStringSync();
  final row = RegExp(r"^\s*\('([0-9a-z]+)', (\d+), (\d+), (\d+), '([^']+)', ",
      multiLine: true);
  return [
    for (final m in row.allMatches(src))
      _Fix(m[1]!, int.parse(m[2]!), int.parse(m[3]!), int.parse(m[4]!), m[5]!),
  ];
}

final _chapters = <String, List<String>>{};

List<String> _text(String version, String book, int ch) =>
    _chapters['$version/$book/$ch'] ??= [
      for (final v in jsonDecode(
              File('assets/bible/$version/$book/$ch.json').readAsStringSync())
          as List)
        v as String,
    ];

Iterable<(String, int)> _allChapters(String version) sync* {
  for (final d in Directory('assets/bible/$version').listSync()) {
    if (d is! Directory) continue;
    final book = d.uri.pathSegments.where((s) => s.isNotEmpty).last;
    for (final f in d.listSync()) {
      final name = f.uri.pathSegments.last;
      if (!name.endsWith('.json')) continue;
      yield (book, int.parse(name.substring(0, name.length - 5)));
    }
  }
}

final _cjk = RegExp(r'[\u3400-\u9fff]');

/// 말씀이 아닌 자리 표시 ('앞 절에 합침' 같은 글). 말씀 안에는 나오지 않는 말이다.
final _marker = RegExp('併入|并入');

void main() {
  final fixes = _readFixes();
  final fixIds = {for (final f in fixes) f.id};

  group('和合本 본문', () {
    test('고친 표는 71곳, 겹치는 줄 없음', () {
      expect(fixes.length, 71);
      expect(fixIds.length, 71);
    });

    test('한자가 없는 절·자리 표시 글은 없고(빈 절뿐), 빈 절은 표와 똑같다', () {
      final empties = <String>{};
      final odd = <String>[];
      var total = 0;
      for (final (book, ch) in _allChapters('chiun')) {
        final verses = _text('chiun', book, ch);
        for (var i = 0; i < verses.length; i++) {
          total++;
          final t = verses[i];
          if (t == '') {
            empties.add('$book $ch:${i + 1}');
          } else if (!_cjk.hasMatch(t) || t == 'a' || _marker.hasMatch(t)) {
            odd.add('$book $ch:${i + 1} "$t"');
          }
        }
      }
      expect(total, 31104);
      expect(odd, isEmpty, reason: '말씀이 아닌 글이 절 자리에 있음');
      expect(empties.length, 71);
      expect(empties, fixIds);
    });

    test('빈 절의 말씀은 바로 앞의 글 있는 절에 들어 있다 (근거 구절)', () {
      for (final f in fixes) {
        final verses = _text('chiun', f.book, f.chapter);
        expect(f.host < f.verse, isTrue, reason: f.id);
        expect(verses[f.verse - 1], '', reason: f.id);
        expect(verses[f.host - 1], contains(f.proof), reason: f.id);
        // 그 사이의 절은 모두 빈 절 (시 8:6–8)
        for (var v = f.host + 1; v < f.verse; v++) {
          expect(verses[v - 1], '', reason: '${f.id} 사이 $v절');
        }
        // KJV에는 그 절이 따로 있다 (번호가 밀린 것이 아니라 합쳐 적은 것)
        final kjv = _text('kjv', f.book, f.chapter);
        expect(kjv.length, verses.length, reason: f.id);
        expect(kjv[f.verse - 1].trim(), isNotEmpty, reason: f.id);
      }
    });

    test('아는 자리 몇 곳', () {
      expect(_text('chiun', 'psalms', 105)[5], '');
      expect(_text('chiun', 'psalms', 105)[4], startsWith('他僕人亞伯拉罕的後裔'));
      expect(_text('chiun', 'luke', 1)[1], '');
      expect(_text('chiun', 'numbers', 1)[20], '');
      expect(_text('chiun', 'numbers', 1)[19], endsWith('共有四萬六千五百名。'));
      expect(_text('chiun', 'psalms', 8).sublist(6, 8), ['', '']);
      // '併入上節'이던 두 곳
      expect(_text('chiun', 'genesis', 24)[29], '');
      expect(_text('chiun', 'genesis', 24)[28], contains('看見金環'));
      expect(_text('chiun', 'leviticus', 3)[14], '');
      expect(_text('chiun', 'leviticus', 3)[13], contains('兩個腰子和腰子上的脂油'));
      expect(VerseNumbering.fromKjv('chiun', 'genesis', 24, 30),
          const VerseSpan(29, 30));
      expect(VerseNumbering.fromKjv('chiun', 'leviticus', 3, 15),
          const VerseSpan(14, 15));
    });
  });

  group('절 번호 표 (和合本)', () {
    test('표의 빈 절 = 본문의 빈 절, 장마다', () {
      final byChapter = <String, Set<int>>{};
      for (final f in fixes) {
        (byChapter['${f.book}:${f.chapter}'] ??= {}).add(f.verse);
      }
      // 표에 적힌 장 = 고친 장 + 번호가 다른 두 장
      expect(VerseNumbering.chaptersOf('chiun').toSet(),
          {...byChapter.keys, '3john:1', '1john:5'});
      for (final e in byChapter.entries) {
        final parts = e.key.split(':');
        expect(
            VerseNumbering.blankVerses('chiun', parts[0], int.parse(parts[1])),
            e.value,
            reason: e.key);
      }
    });

    test('KJV의 그 절 → 말씀이 든 절부터 그 절까지', () {
      for (final f in fixes) {
        final span = VerseNumbering.fromKjv('chiun', f.book, f.chapter, f.verse);
        expect(span, VerseSpan(f.host, f.verse), reason: f.id);
        // 말씀이 든 절을 고르면 합쳐진 절의 참조·주석도 함께 다룬다
        expect(VerseNumbering.toKjv('chiun', f.book, f.chapter, f.host),
            containsAll([f.host, f.verse]),
            reason: f.id);
        final src =
            VerseNumbering.sourceSpan('chiun', f.book, f.chapter, f.host);
        expect(src.lo, f.host, reason: f.id);
        expect(src.covers(f.verse), isTrue, reason: f.id);
        // 다른 번역본에는 영향 없음
        expect(VerseNumbering.fromKjv('kjv', f.book, f.chapter, f.verse),
            VerseSpan(f.verse));
      }
      expect(VerseNumbering.fromKjv('chiun', 'psalms', 8, 8),
          const VerseSpan(6, 8));
      expect(VerseNumbering.toKjv('chiun', 'psalms', 8, 6), [6, 7, 8]);
      expect(VerseNumbering.sourceSpan('chiun', 'psalms', 8, 6).label, '6–8');
    });

    test('표의 모든 자리: 가리키는 범위의 첫 절에는 글이 있다', () {
      for (final key in VerseNumbering.chaptersOf('chiun')) {
        final parts = key.split(':');
        final book = parts[0], ch = int.parse(parts[1]);
        final verses = _text('chiun', book, ch);
        for (final v in VerseNumbering.blankVerses('chiun', book, ch)) {
          expect(verses[v - 1], '', reason: '$key:$v');
          final span = VerseNumbering.fromKjv('chiun', book, ch, v);
          expect(span, isNotNull, reason: '$key:$v');
          expect(_cjk.hasMatch(verses[span!.lo - 1]), isTrue, reason: '$key:$v');
        }
      }
    });

    test('교차 참조: 빈 절을 가리키던 참조는 모두 글이 든 절로 간다', () {
      final raw = jsonDecode(
              File('assets/data/cross_references.json').readAsStringSync())
          as Map<String, dynamic>;
      final target = RegExp(r'^([0-9a-z]+):(\d+):(\d+)');
      var moved = 0;
      for (final list in raw.values) {
        for (final r in list as List) {
          final m = target.firstMatch(r as String);
          if (m == null) continue;
          final book = m[1]!, ch = int.parse(m[2]!), v = int.parse(m[3]!);
          if (!fixIds.contains('$book $ch:$v')) continue;
          final span = VerseNumbering.fromKjv('chiun', book, ch, v)!;
          expect(_text('chiun', book, ch)[span.lo - 1], isNotEmpty,
              reason: r);
          moved++;
        }
      }
      // 자료 모양이 바뀌어 하나도 못 찾으면 이 검사는 뜻이 없다
      expect(moved, greaterThan(0));
    });

    test('주석: 빈 절에는 표시를 달지 않고, 그 절 주석은 범위로 옮긴다', () {
      ChapterCommentary load(String book, int ch) => ChapterCommentary.fromJson(
          jsonDecode(File('assets/data/commentary/$book/$ch.json')
              .readAsStringSync()) as Map<String, dynamic>);
      for (final f in fixes) {
        final file = File('assets/data/commentary/${f.book}/${f.chapter}.json');
        if (!file.existsSync()) continue;
        final zh = load(f.book, f.chapter).forVersion('chiun', f.book);
        expect(zh.coveredVerses().contains(f.verse), isFalse, reason: f.id);
        expect(zh.koreanVerses.containsKey('${f.verse}'), isFalse,
            reason: f.id);
      }
      // 눅 2:35 '칼이 네 마음을 찌르듯' 주석 → 34–35
      final raw = load('luke', 2);
      expect(raw.koreanVerses.containsKey('35'), isTrue);
      final zh = raw.forVersion('chiun', 'luke');
      expect(zh.koreanVerses['34-35'], raw.koreanVerses['35']);
      // 개역한글에서는 그대로
      expect(identical(raw.forVersion('korv', 'luke'), raw), isTrue);
    });
  });
}
