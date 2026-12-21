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

  test('reads a follow-up only when the question leans on the last answer', () {
    String? t(String q) => HelperService.followUpOf(q)?.type;
    expect(t('다음 절'), 'next');
    expect(t('그 다음은?'), 'next');
    expect(t('이어서 보여 줘'), 'next');
    expect(t('앞 절은요?'), 'prev');
    expect(t('17절은?'), 'verse');
    expect(HelperService.followUpOf('4-6절 보여 줘'), (type: 'verse', a: 4, b: 6));
    expect(t('주석 보여 줘'), 'commentary');
    expect(t('이 말씀 풀이 좀 알려 줘'), 'commentary');
    expect(t('이게 무슨 뜻이야?'), 'commentary');
    expect(t('찬송 있어요?'), 'hymn');
    expect(t('이 장 전체 보여 줘'), 'chapter');
    expect(t('이 책은 어떤 책이야?'), 'book');
    expect(t('더 보여 줘'), 'more');
    // 알맹이 낱말이 있으면 이어 묻는 말이 아니다
    expect(t('은혜가 무슨 뜻이야'), isNull);
    expect(t('다음 세대에 대한 말씀'), isNull);
    expect(t('찬양이 뭐예요?'), isNull);
    expect(t('요 3:16 주석'), isNull);
    expect(t('이삭은 누구야'), isNull);
  });

  test('follow-ups walk on from the last answer', () async {
    var a = await helper.answer('요 3:16 보여 줘');
    expect(a.context!.book, 'john');
    expect(a.extras.where((e) => e.type == 'commentary'), isNotEmpty); // 그 절의 주석을 곁들인다

    a = await helper.answer('다음 절', prev: a.context);
    expect(a.kind, 'ref');
    expect(a.verses.single.label, contains('3:17'));

    a = await helper.answer('주석 보여 줘', prev: a.context);
    expect(a.kind, 'commentary');
    expect(a.extras.first.title, contains('요한복음 3:'));
    expect(a.extras.first.body, isNotEmpty);
    expect(a.context!.v1, 17);

    a = await helper.answer('36절은?', prev: a.context);
    expect(a.verses.single.label, contains('3:36'));
    a = await helper.answer('이어서', prev: a.context); // 장 끝 → 다음 장
    expect(a.verses.single.label, contains('4:1'));
    a = await helper.answer('99절', prev: a.context);
    expect(a.kind, 'none');
    expect(a.context, isNotNull); // 자리를 잃지 않는다

    a = await helper.answer('이 책은 어떤 책이야?', prev: a.context);
    expect(a.kind, 'book');
    expect(a.text, contains('요한복음'));

    // 장 첫머리 다음은 이어지는 세 절
    a = await helper.answer('시편 23편');
    a = await helper.answer('이어서', prev: a.context);
    expect(a.verses.single.label, contains('23:4–6'));
    a = await helper.answer('이어서', prev: a.context);
    expect(a.verses.single.label, contains('24:1'));
    a = await helper.answer('요한계시록 22:21');
    a = await helper.answer('다음 절', prev: a.context);
    expect(a.kind, 'none');
    expect(a.text, contains('마지막'));

    // 앞 답이 없으면 지어내지 않고 되묻는다
    a = await helper.answer('다음 절');
    expect(a.kind, 'none');
    expect(a.text, contains('먼저'));

    // 낱말로 찾은 절은 '더 보여 줘'로 이어 본다
    a = await helper.answer('은혜가 뭐예요?');
    final firstLabels = a.verses.map((v) => v.label).toSet();
    expect(a.followUps, contains('더 보여 줘'));
    a = await helper.answer('더 보여 줘', prev: a.context);
    expect(a.kind, 'verses');
    expect(a.verses.map((v) => v.label).toSet().intersection(firstLabels), isEmpty);
    expect(a.context!.shown, 6);
  });

  test('commentary, hymns, kids stories and my memos', () async {
    var a = await helper.answer('요 3:16 주석');
    expect(a.kind, 'commentary');
    expect(a.source, contains('공개 도메인'));
    expect(a.extras.every((e) => e.type == 'commentary' && e.label.startsWith('주석')), isTrue);

    a = await helper.answer('민수기 33장 주석'); // 주석이 없는 장
    expect(a.kind, 'none');
    expect(a.text, contains('아직 없어요'));
    expect(a.extras, isEmpty);

    a = await helper.answer('시편 23편 찬송');
    expect(a.kind, 'hymn');
    expect(a.extras.first.label, startsWith('찬송 · 새찬송가'));
    a = await helper.answer('민수기 33장 찬송');
    expect(a.kind, 'none');

    // 구절 답에 그 장의 어린이 이야기를 곁들인다
    a = await helper.answer('창세기 1:1');
    expect(a.extras.where((e) => e.type == 'story'), isNotEmpty);
    a = await helper.answer('어린이 이야기 있어?', prev: a.context);
    expect(a.kind, 'story');

    // 내 메모
    final withMemos = HelperService(
      searchAll: _fake, version: 'korv',
      memos: (q) => [
        if ('주일 설교에서 들은 은혜'.contains(q)) (id: 'm1', title: '주일 설교', body: '주일 설교에서 들은 은혜', verses: '요한복음 3:16'),
      ],
    );
    a = await withMemos.answer('내 메모에서 은혜 찾아 줘');
    expect(a.kind, 'memo');
    expect(a.extras.single.id, 'm1');
    expect(a.extras.single.label, '내 메모 · 요한복음 3:16');
    a = await withMemos.answer('내 메모에서 스마트폰 찾아 줘');
    expect(a.kind, 'none');
    a = await withMemos.answer('은혜가 뭐예요?');
    expect(a.extras.where((e) => e.type == 'memo'), isNotEmpty);
    a = await helper.answer('내 메모 보여 줘'); // 메모를 볼 수 없는 자리
    expect(a.kind, 'none');
  });

  test('a place question points to the map, and only for a real place name', () async {
    var a = await helper.answer('베들레헴이 어디예요?');
    expect(a.kind, 'place');
    expect(a.extras.single.type, 'map');
    expect(a.extras.single.title, '베들레헴');
    expect(a.verses, isNotEmpty);
    expect(a.verses.first.text, contains('베들레헴'));
    a = await helper.answer('시내 산은 어디에 있어요');
    expect(a.kind, 'place');
    expect(a.text, contains('추정 위치')); // 견해가 갈리는 곳은 그렇게 말한다
    a = await helper.answer('가이사랴 빌립보 지도');
    expect(a.extras.single.title, '가이사랴 빌립보');
    // 곳 이름이 아니면 지도로 답하지 않는다 ('단어'의 '단', 지도에 없는 곳)
    a = await helper.answer('이 단어는 어디서 왔어요');
    expect(a.kind, isNot('place'));
    a = await helper.answer('엠마오가 어디예요?');
    expect(a.kind, isNot('place'));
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
