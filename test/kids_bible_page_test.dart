// 어린이 성경 새 화면: 그림 카드 목록과 이야기 쪽.
// 화면을 그림으로 보려면: KIDS_PAGE_SHOT=1 flutter test test/kids_bible_page_test.dart
//   → build/kids_art/page_{list|story|story_end}_{light|dark}.png (360×760, 글꼴은 명조로 대신)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/pages/kids_bible_page.dart';
import 'package:bible_app/pages/sheets/kids_art.dart';
import 'package:bible_app/pages/sheets/treasure_icons.dart';

// 이 PC의 시험 환경에서는 물결 효과 셰이더를 읽지 못한다 → 물결 없이
Widget _app(Widget home, {bool dark = false, double scale = 1}) => MaterialApp(
      theme: ThemeData(
          brightness: dark ? Brightness.dark : Brightness.light,
          splashFactory: NoSplash.splashFactory),
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!),
      home: home,
    );

/// 자료 읽기는 진짜 파일 읽기라 시험 시계 밖에서 기다려 준다.
Future<void> _settle(WidgetTester t, {int rounds = 6}) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 25)));
    await t.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _size(WidgetTester t, Size s) async {
  await t.binding.setSurfaceSize(s);
  addTearDown(() => t.binding.setSurfaceSize(null));
  // MediaQuery가 아는 화면 크기도 같게 (그림 높이 한도가 화면 높이를 본다)
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = s;
  addTearDown(t.view.reset);
}

bool _isEmoji(int c) =>
    (c >= 0x1F000 && c <= 0x1FAFF) || // 그림 글자
    (c >= 0x2600 && c <= 0x27BF) || // 기호·딩뱃
    (c >= 0x2B00 && c <= 0x2BFF) || // 별·화살표 그림
    c == 0xFE0F || c == 0x200D;

