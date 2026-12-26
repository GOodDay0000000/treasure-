// 세 번째 검토: 교차 참조·주석의 절 번호(KJV)를 읽는 번역본의 절 번호에 맞춘다.
// - 고후 13장처럼 번호가 다른 곳, 앞 절에 합쳐진 빈 절, 그 번역본에 없는 절
// - 보여 줄 말씀이 없는 참조는 빈 카드 대신 뺀다, 못 불러오면 '불러올 수 없어요'
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/pages/sheets/cross_reference_sheet.dart';
import 'package:bible_app/services/commentary_service.dart';
import 'package:bible_app/services/cross_reference_service.dart';
import 'package:bible_app/services/verse_numbering.dart';

final _chapters = <String, List<String>>{};

/// 앱에 든 본문을 파일에서 바로 읽는다.
List<String> _text(String version, String book, int ch) =>
    _chapters['$version/$book/$ch'] ??= [
      for (final v in jsonDecode(
              File('assets/bible/$version/$book/$ch.json').readAsStringSync())
          as List)
        v.toString(),
    ];

/// 그 번역본의 모든 장 (book, chapter).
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

ChapterCommentary _commentary(String book, int ch) => ChapterCommentary.fromJson(
    jsonDecode(File('assets/data/commentary/$book/$ch.json').readAsStringSync())
        as Map<String, dynamic>);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('절 번호 표 (VerseNumbering)', () {
    test('고후 13장: 개역한글은 끝에서 한 절씩 다르다', () {
      const v = 'korv', b = '2corinthians';
      expect(VerseNumbering.toKjv(v, b, 13, 10), [10]);
      expect(VerseNumbering.toKjv(v, b, 13, 11), [11, 12]); // 입맞춤 문안이 11절 끝에
      expect(VerseNumbering.toKjv(v, b, 13, 12), [13]);
      expect(VerseNumbering.toKjv(v, b, 13, 13), [14]); // 축도
      expect(VerseNumbering.toKjv(v, b, 13, 14), isEmpty); // 빈 절
      expect(VerseNumbering.fromKjv(v, b, 13, 12), const VerseSpan(11));
      expect(VerseNumbering.fromKjv(v, b, 13, 13), const VerseSpan(12));
      expect(VerseNumbering.fromKjv(v, b, 13, 14), const VerseSpan(13));
      expect(VerseNumbering.sourceSpan(v, b, 13, 13).label, '13');
      // 본문으로 확인
      expect(_text(v, b, 13)[10], contains('입맞춤'));
      expect(_text('kjv', b, 13)[11], contains('holy kiss'));
      expect(_text(v, b, 13)[12], contains('성령의 교통하심'));
      expect(_text('kjv', b, 13)[13], contains('communion of the Holy Ghost'));
    });

    test('요삼 1:14(KJV) = 개역한글·和合本 14–15', () {
      for (final v in ['korv', 'chiun']) {
        expect(VerseNumbering.fromKjv(v, '3john', 1, 14), const VerseSpan(14, 15));
        expect(VerseNumbering.toKjv(v, '3john', 1, 14), [14]);
        expect(VerseNumbering.toKjv(v, '3john', 1, 15), [14, 15]);
        expect(VerseNumbering.sourceSpan(v, '3john', 1, 14).label, '14–15');
        expect(_text(v, '3john', 1).length, 15);
      }
      expect(_text('kjv', '3john', 1).length, 14);
    });

    test('합쳐진 절은 말씀이 든 앞 절로, 없는 절은 null', () {
      expect(VerseNumbering.fromKjv('korv', 'isaiah', 7, 9), const VerseSpan(8, 9));
      expect(VerseNumbering.toKjv('korv', 'isaiah', 7, 8), [8, 9]);
      expect(VerseNumbering.sourceSpan('korv', 'isaiah', 7, 8).label, '8–9');
      expect(VerseNumbering.fromKjv('korv', 'psalms', 105, 6), const VerseSpan(5, 6));
      expect(VerseNumbering.fromKjv('korv', 'acts', 8, 37), isNull);
      expect(VerseNumbering.fromKjv('korv', 'mark', 7, 16), isNull);
      expect(VerseNumbering.fromKjv('korv', 'mark', 7, 15), const VerseSpan(15, 16));
      expect(VerseNumbering.toKjv('korv', 'mark', 7, 16), [15]);
      expect(VerseNumbering.toKjv('korv', 'acts', 24, 7), [8]);
      expect(VerseNumbering.fromKjv('korv', '1john', 5, 7), isNull);
      expect(VerseNumbering.toKjv('korv', '1john', 5, 7), [6]);
    });

    test('KJV는 그대로, 和合本은 확인한 두 곳만', () {
      for (final (b, c, v) in [('2corinthians', 13, 13), ('isaiah', 7, 9), ('3john', 1, 14), ('acts', 8, 37)]) {
        expect(VerseNumbering.fromKjv('kjv', b, c, v), VerseSpan(v));
        expect(VerseNumbering.toKjv('kjv', b, c, v), [v]);
      }
      expect(VerseNumbering.chaptersOf('kjv'), isEmpty);
      expect(VerseNumbering.chaptersOf('chiun').toSet(), containsAll({'3john:1', '1john:5'}));
      expect(VerseNumbering.fromKjv('chiun', '2corinthians', 13, 14), const VerseSpan(14));
      expect(VerseNumbering.fromKjv('chiun', 'isaiah', 7, 9), const VerseSpan(9));
    });

    test('말씀으로 보일 수 없는 글', () {
      expect(VerseNumbering.isBlankText(''), isTrue);
      expect(VerseNumbering.isBlankText(null), isTrue);
      expect(VerseNumbering.isBlankText('(없음)'), isTrue);
      expect(VerseNumbering.isBlankText('a'), isTrue);
      expect(VerseNumbering.isBlankText('항상 기뻐하라'), isFalse);
    });

    test('개역한글의 빈 절은 하나도 빠짐없이 표에 있고, 표의 자리는 본문과 맞는다', () {
      final blankInText = <String>{};
      for (final (book, ch) in _allChapters('korv')) {
        final list = _text('korv', book, ch);
        for (var i = 0; i < list.length; i++) {
          if (VerseNumbering.isBlankText(list[i])) blankInText.add('$book:$ch:${i + 1}');
        }
      }
      final blankInTable = <String>{
        for (final key in VerseNumbering.chaptersOf('korv'))
          for (final v in VerseNumbering.blankVerses(
              'korv', key.split(':')[0], int.parse(key.split(':')[1])))
            '$key:$v',
      };
      expect(blankInTable, blankInText);

      // 표가 가리키는 자리에는 말씀이 있어야 한다 (KJV 절이 실제로 있는 절일 때)
      for (final key in VerseNumbering.chaptersOf('korv')) {
        final book = key.split(':')[0], ch = int.parse(key.split(':')[1]);
        final korv = _text('korv', book, ch), kjv = _text('kjv', book, ch);
        for (var v = 1; v <= kjv.length; v++) {
          final span = VerseNumbering.fromKjv('korv', book, ch, v);
          if (span == null) continue;
          expect(span.hi <= korv.length, isTrue, reason: '$key:$v');
          expect(VerseNumbering.isBlankText(korv[span.lo - 1]), isFalse, reason: '$key:$v → ${span.label}');
        }
      }
    });

    test('KJV에는 빈 절이 없고, 절 수가 다른 장은 아는 두 곳뿐', () {
      final differ = <String>{};
      for (final (book, ch) in _allChapters('kjv')) {
        final kjv = _text('kjv', book, ch);
        expect(kjv.any(VerseNumbering.isBlankText), isFalse, reason: '$book $ch');
        for (final v in ['korv', 'chiun']) {
          if (_text(v, book, ch).length != kjv.length) differ.add('$v:$book:$ch');
        }
      }
      expect(differ, {
        'korv:3john:1', 'chiun:3john:1', 'korv:revelation:12', 'chiun:revelation:12',
      });
    });
  });

  group('교차 참조', () {
    late Map<String, dynamic> raw;
    setUpAll(() async {
      raw = jsonDecode(File('assets/data/cross_references.json').readAsStringSync())
          as Map<String, dynamic>;
      await CrossReferenceService().preload();
    });

    test('개역한글 고후 13:13(축도)은 KJV 13:14의 참조를 보여 준다', () async {
      final svc = CrossReferenceService();
      final refs = await svc.getReferences('2corinthians', 13, 13, version: 'korv');
      final keys = refs.map((r) => r.key).toSet();
      expect(refs, isNotEmpty);
      // KJV 13:13('모든 성도가 문안') 참조가 아니다
      expect(keys.contains('philemon:1:23'), isFalse);
      expect(keys.contains('2john:1:13'), isFalse);
      final want = (raw['2corinthians:13:14'] as List).cast<String>();
      expect(refs.length, lessThanOrEqualTo(want.length));
      expect(refs.length, greaterThan(want.length - 3));

      // 13:12는 문안 참조, 13:11은 KJV 11 + 12(입맞춤), 13:14(빈 절)는 없음
      final v12 = await svc.getReferences('2corinthians', 13, 12, version: 'korv');
      expect(v12.map((r) => r.key), contains('philemon:1:23'));
      final v11 = await svc.getReferences('2corinthians', 13, 11, version: 'korv');
      expect(v11.length,
          greaterThan((raw['2corinthians:13:11'] as List).length));
      expect(await svc.getReferences('2corinthians', 13, 14, version: 'korv'), isEmpty);

      // KJV로 읽을 때는 자료 그대로
      final kjv = await svc.getReferences('2corinthians', 13, 13, version: 'kjv');
      expect(kjv.map((r) => r.key).toList(),
          (raw['2corinthians:13:13'] as List).cast<String>());
    });

    test('다른 곳에서 고후 13장을 가리키는 참조도 번호를 맞춘다', () async {
      final svc = CrossReferenceService();
      // 레 9:22 → KJV 고후 13:14(축도) = 개역한글 13:13
      expect((raw['leviticus:9:22'] as List), contains('2corinthians:13:14'));
      final refs = await svc.getReferences('leviticus', 9, 22, version: 'korv');
      expect(refs.map((r) => r.key), contains('2corinthians:13:13'));
      expect(refs.map((r) => r.key), isNot(contains('2corinthians:13:14')));
      // 창 28:4 → 시 105:6(합쳐진 절) = 개역한글 105:5–6, 눌러서 가는 곳은 5절
      final g = await svc.getReferences('genesis', 28, 4, version: 'korv');
      final ps = g.firstWhere((r) => r.bookKey == 'psalms' && r.chapter == 105);
      expect((ps.verse, ps.verseEnd, ps.verseLabel), (5, 6, '5–6'));
    });

    test('개역한글에서 어떤 참조도 빈 절을 말씀 없이 가리키지 않는다 (전체 자료)', () async {
      var dropped = 0, moved = 0;
      for (final e in raw.entries) {
        for (final t in (e.value as List).cast<String>()) {
          final r = CrossRef.parse(t)!;
          final span = VerseNumbering.fromKjv('korv', r.bookKey, r.chapter, r.verse);
          if (span == null) {
            dropped++;
            continue;
          }
          if (span.lo != r.verse || span.hi != r.verse) moved++;
          final list = _text('korv', r.bookKey, r.chapter);
          expect(span.lo <= list.length, isTrue, reason: t);
          expect(VerseNumbering.isBlankText(list[span.lo - 1]), isFalse, reason: '${e.key} → $t');
        }
      }
      // 사람이 훑어볼 수 있게 숫자를 남긴다
      // ignore: avoid_print
      print('korv: 번호를 옮긴 참조 $moved, 본문에 없어 뺀 참조 $dropped');
      expect(moved, greaterThan(184 - 60));
    });

    test('본문 붙이기: 빈 절은 빼고, 못 불러온 장은 failed, 범위는 이어서', () async {
      const refs = [
        CrossRef(bookKey: 'a', chapter: 1, verse: 1),
        CrossRef(bookKey: 'a', chapter: 1, verse: 2), // 빈 절
        CrossRef(bookKey: 'a', chapter: 1, verse: 3, verseEnd: 4),
        CrossRef(bookKey: 'a', chapter: 1, verse: 9), // 없는 절 번호
        CrossRef(bookKey: 'a', chapter: 1, verse: 5), // 和合本 자료의 'a'
        CrossRef(bookKey: 'b', chapter: 1, verse: 1), // 못 불러옴
        CrossRef(bookKey: 'c', chapter: 1, verse: 1), // 읽다가 오류
      ];
      final cards = await CrossReferenceService.attachTexts(refs, (b, c) async {
        if (b == 'b') return null;
        if (b == 'c') throw StateError('x');
        return ['하나', '', '셋', '넷', 'a'];
      });
      expect(cards.map((c) => (c.ref.key, c.text, c.failed)).toList(), [
        ('a:1:1', '하나', false),
        ('a:1:3', '셋 넷', false),
        ('b:1:1', null, true),
        ('c:1:1', null, true),
      ]);
    });

    test('앱에 든 본문으로: 카드에 빈 글이 없다', () async {
      final svc = CrossReferenceService();
      for (final (b, c, v) in [('genesis', 28, 4), ('exodus', 4, 5), ('leviticus', 9, 22), ('2corinthians', 13, 13)]) {
        final cards = await svc.getCards('korv', b, c, v);
        expect(cards, isNotEmpty);
        for (final card in cards) {
          expect(card.failed, isFalse);
          expect(card.text!.trim(), isNotEmpty, reason: '$b $c:$v → ${card.ref.key}');
          expect(card.text, isNot('(없음)'));
        }
      }
      // 고후 13:13 축도를 가리키는 카드는 축도 본문을 싣는다
      final lev = await svc.getCards('korv', 'leviticus', 9, 22);
      final bless = lev.firstWhere((c) => c.ref.key == '2corinthians:13:13');
      expect(bless.text, _text('korv', '2corinthians', 13)[12]);
      // 和合本: 빈 절(시 105:6)을 가리키는 카드는 내지 않는다
      expect(_text('chiun', 'psalms', 105)[5], '');
      final zh = await svc.getCards('chiun', 'genesis', 28, 4);
      expect(zh.any((c) => c.ref.bookKey == 'psalms' && c.ref.chapter == 105 && c.ref.verse == 6), isFalse);
      expect(zh.every((c) => c.text != 'a'), isTrue);
      // KJV: 그대로 다 나온다
      final en = await svc.getCards('kjv', 'genesis', 28, 4);
      expect(en.length, (raw['genesis:28:4'] as List).length);
    });

    testWidgets('시트: 못 불러온 장은 "불러올 수 없어요"', (tester) async {
      await tester.runAsync(() => CrossReferenceService().preload());
      late List<CrossRefCard> cards;
      await tester.runAsync(() async {
        cards = await CrossReferenceService().getCards('nope', '3john', 1, 14);
      });
      expect(cards, isNotEmpty);
      expect(cards.every((c) => c.failed), isTrue);

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: CrossReferenceSheet(
              version: 'nope', bookKey: '3john', chapter: 1, verse: 14, onSelect: (_) {}),
        ),
      ));
      for (var i = 0; i < 20 && find.text('불러올 수 없어요').evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
      expect(find.text('불러올 수 없어요'), findsWidgets);
      expect(find.text('...'), findsNothing);
    });
  });

  group('주석', () {
    test('고후 13장: 개역한글에서는 입맞춤 주석이 11절, 축도 주석이 13절', () {
      final rawCh = _commentary('2corinthians', 13);
      expect(rawCh.sortedEntries().map((e) => e.key).toList(), ['2', '4', '12', '14']);
      final ko = rawCh.forVersion('korv', '2corinthians');
      expect(ko.sortedEntries().map((e) => e.key).toList(), ['2', '4', '11', '13']);
      expect(ko.coveredVerses(), {2, 4, 11, 13});
      expect(ko.koreanVerses['13'], rawCh.koreanVerses['14']);
      expect(ko.attributions['13'], rawCh.attributions['14']);
      expect(ko.verses['11'], rawCh.verses['12']);
      expect(ko.entryCount, rawCh.entryCount);
      // KJV·和合本은 그대로
      expect(identical(rawCh.forVersion('kjv', '2corinthians'), rawCh), isTrue);
      expect(identical(rawCh.forVersion('chiun', '2corinthians'), rawCh), isTrue);
    });

    test('합쳐진 절의 주석은 말씀이 든 절에 표시, 빈 절에는 표시 없음', () {
      final isa = _commentary('isaiah', 7).forVersion('korv', 'isaiah');
      expect(isa.koreanVerses.containsKey('9') || isa.verses.containsKey('9'), isFalse);
      expect(isa.sortedEntries().map((e) => e.key), contains('8-9'));
      expect(isa.coveredVerses().contains(8), isTrue);
      expect(isa.coveredVerses().contains(9), isFalse);
      expect(ChapterCommentary.keyCovers('8-9', 8), isTrue);

      final ps = _commentary('psalms', 92).forVersion('korv', 'psalms');
      expect(ps.sortedEntries().map((e) => e.key).take(3).toList(), ['1', '1-2', '1-3']);
      expect(ps.coveredVerses().intersection({2, 3}), isEmpty);
    });

    test('개역한글에 없는 절만 다루는 주석은 내지 않는다', () {
      final acts = _commentary('acts', 28);
      expect(acts.sortedEntries().map((e) => e.key), contains('29'));
      final ko = acts.forVersion('korv', 'acts');
      expect(ko.sortedEntries().map((e) => e.key), isNot(contains('29')));
      expect(ko.coveredVerses().contains(29), isFalse);
      expect(ko.entryCount, acts.entryCount - 1);
    });

    test('표에 있는 모든 장: 빈 절에 표시가 없고, 번호가 겹쳐 사라지는 주석이 없다', () {
      final hidden = <String>[];
      for (final key in VerseNumbering.chaptersOf('korv')) {
        final book = key.split(':')[0], ch = int.parse(key.split(':')[1]);
        if (!File('assets/data/commentary/$book/$ch.json').existsSync()) continue;
        final rawCh = _commentary(book, ch);
        final ko = rawCh.forVersion('korv', book);
        final text = _text('korv', book, ch);
        for (final v in ko.coveredVerses()) {
          if (v <= text.length) {
            expect(VerseNumbering.isBlankText(text[v - 1]), isFalse, reason: '$key:$v');
          }
        }
        // 사라진 항목 = 그 번역본에 없는 절 하나만 다루는 항목뿐
        final absent = [
          for (final e in rawCh.sortedEntries())
            if (!e.key.contains('-') &&
                VerseNumbering.fromKjv('korv', book, ch, int.parse(e.key)) == null)
              e.key,
        ];
        expect(ko.entryCount, rawCh.entryCount - absent.length, reason: key);
        hidden.addAll(absent.map((k) => '$key:$k'));
      }
      // ignore: avoid_print
      print('korv에서 내지 않는 주석 항목: $hidden');
    });

    test('서비스는 읽는 번역본에 맞춰 준다', () async {
      SharedPreferences.setMockInitialValues({'last_version': 'kjv'});
      final svc = CommentaryService();
      final en = await svc.getChapter('2corinthians', 13);
      expect(en!.coveredVerses(), {2, 4, 12, 14});
      final ko = await svc.getChapter('2corinthians', 13, version: 'korv');
      expect(ko!.coveredVerses(), {2, 4, 11, 13});
      SharedPreferences.setMockInitialValues({'last_version': 'korv'});
      expect((await svc.getChapter('2corinthians', 13))!.coveredVerses(), {2, 4, 11, 13});
      // 번호가 같은 장은 그대로
      final gen = await svc.getChapter('genesis', 1);
      expect(gen, isNotNull);
      expect(identical(gen, await svc.getChapter('genesis', 1, version: 'kjv')), isTrue);
    });
  });
}
