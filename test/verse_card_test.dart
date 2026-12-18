// 말씀 카드와 '마이' 탭.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/pages/main_navigation_page.dart';
import 'package:bible_app/pages/profile_page.dart';
import 'package:bible_app/pages/sheets/verse_card_view.dart';
import 'package:bible_app/pages/verse_card_page.dart';
import 'package:bible_app/services/verse_card_service.dart';

const _spec = VerseCardSpec(
    book: 'psalms', chapter: 23, v1: 1, v2: 1, text: '여호와는 나의 목자시니 내가 부족함이 없으리로다', created: 1);

Future<void> _settle(WidgetTester tester, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 40)));
    await tester.pump();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('cards are kept newest first, without duplicates, and can be removed', () async {
    SharedPreferences.setMockInitialValues({});
    await VerseCards.add(_spec);
    await VerseCards.add(_spec.copyWith(bg: 'night', created: 2));
    await VerseCards.add(_spec.copyWith(created: 3)); // 같은 말씀·같은 모양
    var list = await VerseCards.load();
    expect(list.map((c) => c.created), [3, 2]);
    expect(VerseCardSpec.fromJson(list.last.toJson()).bg, 'night');
    await VerseCards.remove(list.first);
    list = await VerseCards.load();
    expect(list.single.bg, 'night');
    expect(cardBackground('없는 바탕').id, 'paper');
  });

  testWidgets('every background draws in both shapes, long verses included', (tester) async {
    final long = _spec.copyWith().text * 5;
    for (final b in [...kCardBackgrounds, kPhotoBackground]) {
      for (final tall in [false, true]) {
        await tester.pumpWidget(MaterialApp(
            home: Center(
                child: SizedBox(
                    width: 300,
                    child: VerseCardView(
                        spec: VerseCardSpec(
                            book: 'isaiah', chapter: 41, v1: 10, v2: 10,
                            text: tall ? long : _spec.text, bg: b.id, tall: tall, scale: 1.3))))));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '${b.id} tall=$tall');
      }
    }
  });

  for (final dark in [false, true]) {
    testWidgets('maker: pick a background and shape (${dark ? 'dark' : 'light'})', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(375, 812));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
          theme: dark ? ThemeData.dark() : ThemeData.light(),
          home: const VerseCardPage(start: _spec)));
      await tester.pump();
      // 낱말이 줄 끝에서 쪼개지지 않게 글자 사이에 붙임표가 들어가도 읽으면 같은 글
      expect(find.byWidgetPredicate((w) => w is Text && (w.data ?? '').replaceAll('\u2060', '') == _spec.text), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('card-bg-dawn')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const ValueKey('card-tall')));
      await tester.tap(find.byKey(const ValueKey('card-tall')));
      await tester.pump();
      final view = tester.widget<VerseCardView>(find.byKey(const ValueKey('card-preview')));
      expect(view.spec.bg, 'dawn');
      expect(view.spec.tall, isTrue);
      expect(find.byKey(const ValueKey('card-share')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('my tab shows numbers and saved cards (${dark ? 'dark' : 'light'})', (tester) async {
      SharedPreferences.setMockInitialValues({
        'voyager_read_chapters': ['genesis:1', 'genesis:2', 'john:3'],
        'profile_name': '은서의 성경',
      });
      await tester.runAsync(() => VerseCards.add(_spec));
      await tester.binding.setSurfaceSize(const Size(375, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
          theme: dark ? ThemeData.dark() : ThemeData.light(), home: const ProfilePage()));
      await _settle(tester);
      expect(find.text('은서의 성경'), findsOneWidget);
      expect(find.text('3'), findsOneWidget); // 읽은 장
      expect(find.byKey(const ValueKey('profile-card-1')), findsOneWidget);
      expect(find.text('말씀 카드 만들기'), findsOneWidget);
      expect(find.text('어린이 성경'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('bottom bar has four tabs', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(360, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: MainNavigationPage()));
    await _settle(tester, 4);
    for (final t in ['찾기', '나눔', '마이']) {
      expect(find.text(t), findsWidgets);
    }
    await tester.tap(find.text('마이').last);
    await _settle(tester);
    expect(find.byKey(const ValueKey('profile-make-card')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
