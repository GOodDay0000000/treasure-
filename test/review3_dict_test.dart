// 세 번째 검토 — 원어 사전 자료(잘못 붙은 헬라어·뜻에 섞인 뒤 항목) · 번호로 찾기 ·
// 주제 쪽의 낱말 수 설명 · 통계의 개역한글 본문
import 'dart:convert';
import 'dart:io';

import 'package:bible_app/pages/bible_stats_page.dart';
import 'package:bible_app/pages/dictionary_page.dart';
import 'package:bible_app/pages/sheets/study_style.dart';
import 'package:bible_app/pages/topic_page.dart';
import 'package:bible_app/services/topic_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<Map<String, dynamic>> _dict(String lang) =>
    (jsonDecode(File('assets/data/${lang}_dict.json').readAsStringSync()) as List)
        .cast<Map<String, dynamic>>();

String _verse(String version, String book, int ch, int v) =>
    '${(jsonDecode(File('assets/bible/$version/$book/$ch.json').readAsStringSync()) as List)[v - 1]}'
        .trim();

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 3; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await t.pump(const Duration(milliseconds: 400));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('원어 사전 자료', () {
    final greek = _dict('greek');
    final hebrew = _dict('hebrew');

    test('뜻·음역에 뒤 항목({번호} …)이 섞여 있지 않다', () {
      final fused = RegExp(r'\{\s*\d|\d+\}');
      for (final e in [...hebrew, ...greek]) {
        for (final k in const ['meaning', 'pronunciation']) {
          expect(fused.hasMatch('${e[k] ?? ''}'), isFalse, reason: '${e['id']} $k: ${e[k]}');
        }
      }
      // 제 뜻은 그대로 남아 있다
      String meaning(int id) => hebrew.singleWhere((e) => e['id'] == id)['meaning'] as String;
      expect(meaning(389), '오직, 또한, 아무래도, 적어도, 그러나');
      expect(meaning(3444), '구원받은 어떤 것, 구출, 번성');
      expect(meaning(7965), '행복한, 잘 있는, 안전한, 안녕');
      expect(meaning(3581), isNot(contains('3582')));
      for (final e in hebrew) {
        expect('${e['meaning'] ?? ''}'.trimRight(), '${e['meaning'] ?? ''}', reason: '${e['id']}');
      }
    });

    test('히브리어: 한 번호에 한 항목', () {
      final seen = <int>{};
      for (final e in hebrew) {
        expect(seen.add(e['id'] as int), isTrue, reason: 'H${e['id']}');
        expect(e['hebrew'], isNotNull, reason: 'H${e['id']}'); // 없으면 카드가 G로 적는다
      }
      String meaning(int id) => hebrew.singleWhere((e) => e['id'] == id)['meaning'] as String;
      expect(meaning(4205), '붕대, 상처, 묶인');
      expect(meaning(5023), '보상, 상금');
      expect(meaning(5699), '어떤 것, 차, 달구지, 전차');
      expect(meaning(6842), '뛰어 다니는 숫염소, -숫염소');
    });

    test('헬라어: 한 번호의 두 항목이 같은 헬라어·영어 뜻을 나눠 갖지 않는다', () {
      final byId = <int, List<Map<String, dynamic>>>{};
      for (final e in greek) {
        byId.putIfAbsent(e['id'] as int, () => []).add(e);
      }
      var groups = 0;
      for (final g in byId.values.where((g) => g.length > 1)) {
        groups++;
        for (final a in g) {
          for (final b in g) {
            if (identical(a, b) || a['greek'] == null) continue;
            final same = a['greek'] == b['greek'] && a['strongsDef'] == b['strongsDef'];
            expect(same && a['meaning'] != b['meaning'], isFalse,
                reason: 'G${a['id']}${a['sub']} / G${b['id']}${b['sub']}');
          }
        }
        // 헬라어·영어 뜻은 그 낱말이 맞는 한 항목에만, 나머지는 한글 음역·뜻만
        final real = g.where((e) => e['greek'] != null).toList();
        expect(real, hasLength(1), reason: 'G${g.first['id']}');
        expect({for (final e in g) e['sub']}.length, g.length, reason: 'G${g.first['id']}');
        for (final e in g.where((e) => e['greek'] == null)) {
          for (final k in const ['transliteration', 'strongsDef', 'kjvDef']) {
            expect(e[k], isNull, reason: 'G${e['id']}${e['sub']} $k');
          }
          expect('${e['pronunciation']}${e['meaning']}', isNotEmpty);
        }
      }
      expect(groups, 179);

      Map<String, dynamic> at(int id, String sub) =>
          greek.singleWhere((e) => e['id'] == id && e['sub'] == sub);
      expect(at(32, 'a')['greek'], 'ἄγγελος');
      expect(at(32, 'a')['meaning'], '사자, 천사, 파송된 자');
      expect(at(32, 'b')['pronunciation'], '앙고스'); // 그릇 — 천사 아래에 두지 않는다
      expect(at(32, 'b')['greek'], isNull);
      expect(at(537, 'b')['greek'], isNull);
      expect(at(96, 'b')['greek'], 'ἀδόκιμος');
      expect(at(96, 'a')['greek'], isNull);
      expect(at(1705, 'a')['strongsDef'], contains('fill'));
      expect(at(1705, 'b')['greek'], isNull); // 엠피프레미(불태우다)
      expect(at(3103, 'c')['greek'], 'Μαθουσάλα');
      expect(at(5012, 'a')['greek'], 'ταπεινοφροσύνη');
      expect(at(5012, 'b')['greek'], isNull);
      expect(at(1490, 'b')['pronunciation'], '에이 데 메');
    });

    test('떼어 낸 것은 사람이 볼 수 있게 적혀 있다', () {
      final r = jsonDecode(File('tools/dict/removed_for_review.json').readAsStringSync())
          as Map<String, dynamic>;
      expect((r['greek_fields_removed'] as Map), hasLength(181));
      expect((r['hebrew_fused_text_removed'] as Map), hasLength(360));
      expect((r['hebrew_duplicates_dropped'] as Map), hasLength(4));
      expect((r['greek_fields_removed'] as Map)['G32b']['was_shown_as']['greek'], 'ἄγγελος');
    });
  });

  group('원어 사전: 번호로 찾기', () {
    test('H·G를 붙인 번호를 알아듣는다', () {
      expect(strongNumberOf('hebrew', 'H430'), 430);
      expect(strongNumberOf('hebrew', 'h430'), 430);
      expect(strongNumberOf('hebrew', 'H0430'), 430);
      expect(strongNumberOf('hebrew', ' H 430 '), 430);
      expect(strongNumberOf('hebrew', '430'), 430);
      expect(strongNumberOf('greek', 'G26'), 26);
      expect(strongNumberOf('greek', 'g0026'), 26);
      expect(strongNumberOf('greek', '32b'), 32);
      // 다른 말의 번호는 이 사전의 번호로 읽지 않는다
      expect(strongNumberOf('greek', 'H430'), isNull);
      expect(strongNumberOf('hebrew', 'G26'), isNull);
      expect(strongNumberOf('hebrew', '엘로힘'), isNull);
      expect(strongNumberOf('greek', 'G'), isNull);
      expect(strongNumberOf('greek', 'agape'), isNull);
    });

    test('적힌 꼴 그대로 넣으면 바로 그 낱말이 나온다', () async {
      for (final q in const ['H430', 'h430', 'H0430', '430']) {
        final r = await searchDictionary('hebrew', q);
        expect([for (final e in r) e.id], [430], reason: q);
        expect(r.single.pronunciation, '엘로힘', reason: q);
      }
      for (final q in const ['G26', 'g26', '26']) {
        final r = await searchDictionary('greek', q);
        expect([for (final e in r) e.id], [26], reason: q);
        expect(r.single.greek, 'ἀγάπη', reason: q);
      }
      expect([for (final e in await searchDictionary('hebrew', 'H7965')) e.id], [7965]);
      expect([for (final e in await searchDictionary('greek', 'G2316')) e.id], [2316]);
      // 한 번호에 두 항목: 둘 다 나오되 헬라어는 맞는 쪽에만, 꼬리 글자를 적으면 그것만
      final both = await searchDictionary('greek', 'G32');
      expect([for (final e in both) e.displayId], ['32a', '32b']);
      expect([for (final e in both) e.greek], ['ἄγγελος', null]);
      expect([for (final e in await searchDictionary('greek', 'G32b')) e.pronunciation], ['앙고스']);
      // 헬라어 칸에 히브리어 번호를 넣어도 G430을 내놓지 않는다
      expect((await searchDictionary('greek', 'H430')).any((e) => e.id == 430), isFalse);
    });
  });

  group('낱말 수 설명', () {
    testWidgets('주제 쪽: 여러 낱말을 함께 센 숫자에는 그 말이 붙는다', (t) async {
      t.view.physicalSize = const Size(375, 812);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      late List<Topic> topics;
      late BibleStats stats;
      await t.runAsync(() async {
        topics = await Topic.loadAll();
        stats = await BibleStats.load();
      });
      final withNote = topics.where((x) =>
          x.stat != null && (stats.word(x.stat!)?.note ?? '').isNotEmpty).toList();
      final plain = topics.where((x) =>
          x.stat != null && stats.word(x.stat!) != null && stats.word(x.stat!)!.note.isEmpty);
      expect(withNote, isNotEmpty);
      expect(plain, isNotEmpty);

      for (final b in Brightness.values) {
        for (final x in withNote) {
          final w = stats.word(x.stat!)!;
          SharedPreferences.setMockInitialValues({});
          await t.pumpWidget(MaterialApp(
              key: ValueKey('${x.id}$b'),
              theme: ThemeData(brightness: b),
              home: TopicPage(topic: x)));
          await _settle(t);
          expect(t.takeException(), isNull, reason: x.id);
          expect(find.text('개역한글에서 ${comma(w.total)}절이에요. ${w.note}'), findsOneWidget,
              reason: x.id);
          expect(find.textContaining('이 낱말이 들어 있는 절은'), findsNothing, reason: x.id);
        }
      }
      final x = plain.first;
      await t.pumpWidget(MaterialApp(key: ValueKey(x.id), home: TopicPage(topic: x)));
      await _settle(t);
      expect(
          find.text('개역한글에서 이 낱말이 들어 있는 절은 ${comma(stats.word(x.stat!)!.total)}절이에요'),
          findsOneWidget);
    });
  });

  group('통계의 본문', () {
    // 앞의 화면 시험이 가짜 시계 안에서 읽다 만 장이 rootBundle에 남아 있으면 그 장을 다시 읽을 때 끝나지 않는다
    setUp(rootBundle.clear);
    // 화면 시험 뒤에 도는 시험이라 runAsync 안에서 읽는다 (그냥 test로 두면 앞 시험의 가짜 시계에 걸려 멈출 때가 있다)
    testWidgets('번역본을 주면 읽는 번역본과 상관없이 그 번역본의 글', (t) async {
      SharedPreferences.setMockInitialValues({'last_version': 'kjv'});
      const ref = '1thessalonians:5:16';
      final korv = _verse('korv', '1thessalonians', 5, 16);
      final kjv = _verse('kjv', '1thessalonians', 5, 16);
      expect(korv, isNot(kjv));
      await t.runAsync(() async {
        expect(await loadVerseText(ref, version: 'korv'), korv);
        expect(await loadVerseText(ref), kjv); // 주지 않으면 예전처럼 읽는 번역본
      });
    });

    testWidgets('KJV로 읽고 있어도 글자 수 옆에는 개역한글 본문', (t) async {
      t.view.physicalSize = const Size(375, 812);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      late BibleStats stats;
      await t.runAsync(() async => stats = await BibleStats.load());
      SharedPreferences.setMockInitialValues({'last_version': 'kjv'});
      await t.pumpWidget(const MaterialApp(home: BibleStatsPage()));
      await _settle(t);
      final quotes = t.widgetList<VerseQuote>(find.byType(VerseQuote)).toList();
      expect(quotes, isNotEmpty);
      expect(quotes.every((q) => q.version == 'korv'), isTrue);
      // 가장 긴 절: 적힌 글자 수와 보이는 글이 같은 번역본의 것
      final long = stats.longVerses.first;
      final p = long.ref.split(':');
      final korv = _verse('korv', p[0], int.parse(p[1]), int.parse(p[2]));
      await _settle(t);
      expect(find.text(korv), findsOneWidget);
      expect(find.text(_verse('kjv', p[0], int.parse(p[1]), int.parse(p[2]))), findsNothing);
      expect(t.takeException(), isNull);
    });
  });
}
