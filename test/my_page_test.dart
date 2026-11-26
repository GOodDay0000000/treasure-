// 마이페이지가 빈 화면이 되지 않는지 확인.
// (IntrinsicHeight 안의 LayoutBuilder 때문에 그려지지 않던 문제 재발 방지)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/pages/my_page.dart';

void main() {
  testWidgets('MyPage renders without layout errors', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const MaterialApp(home: MyPage()));
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), isNull);
    expect(find.byType(MyPage), findsOneWidget);
  });
}
