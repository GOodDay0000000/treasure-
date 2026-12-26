// 세 번째 검토에서 고친 것 (소식·새 찬양 받기, 오늘의 말씀 번역본, 폰 뒤로 버튼, CCM 구절).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/pages/main_navigation_page.dart';
import 'package:bible_app/pages/share_page.dart';
import 'package:bible_app/services/ccm_service.dart';
import 'package:bible_app/services/news_service.dart';

final _plain = ThemeData(splashFactory: NoSplash.splashFactory);

http.Response _ok(String body) => http.Response.bytes(utf8.encode(body), 200);
String _news(String title) => '{"items":[{"id":"n-$title","date":"2026-12-20","title":"$title"}]}';
String _ccm(String title) =>
    '{"items":[{"id":"v-$title","title":"$title","team":"어노인팅","published":"2026-12-20","refs":[]}]}';

Future<void> _settle(WidgetTester tester, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // 한 번 읽은 자료(오늘의 말씀 목록)를 여러 시험이 함께 쓰므로 미리 읽어 둔다
  setUpAll(() => DailyVerse.forDay(DateTime(2026, 12, 18), 'korv'));
  tearDown(() {
    NewsService().reset();
    CcmService().reset();
  });

  test('bundled ccm feed: every ref is a real chapter and verse of korv, no ref twice', () {
    final j = jsonDecode(File('assets/data/ccm_feed.json').readAsStringSync()) as Map<String, dynamic>;
    for (final it in j['items'] as List) {
      final seen = <String>{};
      for (final r in (it['refs'] as List)) {
        final f = File('assets/bible/korv/${r['book']}/${r['ch']}.json');
        expect(f.existsSync(), isTrue, reason: '$it');
        final n = (jsonDecode(f.readAsStringSync()) as List).length;
        final v1 = r['v1'] as int?, v2 = r['v2'] as int?;
        if (v1 != null) expect(v1 >= 1 && v1 <= n, isTrue, reason: '$it');
        if (v2 != null) expect(v1 != null && v2 >= v1 && v2 <= n, isTrue, reason: '$it');
        expect(seen.add('${r['book']} ${r['ch']} $v1 $v2'), isTrue, reason: '$it');
      }
    }
  });

  test('news: asks again later, sooner after a failure, and a failed or broken answer never replaces a good one',
      () async {
    SharedPreferences.setMockInitialValues({});
    final s = NewsService();
    var now = DateTime(2026, 12, 20, 9);
    var calls = 0;
    http.Response Function() answer = () => throw const SocketException('offline');
    s.clock = () => now;
    s.fetch = (_) async {
      calls++;
      return answer();
    };

    // 처음: 받지 못함 → 앱에 든 파일
    final bundled = await s.items();
    expect(calls, 1);
    expect(bundled, isNotEmpty);
    expect(s.stale, isFalse);
    await s.items();
    expect(calls, 1); // 곧바로 또 묻지는 않는다

    // 몇 분 뒤 인터넷이 돌아옴 → 다시 받는다
    now = now.add(NewsService.retryAfter);
    expect(s.stale, isTrue);
    answer = () => _ok(_news('새 소식'));
    await s.items(); // 손에 든 것을 바로 주고 뒤에서 다시 받는다
    expect((await s.items()).single.title, '새 소식');
    expect(calls, 2);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('news_feed_cache'), contains('새 소식'));

    // 잘 받은 뒤에는 한동안 그대로
    now = now.add(const Duration(minutes: 5));
    answer = () => _ok(_news('더 새 소식'));
    expect((await s.items()).single.title, '새 소식');
    expect(calls, 2);

    // 당겨서 새로 고침은 바로 받는다
    expect((await s.items(refresh: true)).single.title, '더 새 소식');
    expect(calls, 3);

    // 오래 지나 다시 물었는데 받지 못함 · 깨진 파일 · 서버 오류 → 보여 주던 것 그대로, 받아 둔 것도 그대로
    for (final bad in <http.Response Function()>[
      () => throw const SocketException('offline'),
      () => _ok('<html>not json</html>'),
      () => _ok('{"items":[{"id":1}]}'),
      () => http.Response('nope', 404),
    ]) {
      now = now.add(NewsService.freshFor);
      answer = bad;
      final before = calls;
      await s.items();
      expect((await s.items()).single.title, '더 새 소식');
      expect(calls, before + 1);
      expect(prefs.getString('news_feed_cache'), contains('더 새 소식'));
    }

    // 한꺼번에 여러 곳에서 물어도 한 번만 받는다
    now = now.add(NewsService.freshFor);
    answer = () => _ok(_news('마지막'));
    final before = calls;
    final first = await s.items(); // 손에 든 것
    expect(first.single.title, '더 새 소식');
    final both = await Future.wait([s.items(), s.items()]);
    expect(calls, before + 1);
    expect(both[0].single.title, '마지막');
    expect(both[1].single.title, '마지막');
  });

  test('ccm: same rules, and an empty feed is treated as broken', () async {
    SharedPreferences.setMockInitialValues({});
    final s = CcmService();
    var now = DateTime(2026, 12, 20, 9);
    var calls = 0;
    http.Response Function() answer = () => _ok(_ccm('새 곡'));
    s.clock = () => now;
    s.fetch = (_) async {
      calls++;
      return answer();
    };
    expect((await s.latest(3)).single.title, '새 곡');
    expect((await s.forChapter('psalms', 23)), isEmpty);
    expect(calls, 1);

    now = now.add(CcmService.freshFor);
    answer = () => _ok('{"items":[]}');
    expect((await s.songs()).single.title, '새 곡');
    expect(calls, 2);
    expect((await SharedPreferences.getInstance()).getString('ccm_feed_cache'), contains('새 곡'));

    // 받지 못한 뒤에는 몇 분 뒤에 다시 물어본다
    now = now.add(const Duration(minutes: 1));
    await s.songs();
    expect(calls, 2);
    now = now.add(CcmService.retryAfter);
    answer = () => _ok(_ccm('다음 곡'));
    await s.songs(); // 손에 든 것을 바로 주고 뒤에서 다시 받는다
    expect((await s.songs()).single.title, '다음 곡');
    expect(calls, 3);
  });

  testWidgets('share tab: coming back after a while brings newer news and songs without blanking the list',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(375, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var now = DateTime(2026, 12, 20, 9);
    var title = '처음 소식';
    for (final clockOf in [(DateTime Function() c) => NewsService().clock = c, (DateTime Function() c) => CcmService().clock = c]) {
      clockOf(() => now);
    }
    NewsService().fetch = (_) async => _ok(_news(title));
    CcmService().fetch = (_) async => _ok(_ccm('$title 곡'));

    await tester.pumpWidget(MaterialApp(theme: _plain, home: SharePage(today: DateTime(2026, 12, 20))));
    await _settle(tester);
    expect(find.text('처음 소식'), findsOneWidget);
    expect(find.text('처음 소식 곡'), findsOneWidget);

    // 금방 돌아오면 그대로
    title = '나중 소식';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _settle(tester, 4);
    expect(find.text('처음 소식'), findsOneWidget);

    // 한참 뒤에 돌아오면 새로 받는다
    now = now.add(const Duration(hours: 3));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('소식을 불러오고 있어요…'), findsNothing);
    await _settle(tester, 4);
    expect(find.text('나중 소식'), findsOneWidget);
    expect(find.text('나중 소식 곡'), findsOneWidget);
    expect(find.text('처음 소식'), findsNothing);

    // 당겨서 새로 고침
    title = '당긴 소식';
    await tester.drag(find.byKey(const ValueKey('share-daily')), const Offset(0, 1000));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await _settle(tester, 6);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('당긴 소식'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("share tab: today's verse follows the reading version", (tester) async {
    SharedPreferences.setMockInitialValues({'last_version': 'korv'});
    NewsService().parse(File('assets/data/news.json').readAsStringSync());
    CcmService().parse(File('assets/data/ccm_feed.json').readAsStringSync());
    await tester.binding.setSurfaceSize(const Size(375, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final day = DateTime(2026, 12, 18);
    final ko = (await tester.runAsync(() => DailyVerse.forDay(day, 'korv')))!;
    final en = (await tester.runAsync(() => DailyVerse.forDay(day, 'kjv')))!;
    expect(en.text, isNot(ko.text));

    await tester.pumpWidget(MaterialApp(theme: _plain, home: SharePage(today: day)));
    await _settle(tester);
    expect(find.text(ko.text), findsWidgets);

    // 설정에서 번역본을 바꾸고 돌아옴
    (await SharedPreferences.getInstance()).setString('last_version', 'kjv');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _settle(tester);
    expect(find.text(en.text), findsWidgets);
    expect(find.text(ko.text), findsNothing);

    // 복사에도 지금 번역본 글이 들어간다
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() =>
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.tap(find.text('복사').first);
    await tester.pump();
    expect(copied, startsWith(en.text));
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone back: other tabs go to the Bible tab first, pages on top still close, the Bible tab closes the app',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    NewsService().parse(File('assets/data/news.json').readAsStringSync());
    CcmService().parse(File('assets/data/ccm_feed.json').readAsStringSync());
    await tester.binding.setSurfaceSize(const Size(360, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var closed = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.pop') closed++;
      return null;
    });
    addTearDown(() =>
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

    await tester.pumpWidget(MaterialApp(theme: _plain, home: const MainNavigationPage()));
    await _settle(tester, 4);
    bool on(String tab) =>
        tester.widget<Text>(find.text(tab).last).style!.fontWeight == FontWeight.w700;

    await tester.tap(find.text('마이').last);
    await _settle(tester, 4);
    expect(on('마이'), isTrue);

    // 탭 위에 연 화면은 늘 하던 대로 닫히고 탭은 그대로
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('위에 연 화면'))));
    await tester.pumpAndSettle();
    expect(find.text('위에 연 화면'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('위에 연 화면'), findsNothing);
    expect(on('마이'), isTrue);
    expect(closed, 0);

    // 마이 탭에서 뒤로 → 성경 탭 (앱은 닫히지 않음)
    await tester.binding.handlePopRoute();
    await _settle(tester, 4);
    expect(on('마이'), isFalse);
    expect(closed, 0);

    // 성경 탭에서 뒤로 → 앱을 닫음
    await tester.binding.handlePopRoute();
    await _settle(tester, 2);
    expect(closed, 1);
    expect(tester.takeException(), isNull);
  });
}
