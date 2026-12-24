// 성경 지도: 자료가 지도 안에 있고 구절이 실제로 있는지, 곳을 누르면 그 곳이 나오는 절이 본문 그대로 뜨는지.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/pages/bible_map_page.dart';
import 'package:bible_app/pages/dictionary_catalog.dart';
import 'package:bible_app/pages/sheets/reading_chrome.dart';
import 'package:bible_app/services/map_service.dart';

/// 창을 끝까지 올려 아래쪽 줄까지 그리게 한다 (목록은 보이는 줄만 만든다)
Future<void> _toEnd(WidgetTester t, Key sheet) async {
  for (var i = 0; i < 4; i++) {
    await t.drag(find.byKey(sheet), const Offset(0, -300));
    await t.pumpAndSettle();
  }
}

// 시험에서는 누를 때 번지는 그림(셰이더)을 쓰지 않는다
final _plain = ThemeData(splashFactory: NoSplash.splashFactory);

void main() {
  test('places that share a name with another place say which one the map shows', () {
    final j = jsonDecode(File('assets/data/map_places.json').readAsStringSync()) as Map;
    final places = {
      for (final e in j['places'] as List) (e as Map)['name'] as String: e['note'] as String?
    };
    // 곳 이름 → 한 줄이 맨 먼저 말하는 것(지도의 점이 어느 곳인지) · 다른 곳으로 꼽는 절
    const want = {
      '베들레헴': ('유다 베들레헴이에요.', ['여호수아 19:15']),
      '베다니': ('예루살렘 가까이 있는 베다니예요.', ['요한복음 1:28']),
      '미스바': ('베냐민 땅의 미스바예요.', ['창세기 31장', '사사기 10–11장', '여호수아 11:3']),
      '라마': ('베냐민 땅의 라마예요.', ['여호수아 19장', '열왕기하 8:29']),
      '고센': ('애굽의 고센 땅이에요.', ['여호수아 10:41·11:16', '15:51']),
      '하솔': ('납달리 땅의 하솔이에요.', ['여호수아 15장', '느헤미야 11:33', '예레미야 49:28–33']),
      '벧세메스': ('유다의 벧세메스예요.', ['여호수아 19:22', '사사기 1:33', '예레미야 43:13']),
      '디본': ('모압 땅의 디본이에요.', ['느헤미야 11:25']),
      '이스르엘': ('잇사갈 땅의 이스르엘이에요.', ['여호수아 15:56']),
    };
    for (final e in want.entries) {
      final note = places[e.key];
      expect(note, isNotNull, reason: '${e.key}: 같은 이름의 다른 곳이 있다');
      expect(note, startsWith(e.value.$1), reason: e.key);
      for (final r in e.value.$2) {
        expect(note, contains(r), reason: e.key);
      }
    }
    // 다른 곳으로 꼽은 절은 지도의 그 곳 절로 세지 않는다 (장마다 나오는 곳에도 없다)
    final chapters =
        (jsonDecode(File('assets/data/map_chapters.json').readAsStringSync()) as Map)['chapters'] as Map;
    bool has(String key, String name) =>
        ((chapters[key] as List?) ?? const []).any((e) => (e as List)[0] == name);
    expect(has('john:1', '베다니'), isFalse);
    expect(has('genesis:31', '미스바'), isFalse);
    expect(has('judges:11', '미스바'), isFalse);
    expect(has('2kings:8', '라마'), isFalse);
    expect(has('joshua:10', '고센'), isFalse);
    expect(has('joshua:15', '하솔'), isFalse);
    expect(has('jeremiah:49', '하솔'), isFalse);
    expect(has('jeremiah:43', '벧세메스'), isFalse);
    expect(has('nehemiah:11', '디본'), isFalse);
    expect(has('joshua:15', '이스르엘'), isFalse);
    expect(has('joshua:19', '이스르엘'), isTrue);
    expect(has('joshua:19', '베들레헴'), isFalse);
    expect(has('ruth:1', '베들레헴'), isTrue);
  });

  test('Jeremiah 49:38 reads 엘람 and the chapter does not list 엘림', () {
    final verses = jsonDecode(File('assets/bible/korv/jeremiah/49.json').readAsStringSync()) as List;
    expect(verses[37], startsWith('내가 나의 위를 엘람에 베풀고'));
    for (var v = 34; v <= 39; v++) {
      expect(verses[v - 1], contains('엘람'), reason: '렘 49:$v');
      expect(verses[v - 1], isNot(contains('엘림')), reason: '렘 49:$v');
    }
    final chapters =
        (jsonDecode(File('assets/data/map_chapters.json').readAsStringSync()) as Map)['chapters'] as Map;
    expect(((chapters['jeremiah:49'] as List?) ?? const []).map((e) => (e as List)[0]),
        isNot(contains('엘림')));
    final places = (jsonDecode(File('assets/data/map_places.json').readAsStringSync()) as Map)['places'] as List;
    final elim = places.firstWhere((e) => (e as Map)['name'] == '엘림') as Map;
    expect((elim['refs'] as List).where((r) => (r as String).startsWith('jeremiah:')), isEmpty);
    expect(elim['count'], 4); // 출 15:27 · 16:1 · 민 33:9 · 33:10
  });

  test("dictionary articles open the map only for the place the map shows", () {
    final places = [
      for (final e in (jsonDecode(File('assets/data/map_places.json').readAsStringSync()) as Map)['places'] as List)
        MapPlace.fromJson(e as Map<String, dynamic>)
    ];
    final names = (jsonDecode(File('assets/data/bible_names_ko.json').readAsStringSync()) as Map)['entries'] as List;
    final dict =
        (jsonDecode(File('assets/data/bible_dictionary_ko.json').readAsStringSync()) as Map)['entries'] as List;
    MapPlace? link(Map e) => mapPlaceForArticle(places,
        title: e['title'] as String, term: e['term'] as String, key: e['key'] as String? ?? '');
    // 이스르엘 기사 둘: 잇사갈 땅의 이스르엘만 지도로, 유다 산지의 이스르엘은 단추가 없다
    final jezreel = [for (final e in names) if ((e as Map)['title'] == '이스르엘' && e['category'] == 'place') e];
    expect(jezreel.length, 2);
    final north = jezreel.firstWhere((e) => e['key'] == 'Jezreel@Jos.19.18-Hos');
    final south = jezreel.firstWhere((e) => e['key'] == 'Jezreel@Jos.15.56-2Sa');
    expect(south['summary'], contains('유다'));
    expect(link(north)?.name, '이스르엘');
    expect(link(north)!.refs, contains('joshua:19:18'));
    expect(link(south), isNull);
    // 같은 이름의 지명 기사 둘이 지도의 한 곳으로 가지 않는다
    final seen = <String, String>{};
    var linked = 0;
    for (final e in [...dict, ...names]) {
      if ((e as Map)['category'] != 'place') continue;
      final p = link(e);
      if (p == null) continue;
      linked++;
      final id = '${e['key'] ?? e['id']}';
      expect(seen[p.name], isNull, reason: '${p.name}: ${seen[p.name]} · $id');
      seen[p.name] = id;
      // 인물·지명 자료의 성읍 기사는 자료의 자리가 지도의 점과 가까워야 한다 (땅 이름은 대표 점이 달라 빼고 봄)
      final c = e['coords'] as List?;
      if (c != null && p.kind == 'city') {
        expect((c[0] as num).toDouble(), closeTo(p.lat, 0.3), reason: id);
        expect((c[1] as num).toDouble(), closeTo(p.lon, 0.3), reason: id);
      }
    }
    expect(linked, 69);
  });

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
    // 같은 이름의 다른 곳이 있는 곳은 한 줄로 알린다
    expect(of('놉').note, contains('애굽'));
    expect(of('립나').note, contains('하맛'));
    expect(of('예루살렘').note, isNull);
    // '성경에 n절'은 개역한글 본문에서 센 수 — 보여 주는 절보다 적을 수 없다
    for (final p in places) {
      expect(p.count, greaterThanOrEqualTo(p.refs.length), reason: p.name);
    }
    expect(of('빌라델비아').count, 2); // 계 1:11 · 3:7
    expect(of('빌라델비아').refs, contains('revelation:1:11'));
    expect(of('아벨싯딤').kindLabel, '진 친 곳');
  });

  test('verses that are not about the place are left out', () {
    final chapters =
        (jsonDecode(File('assets/data/map_chapters.json').readAsStringSync()) as Map)['chapters'] as Map;
    bool has(String key, String name) =>
        ((chapters[key] as List?) ?? const []).any((e) => (e as List)[0] == name);
    expect(has('genesis:49', '실로'), isFalse, reason: "창 49:10 '실로가 오시기까지'는 성읍이 아니다");
    expect(has('ezekiel:27', '단'), isFalse, reason: "겔 27:19는 '워단'");
    expect(has('revelation:21', '예루살렘'), isFalse, reason: '새 예루살렘');
    expect(has('revelation:3', '예루살렘'), isFalse);
    expect(has('hebrews:12', '예루살렘'), isFalse);
    expect(has('revelation:11', '애굽'), isFalse);
    // 진짜 그 곳인 절은 그대로
    expect(has('joshua:18', '실로'), isTrue);
    expect(has('genesis:14', '단'), isTrue);
    expect(has('genesis:35', '벧엘'), isTrue);
    expect(has('revelation:1', '빌라델비아'), isTrue);
    final places = (jsonDecode(File('assets/data/map_places.json').readAsStringSync()) as Map)['places'] as List;
    final shiloh = places.firstWhere((e) => (e as Map)['name'] == '실로') as Map;
    expect(shiloh['refs'], isNot(contains('genesis:49:10')));
    // 한두 글자 이름은 낱말 첫머리에 있을 때만 — 보여 주는 절마다 확인
    final hangul = RegExp('[가-힣]');
    for (final e in places) {
      final name = (e as Map)['name'] as String;
      if (name.contains(' ') || name.length > 2) continue;
      for (final r in e['refs'] as List) {
        final x = (r as String).split(':');
        final text = (jsonDecode(File('assets/bible/korv/${x[0]}/${x[1]}.json').readAsStringSync())
            as List)[int.parse(x[2]) - 1] as String;
        var ok = false;
        for (var i = text.indexOf(name); i >= 0; i = text.indexOf(name, i + 1)) {
          if (i == 0 || !hangul.hasMatch(text[i - 1])) ok = true;
        }
        expect(ok, isTrue, reason: '$name $r');
      }
    }
  });

  testWidgets('view chips never throw, whatever the height of the phone', (t) async {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.runAsync(MapData.load);
    // '성경의 세계'는 배율이 가장 작은 값에 걸린다 — 높이에 따라 소수 끝자리 때문에 clamp가 터지던 곳 (스무 높이에 하나쯤)
    for (var h = 800.0; h <= 900; h++) {
      await t.binding.setSurfaceSize(Size(360, h));
      await t.pumpWidget(MaterialApp(theme: _plain, home: BibleMapPage(key: ValueKey(h))));
      for (var i = 0; i < 40 && find.byKey(const ValueKey('map-viewer')).evaluate().isEmpty; i++) {
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 25)));
        await t.pump();
      }
      final chip = find.byKey(const ValueKey('map-view-성경의 세계'));
      await t.ensureVisible(chip);
      await t.pump();
      await t.tap(chip);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(t.takeException(), isNull, reason: '높이 $h');
    }
  });

  testWidgets('opening a place on a wide screen stays within the zoom limit', (t) async {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
    await t.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.runAsync(MapData.load);
    await t.pumpWidget(MaterialApp(theme: _plain, home: const BibleMapPage(focus: '수가')));
    for (var i = 0; i < 40 && find.byKey(const ValueKey('map-viewer')).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 25)));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    final v = t.widget<InteractiveViewer>(find.byKey(const ValueKey('map-viewer')));
    expect(v.transformationController!.value.storage[0], lessThanOrEqualTo(v.maxScale));
    // 짧은 이름은 '더 찾아보기'를 두지 않는다
    expect(find.byKey(const ValueKey('map-place-sheet')), findsOneWidget);
    await _toEnd(t, const ValueKey('map-place-sheet'));
    expect(find.byKey(const ValueKey('map-place-search')), findsNothing);
  });

  testWidgets('a place that shares its name with another place says which one it is', (t) async {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
    await t.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.runAsync(MapData.load);
    await t.pumpWidget(MaterialApp(
        theme: ThemeData.dark().copyWith(splashFactory: NoSplash.splashFactory),
        home: const BibleMapPage(focus: '립나')));
    for (var i = 0; i < 40 && find.byKey(const ValueKey('map-viewer')).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 25)));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('map-place-note')), findsOneWidget);
    expect(find.textContaining('여호수아 10장의 유다 성읍 립나는 다른 곳이에요'), findsOneWidget);
    await _toEnd(t, const ValueKey('map-place-sheet'));
    expect(find.byKey(const ValueKey('map-place-search')), findsNothing);
    expect(t.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets('find a place in the list and read its verses (${dark ? 'dark' : 'light'})', (t) async {
      SharedPreferences.setMockInitialValues({});
      rootBundle.clear();
      await t.binding.setSurfaceSize(const Size(375, 812));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.runAsync(MapData.load);
      await t.pumpWidget(MaterialApp(
          theme: (dark ? ThemeData.dark() : ThemeData.light())
              .copyWith(splashFactory: NoSplash.splashFactory),
          home: const BibleMapPage()));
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
      // 스불론 땅에도 베들레헴이 있어서 어느 곳인지 한 줄로 알린다 (본문과 다른 칸)
      expect(find.byKey(const ValueKey('map-place-note')), findsOneWidget);
      expect(find.textContaining('유다 베들레헴이에요. 여호수아 19:15의 스불론 땅 베들레헴은 다른 곳이에요.'),
          findsOneWidget);
      // 절 글은 본문 그대로
      for (var i = 0; i < 30 && find.textContaining('베들레헴', findRichText: true).evaluate().length < 2; i++) {
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
        await t.pump();
      }
      expect(find.textContaining('곧 베들레헴 길에 장사되었고'), findsOneWidget); // 창 35:19
      await _toEnd(t, const ValueKey('map-place-sheet'));
      expect(find.byKey(const ValueKey('map-place-search')), findsOneWidget); // 세 글자 넘는 이름은 더 찾아보기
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

  test('routes: every stop is on the map and its verse names the place', () {
    final places = {
      for (final e in (jsonDecode(File('assets/data/map_places.json').readAsStringSync()) as Map)['places'] as List)
        (e as Map)['name'] as String
    };
    final routes = (jsonDecode(File('assets/data/map_routes.json').readAsStringSync()) as Map)['routes'] as List;
    expect(routes.length, 5);
    expect([for (final r in routes) (r as Map)['id']], ['paul1', 'paul2', 'paul3', 'rome', 'exodus']);
    // 본문에서 찾는 말 — 곳 이름이 본문 표기와 다른 곳만 (build_routes.py와 같다)
    const findAs = {'시내 산': '시내 광야', '가데스 바네아': '가데스', '비시디아 안디옥': '안디옥'};
    const order = ['numbers', 'joshua', 'acts']; // 책 차례
    for (final r in routes) {
      final stops = (r as Map)['stops'] as List;
      final exodus = r['id'] == 'exodus';
      expect(stops.length, greaterThan(5), reason: r['name'] as String);
      expect(r['basis'], exodus ? '민수기 33장에 나오는 순서' : '사도행전에 나오는 순서');
      var last = 0;
      for (final s in stops) {
        final place = (s as Map)['place'] as String;
        expect(places, contains(place));
        final x = (s['ref'] as String).split(':');
        expect(order, contains(x[0]), reason: '$place ${s['ref']}');
        if (!exodus) expect(x[0], 'acts');
        final verses = jsonDecode(File('assets/bible/korv/${x[0]}/${x[1]}.json').readAsStringSync()) as List;
        final text = verses[int.parse(x[2]) - 1] as String;
        expect(text, contains(findAs[place] ?? place), reason: '$place ${s['ref']}');
        // 본문 순서대로 (로마로 가는 길의 첫 곳만 앞 장에서 이름을 가져옴)
        final at = order.indexOf(x[0]) * 1000000 + int.parse(x[1]) * 1000 + int.parse(x[2]);
        expect(at, greaterThanOrEqualTo(last), reason: '$place ${s['ref']}');
        last = at;
      }
    }
    // 로마로 가는 길: 적어 둔 범위가 첫 곳의 절(행 25:4)부터다
    final rome = routes.firstWhere((r) => (r as Map)['id'] == 'rome') as Map;
    expect(rome['range'], '행 25:4–28:16');
    expect(((rome['stops'] as List).first as Map)['ref'], 'acts:25:4');

    // 출애굽 길: 민수기 33장 차례대로, 마지막은 요단을 건넌 뒤 길갈 (수 4:19)
    final ex = routes.last as Map;
    expect(ex['name'], '출애굽 길');
    expect(ex['range'], '민 33:3–49 · 수 4:19');
    expect(ex['note'], contains('견해가 갈려요'));
    final stops = [for (final s in ex['stops'] as List) (s as Map)];
    expect(stops.first['place'], '라암셋');
    expect(stops.last['place'], '길갈');
    expect(stops.last['ref'], 'joshua:4:19');
    for (final s in stops.take(stops.length - 1)) {
      expect(s['ref'] as String, startsWith('numbers:33:'), reason: s['place'] as String);
    }
    // 진 친 곳이 아닌 이름과, 본문이 가리키는 곳이 확실하지 않은 곳은 잇지 않는다
    for (final no in ['여리고', '에돔', '모압', '애굽', '고센', '헤스본', '느보 산']) {
      expect(stops.map((s) => s['place']), isNot(contains(no)));
    }
  });

  testWidgets('pick the Exodus route: its note and the guessed stops are marked', (t) async {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
    await t.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.runAsync(MapData.load);
    await t.pumpWidget(MaterialApp(theme: _plain, home: const BibleMapPage()));
    for (var i = 0; i < 40 && find.byKey(const ValueKey('map-viewer')).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 25)));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(find.text('성경 속 길'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('map-routes')));
    await t.pumpAndSettle();
    expect(find.text('성경 속 길'), findsNWidgets(2)); // 단추 + 창 제목
    expect(find.textContaining('본문에 이름이 나오는 순서대로'), findsOneWidget);
    expect(find.text('행 25:4–28:16 · 들른 곳 9'), findsOneWidget);
    await _toEnd(t, const ValueKey('map-route-paul1'));
    expect(find.text('민 33:3–49 · 수 4:19 · 들른 곳 12'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('map-route-exodus')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('map-route-bar')), findsOneWidget);
    expect(find.textContaining('점선은 민수기 33장에 나오는 순서 · 실제 길 모양은 아니에요'), findsOneWidget);
    expect(find.textContaining('OpenBible.info (CC BY 4.0)'), findsOneWidget, reason: '출처 표시는 늘 보인다');
    expect(t.takeException(), isNull);

    await t.tap(find.byKey(const ValueKey('map-route-stops')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('map-route-note')), findsOneWidget);
    expect(find.textContaining('홍해를 건넌 자리와 여러 곳의 위치는 견해가 갈려요'), findsOneWidget);
    expect(find.text('라암셋'), findsOneWidget);
    expect(find.byKey(const ValueKey('map-stop-guess-0')), findsOneWidget); // 라암셋은 추정 위치
    expect(find.textContaining('추정'), findsWidgets);
    // 사도행전이 아닌 책의 절도 본문 그대로 뜬다 (민 33:3)
    for (var i = 0; i < 40 && find.textContaining('라암셋에서 발행하였으니').evaluate().isEmpty; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 25)));
      await t.pump();
    }
    expect(find.textContaining('라암셋에서 발행하였으니'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets("draw one of Paul's routes and read its stops in order", (t) async {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
    await t.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.runAsync(MapData.load);
    await t.pumpWidget(MaterialApp(
        theme: ThemeData.dark().copyWith(splashFactory: NoSplash.splashFactory),
        home: const BibleMapPage()));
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
    expect(find.textContaining('점선은 사도행전에 나오는 순서 · 실제 길 모양은 아니에요'), findsOneWidget);
    expect(find.textContaining('OpenBible.info (CC BY 4.0)'), findsOneWidget, reason: '출처 표시는 늘 보인다');
    expect(t.takeException(), isNull);

    await t.tap(find.byKey(const ValueKey('map-route-stops')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('map-route-sheet')), findsOneWidget);
    expect(find.byKey(const ValueKey('map-route-note')), findsNothing);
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
        theme: _plain,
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
