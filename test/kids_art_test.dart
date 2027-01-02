import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bible_app/pages/sheets/kids_art.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final data = jsonDecode(File('assets/data/kids_bible.json').readAsStringSync());
  final ids = [for (final s in data['stories'] as List) s['id'] as String];

  test('이야기마다 그림이 있고, 남는 그림은 없다', () {
    expect(ids.where((id) => !kKidsScenes.containsKey(id)).toList(), isEmpty,
        reason: '그림이 없는 이야기');
    expect(kKidsScenes.keys.where((id) => !ids.contains(id)).toList(), isEmpty,
        reason: '이야기가 없는 그림');
  });

  test('모든 그림이 밝은 화면·어두운 화면에서 오류 없이 그려진다', () {
    for (final dark in [false, true]) {
      for (final e in kKidsScenes.entries) {
        final rec = ui.PictureRecorder();
        final c = Canvas(rec, KidsArt.bounds);
        final before = c.getSaveCount();
        try {
          e.value(c, KidsArt(dark: dark));
        } catch (err) {
          fail('${e.key} (dark=$dark): $err');
        }
        expect(c.getSaveCount(), before, reason: '${e.key}: save/restore 짝이 안 맞음');
        rec.endRecording().dispose();
      }
      // 모르는 id일 때의 그림
      final rec = ui.PictureRecorder();
      KidsScenePainter(id: '없는 이야기', dark: dark).paint(Canvas(rec), const Size(240, 180));
      rec.endRecording().dispose();
    }
  });

  testWidgets('모르는 id여도 KidsScene이 그려진다', (tester) async {
    for (final b in [Brightness.light, Brightness.dark]) {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: b),
        home: const Center(child: SizedBox(width: 150, child: KidsScene(id: '없는 이야기'))),
      ));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(KidsScene)), const Size(150, 112.5));
    }
    await tester.pumpWidget(const MaterialApp(
      home: Center(child: SizedBox(width: 340, child: KidsScene(id: 'creation', radius: 20))),
    ));
    expect(tester.takeException(), isNull);
  });
}
