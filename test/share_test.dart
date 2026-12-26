// '나눔' 탭: 오늘의 말씀이 날마다 바뀌고, 소식과 내 기록이 함께 보인다.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/pages/daily_note_page.dart';
import 'package:bible_app/pages/share_page.dart';
import 'package:bible_app/services/ccm_service.dart';
import 'package:bible_app/services/daily_note_service.dart';
import 'package:bible_app/services/news_service.dart';

// 이 PC의 시험 환경에서는 물결 효과 셰이더(ink_sparkle)를 읽지 못해 처음 누를 때 시험이 깨진다 → 물결 없이
final _plain = ThemeData(splashFactory: NoSplash.splashFactory);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // 한 번 읽은 자료를 두 시험이 함께 쓰므로 미리 읽어 둔다
  setUpAll(() => DailyVerse.forDay(DateTime(2026, 12, 18), 'korv'));

  test('every daily verse exists and each one comes up once per round', () {
    final list = jsonDecode(File('assets/data/daily_verses.json').readAsStringSync()) as List;
    expect(list.length, 365); // 하루에 하나씩 한 해
    // 처음 174절은 제자리에 (차례가 바뀌면 날마다 나오는 절이 뒤섞인다)
    expect('${list.first}', '{book: genesis, ch: 1, v1: 1, v2: 1}');
    expect('${list[173]}', '{book: revelation, ch: 22, v1: 20, v2: 20}');
    // 가운데 것들도 그대로인지: 174절을 차례대로 이은 글 (하나라도 바뀌거나 자리를 옮기면 달라진다)
    final first = [
      for (final r in list.take(174)) '${r['book']} ${r['ch']}:${r['v1']}-${r['v2']}'
    ].join('|');
    var sum = 0x811c9dc5; // FNV-1a 32비트
    for (final c in first.codeUnits) {
      sum = ((sum ^ c) * 0x01000193) & 0xffffffff;
    }
    expect(first.length, 2732);
    expect(sum, 4074943656);
    const spots = {27: 'psalms 34:18-18', 60: 'proverbs 22:6-6', 99: 'john 1:1-1', 139: 'ephesians 2:8-9'};
    for (final at in spots.entries) {
      expect(first.split('|')[at.key], at.value);
    }
    List chapter(String version, r) =>
        jsonDecode(File('assets/bible/$version/${r['book']}/${r['ch']}.json').readAsStringSync()) as List;
    bool blank(v) => v.toString().trim().length < 2; // '' 또는 和合本의 'a' = 합쳐진 절
    var mismatched = 0;
    for (var i = 0; i < list.length; i++) {
      final r = list[i];
      final verses = chapter('korv', r);
      final v1 = r['v1'] as int, v2 = r['v2'] as int;
      expect(v2 - v1, inInclusiveRange(0, 2), reason: '$r'); // 세 절까지
      final parts = [for (var v = v1; v <= v2; v++) verses[v - 1].toString().trim()];
      for (final t in parts) {
        expect(t, isNotEmpty, reason: '$r');
      }
      // 처음 174절은 230자, 새로 넣은 절은 200자까지
      expect(parts.join(' ').length, lessThanOrEqualTo(i < 174 ? 230 : 200), reason: '$r');
      // 앱은 읽는 번역본에서 같은 번호의 절을 꺼낸다 → 세 번역본에서 같은 말씀이어야 한다
      // (고후 13:13: 개역한글은 축도, KJV·和合本은 문안 인사 — 넣으면 안 됨)
      final kjv = chapter('kjv', r), chiun = chapter('chiun', r);
      for (final other in [verses, kjv, chiun]) {
        for (var v = v1 - 1; v <= v2 + 1; v++) {
          if (v < 1 || v > other.length) {
            expect(v < v1 || v > v2, isTrue, reason: '$r: 없는 절');
            continue;
          }
          expect(blank(other[v - 1]), isFalse, reason: '$r: $v절(고른 절이나 바로 옆 절)이 빈 절');
        }
      }
      if (verses.length != kjv.length || verses.length != chiun.length) {
        mismatched++;
        // 절 수가 다른 장은 읽어서 확인한 이 한 곳뿐 (KJV 요삼은 14절까지, 11절은 같은 말씀)
        expect('${r['book']} ${r['ch']}:$v1-$v2', '3john 1:11-11');
        expect(kjv[10].toString(), startsWith('Beloved, follow not that which is evil'));
      }
    }
    expect(mismatched, lessThanOrEqualTo(1));
    expect(
        list.any((r) => r['book'] == '2corinthians' && r['ch'] == 13 && (r['v2'] as int) >= 12), isFalse);
    // 같은 절이 두 번 나오거나 범위가 겹치지 않는다
    for (var i = 0; i < list.length; i++) {
      for (var j = i + 1; j < list.length; j++) {
        final a = list[i], b = list[j];
        if (a['book'] != b['book'] || a['ch'] != b['ch']) continue;
        expect((a['v1'] as int) <= (b['v2'] as int) && (b['v1'] as int) <= (a['v2'] as int), isFalse,
            reason: '$a / $b');
      }
    }
    // 성경 전체에 고르게: 구약·신약이 반반쯤, 시편이 다섯에 하나를 넘지 않는다
    expect({for (final r in list) r['book']}.length, greaterThanOrEqualTo(60));
    const nt = {
      'matthew', 'mark', 'luke', 'john', 'acts', 'romans', '1corinthians', '2corinthians', 'galatians',
      'ephesians', 'philippians', 'colossians', '1thessalonians', '2thessalonians', '1timothy', '2timothy',
      'titus', 'philemon', 'hebrews', 'james', '1peter', '2peter', '1john', '2john', '3john', 'jude',
      'revelation'
    };
    final ntCount = list.where((r) => nt.contains(r['book'])).length;
    expect(ntCount, inInclusiveRange(165, 200)); // 365의 45~55%
    expect(list.where((r) => r['book'] == 'psalms').length, lessThan(list.length ~/ 5));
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
    testWidgets('share tab shows the verse, news and the card maker (${dark ? 'dark' : 'light'})', (tester) async {
      SharedPreferences.setMockInitialValues({});
      NewsService().parse(File('assets/data/news.json').readAsStringSync());
      CcmService().parse(File('assets/data/ccm_feed.json').readAsStringSync());
      await tester.binding.setSurfaceSize(const Size(375, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
        theme: dark ? ThemeData.dark().copyWith(splashFactory: NoSplash.splashFactory) : ThemeData.light().copyWith(splashFactory: NoSplash.splashFactory),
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
      expect(find.byKey(const ValueKey('share-make-card')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  // 탭은 앱이 켜져 있는 동안 살아 있다 — 날이 바뀌면 오늘의 말씀과 '오늘'이 따라 바뀌어야 한다
  testWidgets('the day moves on: verse and date follow on resume, and keeping writes under the new day',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    NewsService().parse(File('assets/data/news.json').readAsStringSync());
    CcmService().parse(File('assets/data/ccm_feed.json').readAsStringSync());
    await tester.binding.setSurfaceSize(const Size(375, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var now = DateTime(2026, 12, 18, 21);
    todayClock = () => now;
    addTearDown(() => todayClock = DateTime.now);
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
    }

    final v18 = (await tester.runAsync(() => DailyVerse.forDay(DateTime(2026, 12, 18), 'korv')))!;
    final v19 = (await tester.runAsync(() => DailyVerse.forDay(DateTime(2026, 12, 19), 'korv')))!;
    final v20 = (await tester.runAsync(() => DailyVerse.forDay(DateTime(2026, 12, 20), 'korv')))!;
    expect(v19.text, isNot(v18.text));
    // 어제 적어 둔 한 장
    await DailyNotes.save(DailyNote(
        date: '2026-12-18', book: 'psalms', chapter: 23, v1: 1, v2: 1, text: '어제 적은 말씀', say: '어제'));

    await tester.pumpWidget(MaterialApp(theme: _plain, home: SharePage()));
    await settle();
    expect(find.text('12월 18일'), findsWidgets);
    expect(find.text(v18.text), findsWidgets);
    expect(find.byKey(const ValueKey('daily-today-leaf')), findsOneWidget);

    // 앱을 내려 두었다가 다음 날 돌아옴
    now = DateTime(2026, 12, 19, 8);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle();
    expect(find.text('12월 19일'), findsOneWidget);
    expect(find.text('12월 18일'), findsNothing);
    expect(find.text(v19.text), findsWidgets);
    expect(find.byKey(const ValueKey('daily-today-leaf')), findsNothing); // 오늘은 아직 안 적음
    expect(find.byKey(const ValueKey('daily-today-empty')), findsOneWidget);

    // 돌아옴 없이 날이 또 바뀐 채로 '오늘에 남기기' → 새 날에 적히고 앞 날 장은 그대로
    now = DateTime(2026, 12, 20, 0, 5);
    await tester.tap(find.text('오늘에 남기기'));
    await settle();
    await tester.tap(find.byKey(const ValueKey('daily-save')));
    await settle();
    final all = await DailyNotes.load();
    expect(all.keys.toSet(), {'2026-12-18', '2026-12-20'});
    expect(all['2026-12-18']!.text, '어제 적은 말씀');
    expect(all['2026-12-20']!.text, v19.text); // 눌렀을 때 보이던 말씀 그대로
    expect(find.text('12월 20일'), findsWidgets);
    expect(find.text(v20.text), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  // 자정을 넘기면 돌아옴 없이도 바뀐다
  testWidgets('the day moves on at midnight while the tab stays open', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(375, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var now = DateTime(2026, 12, 18, 23, 59);
    todayClock = () => now;
    addTearDown(() => todayClock = DateTime.now);
    await tester.pumpWidget(MaterialApp(theme: _plain, home: SharePage()));
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.text('12월 18일'), findsOneWidget);
    now = DateTime(2026, 12, 19, 0, 0, 2);
    await tester.pump(const Duration(minutes: 2));
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.text('12월 19일'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
