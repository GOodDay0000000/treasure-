// '나의 오늘': 하루에 말씀 한 절 + 한 줄 느낌을 색종이 한 장으로 남기고 달력으로 돌아본다.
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

  test('streak counts back from today, or from yesterday if today is not written yet', () {
    Map<String, DailyNote> of(List<String> days) => {for (final d in days) d: note(d)};
    expect(DailyNotes.streak(of([]), today), 0);
    expect(DailyNotes.streak(of(['2026-12-18', '2026-12-17', '2026-12-16']), today), 3);
    expect(DailyNotes.streak(of(['2026-12-17', '2026-12-16']), today), 2);
    expect(DailyNotes.streak(of(['2026-12-18', '2026-12-16']), today), 1);
    expect(DailyNotes.streak(of(['2026-12-15']), today), 0);
    // 달이 바뀌어도 이어진다
    expect(DailyNotes.streak(of(['2026-12-01', '2026-11-30']), DateTime(2026, 12, 1)), 2);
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
          theme: ThemeData.light(), darkTheme: ThemeData.dark(), themeMode: mode,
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
          theme: ThemeData.light(), darkTheme: ThemeData.dark(), themeMode: mode,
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
          theme: ThemeData.light(), darkTheme: ThemeData.dark(), themeMode: mode,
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

  testWidgets('a verse brought from elsewhere is already on the leaf', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: DailyNoteEditPage(
            today: today,
            start: const VerseCardSpec(book: 'john', chapter: 3, v1: 16, v2: 16, text: '하나님이 세상을 이처럼 사랑하사'))));
    await settle(tester);
    expect(find.text('요한복음 3:16'), findsOneWidget);
    expect(find.byKey(const ValueKey('daily-save')), findsOneWidget);
  });
}
