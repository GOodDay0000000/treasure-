// 사전 첫 화면 · 주제별 탐구 · 통계 · 펜 막대 · 듣기 설정
import 'dart:convert';
import 'dart:io';

import 'package:bible_app/pages/bible_stats_page.dart';
import 'package:bible_app/pages/lab_page.dart';
import 'package:bible_app/pages/sheets/audio_player_bar.dart';
import 'package:bible_app/pages/sheets/page_ink.dart';
import 'package:bible_app/pages/topic_page.dart';
import 'package:bible_app/services/audio_bible_service.dart';
import 'package:bible_app/services/topic_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _size(WidgetTester t, Size s) async {
  t.view.physicalSize = s;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

late List<Topic> _topics;
late BibleStats _stats;

/// 미리 불러 둔 데이터가 화면에 닿을 때까지 (가짜 시계 밖에서) 잠깐 기다린다
Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 3; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await t.pump(const Duration(milliseconds: 400));
  }
}

Future<void> _open(WidgetTester t, Widget page, {Brightness b = Brightness.light}) async {
  SharedPreferences.setMockInitialValues({});
  await t.pumpWidget(MaterialApp(theme: ThemeData(brightness: b), home: page));
  await _settle(t);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    _topics = await Topic.loadAll();
    _stats = await BibleStats.load();
  });

  test('주제의 구절은 모두 본문에 있다', () async {
    final topics = await Topic.loadAll();
    expect(topics, hasLength(30));
    // 2026-12-26 더한 열 주제
    expect({for (final t in topics) t.id}, containsAll(const [
      'thanksgiving', 'obedience', 'church', 'word', 'repentance',
      'patience', 'peace', 'kingdom', 'eternal_life', 'cross',
    ]));
    final ids = {for (final t in topics) t.id};
    expect({for (final p in kTopicParts) ...p.$2}, ids);
    for (final t in topics) {
      expect(t.flow, hasLength(4), reason: t.id);
      expect(t.words.length, greaterThanOrEqualTo(3), reason: t.id);
      for (final r in [for (final s in [...t.flow, ...t.groups]) ...s.refs]) {
        final p = r.split(':');
        final l = jsonDecode(
            File('assets/bible/korv/${p[0]}/${p[1]}.json').readAsStringSync()) as List;
        expect('${l[int.parse(p[2]) - 1]}'.trim(), isNotEmpty, reason: r);
      }
      expect(t.related.every(ids.contains), isTrue, reason: t.id);
      // 뜻풀이는 한 문장, 통째로 읽을 장은 셋, 낱말마다 음역과 풀이가 있다
      expect(t.define.trim(), endsWith('.'), reason: t.id);
      expect(t.intro.trim(), isNotEmpty, reason: t.id);
      expect(t.groups, hasLength(3), reason: t.id);
      expect(t.read, hasLength(3), reason: t.id);
      expect(t.related, isNot(contains(t.id)), reason: t.id);
      for (final w in t.words) {
        expect(w.lemma.trim(), isNotEmpty, reason: '${t.id} ${w.code}');
        expect(w.korean.trim(), isNotEmpty, reason: '${t.id} ${w.code}');
        expect(w.desc.trim(), isNotEmpty, reason: '${t.id} ${w.code}');
      }
    }
  });

  test('새로 더한 열 주제: 한 문장 뜻풀이 · 통계 낱말 · 견해 문단 · 겹치는 구절', () async {
    const added = [
      'thanksgiving', 'obedience', 'church', 'word', 'repentance',
      'patience', 'peace', 'kingdom', 'eternal_life', 'cross',
    ];
    // 교단마다 보는 눈이 다른 점을 적은 주제는 이 셋뿐 (더하려면 사람 감수 뒤에)
    const withViews = {'church', 'word', 'kingdom'};
    final by = {for (final t in await Topic.loadAll()) t.id: t};
    List<String> refsOf(String id) =>
        [for (final s in [...by[id]!.flow, ...by[id]!.groups]) ...s.refs];
    for (final id in added) {
      final t = by[id]!;
      final d = t.define.trim();
      expect('.'.allMatches(d).length, 1, reason: '$id 뜻풀이는 한 문장');
      expect(d, endsWith('.'), reason: id);
      expect(t.stat, isNotNull, reason: '$id 통계 낱말');
      expect(t.views.trim().isNotEmpty, withViews.contains(id), reason: '$id 견해 문단');
      final refs = refsOf(id);
      expect(refs.toSet().length, refs.length, reason: '$id 같은 구절이 두 번');
      // 낱말 풀이는 뜻 한마디로 끝나지 않고, 머리글을 되풀이하지도 않는다
      for (final w in t.words) {
        expect(w.desc.trim().length, greaterThan(6), reason: '$id ${w.code}');
        expect(t.intro.replaceAll(' ', ''), isNot(contains(w.desc.split('. ').last.replaceAll(' ', '').replaceAll('이에요.', ''))), reason: '$id ${w.code}');
      }
    }
    // 검토에서 뺀 구절 (2026-12-26): 본문이 잘린 절, 묶음 제목과 맞지 않는 절,
    // 풀이 없이 홀로 두면 한쪽으로 읽히는 절 — 되돌리려면 사람 감수 뒤에
    const removed = {
      'eternal_life': ['psalms:16:11', 'psalms:23:6'],
      'repentance': ['2chronicles:7:14'],
      'patience': ['revelation:14:12', 'matthew:24:13'],
      'kingdom': ['john:3:5'],
      'cross': ['philippians:2:8'],
      'church': ['acts:20:28'],
      'peace': ['micah:5:5'],
    };
    removed.forEach((id, gone) {
      for (final r in gone) {
        expect(refsOf(id), isNot(contains(r)), reason: '$id $r');
      }
    });
    // 서로 이어진 두 주제에 같은 묶음이 두 번 나오지 않는다
    for (final a in added) {
      for (final b in added) {
        if (a.compareTo(b) >= 0) continue;
        for (final ga in by[a]!.groups) {
          for (final gb in by[b]!.groups) {
            final same = ga.refs.toSet().intersection(gb.refs.toSet()).length;
            expect(same, lessThan(3), reason: '$a "${ga.title}" · $b "${gb.title}"');
          }
        }
      }
    }
  });

  test('통계 합계가 맞다', () async {
    final s = await BibleStats.load();
    expect(s.books, hasLength(66));
    expect(s.chapters, 1189);
    expect(s.books.fold(0, (a, b) => a + b.verses), s.verses);
    expect(s.word('예수')!.ot, 0); // 예수아는 세지 않는다
    expect(s.word('부활')!.ot, 0);
    expect(s.middle, 'psalms:117:1');
    expect(comma(31070), '31,070');
    expect([iGa('사랑'), iGa('지혜')], ['이', '가']);
  });

  for (final b in Brightness.values) {
    for (final size in const [Size(360, 640), Size(375, 812), Size(800, 1000)]) {
      testWidgets('넘침 없음 $b $size', (t) async {
        await _size(t, size);
        for (final page in [
          const LabPage(), const TopicListPage(), const BibleStatsPage(),
        ]) {
          await _open(t, page, b: b);
          expect(t.takeException(), isNull, reason: '$page');
        }
        for (final x in _topics) {
          await t.pumpWidget(MaterialApp(
              key: ValueKey(x.id), theme: ThemeData(brightness: b), home: TopicPage(topic: x)));
          await _settle(t);
          expect(t.takeException(), isNull, reason: x.id);
        }
      });
    }
  }

  testWidgets('사전: 검색창이 가운데, 책장에서 주제로', (t) async {
    await _size(t, const Size(375, 752));
    await _open(t, const LabPage());
    final y = t.getCenter(find.byKey(const ValueKey('dictionary-search'))).dy;
    expect(y, inInclusiveRange(752 * 0.3, 752 * 0.55));
    await t.tap(find.byKey(const ValueKey('shelf-주제탐구')));
    await _settle(t);
    expect(find.text('복음의 중심'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('topic-love')));
    await _settle(t);
    expect(find.text('낱말 풀이'), findsOneWidget);
  });

  testWidgets('통계: 낱말을 고르면 수가 바뀐다', (t) async {
    await _size(t, const Size(375, 812));
    await _open(t, const BibleStatsPage());
    final s = _stats;
    expect(find.text(comma(s.word('사랑')!.total)), findsOneWidget);
    await t.ensureVisible(find.text('지혜'));
    await t.tap(find.text('지혜'));
    await t.pump();
    expect((t.widget(find.byKey(const ValueKey('word-total'))) as Text).data,
        comma(s.word('지혜')!.total));
  });

  testWidgets('펜: 색과 되돌리기가 겹치지 않는다', (t) async {
    for (final w in [320.0, 360.0, 412.0]) {
      await _size(t, Size(w, 640));
      await t.pumpWidget(MaterialApp(
        home: Align(
          alignment: Alignment.bottomCenter,
          child: PageInkToolbar(
            tool: InkTool.pen, penColor: 0, highlightColor: 0, isDark: false, canUndo: true,
            onTool: (_) {}, onPenColor: (_) {}, onHighlightColor: (_) {},
            onUndo: () {}, onDone: () {},
          ),
        ),
      ));
      expect(t.takeException(), isNull);
      final undo = t.getRect(find.byKey(const ValueKey('ink-undo')));
      final colors = find.byWidgetPredicate(
          (x) => x.key is ValueKey<String> && '${(x.key as ValueKey).value}'.startsWith('ink-color-'));
      expect(colors, findsNWidgets(4));
      for (final e in colors.evaluate()) {
        expect(t.getRect(find.byWidget(e.widget)).overlaps(undo), isFalse);
      }
    }
  });

  testWidgets('듣기: 빠르기를 골라 바꾸고 절을 고른다', (t) async {
    SharedPreferences.setMockInitialValues({});
    await _size(t, const Size(360, 640));
    final audio = AudioBible.instance..rate = 1.0;
    int? picked;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => AudioOptionsRow(
            audio: audio, isDark: false,
            onPickVerse: () => showVersePicker(context,
                title: '시편 119장', count: 176, current: 3, onPick: (v) => picked = v),
          ),
        ),
      ),
    ));
    await t.tap(find.byKey(const ValueKey('audio-verse')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('listen-verse-12')));
    await t.pumpAndSettle();
    expect(picked, 12);
    await t.tap(find.byKey(const ValueKey('audio-sleep')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('sleep-30')));
    await t.pumpAndSettle();
    expect(find.text('30분 남음'), findsOneWidget);
    audio.setSleep(null);
    await t.pump();
    expect(find.text('타이머'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  test('기기 목소리 이름', () {
    expect(voiceLabel('ko-kr-x-kod-network', 2), '목소리 2');
    expect(voiceLabel('Microsoft SunHi Online (Natural) - Korean (Korea)', 1), 'SunHi');
    expect(rateText(1.0), '1.0배');
    expect(rateText(1.75), '1.75배');
  });
}
