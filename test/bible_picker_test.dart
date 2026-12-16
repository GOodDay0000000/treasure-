// 성경 전체 보기(BiblePickerSheet): 권 → 장 → (절) 흐름 확인.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/pages/book_select_page.dart';

Future<void> _pumpPicker(
  WidgetTester tester, {
  bool startWithVerses = false,
  void Function(String key, int chapter, int? verse)? onSelect,
}) async {
  SharedPreferences.setMockInitialValues({});
  await tester.binding.setSurfaceSize(const Size(400, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: BiblePickerSheet(
        version: 'korv',
        recentKey: 'genesis',
        recentChapter: 3,
        startWithVerses: startWithVerses,
        onSelect: (key, name, chapter, {int? verse}) =>
            onSelect?.call(key, chapter, verse),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('picking a book moves to its chapter grid', (tester) async {
    await _pumpPicker(tester);
    expect(find.text('성경 전체'), findsOneWidget);
    expect(find.text('이어 읽기'), findsNothing); // 기능을 줄이려고 뺌

    await tester.tap(find.text('출애굽기'));
    await tester.pumpAndSettle();

    // 탭 이름이 책 이름으로, 장 격자 제목 줄에 책 이름과 장 수
    expect(find.text('40장'), findsOneWidget);
    expect(find.text('40'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('picking a chapter opens it (no verse step)', (tester) async {
    String? key; int? ch;
    await _pumpPicker(tester, onSelect: (k, c, v) { key = k; ch = c; });
    await tester.tap(find.text('출애굽기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5'));
    await tester.pumpAndSettle();
    expect(key, 'exodus');
    expect(ch, 5);
  });

  testWidgets('with verses: chapter then verse', (tester) async {
    String? key; int? ch; int? verse;
    await _pumpPicker(tester, startWithVerses: true,
        onSelect: (k, c, v) { key = k; ch = c; verse = v; });
    await tester.tap(find.text('출애굽기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2'));
    await tester.pumpAndSettle();
    expect(find.text('출애굽기 2장'), findsOneWidget); // 절 격자 제목
    await tester.tap(find.text('7'));
    await tester.pumpAndSettle();
    expect((key, ch, verse), ('exodus', 2, 7));
  });

  testWidgets('index tabs: OT black, NT red, with gold abbreviations', (tester) async {
    await _pumpPicker(tester);
    expect(find.text('율법서'), findsNWidgets(2)); // 색인 + 갈래 머리
    Color tabOf(String abbr) => tester
        .widget<Container>(find
            .ancestor(of: find.text(abbr), matching: find.byType(Container))
            .first)
        .color!;
    final ot = tabOf('창');
    await tester.tap(find.text('신약'));
    await tester.pumpAndSettle();
    expect(find.text('복음서'), findsNWidgets(2));
    final nt = tabOf('마');
    expect(ot.r, lessThan(0.2));
    expect(nt.r, greaterThan(0.4));
    expect(nt.g, lessThan(0.2));
    expect(tester.takeException(), isNull);
  });
}
