// 첫 실행 안내: 환영 → 언어 → 번역본 → 읽기 편하게. 고른 글씨 크기·글꼴이 본문 화면의 설정 키에 저장된다.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/pages/onboarding_page.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets('walks four steps and saves the reading choices (${dark ? 'dark' : 'light'})', (tester) async {
      SharedPreferences.setMockInitialValues({});
      rootBundle.clear(); // 앞 시험이 읽다 만 파일이 남아 있지 않게
      await tester.binding.setSurfaceSize(const Size(375, 812));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var done = false;
      await tester.pumpWidget(MaterialApp(
          theme: dark ? ThemeData.dark() : ThemeData.light(),
          home: OnboardingPage(onDone: () => done = true)));
      await tester.pump();

      const next = ValueKey('onboarding-next');
      for (final title in ['언어를 선택해주세요', '번역본을 선택해주세요', '읽기 편하게 맞춰 보세요']) {
        await tester.tap(find.byKey(next));
        await tester.pumpAndSettle();
        expect(find.text(title), findsOneWidget);
      }
      // 미리 보기에 시편 23:1 본문이 그대로 뜬다
      for (var i = 0; i < 30 && find.textContaining('목자', findRichText: true).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
      expect(find.textContaining('여호와는 나의 목자시니', findRichText: true), findsOneWidget);
      expect(find.text('성경 펴기'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('onboarding-size-26')));
      await tester.tap(find.byKey(const ValueKey('onboarding-font-sans')));
      await tester.pump();
      await tester.tap(find.byKey(next));
      await tester.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(done, isTrue);
      expect(prefs.getBool('onboarding_done'), isTrue);
      expect(prefs.getDouble('font_size'), 26);
      expect(prefs.getString('reading_font'), 'sans');
      expect(prefs.getString('last_version'), isNotNull);
      expect(tester.takeException(), isNull);
    });
  }
}
