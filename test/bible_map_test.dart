// 성경 지도: 자료가 지도 안에 있고 구절이 실제로 있는지, 곳을 누르면 그 곳이 나오는 절이 본문 그대로 뜨는지.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/pages/bible_map_page.dart';
import 'package:bible_app/pages/sheets/reading_chrome.dart';
import 'package:bible_app/services/map_service.dart';

void main() {
  test('every place sits on the map and names a real verse that contains it', () {
    final j = jsonDecode(File('assets/data/map_places.json').readAsStringSync()) as Map;
    final places = [for (final e in j['places'] as List) MapPlace.fromJson(e as Map<String, dynamic>)];
    expect(places.length, greaterThan(120));
    expect(places.map((p) => p.name).toSet().length, places.length, reason: '이름이 겹치지 않는다');
    for (final p in places) {
      expect(p.lon, inInclusiveRange(MapData.west, MapData.east), reason: p.name);
      expect(p.lat, inInclusiveRange(MapData.south, MapData.north), reason: p.name);
      expect(p.refs, isNotEmpty, reason: p.name);
      for (final r in p.refs) {
        final x = r.split(':');
        final f = File('assets/bible/korv/${x[0]}/${x[1]}.json');
        expect(f.existsSync(), isTrue, reason: '${p.name} $r');
        final verses = jsonDecode(f.readAsStringSync()) as List;
        expect(int.parse(x[2]), inInclusiveRange(1, verses.length), reason: '${p.name} $r');
      }
    }
    // 잘 알려진 자리 몇 곳 (예루살렘은 염해 서쪽, 갈릴리 바다 남쪽 · 로마는 훨씬 서쪽)
    MapPlace of(String n) => places.firstWhere((p) => p.name == n);
    expect(of('예루살렘').lat, closeTo(31.78, 0.05));
    expect(of('예루살렘').lon, closeTo(35.23, 0.05));
    expect(of('베들레헴').lat, lessThan(of('예루살렘').lat));
    expect(of('나사렛').lat, greaterThan(of('사마리아').lat));
    expect(of('로마').lon, lessThan(of('아덴').lon));
    expect(of('바벨론').lon, greaterThan(of('다메섹').lon));
    // 견해가 갈리는 곳은 추정으로 표시한다
    expect(of('시내 산').guess, isTrue);
    expect(of('예루살렘').guess, isFalse);
  });

  for (final dark in [false, true]) {
    testWidgets('find a place in the list and read its verses (${dark ? 'dark' : 'light'})', (t) async {
      SharedPreferences.setMockInitialValues({});
      rootBundle.clear();
      await t.binding.setSurfaceSize(const Size(375, 812));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.runAsync(MapData.load);
      await t.pumpWidget(MaterialApp(
          theme: dark ? ThemeData.dark() : ThemeData.light(), home: const BibleMapPage()));
      for (var i = 0; i < 40 && find.byKey(const ValueKey('map-viewer')).evaluate().isEmpty; i++) {
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 25)));
        await t.pump();
      }
      expect(find.byKey(const ValueKey('map-viewer')), findsOneWidget);
      expect(t.takeException(), isNull);

      // 보는 범위 바꾸기
      await t.ensureVisible(find.byKey(const ValueKey('map-view-성경의 세계')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('map-view-성경의 세계')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);

      // 옆으로 민 단추 줄을 처음으로 되돌린다
      await t.drag(find.byKey(const ValueKey('map-view-성경의 세계')), const Offset(400, 0));
      await t.pumpAndSettle();
      // 곳 찾기 → 베들레헴
      await t.tap(find.byKey(const ValueKey('map-list')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('map-list-field')), '베들');
      await t.pump();
      expect(find.byKey(const ValueKey('map-list-예루살렘')), findsNothing);
      await t.tap(find.byKey(const ValueKey('map-list-베들레헴')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('map-place-sheet')), findsOneWidget);
      expect(find.textContaining('성읍 · Bethlehem'), findsOneWidget);
      // 절 글은 본문 그대로
      for (var i = 0; i < 30 && find.textContaining('베들레헴', findRichText: true).evaluate().length < 2; i++) {
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
        await t.pump();
      }
      expect(find.textContaining('곧 베들레헴 길에 장사되었고'), findsOneWidget); // 창 35:19
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('a guessed place says so', (t) async {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
    await t.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.runAsync(MapData.load);
    await t.pumpWidget(const MaterialApp(home: BibleMapPage(focus: '시내 산')));
    for (var i = 0; i < 40 && find.byKey(const ValueKey('map-viewer')).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 25)));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('map-place-sheet')), findsOneWidget);
    expect(find.textContaining('추정 위치'), findsWidgets);
  });

  test("Paul's routes: every stop is on the map and its verse names the place", () {
    final places = {
      for (final e in (jsonDecode(File('assets/data/map_places.json').readAsStringSync()) as Map)['places'] as List)
        (e as Map)['name'] as String
    };
    final routes = (jsonDecode(File('assets/data/map_routes.json').readAsStringSync()) as Map)['routes'] as List;
    expect(routes.length, 4);
    for (final r in routes) {
      final stops = (r as Map)['stops'] as List;
      expect(stops.length, greaterThan(5), reason: r['name'] as String);
      var last = 0;
      for (final s in stops) {
        final place = (s as Map)['place'] as String;
        expect(places, contains(place));
        final x = (s['ref'] as String).split(':');
        expect(x[0], 'acts');
        final verses = jsonDecode(File('assets/bible/korv/acts/${x[1]}.json').readAsStringSync()) as List;
        final text = verses[int.parse(x[2]) - 1] as String;
        expect(text, contains(place.split(' ').last), reason: '$place ${s['ref']}');
        // 본문 순서대로 (로마로 가는 길의 첫 곳만 앞 장에서 이름을 가져옴)
        final at = int.parse(x[1]) * 1000 + int.parse(x[2]);
        expect(at, greaterThanOrEqualTo(last), reason: '$place ${s['ref']}');
        last = at;
      }
    }
  });

  testWidgets("draw one of Paul's routes and read its stops in order", (t) async {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
    await t.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.runAsync(MapData.load);
    await t.pumpWidget(MaterialApp(theme: ThemeData.dark(), home: const BibleMapPage()));
    for (var i = 0; i < 40 && find.byKey(const ValueKey('map-viewer')).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 25)));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('map-route-bar')), findsNothing);
    await t.tap(find.byKey(const ValueKey('map-routes')));
    await t.pumpAndSettle();
    expect(find.textContaining('실제로 다닌 길의 모양이 아니에요'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('map-route-paul1')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('map-route-bar')), findsOneWidget);
    expect(find.text('행 13:1–14:28'), findsOneWidget);
    expect(find.textContaining('실제 길 모양은 아니에요'), findsOneWidget);
    expect(find.textContaining('OpenBible.info (CC BY 4.0)'), findsOneWidget, reason: '출처 표시는 늘 보인다');
    expect(t.takeException(), isNull);

    await t.tap(find.byKey(const ValueKey('map-route-stops')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('map-route-sheet')), findsOneWidget);
    expect(find.text('실루기아'), findsOneWidget);
    for (var i = 0; i < 40 && find.textContaining('실루기아에 내려가').evaluate().isEmpty; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 25)));
      await t.pump();
    }
    expect(find.textContaining('실루기아에 내려가'), findsOneWidget); // 행 13:4 본문 그대로
    await t.tap(find.text('실루기아'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('map-place-sheet')), findsOneWidget);
    Navigator.of(t.element(find.byKey(const ValueKey('map-place-sheet')))).pop();
    await t.pumpAndSettle();

    await t.tap(find.byKey(const ValueKey('map-route-close')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('map-route-bar')), findsNothing);
    expect(t.takeException(), isNull);
  });
  test('places listed for a chapter are on the map and the verse is in that chapter', () {
    final places = {
      for (final e in (jsonDecode(File('assets/data/map_places.json').readAsStringSync()) as Map)['places'] as List)
        (e as Map)['name'] as String
    };
    final chapters =
        (jsonDecode(File('assets/data/map_chapters.json').readAsStringSync()) as Map)['chapters'] as Map;
    expect(chapters.length, greaterThan(500));
    chapters.forEach((key, list) {
      final x = (key as String).split(':');
      final f = File('assets/bible/korv/${x[0]}/${x[1]}.json');
      expect(f.existsSync(), isTrue, reason: key);
      final verses = jsonDecode(f.readAsStringSync()) as List;
      var last = 0;
      for (final e in list as List) {
        expect(places, contains(e[0]), reason: '$key ${e[0]}');
        expect(e[1], inInclusiveRange(1, verses.length), reason: '$key ${e[0]}');
        expect(e[1], greaterThanOrEqualTo(last), reason: '$key 절 차례');
        last = e[1] as int;
      }
    });
    // 룻 1:1 '베들레헴', '모압' — 본문에 그 이름이 있다
    final ruth = jsonDecode(File('assets/bible/korv/ruth/1.json').readAsStringSync()) as List;
    for (final e in chapters['ruth:1'] as List) {
      expect(ruth[(e[1] as int) - 1] as String, contains(e[0]));
    }
    expect(chapters.containsKey('psalms:23'), isFalse);
  });

  testWidgets('chapter end lists the places in this chapter and opens the map', (t) async {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
    await t.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.runAsync(MapData.load);
    await t.runAsync(() => MapChapters.of('ruth', 1));
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: ChapterEndSection(
      bookKey: 'ruth', chapter: 1, totalChapters: 4, isDark: false,
      primary: const Color(0xFF1B4F72), onHymns: () {}, onCommentary: () {}, onNext: () {},
    )))));
    final card = find.byKey(const ValueKey('chapter-places'));
    for (var i = 0; i < 80 && card.evaluate().isEmpty; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 25)));
      await t.pump();
    }
    expect(card, findsOneWidget);
    expect(find.text('지도 · 곳 2'), findsOneWidget);
    expect(find.text('베들레헴 · 모압'), findsOneWidget);
    await t.ensureVisible(card);
    await t.tap(card);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('chapter-places-sheet')), findsOneWidget);
    expect(find.text('1절'), findsNWidgets(2));
    await t.tap(find.byKey(const ValueKey('chapter-place-베들레헴')));
    for (var i = 0; i < 60 && find.byKey(const ValueKey('map-viewer')).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 25)));
      await t.pump();
    }
    expect(find.byKey(const ValueKey('map-viewer')), findsOneWidget);
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey('chapter-places-sheet')), findsNothing);
    expect(t.takeException(), isNull);
  });
}
