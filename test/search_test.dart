// 통합 검색: 구절 이름 알아듣기, 본문 찾기, 한 화면에 모아 보여 주기
import 'package:bible_app/pages/dictionary_catalog.dart';
import 'package:bible_app/pages/kids_bible_page.dart';
import 'package:bible_app/pages/search_page.dart';
import 'package:bible_app/pages/sheets/treasure_icons.dart';
import 'package:bible_app/services/hymn_service.dart';
import 'package:bible_app/services/verse_search_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // 한 번 읽은 자료를 여러 시험이 함께 쓰므로 미리 읽어 둔다
  setUpAll(() => Future.wait([
        DictionaryCatalog.warmUp(), HymnService().all(),
        KidsStory.loadAll(), VerseSearch.load('korv'),
      ]));

  test('구절 이름을 알아듣는다', () {
    String? r(String q) => VerseSearch.parse(q)?.ref;
    expect(r('요 3:16'), 'john:3:16');
    expect(r('요3:16'), 'john:3:16');
    expect(r('요한복음 3장 16절'), 'john:3:16');
    expect(r('시편 23편'), 'psalms:23');
    expect(r('시 23 1'), 'psalms:23:1');
    expect(r('John 3:16'), 'john:3:16');
    expect(r('1 John 4:8'), '1john:4:8');
    expect(r('요한1서 4:8'), '1john:4:8');
    expect(r('창세기'), 'genesis:1');
    expect(r('창세기 99장'), isNull);
    expect(r('사랑'), isNull);
    expect(r('시'), isNull);
    expect(r('두려워 말라'), isNull);
  });

  testWidgets('본문에서 찾는다', (t) async {
    await t.runAsync(() async {
      final a = await VerseSearch.search('korv', '태초에 하나님이');
      expect(a.first.ref, 'genesis:1:1');
      final b = await VerseSearch.search('korv', '천지를 태초에'); // 순서가 달라도
      expect(b.map((v) => v.ref), contains('genesis:1:1'));
      expect(await VerseSearch.search('korv', '없는말없는말'), isEmpty);
    });
  });

  for (final bright in Brightness.values) {
    testWidgets('한 화면에 말씀·사전·찬송이 함께 나온다 $bright', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(360, 2400);
      addTearDown(t.view.reset);
      Future<void> settle() async {
        for (var i = 0; i < 40; i++) {
          await t.runAsync(() => Future.delayed(const Duration(milliseconds: 250)));
          await t.pump(const Duration(milliseconds: 50));
        }
      }
      await t.pumpWidget(MaterialApp(
          theme: ThemeData(brightness: bright), home: const SearchPage(initialQuery: '은혜')));
      await settle();
      expect(t.takeException(), isNull);
      expect(find.byKey(const ValueKey('search-best')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('search-best')), matching: find.text('주제별 탐구')), findsOneWidget);
      for (final tab in ['verse', 'dict', 'original']) {
        expect(find.byKey(ValueKey('search-tab-$tab')), findsOneWidget, reason: tab);
      }
      await t.tap(find.byKey(const ValueKey('search-tab-verse')));
      await t.pump();
      expect(find.byKey(const ValueKey('search-scope')), findsOneWidget);
      await t.enterText(find.byKey(const ValueKey('search-field')), '요 3:16');
      await t.pump(const Duration(milliseconds: 500));
      await settle();
      expect(find.byKey(const ValueKey('search-ref')), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('아이콘이 모두 그려진다', (t) async {
    await t.pumpWidget(MaterialApp(
        home: Wrap(children: [for (final g in TG.values) ...[TIcon(g), TIcon(g, on: true)]])));
    expect(t.takeException(), isNull);
    expect(find.byType(TIcon), findsNWidgets(TG.values.length * 2));
  });
}
