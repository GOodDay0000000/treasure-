// 본문 읽기 검토에서 고친 것 (2차):
// 빈 절 안내는 화면에만 · 읽던 자리가 되살릴 때 밀리지 않음 · 필기 안내가 본문을 밀지 않음 ·
// 찾아온 절 비추기는 한 번만 · 띄엄띄엄 고른 절 이름표 · 뒤로 가기 기록은 본문 줄기마다 · 한 절씩 묵상의 빈 절
import 'dart:convert';
import 'dart:io';

import 'package:bible_app/models/verse_ref.dart';
import 'package:bible_app/pages/bible_read_page.dart';
import 'package:bible_app/pages/meditation_scroll_page.dart';
import 'package:bible_app/services/bookmark_service.dart';
import 'package:bible_app/services/highlight_service.dart';
import 'package:bible_app/services/memo_service.dart';
import 'package:bible_app/services/paragraph_service.dart';
import 'package:bible_app/services/reading_history.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<String> _raw(String book, int ch) => parseChapterJson(
    File('assets/bible/korv/$book/$ch.json').readAsStringSync());

VerseRef _ref(int v) => VerseRef(
    version: 'korv', bookKey: 'genesis', bookName: '창세기', chapter: 1, verse: v, verseText: '본문');

Future<void> _phone(WidgetTester t) async {
  t.view.physicalSize = const Size(400, 800);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

/// 자료(본문·문단·주석)가 화면에 닿고 '그 절로 옮기기'가 끝날 때까지
Future<void> _settle(WidgetTester t, {int rounds = 8}) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump(const Duration(milliseconds: 400));
  }
}

/// 그 장 본문이 그려질 때까지 (본문 해석은 다른 isolate라 걸리는 시간이 들쭉날쭉하다)
Future<void> _untilChapter(WidgetTester t, int chapter) async {
  for (var i = 0; i < 300; i++) {
    if (find.byKey(ValueKey('ready-$chapter')).evaluate().isNotEmpty) break;
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump(const Duration(milliseconds: 50));
  }
  await _settle(t);
}

Future<void> _open(
  WidgetTester t, {
  required String book,
  required String name,
  required int chapter,
  int total = 50,
  int? resume,
  int? highlight,
  Map<String, Object> prefs = const {},
  Brightness brightness = Brightness.light,
}) async {
  await _phone(t);
  // 첫 실행 안내(스낵바)는 끈다
  SharedPreferences.setMockInitialValues({'reading_chrome_hint': true, ...prefs});
  await t.pumpWidget(MaterialApp(
    // 이 PC의 시험 환경에서는 물결 효과 셰이더(ink_sparkle)를 읽지 못해 처음 누를 때 시험이 깨진다 → 물결 없이
    theme: ThemeData(brightness: brightness, splashFactory: NoSplash.splashFactory),
    home: BibleReadPage(
      version: 'korv',
      bookKey: book,
      bookName: name,
      chapter: chapter,
      totalChapters: total,
      resumeVerse: resume,
      highlightVerse: highlight,
    ),
  ));
  await _untilChapter(t, chapter);
}

