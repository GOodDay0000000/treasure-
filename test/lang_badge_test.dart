// 언어 딱지: 국기 그림 글자 대신 언어 약자를 글자로 보여 준다.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bible_app/l10n/app_strings.dart';
import 'package:bible_app/pages/sheets/lang_badge.dart';

void main() {
  test('언어 약자는 짧고, 서로 다르고, 국기 그림 글자가 아니다', () {
    final codes = AppLanguage.values.map((l) => l.code).toList();
    expect(codes.toSet().length, AppLanguage.values.length);
    for (final l in AppLanguage.values) {
      expect(l.code.runes.length, inInclusiveRange(1, 2), reason: l.name);
      for (final r in l.code.runes) {
        // 국기(지역 표시 글자)와 그림 글자 범위가 아니어야 한다
        expect(r >= 0x1F000 && r <= 0x1FAFF, isFalse, reason: l.name);
      }
    }
    expect(AppLanguage.zhCN.code, isNot(AppLanguage.zhTW.code));
  });

  test('저장된 언어 값(이름)은 그대로다', () {
    expect(AppLanguage.values.map((l) => l.name).toList(), [
      'ko', 'en', 'zhCN', 'zhTW', 'ja', 'es', 'fr', 'de', 'pt', 'ru',
      'id', 'vi', 'th', 'tl', 'sw',
    ]);
  });

  for (final dark in [false, true]) {
    testWidgets('모든 언어 딱지가 좁은 칸에서도 넘치지 않는다 (${dark ? '다크' : '라이트'})',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: dark ? ThemeData.dark() : ThemeData.light(),
        home: Scaffold(
          body: Wrap(children: [
            for (final l in AppLanguage.values) ...[
              SizedBox(width: 60, child: Center(child: LangBadge(l))),
              LangBadge(l, size: 20, selected: true),
            ],
          ]),
        ),
      ));
      expect(tester.takeException(), isNull);
      for (final l in AppLanguage.values) {
        expect(find.text(l.code), findsNWidgets(2));
      }
    });
  }
}
