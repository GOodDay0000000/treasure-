// 보물 도우미: 묻는 말을 알아듣고 앱에 든 자료에서만 답한다.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/pages/dictionary_catalog.dart';
import 'package:bible_app/pages/helper_page.dart';
import 'package:bible_app/services/helper_service.dart';
import 'package:bible_app/services/verse_search_service.dart';

SearchHit _hit(String title, int score, {String kind = '성경 사전 · 용어', String detail = '설명 글이에요.'}) =>
    SearchHit(kind: kind, title: title, subtitle: '', detail: detail, score: score);

/// 사전 흉내: 아는 낱말만 찾는다
Future<List<SearchHit>> _fake(String q) async => switch (q) {
      '은혜' => [_hit('은혜', 3, detail: '받을 자격이 없는 이에게 베푸시는 하나님의 호의. ' * 12), _hit('은혜의 보좌', 2)],
      '다윗' => [_hit('다윗', 3, kind: '성경 사전 · 인물')],
      '베드' => [_hit('베드로', 2, kind: '성경 사전 · 인물')],
      '베드로' => [_hit('베드로', 3, kind: '성경 사전 · 인물')],
      '에서' => [_hit('에서', 3, kind: '성경 사전 · 인물')],
      '로마서' => [_hit('로마서', 3, kind: '성경 66권')],
      _ => const [],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => Future.wait([DictionaryCatalog.warmUp(), VerseSearch.load('korv')]));
  final helper = HelperService(searchAll: _fake, version: 'korv');

  test('picks the real word out of a question', () {
    expect(HelperService.keywords('은혜가 뭐예요?').first, '은혜');
    expect(HelperService.keywords('은혜란 무엇인가요').first, '은혜');
    expect(HelperService.keywords('다윗은 누구야').first, '다윗');
    expect(HelperService.keywords('요한은 누구예요?').first, '요한'); // '요'를 지우지 않는다
    expect(HelperService.keywords('에서는 누구야'), contains('에서')); // 사람 이름 에서
    expect(HelperService.keywords('삼위일체에 대해 알려줘').first, '삼위일체');
    expect(HelperService.keywords('베드로는 누구야'), contains('베드로'));
    expect(HelperService.keywords('선한 사마리아인 비유').first, '선한 사마리아인 비유');
    expect(HelperService.keywords('뭐야?'), isEmpty);
  });

  test('every mood verse exists in the Bible text', () {
    for (final m in kHelperMoods) {
      expect(m.refs.length, greaterThanOrEqualTo(3), reason: m.title);
      for (final r in m.refs) {
        final s = HelperService.splitRef(r);
        final verses =
            jsonDecode(File('assets/bible/korv/${s.book}/${s.ch}.json').readAsStringSync()) as List;
        for (var v = s.v1; v <= s.v2; v++) {
          expect(verses[v - 1].toString().trim(), isNotEmpty, reason: r);
        }
      }
    }
    expect(HelperService.moodOf('요즘 너무 불안해요')!.title, contains('두렵고'));
    expect(HelperService.moodOf('잠이 안 와요')!.title, contains('잠'));
    expect(HelperService.moodOf('창세기 1장'), isNull);
  });

  test('answers: verse, chapter, book, word, mood, and an honest "not found"', () async {
    var a = await helper.answer('요 3:16 보여 줘');
    expect(a.kind, 'ref');
    expect(a.verses.single.text, contains('독생자'));

    a = await helper.answer('시편 23편');
    expect(a.kind, 'ref');
    expect(a.verses.first.text, contains('목자'));

    a = await helper.answer('요 3:99');
    expect(a.kind, 'none');

    a = await helper.answer('로마서는 어떤 책이에요?');
    expect(a.kind, 'book');
    expect(a.text, contains('16장'));
    expect(a.source, '책 소개');

    a = await helper.answer('시편은 몇 편이야');
    expect(a.text, contains('150편'));

    a = await helper.answer('은혜가 뭐예요?');
    expect(a.kind, 'word');
    expect(a.title, '은혜');
    expect(a.source, '성경 사전 · 용어');
    expect(a.body!.length, lessThanOrEqualTo(301));
    expect(a.related.single.title, '은혜의 보좌');
    expect(a.verses, isNotEmpty);
    expect(a.versesNote, contains('은혜'));

    a = await helper.answer('베드로는 누구야');
    expect(a.title, '베드로');
    expect(a.searchQuery, '베드로');

    a = await helper.answer('두려울 때 읽을 말씀');
    expect(a.kind, 'mood');
    expect(a.verses.first.text, contains('두려워 말라'));

    // 뜻을 물으면 형편별 말씀보다 사전이 먼저, 사전에 없으면 본문
    a = await helper.answer('감사가 무슨 뜻이야');
    expect(a.kind, isNot('none'));

    a = await helper.answer('스마트폰이 뭐야');
    expect(a.kind, 'none');
    expect(a.text, contains('찾지 못했어요'));
    expect(a.verses, isEmpty);

    a = await helper.answer('안녕');
    expect(a.kind, 'hello');
  });

  for (final dark in [false, true]) {
    testWidgets('chat screen answers with the real dictionary (${dark ? 'dark' : 'light'})', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(375, 2000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
          theme: dark ? ThemeData.dark() : ThemeData.light(),
          home: const HelperPage(initialQuestion: '은혜가 뭐예요?')));
      for (var i = 0; i < 40 && find.byKey(const ValueKey('helper-answer-0')).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('helper-answer-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('helper-article-0')), findsOneWidget);
      expect(find.textContaining('지어낸 글이 아니에요'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