double _scrollOf(WidgetTester t, int chapter) => t
    .state<ScrollableState>(find
        .descendant(
            of: find.byKey(ValueKey('ready-$chapter')),
            matching: find.byType(Scrollable))
        .first)
    .position
    .pixels;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('review2_reading').path);
    SharedPreferences.setMockInitialValues({});
    await BookmarkService.init();
    await HighlightService.init();
    await MemoService.init();
    await ParagraphService.load();
  });

  // 앞 테스트(가짜 시계)에서 읽어 둔 자료를 다시 기다리면 끝나지 않는다 → 테스트마다 새로 읽게
  setUp(rootBundle.clear);

  group('빈 절(앞뒤 절에 합쳐진 절)의 안내는 성경 본문이 아니다', () {
    test('본문 목록은 저장된 그대로 — 빈 절은 빈 글', () {
      final luke23 = _raw('luke', 23);
      expect(luke23[16], isEmpty); // 눅 23:17
      expect(luke23.any((v) => v.contains('이 번역본에는')), isFalse);
      expect(isMergedVerse(luke23[16]), isTrue);
      expect(isMergedVerse(luke23[15]), isFalse);
      // 안내는 그릴 때만
      expect(verseDisplayText(luke23[16]), kEmptyVerseNotice);
      expect(verseDisplayText(luke23[15]), luke23[15]);
    });

    test('복사: 빈 절은 빠지고, 빈 절뿐이면 복사할 것이 없다', () {
      final mark9 = _raw('mark', 9);
      expect(mark9[43], isEmpty); // 막 9:44
      final lines = copyLinesOf(mark9, {44, 43});
      expect(lines, ['43 ${mark9[42]}']);
      expect(copyLinesOf(mark9, {44, 46}), isEmpty);
      expect(lines.join('\n'), isNot(contains('이 번역본')));
    });

    test('카드: 본문이 있는 절만, 범위도 그 절로 좁힌다', () {
      final mark9 = _raw('mark', 9);
      expect(cardTextOf(mark9, [44]), isNull);
      expect(cardTextOf(mark9, [44, 46]), isNull);
      final c = cardTextOf(mark9, [44, 45])!;
      expect((c.v1, c.v2), (45, 45));
      expect(c.text, mark9[44].trim());
      final c2 = cardTextOf(mark9, [43, 44, 45])!;
      expect((c2.v1, c2.v2), (43, 45));
      expect(c2.text, '${mark9[42].trim()} ${mark9[44].trim()}');
    });

    for (final dark in [false, true]) {
      testWidgets('화면에는 안내가 보이지만 복사·카드·말씀메모는 거절한다 (${dark ? 'dark' : 'light'})',
          (t) async {
        String? copied;
        t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
            (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
        addTearDown(() => t.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null));

        await _open(t,
            book: 'luke', name: '누가복음', chapter: 23, total: 24, highlight: 17,
            prefs: {'reading_layout': 'lines'},
            brightness: dark ? Brightness.dark : Brightness.light);
        final notice = find.textContaining(kEmptyVerseNotice, findRichText: true);
        expect(notice, findsOneWidget);

        await t.tap(notice);
        await _settle(t, rounds: 3);
        expect(find.text('누가복음 23:17'), findsOneWidget); // 절 선택 막대

        await t.tap(find.text('복사'));
        await t.pump(const Duration(milliseconds: 100));
        expect(copied, isNull);
        expect(find.text('이 번역본에 본문이 없는 절이라 복사할 말씀이 없어요'), findsOneWidget);

        await t.tap(find.text('카드'));
        await t.pump(const Duration(milliseconds: 100));
        expect(find.text('이 번역본에 본문이 없는 절이라 카드를 만들 수 없어요'), findsOneWidget);

        await t.tap(find.text('말씀메모'));
        await t.pump(const Duration(milliseconds: 100));
        expect(find.text('이 번역본에 본문이 없는 절이라 말씀메모를 남길 수 없어요'), findsOneWidget);
        expect(BookmarkService.hasBookmark('luke', 23, 17), isFalse);
        expect(t.takeException(), isNull);
        await t.pump(const Duration(seconds: 3));
      });
    }

    testWidgets('본문이 있는 절은 저장된 글 그대로 복사된다', (t) async {
      String? copied;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
          (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      final luke23 = _raw('luke', 23);
      await _open(t,
          book: 'luke', name: '누가복음', chapter: 23, total: 24, highlight: 17,
          prefs: {'reading_layout': 'lines'});
      await t.tap(find.textContaining(kEmptyVerseNotice, findRichText: true));
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.textContaining(luke23[17], findRichText: true)); // 18절
      await _settle(t, rounds: 3);
      // 17절(빈 절)과 18절을 골랐다
      expect(find.text('누가복음 23:17-18 · 2절'), findsOneWidget);
      await t.tap(find.text('복사'));
      await t.pump(const Duration(milliseconds: 100));
      expect(copied, '18 ${luke23[17]}');
      await t.pump(const Duration(seconds: 3));
    });

    testWidgets('빈 절과 함께 고르고 저장하면 본문이 있는 절에만 표시가 남는다', (t) async {
      final luke23 = _raw('luke', 23);
      await _open(t,
          book: 'luke', name: '누가복음', chapter: 23, total: 24, highlight: 17,
          prefs: {'reading_layout': 'lines'});
      await t.tap(find.textContaining(kEmptyVerseNotice, findRichText: true));
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.textContaining(luke23[17], findRichText: true)); // 18절
      await _settle(t, rounds: 3);
      await t.tap(find.text('말씀메모'));
      await _settle(t, rounds: 3);
      await t.tap(find.text('저장'));
      await _settle(t, rounds: 4);
      expect([for (final b in BookmarkService.getAll()) b.verseRef.verse], [18]);
      await t.pump(const Duration(seconds: 3));
    });
  });

  group('읽던 자리', () {
    test('맨 위 절 = 첫머리가 선 위로 넘어간 마지막 절, 없으면 첫 절', () {
      expect(topVerseOf({18: 20, 19: 60, 20: 95, 21: 140}, 96), 20);
      expect(topVerseOf({19: 60, 20: 125, 21: 160}, 96), 19);
      expect(topVerseOf({1: 200, 2: 240}, 96), 1);
      expect(topVerseOf({}, 96), isNull);
    });

    for (final lines in [false, true]) {
      testWidgets('되살린 자리는 그대로 남는다 — 한 절씩 앞으로 밀리지 않는다 (${lines ? '절마다' : '클래식'})',
          (t) async {
        await _open(t,
            book: 'genesis', name: '창세기', chapter: 1, resume: 20,
            prefs: {'last_read_verse': 20, if (lines) 'reading_layout': 'lines'});
        expect(_scrollOf(t, 1), greaterThan(100)); // 실제로 그 절로 옮겼다
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getInt('last_read_verse'), 20);

        // 닫았다 다시 열어도 (두 번째 되살리기) 그대로
        await t.pumpWidget(const MaterialApp(home: SizedBox()));
        await t.pump(const Duration(milliseconds: 100));
        final saved = prefs.getInt('last_read_verse')!;
        expect(saved, 20);
        await _open(t,
            book: 'genesis', name: '창세기', chapter: 1, resume: saved,
            prefs: {'last_read_verse': saved, if (lines) 'reading_layout': 'lines'});
        expect((await SharedPreferences.getInstance()).getInt('last_read_verse'), 20);
      });
    }

    testWidgets('되살린 뒤 손으로 조금만 움직여도 같은 절이다 (옮겨 놓는 자리와 맨 위 절 기준이 맞음)', (t) async {
      await _open(t,
          book: 'genesis', name: '창세기', chapter: 1, resume: 20,
          prefs: {'last_read_verse': 20});
      final before = _scrollOf(t, 1);
      await t.timedDrag(find.byType(PageView), const Offset(0, -24), const Duration(seconds: 1));
      await _settle(t, rounds: 2);
      // 조금(한 줄도 안 되게) 움직였다
      expect(_scrollOf(t, 1) - before, inExclusiveRange(0.5, 12));
      expect((await SharedPreferences.getInstance()).getInt('last_read_verse'), 20);
    });

    testWidgets('장 끝이라 맨 위까지 못 올라가는 절도 되살린 절 그대로', (t) async {
      final last = _raw('genesis', 1).length; // 31절
      await _open(t,
          book: 'genesis', name: '창세기', chapter: 1, resume: last,
          prefs: {'last_read_verse': last});
      expect((await SharedPreferences.getInstance()).getInt('last_read_verse'), last);
    });

    testWidgets('찾아온 절(하이라이트)도 그 절이 읽던 자리로 남는다', (t) async {
      await _open(t, book: 'john', name: '요한복음', chapter: 3, total: 21, highlight: 16);
      expect((await SharedPreferences.getInstance()).getInt('last_read_verse'), 16);
      await t.pump(const Duration(seconds: 2));
    });
  });

  testWidgets('찾아온 절로 가서 비추는 일은 한 번만 — 다른 장에 다녀와도 되풀이하지 않는다', (t) async {
    await _open(t, book: 'john', name: '요한복음', chapter: 3, total: 21, highlight: 16);
    expect(_scrollOf(t, 3), greaterThan(100));
    await t.pump(const Duration(seconds: 2)); // 비추기 끝

    await t.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await _untilChapter(t, 4);
    expect(find.byKey(const ValueKey('ready-4')), findsOneWidget);
    await t.fling(find.byType(PageView), const Offset(300, 0), 1500);
    await _untilChapter(t, 3);
    // 3장으로 돌아왔을 때 다시 16절로 끌고 가지 않는다 (장 처음 그대로)
    expect(_scrollOf(t, 3), 0);
    expect((await SharedPreferences.getInstance()).getInt('last_chapter'), 3);
    await t.pump(const Duration(seconds: 2));
  });

  group('다른 보기에서 쓴 필기 안내', () {
    Future<double> firstVerseY(WidgetTester t) async =>
        t.getTopLeft(find.textContaining('태초에', findRichText: true).first).dy;

    testWidgets('안내가 있어도 본문 자리는 그대로다 (필기가 글자와 어긋나지 않게)', (t) async {
      await _open(t, book: 'genesis', name: '창세기', chapter: 1);
      expect(find.byKey(const ValueKey('hidden-ink-chip')), findsNothing);
      final plain = await firstVerseY(t);
      await t.pumpWidget(const MaterialApp(home: SizedBox()));

      final stroke = jsonEncode([
        {'c': 0xFF1A1A1A, 'w': 2.0, 'l': '26|sans|352', 'p': [10, 300, 80, 300]},
      ]);
      await _open(t,
          book: 'genesis', name: '창세기', chapter: 1,
          prefs: {'page_ink:genesis:1': stroke});
      final chip = find.byKey(const ValueKey('hidden-ink-chip'));
      expect(chip, findsOneWidget);
      expect(await firstVerseY(t), plain);

      // 누르면 안내와 '그 보기로'
      await t.tap(chip);
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('글씨 26'), findsOneWidget);
      await t.tap(find.text('그 보기로'));
      await _settle(t, rounds: 3);
      expect((await SharedPreferences.getInstance()).getDouble('font_size'), 26);
      expect(t.takeException(), isNull);
    });
  });

  test('고른 절 이름표: 띄엄띄엄 고르면 이어진 범위처럼 쓰지 않는다', () {
    expect(verseRangeLabel([]), '');
    expect(verseRangeLabel([_ref(3)]), '창세기 1:3');
    expect(verseRangeLabel([_ref(3), _ref(4), _ref(5)]), '창세기 1:3-5 · 3절');
    expect(verseRangeLabel([_ref(3), _ref(7)]), '창세기 1:3 외 1절');
    expect(verseRangeLabel([_ref(3), _ref(4), _ref(9)]), '창세기 1:3 외 2절');
  });

  group('뒤로 가기 기록은 본문 줄기마다 따로', () {
    test('한 기록을 비워도 다른 기록은 남는다', () {
      final a = ReadingHistory();
      a.push(const ReadingSpot(bookKey: 'genesis', chapter: 1, verse: 1));
      final b = ReadingHistory(); // 위에 새로 열린 본문
      b.clear();
      expect(b.isEmpty, isTrue);
      expect(a.isEmpty, isFalse);
      expect(a.last!.chapter, 1);
      expect(a.pop()!.bookKey, 'genesis');
      expect(a.pop(), isNull);
    });

    test('같은 자리는 연달아 쌓지 않는다', () {
      final h = ReadingHistory();
      const s = ReadingSpot(bookKey: 'john', chapter: 3, verse: 16);
      h.push(s);
      h.push(const ReadingSpot(bookKey: 'john', chapter: 3, verse: 16));
      h.pop();
      expect(h.isEmpty, isTrue);
    });
  });

  group('한 절씩 묵상', () {
    test('빈 절은 쪽으로 만들지 않는다', () {
      final acts8 = _raw('acts', 8);
      expect(acts8[36], isEmpty); // 행 8:37
      final items = meditationVerses(
          version: 'korv', bookKey: 'acts', bookName: '사도행전', chapter: 8, texts: acts8);
      expect(items.length, acts8.length - 1);
      expect(items.any((r) => r.verse == 37), isFalse);
      expect(items.every((r) => r.verseText.trim().isNotEmpty), isTrue);
      expect(items.firstWhere((r) => r.verse == 38).verseText, acts8[37]);
    });

    testWidgets('빈 절에서 시작하면 그다음 절부터, 글 없는 쪽은 없다', (t) async {
      await _phone(t);
      await t.pumpWidget(const MaterialApp(
        home: MeditationScrollPage(
            version: 'korv', bookKey: 'acts', bookName: '사도행전',
            chapter: 8, verse: 37, totalChapters: 28),
      ));
      await _settle(t, rounds: 3);
      expect(find.text('8:38'), findsOneWidget);
      expect(find.text('8:37'), findsNothing);
      expect(find.text(_raw('acts', 8)[37]), findsOneWidget);
    });
  });
}
