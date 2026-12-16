// 홈 '펼친 성경' ↔ 예전 홈, 읽던 자리·가름끈·옆면 색인.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/pages/book_select_page.dart';
import 'package:bible_app/pages/sheets/open_bible_home.dart';
import 'package:bible_app/services/home_style.dart';

Future<void> _pumpHome(WidgetTester tester, Map<String, Object> prefs,
    {Size size = const Size(375, 760), double textScale = 1}) async {
  SharedPreferences.setMockInitialValues(prefs);
  HomeStyle.current.value = HomeStyle.open;
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(textScale)),
      child: const BookSelectPage(),
    ),
  ));
  await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
  await tester.pumpAndSettle();
}

const _psalm23 = {
  'last_book_key': 'psalms',
  'last_book_name': '시편',
  'last_chapter': 23,
  'last_read_verse': 2,
  'reading_ribbons': '[{"b":"john","c":3,"v":16},null,null]',
};

void main() {
  test('near the end of a chapter the page starts a little earlier', () {
    final v = List.filled(10, '가' * 60);
    expect(homeStartVerse(v, 3), 3);
    expect(homeStartVerse(v, 10), 8);
    expect(homeStartVerse(const [], 4), 1);
    expect(homeStartVerse(const ['짧다'], 9), 1);
  });

  testWidgets('opens at the place being read, with only placed ribbons', (tester) async {
    await _pumpHome(tester, _psalm23);
    expect(tester.takeException(), isNull);
    expect(find.text('23'), findsOneWidget);
    expect(find.textContaining('쉴만한 물 가으로', findRichText: true), findsOneWidget);
    expect(find.byKey(const ValueKey('home-ribbon-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-ribbon-1')), findsNothing);
    expect(find.text('말씀메모'), findsOneWidget);
  });

  testWidgets('side index opens the picker at that group', (tester) async {
    await _pumpHome(tester, _psalm23);
    await tester.tap(find.byKey(const ValueKey('home-index-nt-2')));
    await tester.pumpAndSettle();
    expect(find.text('로마서').hitTestable(), findsOneWidget);
    await tester.tapAt(const Offset(100, 30)); // 바깥을 누르면 닫힌다
    await tester.pumpAndSettle();
    expect(find.text('로마서'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('can go back to the old home and it is remembered', (tester) async {
    await _pumpHome(tester, _psalm23);
    await tester.tap(find.text('홈 화면 편집'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('예전 홈'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(100, 20)); // 바깥을 누르면 편집 창이 닫힌다
    await tester.pumpAndSettle();
    expect(find.text('바로가기 설정'), findsNothing);
    expect(find.byType(OpenBiblePage), findsNothing);
    expect(find.text('길게 눌러 편집'), findsOneWidget);
    await tester.runAsync(HomeStyle.load);
    expect(HomeStyle.current.value, HomeStyle.classic);
  });

  for (final (size, scale) in [
    (const Size(320, 520), 1.0),
    (const Size(360, 640), 1.6),
    (const Size(820, 1180), 1.0),
  ]) {
    testWidgets('no overflow at $size, text x$scale', (tester) async {
      await _pumpHome(tester, _psalm23, size: size, textScale: scale);
      expect(tester.takeException(), isNull);
    });
  }
}
