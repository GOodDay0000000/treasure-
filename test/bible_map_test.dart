// 성경 지도: 자료가 지도 안에 있고 구절이 실제로 있는지, 곳을 누르면 그 곳이 나오는 절이 본문 그대로 뜨는지.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/pages/bible_map_page.dart';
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
      await t.tap(find.byKey(const ValueKey('map-view-성경의 세계')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);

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
}
