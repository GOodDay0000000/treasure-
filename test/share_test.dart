// '나눔' 탭: 오늘의 말씀이 날마다 바뀌고, 소식과 내 기록이 함께 보인다.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/pages/share_page.dart';
import 'package:bible_app/services/ccm_service.dart';
import 'package:bible_app/services/news_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // 한 번 읽은 자료를 두 시험이 함께 쓰므로 미리 읽어 둔다
  setUpAll(() => DailyVerse.forDay(DateTime(2026, 12, 18), 'korv'));

  test('every daily verse exists and each one comes up once per round', () {
    final list = jsonDecode(File('assets/data/daily_verses.json').readAsStringSync()) as List;
    expect(list.length, greaterThan(150));
    for (final r in list) {
      final verses = jsonDecode(
          File('assets/bible/korv/${r['book']}/${r['ch']}.json').readAsStringSync()) as List;
      for (var v = r['v1'] as int; v <= (r['v2'] as int); v++) {
        expect(verses[v - 1].toString().trim(), isNotEmpty, reason: '$r');
      }
    }
    final start = DateTime(2026, 12, 18);
    final seen = {
      for (var d = 0; d < list.length; d++) DailyVerse.indexFor(start.add(Duration(days: d)), list.length)
    };
    expect(seen.length, list.length);
    expect(DailyVerse.indexFor(DateTime(2026, 12, 18, 23, 59), list.length),
        DailyVerse.indexFor(DateTime(2026, 12, 18, 0, 1), list.length));
  });

  test('news: newest first, writer and church kept, bundled file is valid', () {
    final s = NewsService();
    s.parse(File('assets/data/news.json').readAsStringSync());
    s.parse('{"items":[{"id":"a","date":"2026-12-01","title":"옛 글"},'
        '{"id":"b","date":"2026-12-17","kind":"묵상","title":"새 글","body":"본문","by":"홍길동 목사","church":"예시교회 · 예시교단","book":"john","ch":3,"v":16}]}');
    return s.items().then((items) {
      expect(items.map((e) => e.id), ['b', 'a']);
      expect(items.first.by, '홍길동 목사');
      expect(items.first.agoFrom(DateTime(2026, 12, 18, 9)), '1일 전');
      expect(items.last.kind, '소식');
    });
  });

  for (final dark in [false, true]) {
    testWidgets('share tab shows the verse, news and my records (${dark ? 'dark' : 'light'})', (tester) async {
      SharedPreferences.setMockInitialValues({});
      NewsService().parse(File('assets/data/news.json').readAsStringSync());
      CcmService().parse(File('assets/data/ccm_feed.json').readAsStringSync());
      await tester.binding.setSurfaceSize(const Size(375, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
        theme: dark ? ThemeData.dark() : ThemeData.light(),
        home: SharePage(today: DateTime(2026, 12, 18)),
      ));
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
      expect(find.byKey(const ValueKey('share-daily')), findsOneWidget);
      expect(find.textContaining('오늘의 말씀 · '), findsOneWidget);
      expect(find.byKey(const ValueKey('share-news-2026-12-18-share')), findsOneWidget);
      expect(find.text('확인됨'), findsNothing); // 보물이 쓴 글에는 붙지 않는다
      expect(find.text('새 찬양'), findsOneWidget);
      expect(find.text('말씀메모'), findsOneWidget);
      expect(find.text('어린이 성경'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