/// 화면에 있는 모든 글(Text·RichText)에 이모지가 없다.
void _expectNoEmoji(WidgetTester t, String where) {
  final texts = <String>[
    for (final w in t.widgetList<Text>(find.byType(Text, skipOffstage: false)))
      w.data ?? w.textSpan?.toPlainText() ?? '',
    for (final w in t.widgetList<RichText>(find.byType(RichText, skipOffstage: false)))
      w.text.toPlainText(),
  ];
  expect(texts, isNotEmpty, reason: where);
  for (final s in texts) {
    expect(s.runes.where(_isEmoji), isEmpty, reason: '$where: "$s"');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<KidsStory> stories;

  // 기기 음성(flutter_tts) 채널을 흉내 낸다 — 부른 것만 적고 소리는 내지 않는다.
  // AudioBible.instance는 시험 사이에 남으므로 파일 전체에 걸어 둔다.
  final ttsCalls = <String>[];
  setUp(() {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({});
    ttsCalls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), (call) async {
      ttsCalls.add(call.method);
      return switch (call.method) {
        'getVoices' || 'getLanguages' || 'getEngines' => <Object?>[],
        _ => 1,
      };
    });
  });

  Future<void> load(WidgetTester t) async => stories = (await t.runAsync(KidsStory.loadAll))!;
  // 아래 막대의 앞·다음 (이야기 끝의 '다음 이야기' 카드와 글자가 같아서 열쇠로 찾는다)
  final prevNav = find.byKey(const ValueKey('kids-nav-prev'));
  final nextNav = find.byKey(const ValueKey('kids-nav-next'));
  Finder title(int i) => find.text(kidsKeepWords(stories[i].title));

  testWidgets('목록: 이어서 읽기, 별 수, 구약·신약 바꾸기', (t) async {
    await _size(t, const Size(400, 900));
    await load(t);
    SharedPreferences.setMockInitialValues({
      'kids_read': [stories[0].id],
    });
    await t.pumpWidget(_app(const KidsBiblePage()));
    await _settle(t);

    expect(find.text('이어서 읽기'), findsOneWidget);
    // 첫 이야기를 읽었으니 이어 읽을 것은 둘째
    expect(find.text('${stories[1].order}. ${kidsKeepWords(stories[1].title)}'), findsOneWidget);
    expect(find.text('별 1 / 64'), findsOneWidget);
    expect(find.byKey(ValueKey('kids-star-${stories[0].id}')), findsOneWidget);
    expect(find.byKey(ValueKey('kids-star-${stories[1].id}')), findsNothing);
    // 그림은 앱이 그린 것
    expect(find.byType(KidsScene), findsWidgets);

    final ot = stories.where((s) => !s.newTestament).length;
    final firstNt = stories.firstWhere((s) => s.newTestament);
    expect(find.text('$ot편 · 창조부터 요나까지'), findsOneWidget);
    expect(find.byKey(ValueKey('kids-card-${stories[0].id}')), findsOneWidget);
    expect(find.byKey(ValueKey('kids-card-${firstNt.id}')), findsNothing);

    await t.tap(find.text('신약'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('${64 - ot}편 · 예수님과 교회'), findsOneWidget);
    expect(find.byKey(ValueKey('kids-card-${firstNt.id}')), findsOneWidget);
    expect(find.byKey(ValueKey('kids-card-${stories[0].id}')), findsNothing);

    await t.tap(find.text('구약'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(ValueKey('kids-card-${stories[0].id}')), findsOneWidget);
    _expectNoEmoji(t, '목록');
  });

  testWidgets('목록: 이어 읽을 이야기가 신약이면 신약 쪽이 먼저 열린다', (t) async {
    await _size(t, const Size(400, 900));
    await load(t);
    SharedPreferences.setMockInitialValues({
      'kids_read': [for (final s in stories.where((s) => !s.newTestament)) s.id],
    });
    await t.pumpWidget(_app(const KidsBiblePage()));
    await _settle(t);
    final firstNt = stories.firstWhere((s) => s.newTestament);
    expect(find.text('${firstNt.order}. ${kidsKeepWords(firstNt.title)}'), findsOneWidget);
    expect(find.byKey(ValueKey('kids-card-${firstNt.id}')), findsOneWidget);
  });

  testWidgets('목록: 모두 읽으면 이어서 읽기 대신 다 찾았다는 카드', (t) async {
    await _size(t, const Size(400, 900));
    await load(t);
    SharedPreferences.setMockInitialValues({
      'kids_read': [for (final s in stories) s.id],
    });
    await t.pumpWidget(_app(const KidsBiblePage()));
    await _settle(t);
    expect(find.text('이어서 읽기'), findsNothing);
    expect(find.text('이야기를 모두 찾았어요'), findsOneWidget);
    expect(find.text('별 64 / 64'), findsOneWidget);
  });

  testWidgets('카드를 누르면 이야기가 열리고, 다 읽었어요가 별을 남긴다', (t) async {
    await _size(t, const Size(400, 900));
    await load(t);
    await t.pumpWidget(_app(const KidsBiblePage()));
    await _settle(t);

    final s = stories[2];
    await t.ensureVisible(find.byKey(ValueKey('kids-card-${s.id}')));
    await t.pump();
    await t.tap(find.byKey(ValueKey('kids-card-${s.id}')));
    await _settle(t);

    expect(find.byType(KidsStoryPage), findsOneWidget);
    expect(find.text(kidsKeepWords(s.title)), findsOneWidget);
    expect(find.text('${stories.indexOf(s) + 1} / 64'), findsOneWidget);
    expect(find.text('성경에서 읽기 · ${s.refLabel()}'), findsOneWidget);
    // 아래 막대 하나
    expect(find.text('들려주기'), findsOneWidget);
    expect(find.descendant(of: prevNav, matching: find.text('앞 이야기')), findsOneWidget);
    expect(find.descendant(of: nextNav, matching: find.text('다음 이야기')), findsOneWidget);
    expect(find.byTooltip('글자 작게'), findsOneWidget);
    expect(find.byTooltip('글자 크게'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);

    await t.scrollUntilVisible(find.text('다 읽었어요'), 400,
        scrollable: find.byType(Scrollable).last);
    // 상자 넷
    for (final title in ['성경은 이렇게 말해요', '외울 말씀', '이야기 나눠요', '함께 기도해요']) {
      expect(find.text(title, skipOffstage: false), findsOneWidget, reason: title);
    }
    _expectNoEmoji(t, '이야기');

    await t.tap(find.text('다 읽었어요'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('보물을 찾았어요'), findsOneWidget);
    expect(find.text('다 읽었어요'), findsNothing);
    expect(find.text('「${s.title}」 보물을 찾았어요!'), findsOneWidget);
    _expectNoEmoji(t, '이야기(읽은 뒤)');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('kids_read'), [s.id]);

    // 알림이 사라진 뒤 목록으로 돌아가면 별이 붙어 있다
    await t.pump(const Duration(seconds: 3));
    await t.pump(const Duration(seconds: 1));
    await t.pageBack();
    await _settle(t);
    expect(find.byKey(ValueKey('kids-star-${s.id}')), findsOneWidget);
    await t.drag(find.byType(CustomScrollView), const Offset(0, 2000));
    await t.pump(const Duration(milliseconds: 300));
    await _settle(t);
    expect(find.text('별 1 / 64'), findsOneWidget);
    expect(find.byKey(ValueKey('kids-star-${s.id}')), findsOneWidget);
  });

  testWidgets('이야기: 앞·다음으로 넘기고, 글자 크기를 저장한다', (t) async {
    await _size(t, const Size(400, 900));
    await load(t);
    await t.pumpWidget(_app(KidsStoryPage(stories: stories, index: 0)));
    await _settle(t);
    expect(title(0), findsOneWidget);

    // 첫 이야기에서는 앞 이야기가 눌리지 않는다
    await t.tap(prevNav);
    await t.pump();
    expect(title(0), findsOneWidget);

    await t.tap(nextNav);
    await _settle(t);
    expect(title(1), findsOneWidget);
    expect(find.text('2 / 64'), findsOneWidget);
    await t.tap(prevNav);
    await _settle(t);
    expect(title(0), findsOneWidget);

    await t.tap(find.byTooltip('글자 크게'));
    await t.pump();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('kids_font_size'), 22);
    for (var i = 0; i < 10; i++) {
      await t.tap(find.byTooltip('글자 작게'));
      await t.pump();
    }
    expect(prefs.getDouble('kids_font_size'), 16);
  });

  testWidgets('이야기: 머리의 n / 전체는 넘겨받은 목록에서의 차례다', (t) async {
    await _size(t, const Size(400, 900));
    await load(t);
    final part = stories.sublist(36, 39);
    await t.pumpWidget(_app(KidsStoryPage(stories: part, index: 0)));
    await _settle(t);
    expect(find.text('1 / 3'), findsOneWidget);
    await t.tap(nextNav);
    await _settle(t);
    expect(find.text('2 / 3'), findsOneWidget);
    expect(find.text(kidsKeepWords(part[1].title)), findsOneWidget);
  });

  testWidgets('이야기 끝의 다음 이야기 카드: 그림·제목을 보여 주고 누르면 넘어간다', (t) async {
    await _size(t, const Size(400, 900));
    await load(t);
    await t.pumpWidget(_app(KidsStoryPage(stories: stories, index: 0)));
    await _settle(t);
    final card = find.byKey(const ValueKey('kids-next-card'));
    await t.scrollUntilVisible(card, 400, scrollable: find.byType(Scrollable).last);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.descendant(of: card, matching: find.text('다음 이야기는')), findsOneWidget);
    expect(find.descendant(of: card, matching: title(1)), findsOneWidget);
    final scene = t.widget<KidsScene>(find.descendant(of: card, matching: find.byType(KidsScene)));
    expect(scene.id, stories[1].id);

    await t.tap(card);
    await _settle(t);
    expect(find.text('2 / 64'), findsOneWidget);
    expect(title(1), findsOneWidget); // 맨 위로 돌아가 새 이야기의 제목이 보인다
    expect(t.takeException(), isNull);
  });

  testWidgets('마지막 이야기: 다음 이야기는 눌리지 않고 카드도 없다', (t) async {
    await _size(t, const Size(400, 900));
    await load(t);
    final lastI = stories.length - 1;
    await t.pumpWidget(_app(KidsStoryPage(stories: stories, index: lastI)));
    await _settle(t);
    expect(title(lastI), findsOneWidget);
    expect(find.text('64 / 64'), findsOneWidget);

    await t.tap(nextNav);
    await _settle(t, rounds: 2);
    expect(title(lastI), findsOneWidget);
    expect(find.text('64 / 64'), findsOneWidget);
    expect(t.takeException(), isNull);

    await t.scrollUntilVisible(find.text('다 읽었어요'), 400,
        scrollable: find.byType(Scrollable).last);
    for (var n = 0; n < 5; n++) {
      await t.drag(find.byType(ListView), const Offset(0, -600));
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey('kids-next-card'), skipOffstage: false), findsNothing);
    // 앞 이야기는 된다
    await t.tap(prevNav);
    await _settle(t);
    expect(find.text('63 / 64'), findsOneWidget);
  });

  testWidgets('제목은 낱말 가운데에서 줄이 바뀌지 않는다 (64편)', (t) async {
    await load(t);
    // 줄 끝 글자들: 이음 표를 넣은 제목은 늘 띄어 쓴 자리에서만 끊긴다
    List<String> lines(String text, double width) {
      final p = TextPainter(
          text: TextSpan(text: text, style: const TextStyle(fontSize: 15)),
          textDirection: TextDirection.ltr)
        ..layout(maxWidth: width);
      final out = <String>[];
      var at = 0;
      while (at < text.length) {
        final r = p.getLineBoundary(TextPosition(offset: at));
        if (r.end <= at) break;
        out.add(text.substring(r.start, r.end));
        at = r.end;
      }
      p.dispose();
      return out;
    }

    String plain(String s) => s.replaceAll('\u2060', '');
    var plainBreaksInside = 0, wrapped = 0;
    for (final s in stories) {
      expect(plain(kidsKeepWords(s.title)), s.title, reason: s.id);
      final words = s.title.split(' ');
      final longest = words.map((w) => w.length).reduce((a, b) => a > b ? a : b);
      // 시험 글꼴은 한 글자가 15px — 가장 긴 낱말은 들어가는 폭
      final width = (longest * 15.0 + 8).clamp(100.0, 400.0);
      final got = lines(kidsKeepWords(s.title), width).map(plain).toList();
      if (got.length > 1) wrapped++;
      for (var i = 0; i < got.length - 1; i++) {
        expect(got[i].endsWith(' '), isTrue, reason: '${s.id}: $got');
      }
      expect(got.join(), s.title, reason: s.id);
      final raw = lines(s.title, width);
      for (var i = 0; i < raw.length - 1; i++) {
        if (!raw[i].endsWith(' ')) plainBreaksInside++;
      }
    }
    expect(wrapped, greaterThan(10));
    // 이음 표가 없으면 실제로 낱말 가운데에서 끊기는 제목이 있다 (이 시험이 헛돌지 않는다는 확인)
    expect(plainBreaksInside, greaterThan(0));
  });

  testWidgets('제목: 화면 읽어 주기에는 원래 글, 길면 말줄임', (t) async {
    await _size(t, const Size(400, 900));
    await load(t);
    final handle = t.ensureSemantics();
    await t.pumpWidget(_app(KidsStoryPage(stories: stories, index: 0)));
    await _settle(t);
    expect(find.bySemanticsLabel(stories[0].title), findsWidgets);
    expect(find.bySemanticsLabel(RegExp('\u2060')), findsNothing);
    await t.pumpWidget(_app(const KidsBiblePage()));
    await _settle(t);
    expect(find.bySemanticsLabel(RegExp('\u2060')), findsNothing);
    handle.dispose();

    // 두 줄을 넘는 제목은 말줄임으로 끝난다 (카드 제목과 같은 설정)
    final long = kidsKeepWords('아주 아주 긴 제목이 여기에 있어요 정말로 길어요');
    final p = TextPainter(
        text: TextSpan(text: long, style: const TextStyle(fontSize: 15)),
        textDirection: TextDirection.ltr,
        maxLines: 2,
        ellipsis: '\u2026')
      ..layout(maxWidth: 120);
    expect(p.didExceedMaxLines, isTrue);
    expect(p.computeLineMetrics().length, 2);
    p.dispose();
  });

  testWidgets('들려주기: 글자가 멈추기·이어 듣기로 바뀌고, 이야기를 넘기면 멈춘다', (t) async {
    final calls = ttsCalls;
    await _size(t, const Size(400, 900));
    await load(t);
    await t.pumpWidget(_app(KidsStoryPage(stories: stories, index: 0)));
    await _settle(t);
    final listen = find.byKey(const ValueKey('kids-listen'));
    Finder label(String s) => find.descendant(of: listen, matching: find.text(s));
    expect(label('들려주기'), findsOneWidget);

    await t.tap(listen);
    await _settle(t);
    expect(calls, contains('speak'));
    expect(label('멈추기'), findsOneWidget);

    await t.tap(listen);
    await _settle(t, rounds: 3);
    expect(label('이어 듣기'), findsOneWidget);

    await t.tap(listen);
    await _settle(t, rounds: 3);
    expect(label('멈추기'), findsOneWidget);

    // 다음 이야기로 넘기면 읽기를 멈추고 글자가 돌아온다
    final stopsBefore = calls.where((c) => c == 'stop').length;
    await t.tap(nextNav);
    await _settle(t);
    expect(title(1), findsOneWidget);
    expect(label('들려주기'), findsOneWidget);
    expect(calls.where((c) => c == 'stop').length, greaterThan(stopsBefore));

    // 다시 듣다가 화면을 나가도 멈춘다
    await t.tap(listen);
    await _settle(t);
    expect(label('멈추기'), findsOneWidget);
    await t.pumpWidget(_app(const SizedBox()));
    await _settle(t, rounds: 3);
    expect(t.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    for (final scale in [1.3, 2.0]) {
      testWidgets('좁은 화면·큰 글자에서 넘치지 않는다 (${dark ? '어두운' : '밝은'} 화면, $scale배)', (t) async {
        await _size(t, const Size(320, 640));
        await load(t);
        SharedPreferences.setMockInitialValues({
          'kids_read': [stories[0].id, stories[3].id],
          'kids_font_size': 30.0,
        });
        await t.pumpWidget(_app(const KidsBiblePage(), dark: dark, scale: scale));
        await _settle(t);
        expect(t.takeException(), isNull);
        expect(find.text('이어서 읽기'), findsOneWidget);

        // 목록 끝까지 (구약·신약 모두)
        for (final tab in ['구약', '신약']) {
          await t.ensureVisible(find.text(tab));
          await t.pump();
          await t.tap(find.text(tab));
          await t.pump(const Duration(milliseconds: 300));
          for (var i = 0; i < 30; i++) {
            await t.drag(find.byType(CustomScrollView), const Offset(0, -500));
            await t.pump(const Duration(milliseconds: 100));
            expect(t.takeException(), isNull, reason: '$tab 목록');
          }
          _expectNoEmoji(t, '$tab 목록');
          for (var i = 0; i < 30; i++) {
            await t.drag(find.byType(CustomScrollView), const Offset(0, 500));
            await t.pump(const Duration(milliseconds: 100));
          }
        }

        // 이야기 쪽: 제목이 가장 긴 이야기, 글자 가장 크게, 처음·가운데·끝
        // (끝까지 내려가면 다음 이야기 카드도 지나간다)
        final longest = stories.reduce((a, b) => a.title.length >= b.title.length ? a : b);
        final before = stories.indexOf(longest) - 1; // 다음 이야기 카드에 가장 긴 제목
        for (final i in {0, if (before >= 0) before, stories.indexOf(longest), stories.length - 1}) {
          await t.pumpWidget(_app(KidsStoryPage(key: ValueKey(i), stories: stories, index: i),
              dark: dark, scale: scale));
          await _settle(t);
          expect(t.takeException(), isNull, reason: stories[i].id);
          for (var n = 0; n < 60; n++) {
            await t.drag(find.byType(ListView), const Offset(0, -500));
            await t.pump(const Duration(milliseconds: 100));
            expect(t.takeException(), isNull, reason: stories[i].id);
          }
          if (i < stories.length - 1) {
            expect(find.byKey(const ValueKey('kids-next-card')), findsOneWidget,
                reason: '끝까지 내려감 ${stories[i].id}');
          }
          _expectNoEmoji(t, stories[i].id);
        }
      });
    }
  }

  testWidgets('낮고 넓은 창: 그림이 화면을 다 차지하지 않고 제목이 보인다', (t) async {
    await _size(t, const Size(640, 320));
    await load(t);
    await t.pumpWidget(_app(KidsStoryPage(stories: stories, index: 0)));
    await _settle(t);
    expect(t.takeException(), isNull);
    final scene = t.getSize(find.byType(KidsScene).first);
    expect(scene.height, lessThanOrEqualTo(320 * 0.45 + 0.01));
    expect(scene.width / scene.height, closeTo(4 / 3, 0.01));

    await t.pumpWidget(_app(const KidsBiblePage()));
    await _settle(t);
    expect(t.takeException(), isNull);
    final top = t.getSize(find.descendant(
        of: find.byKey(const ValueKey('kids-continue')), matching: find.byType(KidsScene)));
    expect(top.height, lessThanOrEqualTo(320 * 0.45 + 0.01));

    // 폰 크기에서는 예전 그대로 폭을 다 쓴다
    await _size(t, const Size(400, 900));
    await t.pumpWidget(_app(KidsStoryPage(key: const ValueKey('tall'), stories: stories, index: 0)));
    await _settle(t);
    expect(t.getSize(find.byType(KidsScene).first).width, 360);
  });

  testWidgets('이야기 글 자체에도 이모지가 없다 (64편)', (t) async {
    await load(t);
    for (final s in stories) {
      for (final text in [s.title, ...s.story, ...s.think, s.prayer]) {
        expect(text.runes.where(_isEmoji), isEmpty, reason: s.id);
      }
    }
  });

  // 눈으로 보는 용도 — 평소에는 건너뛴다
  final shot = Platform.environment['KIDS_PAGE_SHOT'] ?? '';
  testWidgets('화면 그림으로 남기기', (t) async {
    await t.runAsync(() async {
      final loader = FontLoader('NanumMyeongjo');
      for (final f in ['Regular', 'Bold']) {
        final bytes = File('assets/fonts/NanumMyeongjo-$f.ttf').readAsBytesSync();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
    });
    await _size(t, const Size(360, 760));
    await load(t);
    SharedPreferences.setMockInitialValues({
      'kids_read': [stories[0].id, stories[1].id],
    });
    final dir = Directory('build/kids_art')..createSync(recursive: true);
    final key = GlobalKey();
    Future<void> save(String name) async {
      await t.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('${dir.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    for (final dark in [false, true]) {
      final tag = dark ? 'dark' : 'light';
      Widget app(Widget home) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
                brightness: dark ? Brightness.dark : Brightness.light,
                fontFamily: 'NanumMyeongjo',
                splashFactory: NoSplash.splashFactory),
            home: RepaintBoundary(key: key, child: home),
          );
      await t.pumpWidget(app(KidsBiblePage(key: ValueKey('l$tag'))));
      await _settle(t);
      await save('page_list_$tag');
      await t.pumpWidget(app(KidsStoryPage(key: ValueKey('s$tag'), stories: stories, index: 1)));
      await _settle(t);
      await save('page_story_$tag');
      for (var n = 0; n < 12; n++) {
        await t.drag(find.byType(ListView), const Offset(0, -600));
        await t.pump(const Duration(milliseconds: 100));
      }
      await save('page_story_end_$tag');
      // 새 보물 아이콘을 크게·작게
      const glyphs = [
        TG.pray, TG.heart, TG.talk, TG.star, TG.starOn, TG.play, TG.pause,
        TG.textUp, TG.textDown, TG.check,
      ];
      final ink = dark ? const Color(0xFFE8E3D8) : const Color(0xFF3A2E1F);
      await t.pumpWidget(app(Scaffold(
        key: ValueKey('g$tag'),
        body: Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.end, children: [
            for (final g in glyphs) ...[
              TIcon(g, size: 72, color: ink),
              TIcon(g, size: 20, color: ink),
            ],
          ]),
        ),
      )));
      await t.pump();
      await save('page_glyphs_$tag');
    }
  }, skip: shot.isEmpty);
}
