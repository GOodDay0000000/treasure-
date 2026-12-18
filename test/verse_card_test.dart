// 말씀 카드와 '마이' 탭.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/pages/main_navigation_page.dart';
import 'package:bible_app/pages/profile_page.dart';
import 'package:bible_app/pages/sheets/card_scene.dart';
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
      await tester.pump();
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

  test('backgrounds made from words: known words are drawn, unknown ones are refused', () {
    final a = CardScene.fromWords('노을 지는 바다')!;
    expect(a.skyName, '노을');
    expect(a.things, containsAll(['sea', 'sun']));
    final b = CardScene.fromWords('별이 많은 밤 산')!;
    expect(b.skyName, '밤');
    expect(b.things, containsAll(['stars', 'mountains']));
    expect(b.things.contains('sun'), isFalse);
    expect(CardScene.fromWords('새벽 언덕 위 십자가')!.things, containsAll(['hills', 'cross']));
    expect(CardScene.fromWords('자동차'), isNull);
    expect(CardScene.fromWords('동산')!.things.contains('mountains'), isFalse); // 낱말 속의 '산'은 산이 아니다
    for (final e in kSceneExamples) {
      expect(CardScene.fromWords(e), isNotNull, reason: e);
    }
    final id = CardScene.idOf('노을 지는 바다', 2);
    expect(CardScene.fromId(id)!.variant, 2);
    expect(cardBackground(id).ink, a.ink);
    // 저장했다 불러와도 그대로
    final back = VerseCardSpec.fromJson(_spec.copyWith(bg: id).toJson());
    expect(back.bg, id);
  });

  testWidgets('maker: my own words, a background made from words, save apart from export', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: VerseCardPage(start: _spec)));
    await tester.pump();
    // 말로 바탕 만들기
    await tester.tap(find.byKey(const ValueKey('card-bg-made')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('scene-field')), '자동차');
    await tester.tap(find.byKey(const ValueKey('scene-send')));
    await tester.pump();
    expect(find.byKey(const ValueKey('scene-none')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('scene-field')), '노을 지는 바다');
    await tester.tap(find.byKey(const ValueKey('scene-send')));
    await tester.pump();
    expect(find.byKey(const ValueKey('scene-preview')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('scene-again')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('scene-use')));
    await tester.pumpAndSettle();
    var view = tester.widget<VerseCardView>(find.byKey(const ValueKey('card-preview')));
    expect(view.spec.bg, 'made:1:노을 지는 바다');
    // 내 글: 구절 표시가 붙지 않는다
    await tester.tap(find.byKey(const ValueKey('card-mode-own')));
    await tester.pump();
    expect(tester.widget<OutlinedButton>(find.byKey(const ValueKey('card-save'))).onPressed, isNull); // 빈 글은 저장 못 함
    await tester.enterText(find.byKey(const ValueKey('card-own-text')), '오늘도 감사합니다');
    await tester.pump();
    view = tester.widget<VerseCardView>(find.byKey(const ValueKey('card-preview')));
    expect(view.spec.isOwn, isTrue);
    expect(view.spec.bg, 'made:1:노을 지는 바다');
    expect(find.textContaining('시편 23'), findsNothing);
    // 저장만 (보내기 창은 뜨지 않는다)
    await tester.tap(find.byKey(const ValueKey('card-save')));
    await _settle(tester);
    final cards = await VerseCards.load();
    expect(cards.single.isOwn, isTrue);
    expect(cards.single.text, '오늘도 감사합니다');
    // 말씀으로 돌아오면 아까 그 말씀
    await tester.tap(find.byKey(const ValueKey('card-mode-verse')));
    await _settle(tester);
    view = tester.widget<VerseCardView>(find.byKey(const ValueKey('card-preview')));
    expect(view.spec.book, 'psalms');
    // 내 사진: 찍기 · 사진첩
    await tester.tap(find.byKey(const ValueKey('card-bg-photo')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('card-photo-camera')), findsOneWidget);
    expect(find.byKey(const ValueKey('card-photo-gallery')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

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
