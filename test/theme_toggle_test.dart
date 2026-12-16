// 다크모드: 홈 맨 위 아이콘 한 번으로 바뀌고 저장된다. 본문 보기 설정의 '화면 색' 줄도 같다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/main.dart';
import 'package:bible_app/pages/book_select_page.dart';
import 'package:bible_app/pages/sheets/theme_toggle.dart';
import 'package:bible_app/pages/splash_page.dart';

void main() {
  testWidgets('home icon and reading settings switch the theme', (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_done': true});
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    // 로고 글꼴을 먼저 불러 둔다 — 테스트에는 글꼴이 바뀌었다는 알림이 없어
    // 나중에 불려 오면 글자 크기 계산이 어긋난다 (실제 기기는 다시 계산한다).
    await tester.runAsync(() async {
      GoogleFonts.dancingScript(fontWeight: FontWeight.w700);
      GoogleFonts.dancingScript();
      await GoogleFonts.pendingFonts();
    });
    await tester.pumpWidget(const BibleApp(initialDarkMode: false));
    final nav = Navigator.of(tester.element(find.byType(SplashPage)));
    nav.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const BookSelectPage()), (_) => false);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    Brightness now() =>
        Theme.of(tester.element(find.byType(BookSelectPage, skipOffstage: false)))
            .brightness;
    expect(now(), Brightness.light);
    await tester.tap(find.byTooltip('어두운 화면으로'));
    await tester.pumpAndSettle();
    expect(now(), Brightness.dark);
    expect((await SharedPreferences.getInstance()).getBool('dark_mode'), true);
    expect(tester.takeException(), isNull);

    // 본문 보기 설정에 들어가는 '화면 색' 줄
    nav.push(MaterialPageRoute(
        builder: (_) => const Scaffold(body: SafeArea(child: ThemeModeRow()))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('밝게'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(now(), Brightness.light);
    expect(tester.takeException(), isNull);
  });
}
