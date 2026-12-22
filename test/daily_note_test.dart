// '나의 오늘': 하루에 말씀 한 절 + 한 줄 느낌을 색종이 한 장으로 남기고 달력으로 돌아본다.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/pages/daily_note_page.dart';
import 'package:bible_app/services/daily_note_service.dart';
import 'package:bible_app/services/news_service.dart';
import 'package:bible_app/services/verse_card_service.dart';

DailyNote note(String date, {String say = '', int color = 0}) => DailyNote(
    date: date, book: 'psalms', chapter: 23, v1: 1, v2: 1,
    text: '여호와는 나의 목자시니 내가 부족함이 없으리로다', say: say, color: color);

// 이 PC의 시험 환경에서는 물결 효과 셰이더(ink_sparkle)를 읽지 못해 처음 누를 때 시험이 깨진다 → 물결 없이
final _plain = ThemeData(splashFactory: NoSplash.splashFactory);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final today = DateTime(2026, 12, 18, 9);
  setUpAll(() => DailyVerse.forDay(today, 'korv'));
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('one leaf a day: saving again replaces, removing works, old data survives', () async {
    await DailyNotes.save(note('2026-12-18', say: '처음'));
    await DailyNotes.save(note('2026-12-18', say: '고침', color: 2));
    await DailyNotes.save(note('2026-12-16'));
    var all = await DailyNotes.load();
    expect(all.length, 2);
    expect(all['2026-12-18']!.say, '고침');
    expect(all['2026-12-18']!.color, 2);
    expect(DailyNotes.newestFirst(all).first.date, '2026-12-18');
    await DailyNotes.remove('2026-12-16');
    all = await DailyNotes.load();
    expect(all.keys, ['2026-12-18']);
    // 깨진 값이 들어 있어도 앱이 멈추지 않는다
    SharedPreferences.setMockInitialValues({'daily_notes': 'not json'});
    expect(await DailyNotes.load(), isEmpty);
  });

  test('one unreadable leaf does not take the others with it, and nothing unreadable is thrown away', () async {
    // 한 장만 못 읽는 경우: 나머지는 그대로 보이고, 새로 적어도 못 읽은 장이 지워지지 않는다
    final good = note('2026-12-16', say: '남아야 함').toJson();
    final bad = {'date': '2026-12-15', 'book': 'psalms', 'ch': '23', 'v1': 1, 'v2': 1}; // text 없음, ch가 글자
    SharedPreferences.setMockInitialValues({
      'daily_notes': jsonEncode({'2026-12-16': good, '2026-12-15': bad, '2026-12-14': 'x'})
    });
    var all = await DailyNotes.load();
    expect(all.keys, ['2026-12-16']);
    await DailyNotes.save(note('2026-12-18'));
    await DailyNotes.remove('2026-12-16');
    final p = await SharedPreferences.getInstance();
    final stored = jsonDecode(p.getString('daily_notes')!) as Map<String, dynamic>;
    expect(stored.keys.toSet(), {'2026-12-18', '2026-12-15', '2026-12-14'});
    expect(stored['2026-12-15'], bad);
    expect(stored['2026-12-14'], 'x');

    // 통째로 못 읽는 경우: 새로 적어도 옛 글을 다른 이름으로 남겨 둔다
    SharedPreferences.setMockInitialValues({'daily_notes': 'not json'});
    await DailyNotes.remove('2026-12-18'); // 없는 것을 지워도 아무것도 쓰지 않는다
    final q = await SharedPreferences.getInstance();
    expect(q.getString('daily_notes'), 'not json');
    await DailyNotes.save(note('2026-12-18'));
    expect((await DailyNotes.load()).keys, ['2026-12-18']);
    final backups = q.getKeys().where((k) => k.startsWith('daily_notes_unreadable_')).toList();
    expect(backups.length, 1);
    expect(q.getString(backups.single), 'not json');
  });

  test('streak counts back from today, or from yesterday if today is not written yet', () {
    Map<String, DailyNote> of(List<String> days) => {for (final d in days) d: note(d)};
    expect(DailyNotes.streak(of([]), today), 0);
    expect(DailyNotes.streak(of(['2026-12-18', '2026-12-17', '2026-12-16']), today), 3);
    expect(DailyNotes.streak(of(['2026-12-17', '2026-12-16']), today), 2);
    expect(DailyNotes.streak(of(['2026-12-18', '2026-12-16']), today), 1);
    expect(DailyNotes.streak(of(['2026-12-15']), today), 0);
    // 달이 바뀌어도 이어진다
    expect(DailyNotes.streak(of(['2026-12-01', '2026-11-30']), DateTime(2026, 12, 1)), 2);
    // 오늘을 아직 안 적은 날, 달·해의 첫날에도 어제부터 센다
    expect(DailyNotes.streak(of(['2026-12-31', '2026-12-30']), DateTime(2027, 1, 1, 23, 30)), 2);
    expect(DailyNotes.streak(of(['2026-03-08', '2026-03-07', '2026-03-06']), DateTime(2026, 3, 9)), 3);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('write today: pick the verse of the day, add a line, choose paper, save ($mode)', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
          theme: ThemeData.light().copyWith(splashFactory: NoSplash.splashFactory), darkTheme: ThemeData.dark().copyWith(splashFactory: NoSplash.splashFactory), themeMode: mode,
          home: DailyNoteEditPage(today: today)));
      await settle(tester);
      expect(find.byKey(const ValueKey('daily-save')), findsNothing); // 말씀을 골라야 남길 수 있다
      await tester.tap(find.byKey(const ValueKey('daily-pick-today')));
      await tester.pump();
      await tester.enterText(find.byKey(const ValueKey('daily-say')), '오늘도 함께하심');
      await tester.tap(find.byKey(const ValueKey('daily-color-2')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('daily-save')));
      await settle(tester);
      expect(tester.takeException(), isNull);
      final saved = (await DailyNotes.load())['2026-12-18']!;
      final verse = (await tester.runAsync(() => DailyVerse.forDay(today, 'korv')))!;
      expect(saved.text, verse.text); // 본문은 성경 그대로
      expect(saved.say, '오늘도 함께하심');
      expect(saved.color, 2);
    });

    testWidgets('looking back: calendar, this month leaves, section on the share tab ($mode)', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await DailyNotes.save(note('2026-12-17', say: '어제의 느낌', color: 1));
      await DailyNotes.save(note('2026-12-16'));
      await tester.pumpWidget(MaterialApp(
          theme: ThemeData.light().copyWith(splashFactory: NoSplash.splashFactory), darkTheme: ThemeData.dark().copyWith(splashFactory: NoSplash.splashFactory), themeMode: mode,
          home: DailyNotesPage(today: today)));
      await settle(tester);
      expect(find.text('2026년 12월'), findsOneWidget);
      expect(find.text('2일째 이어 적고 있어요 · 모두 2장'), findsOneWidget);
      expect(find.byKey(const ValueKey('daily-write-today')), findsOneWidget);
      expect(find.byKey(const ValueKey('daily-leaf-2026-12-17')), findsOneWidget);
      expect(find.text('어제의 느낌'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('daily-prev-month')));
      await tester.pump();
      expect(find.text('이 달에 남긴 종이가 없어요'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(MaterialApp(
          theme: ThemeData.light().copyWith(splashFactory: NoSplash.splashFactory), darkTheme: ThemeData.dark().copyWith(splashFactory: NoSplash.splashFactory), themeMode: mode,
          home: Scaffold(body: DailyNoteSection(today: today))));
      await settle(tester);
      expect(find.byKey(const ValueKey('daily-today-empty')), findsOneWidget);
      expect(find.text('모아 보기 · 2장'), findsOneWidget);
      await DailyNotes.save(note('2026-12-18', say: '오늘'));
      await settle(tester);
      expect(find.byKey(const ValueKey('daily-today-leaf')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the section follows the day: yesterday\'s leaf is not shown as today\'s after coming back',
      (tester) async {
    var now = DateTime(2026, 12, 18, 22);
    todayClock = () => now;
    addTearDown(() => todayClock = DateTime.now);
    await DailyNotes.save(note('2026-12-18', say: '어제'));
    await tester.pumpWidget(MaterialApp(theme: _plain, home: Scaffold(body: DailyNoteSection())));
    await settle(tester);
    expect(find.byKey(const ValueKey('daily-today-leaf')), findsOneWidget);
    // 돌아옴 없이 날이 바뀐 채로 누르면: 어제 장을 오늘 것처럼 열지 않고 칸만 다시 그린다
    now = DateTime(2026, 12, 19, 7);
    await tester.tap(find.byKey(const ValueKey('daily-today-leaf')));
    await settle(tester);
    expect(find.byKey(const ValueKey('leaf-edit')), findsNothing);
    expect(find.byKey(const ValueKey('daily-today-empty')), findsOneWidget);
    // 앱으로 돌아오면 또 따라간다
    now = DateTime(2026, 12, 20, 7);
    await DailyNotes.save(note('2026-12-20'));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(find.byKey(const ValueKey('daily-today-leaf')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a verse brought from elsewhere is already on the leaf', (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: _plain,
        home: DailyNoteEditPage(
            today: today,
            start: const VerseCardSpec(book: 'john', chapter: 3, v1: 16, v2: 16, text: '하나님이 세상을 이처럼 사랑하사'))));
    await settle(tester);
    expect(find.text('요한복음 3:16'), findsOneWidget);
    expect(find.byKey(const ValueKey('daily-save')), findsOneWidget);
  });
}
