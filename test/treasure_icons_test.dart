// 보물 아이콘: 모든 TG 값이 그려지는지 + (바랄 때만) 한 장에 모아 그려 눈으로 확인.
//   한 장 그리기:  TICON_SHEET=1 flutter test test/treasure_icons_test.dart
//   → build/ticons/sheet_light.png, sheet_dark.png (72px, enum 순서, 한 줄 8개)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bible_app/pages/sheets/treasure_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Brightness b, Widget child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(brightness: b),
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  for (final b in Brightness.values) {
    testWidgets('모든 보물 아이콘이 오류 없이 그려진다 (${b.name})', (tester) async {
      for (final g in TG.values) {
        await tester.pumpWidget(_app(b, Row(mainAxisSize: MainAxisSize.min, children: [
          for (final s in [18.0, 24.0, 48.0]) TIcon(g, size: s),
          TIcon(g, size: 24, on: true),
        ])));
        expect(tester.takeException(), isNull, reason: 'TG.${g.name} 을 그리지 못했어요');
        expect(find.byType(TIcon), findsNWidgets(4));
      }
    });
  }

  test('아이콘 이름이 겹치지 않는다', () {
    expect(TG.values.map((g) => g.name).toSet().length, TG.values.length);
  });

  final sheet = Platform.environment['TICON_SHEET'];
  testWidgets('아이콘 한 장에 모아 그리기', (tester) async {
    const cols = 8, cell = 96.0;
    final rows = (TG.values.length / cols).ceil();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(cols * cell, rows * cell);
    addTearDown(tester.view.reset);
    // ignore: avoid_print
    print('순서: ${[for (final (i, g) in TG.values.indexed) '${i ~/ cols + 1}-${i % cols + 1} ${g.name}'].join(', ')}');
    for (final b in Brightness.values) {
      final dark = b == Brightness.dark;
      final key = GlobalKey();
      await tester.pumpWidget(_app(b, RepaintBoundary(
        key: key,
        child: Container(
          color: dark ? const Color(0xFF0D1B2A) : const Color(0xFFF7F9FC),
          width: cols * cell, height: rows * cell,
          child: Wrap(children: [
            for (final g in TG.values)
              SizedBox(width: cell, height: cell, child: Center(child: TIcon(g, size: 72,
                  color: dark ? const Color(0xFFE8E3D8) : const Color(0xFF1B4F72)))),
          ]),
        ),
      )));
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final rb = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await rb.toImage();
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        final f = File('build/ticons/sheet_${b.name}.png')..createSync(recursive: true);
        f.writeAsBytesSync(data!.buffer.asUint8List());
      });
    }
  }, skip: sheet == null || sheet.isEmpty);
}
