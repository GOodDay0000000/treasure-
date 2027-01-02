// 어린이 성경 그림을 한 장에 모아 PNG로 만든다 (눈으로 확인하는 용도).
// 환경 변수 KIDS_ART_SHEET가 있을 때만 돈다: 1|2|3|4 = 그 파일의 그림, all = 64편 차례대로.
//   KIDS_ART_SHEET=1 /c/flutter/bin/flutter.bat test test/kids_art_sheet_test.dart
// 결과: build/kids_art/sheet_<N>_light.png, sheet_<N>_dark.png (한 줄에 4칸, 칸 240×180)
// 칸 차례는 실행할 때 화면에 id로 찍힌다. 1번 장의 마지막 칸은 모르는 id일 때의 그림.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bible_app/pages/sheets/kids_art.dart';
import 'package:bible_app/pages/sheets/kids_scenes_1.dart';
import 'package:bible_app/pages/sheets/kids_scenes_2.dart';
import 'package:bible_app/pages/sheets/kids_scenes_3.dart';
import 'package:bible_app/pages/sheets/kids_scenes_4.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const _cols = 4;
const _cellW = 240.0;
const _cellH = 180.0;
const _gap = 12.0;

void main() {
  final which = Platform.environment['KIDS_ART_SHEET'];

  testWidgets('그림 모아 보기', (tester) async {
    final data = jsonDecode(File('assets/data/kids_bible.json').readAsStringSync());
    final order = [for (final s in data['stories'] as List) s['id'] as String];
    final maps = {'1': kidsScenes1, '2': kidsScenes2, '3': kidsScenes3, '4': kidsScenes4};

    late final List<String> ids;
    if (which == 'all') {
      ids = order;
    } else {
      final m = maps[which];
      if (m == null) fail('KIDS_ART_SHEET는 1, 2, 3, 4, all 가운데 하나');
      // 이야기 차례대로, json에 없는 id(시험 그림)는 뒤에
      ids = [...order.where(m.containsKey), ...m.keys.where((k) => !order.contains(k))];
      if (which == '1') ids.add('(fallback)');
    }

    final rows = (ids.length / _cols).ceil();
    final w = _cols * _cellW + (_cols + 1) * _gap;
    final h = rows * _cellH + (rows + 1) * _gap;
    tester.view.physicalSize = Size(w, h);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // ignore: avoid_print
    print('KIDS_ART_SHEET=$which · ${ids.length}칸 · 한 줄에 $_cols칸');
    for (var r = 0; r < rows; r++) {
      final row = ids.skip(r * _cols).take(_cols).toList();
      // ignore: avoid_print
      print('  ${r + 1}줄: ${row.join(' | ')}');
    }

    final dir = Directory('build/kids_art')..createSync(recursive: true);
    for (final dark in [false, true]) {
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
        home: RepaintBoundary(
          key: key,
          child: Container(
            // 어린이 성경 바탕색
            color: dark ? const Color(0xFF0D1B2A) : const Color(0xFFFFFBF2),
            padding: const EdgeInsets.all(_gap),
            alignment: Alignment.topLeft,
            child: Wrap(spacing: _gap, runSpacing: _gap, children: [
              for (final id in ids) SizedBox(width: _cellW, height: _cellH, child: KidsScene(id: id)),
            ]),
          ),
        ),
      ));
      // 밝기 바뀜은 서서히 넘어가므로 끝까지 기다린다
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      final file = File('${dir.path}/sheet_${which}_${dark ? 'dark' : 'light'}.png');
      await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        file.writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
      // ignore: avoid_print
      print('  → ${file.path}');
    }
  }, skip: which == null || which.isEmpty);
}
