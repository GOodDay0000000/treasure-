// 어린이 성경 그림 2 — 이야기 차례 17–34.
// 규칙과 도구는 kids_art.dart 머리말, 본보기는 kids_scenes_1.dart의 'creation'.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'kids_art.dart';

// ── 이 파일에서만 쓰는 모양 ──

Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// 뿔(뿔나팔·기름 뿔). 가는 끝 (x, y), 길이 len, rot만큼 돌림
void _horn(Canvas c, KidsArt a, double x, double y, double len, {double rot = 0, Color? color}) {
  c.save();
  c.translate(x, y);
  c.rotate(rot);
  final p = Path()
    ..moveTo(0, 0)
    ..quadraticBezierTo(len * 0.6, len * 0.16, len, -len * 0.3)
    ..lineTo(len * 0.8, -len * 0.46)
    ..quadraticBezierTo(len * 0.5, -len * 0.06, 0, -len * 0.07)
    ..close();
  c.drawPath(p, a.fill(color ?? a.cream));
  c.drawPath(p, _stroke(color ?? a.cream, len * 0.05));
  a.line(c, len * 0.8, -len * 0.46, len, -len * 0.3, a.woodDark, len * 0.09);
  a.line(c, len * 0.3, len * 0.02, len * 0.27, -len * 0.1, a.woodDark, len * 0.04);
  c.restore();
}

/// 비스듬히 놓인 돌덩이. 가운데 (x, y)
void _block(Canvas c, KidsArt a, double x, double y, double w, double h, double rot,
    {Color? color}) {
  c.save();
  c.translate(x, y);
  c.rotate(rot);
  c.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: w, height: h), const Radius.circular(1.2)),
      a.fill(color ?? a.stone));
  c.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: w, height: h), const Radius.circular(1.2)),
      _stroke(a.stoneDark, 0.7));
  c.restore();
}

/// 앉은 사람 (얼굴 없음). 바닥 가운데 (x, y), 앉은키 h
void _sit(Canvas c, KidsArt a, double x, double y, double h, Color robe) {
  final r = h * 0.2;
  final p = Path()
    ..moveTo(x - h * 0.44, y)
    ..quadraticBezierTo(x - h * 0.4, y - h * 0.62, x, y - h * 0.64)
    ..quadraticBezierTo(x + h * 0.4, y - h * 0.62, x + h * 0.44, y)
    ..close();
  c.drawPath(p, a.fill(robe));
  c.drawCircle(Offset(x, y - h * 0.64 - r * 0.75), r, a.fill(a.skin));
}

/// 엎드려 있는 사자 (입을 다물고 눈을 감음). 발밑 가운데 (x, y), 길이 w
void _lion(Canvas c, KidsArt a, double x, double y, double w, {bool left = false}) {
  c.save();
  c.translate(x, y);
  if (left) c.scale(-1, 1);
  final body = a.fill(a.sandDark);
  // 꼬리
  final tail = Path()
    ..moveTo(-w * 0.44, -w * 0.12)
    ..quadraticBezierTo(-w * 0.66, -w * 0.1, -w * 0.6, -w * 0.36);
  c.drawPath(tail, _stroke(a.sandDark, w * 0.06));
  c.drawCircle(Offset(-w * 0.6, -w * 0.38), w * 0.055, a.fill(a.woodDark));
  // 몸·앞발
  c.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTRB(-w * 0.5, -w * 0.36, w * 0.22, 0), Radius.circular(w * 0.17)),
      body);
  c.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTRB(w * 0.02, -w * 0.11, w * 0.5, 0), Radius.circular(w * 0.055)),
      body);
  // 갈기·얼굴
  c.drawCircle(Offset(w * 0.22, -w * 0.36), w * 0.25, a.fill(a.woodDark));
  c.drawCircle(Offset(w * 0.1, -w * 0.55), w * 0.06, a.fill(a.sandDark));
  c.drawCircle(Offset(w * 0.36, -w * 0.55), w * 0.06, a.fill(a.sandDark));
  c.drawCircle(Offset(w * 0.24, -w * 0.34), w * 0.165, a.fill(a.sand));
  final lw = math.max(0.6, w * 0.025);
  a.line(c, w * 0.15, -w * 0.38, w * 0.2, -w * 0.38, a.ink, lw);
  a.line(c, w * 0.28, -w * 0.38, w * 0.33, -w * 0.38, a.ink, lw);
  c.drawCircle(Offset(w * 0.24, -w * 0.29), w * 0.03, a.fill(a.ink));
  c.restore();
}

/// 보리 한 줄기. 밑 (x, y), 높이 h, tilt만큼 기울임
void _barley(Canvas c, KidsArt a, double x, double y, double h, [double tilt = 0]) {
  a.line(c, x, y, x + tilt, y - h * 0.62, a.gold, math.max(0.8, h * 0.07));
  c.save();
  c.translate(x + tilt * 1.25, y - h * 0.8);
  c.rotate(tilt / h * 1.4);
  c.drawOval(Rect.fromCenter(center: Offset.zero, width: h * 0.22, height: h * 0.44),
      a.fill(a.sunColor));
  c.restore();
}

/// 보릿단. 밑 가운데 (x, y), 높이 h
void _sheaf(Canvas c, KidsArt a, double x, double y, double h) {
  final p = Path()
    ..moveTo(x - h * 0.3, y)
    ..lineTo(x - h * 0.1, y - h * 0.5)
    ..lineTo(x - h * 0.36, y - h * 0.92)
    ..quadraticBezierTo(x, y - h * 1.12, x + h * 0.36, y - h * 0.92)
    ..lineTo(x + h * 0.1, y - h * 0.5)
    ..lineTo(x + h * 0.3, y)
    ..close();
  c.drawPath(p, a.fill(a.gold));
  for (var i = -2; i <= 2; i++) {
    a.oval(c, x + i * h * 0.15, y - h * 0.95 + i.abs() * h * 0.03, h * 0.13, h * 0.26, a.sunColor);
  }
  a.line(c, x - h * 0.1, y - h * 0.5, x + h * 0.1, y - h * 0.5, a.woodDark, math.max(1, h * 0.09));
}

/// 번개 한 줄기. 위 끝 (x, y)
void _bolt(Canvas c, KidsArt a, double x, double y) {
  final p = Path()
    ..moveTo(x, y)
    ..lineTo(x - 4, y + 9)
    ..lineTo(x + 1.5, y + 9)
    ..lineTo(x - 3.5, y + 19);
  c.drawPath(p, _stroke(a.sunColor, 2));
}

/// 창. 밑 (x, y), 길이 h
void _spear(Canvas c, KidsArt a, double x, double y, double h) {
  a.line(c, x, y, x, y - h, a.woodDark, 1.6);
  final p = Path()
    ..moveTo(x, y - h - 5)
    ..lineTo(x + 2.2, y - h + 1)
    ..lineTo(x - 2.2, y - h + 1)
    ..close();
  c.drawPath(p, a.fill(a.stoneDark));
}

/// 위가 둥근 문·창 모양
RRect _arch(double l, double t, double r, double b) => RRect.fromRectAndCorners(
      Rect.fromLTRB(l, t, r, b),
      topLeft: Radius.circular((r - l) / 2),
      topRight: Radius.circular((r - l) / 2),
    );

final Map<String, KidsScenePaint> kidsScenes2 = {
  // 시내 산: 꼭대기를 덮은 짙은 구름·번개, 구름 속 불빛(산에서 솟는 불로 그리지 않음), 산 아래 진 (출 19:16–18)
  'ten_commandments': (Canvas c, KidsArt a) {
    a.sky(c, top: a.nightLow, bottom: a.dawn);
    a.cloud(c, 60, 9, 112, color: a.grey);
    // 넓고 둥근 산 — 꼭대기는 구름에 묻힌다
    final mount = Path()
      ..moveTo(0, 78)
      ..cubicTo(26, 72, 38, 28, 60, 28)
      ..cubicTo(82, 28, 94, 72, 120, 78)
      ..close();
    c.drawPath(mount, a.fill(a.stoneDark));
    // 위에서 내려온 불빛이 구름 속에서 비친다
    a.glow(c, 60, 22, 22, color: a.fire);
    a.glow(c, 60, 22, 10, color: a.fireCore);
    a.cloud(c, 60, 30, 84, color: Color.lerp(a.grey, a.cloudColor, 0.35)!.withValues(alpha: 0.82));
    a.cloud(c, 38, 36, 40, color: a.grey);
    a.cloud(c, 84, 37, 40, color: a.grey);
    _bolt(c, a, 14, 36);
    _bolt(c, a, 110, 36);
    a.ground(c, 76, color: a.sand);
    a.tent(c, 20, 87, 18);
    a.tent(c, 44, 84, 13, color: a.brown);
    a.tent(c, 78, 84, 13, color: a.brown);
    a.tent(c, 100, 87, 18);
  },

  // 무너지는 여리고 성벽과 닫힌 성문, 앞쪽에 크게 양의 뿔나팔 (수 6:20)
  'jericho': (Canvas c, KidsArt a) {
    a.sky(c, top: a.skyTop, bottom: a.dawn);
    a.sun(c, 102, 16, 6);
    a.ground(c, 68, color: a.sand);
    // 망대와 성벽
    for (final x in [5.0, 13.0, 21.0]) {
      a.box(c, x, 17, 6, 7, a.stone, 1);
    }
    a.wall(c, const Rect.fromLTRB(5, 22, 27, 68));
    for (final x in [29.0, 39.0, 49.0]) {
      a.box(c, x, 30, 6, 6, a.stone, 1);
    }
    a.wall(c, const Rect.fromLTRB(27, 34, 62, 68));
    final edge = Path()
      ..moveTo(62, 34)
      ..lineTo(68, 43)
      ..lineTo(64, 49)
      ..lineTo(72, 57)
      ..lineTo(68, 62)
      ..lineTo(76, 68)
      ..lineTo(62, 68)
      ..close();
    c.drawPath(edge, a.fill(a.stone));
    // 닫힌 성문
    c.drawRRect(_arch(35, 46, 51, 68), a.fill(a.woodDark));
    a.line(c, 43, 47, 43, 68, a.ink, 1);
    a.line(c, 36, 57, 50, 57, a.ink, 1.4);
    // 금
    c.drawPath(
        Path()
          ..moveTo(57, 35)
          ..lineTo(54, 42)
          ..lineTo(58, 47)
          ..lineTo(55, 54),
        _stroke(a.ink, 1));
    // 떨어지는 돌
    a.oval(c, 94, 70, 48, 9, a.sandDark.withValues(alpha: 0.6));
    _block(c, a, 76, 30, 9, 6, 0.5);
    _block(c, a, 88, 40, 10, 6, -0.4);
    _block(c, a, 81, 52, 9, 6, 0.9);
    _block(c, a, 108, 46, 8, 5, -0.8);
    _block(c, a, 97, 56, 10, 6, 0.3);
    _block(c, a, 88, 66, 11, 7, -0.2);
    _block(c, a, 104, 66, 9, 6, 0.6);
    // 뿔나팔
    _horn(c, a, 22, 87, 44);
    a.line(c, 70, 69, 75, 66, a.gold, 1.2);
    a.line(c, 71, 74, 77, 74, a.gold, 1.2);
    a.line(c, 67, 65, 70, 60, a.gold, 1.2);
  },

  // 밤중에 진 둘레에서 든 횃불 둘, 깨뜨린 항아리, 나팔. 미디안 진은 멀리 가운데에 작게 — 불이 장막에 닿지 않게 (삿 7:19–20)
  'gideon': (Canvas c, KidsArt a) {
    a.nightSky(c, stars: 14, seed: 4, starsBelow: 38);
    a.moon(c, 60, 13, 5.5);
    a.ground(c, 50, color: Color.lerp(a.grassDark, a.nightTop, 0.45));
    for (final x in [38.0, 49.0, 60.0, 71.0, 82.0]) {
      a.tent(c, x, 55, 8.5, color: a.grey);
    }
    a.ground(c, 60, color: Color.lerp(a.leafDark, a.nightTop, 0.5));
    // 높이 든 횃불 (양쪽 끝, 진 바깥)
    for (final x in [15.0, 105.0]) {
      a.glow(c, x, 42, 15, color: a.fire);
      a.line(c, x, 90, x, 50, a.woodDark, 2.8);
      a.box(c, x - 2.6, 46, 5.2, 7, a.wood, 1.6);
      a.flame(c, x, 49, 20);
    }
    // 깨진 항아리: 목 한쪽과 배가 남고 한쪽이 떨어져 나감
    const jx = 44.0, jy = 87.0, jh = 24.0;
    final gone = Path()
      ..moveTo(jx + 0.5, jy - jh * 1.1)
      ..lineTo(jx + 2, jy - jh * 0.74)
      ..lineTo(jx - 2, jy - jh * 0.62)
      ..lineTo(jx + 3, jy - jh * 0.5)
      ..lineTo(jx + 1, jy - jh * 0.36)
      ..lineTo(jx + 6, jy - jh * 0.3)
      ..lineTo(jx + jh, jy - jh * 0.4)
      ..lineTo(jx + jh, jy - jh * 1.1)
      ..close();
    c.save();
    c.clipPath(Path.combine(PathOperation.difference, Path()..addRect(KidsArt.bounds), gone));
    a.jar(c, jx, jy, jh);
    c.restore();
    // 조각
    for (final p in [(57.0, 88.0, 0.0), (64.0, 84.0, 0.8), (30.0, 88.0, -0.5), (70.0, 89.0, -0.3)]) {
      c.save();
      c.translate(p.$1, p.$2);
      c.rotate(p.$3);
      c.drawPath(
          Path()
            ..moveTo(-3, 0)
            ..lineTo(1, -4.4)
            ..lineTo(3.4, 0.4)
            ..close(),
          a.fill(a.wood));
      c.restore();
    }
    // 나팔
    _horn(c, a, 66, 80, 27);
  },

  // 보리밭에서 이삭을 줍는 룻, 멀리 베들레헴 (룻 2:2–3)
  'ruth': (Canvas c, KidsArt a) {
    a.sky(c);
    a.sun(c, 20, 15, 7);
    a.hill(c, 86, 30, 130, color: a.grassDark);
    a.house(c, 80, 42, 11, 8);
    a.house(c, 93, 44, 12, 9);
    a.house(c, 105, 45, 9, 7);
    a.ground(c, 52, color: a.sand);
    // 아직 서 있는 보리
    for (var i = 0; i < 24; i++) {
      _barley(c, a, 3.0 + i * 5, 57.0 + (i.isOdd ? 2 : 0), 13, i.isOdd ? 1 : -0.6);
    }
    a.line(c, 0, 57, 120, 57, a.gold, 1.6);
    // 벤 자리
    for (final y in [66.0, 76.0, 86.0]) {
      for (var x = 6.0 + (y % 4); x < 120; x += 9) {
        a.line(c, x, y, x + 0.6, y - 2.2, a.sandDark, 0.9);
      }
    }
    _sheaf(c, a, 104, 80, 19);
    _sheaf(c, a, 86, 70, 14);
    // 룻과 주운 이삭
    a.figure(c, 38, 86, 34, a.blue);
    a.line(c, 42, 66, 50, 62, a.blue, 3);
    _barley(c, a, 50, 64, 13, -2.4);
    _barley(c, a, 51, 64, 14, 0.4);
    _barley(c, a, 52, 64, 13, 3);
    // 떨어진 이삭
    for (final p in [(64.0, 84.0, 0.5), (74.0, 78.0, -0.4), (18.0, 80.0, 0.9), (60.0, 72.0, 1.2)]) {
      c.save();
      c.translate(p.$1, p.$2);
      c.rotate(p.$3);
      c.drawOval(Rect.fromCenter(center: Offset.zero, width: 6, height: 2.6), a.fill(a.gold));
      a.line(c, -3, 0, -6, 0, a.gold, 0.8);
      c.restore();
    }
  },

  // 밤에 하나님의 집에 누운 어린 사무엘, 꺼지지 않은 등불 (삼상 3:3–4)
  'samuel': (Canvas c, KidsArt a) {
    c.drawRect(KidsArt.bounds, a.fill(a.woodDark));
    // 창밖의 밤
    c.drawRRect(_arch(12, 10, 38, 42), a.fill(a.nightLow));
    a.moon(c, 26, 22, 5);
    c.drawCircle(const Offset(19, 32), 0.8, a.fill(a.light));
    c.drawCircle(const Offset(32, 34), 0.7, a.fill(a.light));
    c.drawRRect(_arch(12, 10, 38, 42), _stroke(a.wood, 1.8));
    // 부르시는 소리를 빛으로
    a.rays(c, 66, 0, 72, 8, 46);
    a.ground(c, 64, color: a.wood);
    // 등불
    a.glow(c, 106, 33, 13, color: a.fireCore);
    a.line(c, 106, 64, 106, 42, a.gold, 1.8);
    a.box(c, 100, 62, 12, 3.4, a.gold, 1.5);
    c.drawArc(const Rect.fromLTRB(100, 34, 112, 46), 0, math.pi, true, a.fill(a.gold));
    a.flame(c, 106, 40, 9);
    // 자리와 아이
    a.box(c, 30, 70, 66, 12, a.cream, 4);
    a.oval(c, 84, 71, 16, 8, a.wool);
    c.drawCircle(const Offset(82, 67.5), 4.6, a.fill(a.skin));
    a.box(c, 36, 64, 42, 13, a.blue, 6);
    a.line(c, 40, 68, 72, 68, a.skyLow.withValues(alpha: 0.5), 1);
  },

  // 양을 지키던 막내 다윗에게 붓는 뿔의 기름 (삼상 16:11–13)
  'david_anointed': (Canvas c, KidsArt a) {
    a.sky(c);
    a.cloud(c, 24, 14, 22);
    a.hill(c, 24, 46, 120, color: a.grassDark);
    a.hill(c, 92, 56, 150);
    a.sheep(c, 14, 64, 14);
    a.sheep(c, 30, 76, 13, left: true);
    a.sheep(c, 110, 80, 12, left: true);
    // 다윗
    a.figure(c, 54, 86, 30, a.red);
    // 사무엘과 기름 뿔
    a.line(c, 86, 58, 78, 33, a.brown, 4.4);
    a.figure(c, 91, 88, 46, a.brown);
    _horn(c, a, 78, 30, 24, rot: 2.9);
    c.drawCircle(const Offset(78, 31), 2.4, a.fill(a.skin));
    c.drawCircle(const Offset(55.6, 46.5), 1.3, a.fill(a.sunColor));
    c.drawCircle(const Offset(54.6, 51), 1.6, a.fill(a.sunColor));
  },

  // 골짜기를 사이에 둔 작은 다윗과 큰 골리앗, 물매와 시내의 돌 다섯 (삼상 17:40)
  'david_goliath': (Canvas c, KidsArt a) {
    a.sky(c);
    a.hill(c, 12, 40, 116, color: a.grassDark);
    a.hill(c, 108, 34, 112);
    final brook = Path()
      ..moveTo(58, 56)
      ..cubicTo(52, 66, 68, 70, 60, 78)
      ..cubicTo(55, 84, 50, 87, 46, 90)
      ..lineTo(86, 90)
      ..cubicTo(84, 84, 76, 80, 74, 75)
      ..cubicTo(72, 68, 60, 64, 62, 56)
      ..close();
    c.drawPath(brook, a.fill(a.sea));
    a.waves(c, 86, rows: 1, from: 46, to: 86);
    // 골리앗
    a.figure(c, 96, 72, 50, a.grey);
    c.drawArc(Rect.fromCircle(center: const Offset(96, 29.5), radius: 8), math.pi, math.pi, true,
        a.fill(a.wood));
    _spear(c, a, 111, 74, 56);
    a.oval(c, 85, 54, 13, 19, a.brown);
    c.drawCircle(const Offset(85, 54), 2, a.fill(a.gold));
    // 다윗과 물매
    a.figure(c, 26, 72, 22, a.red);
    c.drawPath(
        Path()
          ..moveTo(30, 58)
          ..quadraticBezierTo(36, 50, 42, 45),
        _stroke(a.ink, 1));
    a.oval(c, 43, 44, 5, 3.6, a.woodDark);
    // 매끄러운 돌 다섯
    for (final p in [(16.0, 82.0), (24.0, 85.0), (32.0, 82.0), (20.0, 78.0), (29.0, 77.0)]) {
      a.oval(c, p.$1, p.$2, 6, 4.2, a.stone);
    }
  },

  // 들판에서 작별하는 두 친구, 활과 쏜 화살 셋, 바위 (삼상 20:20, 41)
  'david_jonathan': (Canvas c, KidsArt a) {
    a.sky(c, top: a.skyTop, bottom: a.dawn);
    a.hill(c, 96, 44, 130, color: a.grassDark);
    a.ground(c, 60);
    a.tree(c, 8, 62, 30);
    a.rock(c, 26, 76, 32);
    // 서로 안은 두 사람
    a.figure(c, 52, 84, 37, a.purple);
    a.figure(c, 65, 84, 35, a.red);
    a.line(c, 55, 60, 66, 64, a.purple, 3.6);
    a.line(c, 62, 62, 51, 66, a.red, 3.6);
    // 활
    c.drawArc(Rect.fromCircle(center: const Offset(86, 70), radius: 13), -math.pi / 2, math.pi,
        false, _stroke(a.woodDark, 2.2));
    a.line(c, 86, 57, 86, 83, a.cream, 0.8);
    // 멀리 쏜 화살 셋
    for (final p in [(104.0, 70.0), (111.0, 78.0), (100.0, 82.0)]) {
      a.line(c, p.$1, p.$2, p.$1 + 4, p.$2 - 11, a.woodDark, 1.1);
      a.line(c, p.$1 + 4, p.$2 - 11, p.$1 + 2, p.$2 - 12, a.red, 1.6);
      a.line(c, p.$1 + 4, p.$2 - 11, p.$1 + 6, p.$2 - 10.4, a.red, 1.6);
    }
  },

  // 밤의 꿈에 비친 빛과 어린 왕의 왕관 (왕상 3:5)
  'solomon': (Canvas c, KidsArt a) {
    a.nightSky(c, stars: 18, seed: 7, starsBelow: 46);
    a.rays(c, 60, 0, 72, 16, 70);
    a.glow(c, 60, 12, 24);
    a.ground(c, 74, color: a.stoneDark);
    a.box(c, 22, 66, 76, 10, a.stone, 2);
    a.box(c, 30, 58, 60, 10, a.stoneDark, 2);
    a.box(c, 36, 48, 48, 13, a.purple, 6);
    a.line(c, 40, 59, 80, 59, a.gold, 1.2);
    a.crown(c, 60, 48, 34);
  },

  // 돌 열두 개 제단에 내린 불과 도랑의 물 (왕상 18:31–38)
  'elijah': (Canvas c, KidsArt a) {
    a.sky(c);
    a.hill(c, 60, 52, 260, color: a.sandDark);
    a.ground(c, 72, color: a.sand);
    // 도랑
    a.oval(c, 66, 80, 66, 14, a.sea);
    a.oval(c, 66, 79.4, 54, 8.5, a.sand);
    // 내려온 불
    a.rays(c, 66, 0, 54, 10, 30, color: a.fire);
    a.glow(c, 66, 42, 20, color: a.fireCore);
    // 돌 열두 개 (5·4·3)
    var n = 0;
    for (var row = 0; row < 3; row++) {
      final count = 5 - row;
      final y = 72.0 - row * 7.4;
      final x0 = 66 - count * 4.3;
      for (var i = 0; i < count; i++, n++) {
        a.box(c, x0 + i * 8.6 + 0.4, y, 7.8, 6.8, n.isEven ? a.stone : a.stoneDark, 2);
      }
    }
    a.line(c, 55, 55.5, 77, 55.5, a.woodDark, 2.6);
    a.line(c, 58, 53, 74, 53, a.wood, 2.2);
    a.flame(c, 56, 54, 14);
    a.flame(c, 76, 54, 14);
    a.flame(c, 66, 54, 27);
    // 엘리야와 물을 부은 통
    a.figure(c, 16, 86, 32, a.brown, armsUp: true);
    a.jar(c, 108, 87, 14);
  },

  // 좁은 요단 강에 어깨까지 잠긴 나아만, 일곱 번 잠근 것을 물 동그라미 일곱 겹으로 (왕하 5:14)
  'naaman': (Canvas c, KidsArt a) {
    a.sky(c);
    a.cloud(c, 96, 12, 22);
    a.hill(c, 28, 24, 140, color: a.grassDark);
    a.hill(c, 100, 30, 120);
    // 건너편 강둑
    a.water(c, 46, waves: false);
    a.box(c, 0, 44, 120, 4, a.sandDark, 0);
    a.bush(c, 14, 46, 20, color: a.leafDark);
    a.bush(c, 40, 45, 12);
    a.bush(c, 92, 46, 16, color: a.leafDark);
    a.bush(c, 110, 45, 12);
    // 어깨까지 잠긴 사람
    c.save();
    c.clipRect(const Rect.fromLTRB(0, 0, 120, 64));
    a.figure(c, 60, 88, 40, a.cream);
    c.restore();
    // 물 동그라미 일곱 겹
    for (var i = 0; i < 7; i++) {
      final w = 20.0 + i * 12;
      c.drawOval(Rect.fromCenter(center: const Offset(60, 64.5), width: w, height: w * 0.2),
          _stroke(a.foam.withValues(alpha: 0.95 - i * 0.1), 1.3 - i * 0.08));
    }
    // 가까운 강둑
    final bank = Path()
      ..moveTo(0, 90)
      ..lineTo(0, 78)
      ..quadraticBezierTo(34, 73, 64, 82)
      ..quadraticBezierTo(94, 89, 120, 80)
      ..lineTo(120, 90)
      ..close();
    c.drawPath(bank, a.fill(a.sand));
    a.bush(c, 10, 80, 18);
    a.rock(c, 106, 88, 14);
  },

  // 고치던 성전에서 찾은 율법책 두루마리 (왕하 22:8)
  'josiah': (Canvas c, KidsArt a) {
    a.sky(c);
    a.cloud(c, 100, 12, 20);
    a.ground(c, 66, color: a.sand);
    // 성전
    a.wall(c, const Rect.fromLTRB(28, 20, 92, 58), color: a.cream, brick: 8);
    a.box(c, 24, 14, 72, 8, a.sandDark, 2);
    c.drawRRect(_arch(50, 32, 70, 58), a.fill(a.shade));
    a.box(c, 34, 22, 7, 36, a.stone, 2);
    a.box(c, 79, 22, 7, 36, a.stone, 2);
    a.box(c, 22, 58, 76, 5, a.stone, 1);
    a.box(c, 16, 63, 88, 5, a.stoneDark, 1);
    // 고치는 중: 사다리와 돌
    a.line(c, 100, 66, 91, 26, a.woodDark, 1.4);
    a.line(c, 107, 66, 98, 26, a.woodDark, 1.4);
    for (var i = 0; i < 5; i++) {
      final y = 60.0 - i * 7.5;
      final x = 98.7 - i * 1.7;
      a.line(c, x, y, x + 7, y, a.woodDark, 1.2);
    }
    _block(c, a, 12, 64, 10, 6, 0.3);
    _block(c, a, 112, 74, 9, 6, -0.3);
    // 찾은 책
    a.glow(c, 60, 74, 24);
    a.scroll(c, 60, 74, 42);
  },

  // 절반쯤 올라간 예루살렘 성벽(새 돌이라 밝은 색, 높은 쪽이 오른쪽), 돌 놓는 사람과 창을 든 사람 (느 4:6, 17)
  'nehemiah': (Canvas c, KidsArt a) {
    a.sky(c);
    a.cloud(c, 26, 14, 24);
    a.ground(c, 72, color: a.sandDark);
    // 여리고 그림과 갈리게 좌우를 뒤집어 그린다
    c.save();
    c.translate(120, 0);
    c.scale(-1, 1);
    for (final x in [1.0, 11.0, 21.0, 31.0]) {
      a.box(c, x, 26, 6, 6, a.cream, 1);
    }
    a.wall(c, const Rect.fromLTRB(0, 30, 40, 72), color: a.cream);
    a.wall(c, const Rect.fromLTRB(40, 44, 72, 72), color: a.cream);
    a.wall(c, const Rect.fromLTRB(72, 58, 96, 72), color: a.cream);
    // 사다리
    a.line(c, 48, 86, 56, 46, a.woodDark, 1.5);
    a.line(c, 56, 86, 64, 46, a.woodDark, 1.5);
    for (var i = 0; i < 5; i++) {
      final y = 80.0 - i * 7.5;
      final x = 49.2 + i * 1.5;
      a.line(c, x, y, x + 8, y, a.woodDark, 1.2);
    }
    // 돌을 놓는 사람
    a.figure(c, 84, 58, 22, a.green);
    a.line(c, 81, 45, 75, 49, a.green, 2.6);
    _block(c, a, 73, 54, 10, 7, 0, color: a.cream);
    // 한 손에 창을 든 사람
    a.figure(c, 106, 88, 28, a.blue);
    a.line(c, 109, 71, 115, 68, a.blue, 2.8);
    _spear(c, a, 115, 88, 38);
    // 쌓을 돌
    _block(c, a, 14, 84, 11, 7, 0, color: a.cream);
    _block(c, a, 26, 84, 11, 7, 0, color: a.cream);
    _block(c, a, 20, 77, 11, 7, 0, color: a.cream);
    _block(c, a, 38, 85, 10, 6, 0.25, color: a.cream);
    c.restore();
  },

  // 왕궁 안뜰에 선 에스더에게 내민 금 지팡이 (에 5:1–2)
  'esther': (Canvas c, KidsArt a) {
    c.drawRect(KidsArt.bounds, a.fill(a.cream));
    a.box(c, 0, 0, 120, 9, a.purple, 0);
    a.line(c, 0, 9.6, 120, 9.6, a.gold, 1.4);
    for (final x in [6.0, 60.0]) {
      a.box(c, x, 10, 9, 60, a.stone, 1);
      a.box(c, x - 2, 10, 13, 4, a.stoneDark, 1);
      a.box(c, x - 2, 66, 13, 4, a.stoneDark, 1);
    }
    a.ground(c, 70, color: a.stoneDark);
    a.road(c, 40, 70, 70, 40, 90, 110, color: a.red);
    // 왕좌와 왕
    a.box(c, 78, 64, 42, 10, a.gold, 2);
    a.box(c, 86, 20, 28, 46, a.gold, 5);
    a.box(c, 89, 23, 22, 43, a.purple, 4);
    _sit(c, a, 100, 64, 30, a.blue);
    a.crown(c, 100, 36, 11);
    // 내민 금 지팡이
    a.line(c, 93, 53, 84, 50, a.blue, 3);
    a.line(c, 86, 50, 58, 42, a.sunColor, 2.2);
    c.drawCircle(const Offset(57, 41.6), 3, a.fill(a.sunColor));
    // 에스더
    a.figure(c, 36, 82, 38, a.green);
    a.crown(c, 36, 45.5, 9);
  },

  // 재 가운데 앉은 욥과 말없이 함께 앉은 친구 셋 (욥 2:8, 13)
  'job': (Canvas c, KidsArt a) {
    a.sky(c, top: a.grey, bottom: a.dawn);
    a.hill(c, 90, 52, 160, color: a.sandDark);
    a.ground(c, 64, color: a.sand);
    // 무너진 집
    a.box(c, 50, 52, 8, 12, a.stone, 1);
    _block(c, a, 62, 61, 10, 5, 0.35);
    _block(c, a, 45, 62, 7, 4, -0.3);
    // 재
    a.oval(c, 30, 82, 58, 18, a.grey);
    a.oval(c, 30, 80, 44, 11, a.stoneDark);
    for (final p in [(10.0, 84.0), (50.0, 85.0), (22.0, 88.0), (42.0, 88.5)]) {
      c.drawCircle(Offset(p.$1, p.$2), 1, a.fill(a.ink.withValues(alpha: 0.5)));
    }
    _sit(c, a, 30, 80, 30, a.brown);
    // 친구 셋
    _sit(c, a, 70, 86, 25, a.blue);
    _sit(c, a, 88, 82, 25, a.green);
    _sit(c, a, 106, 86, 25, a.purple);
  },

  // 둥근 풀무(가마) 불 속의 세 사람. 네 번째는 그리지 않고 세 사람을 감싼 넓은 빛으로만 (단 3:24–25)
  'fiery_furnace': (Canvas c, KidsArt a) {
    a.sky(c, top: a.skyTop, bottom: a.dawn);
    a.ground(c, 78, color: a.sand);
    // 꼭대기 구멍으로 솟는 불
    a.glow(c, 60, 12, 14, color: a.fire);
    a.flame(c, 60, 21, 19);
    // 둥근 가마
    final dome = _arch(14, 17, 106, 80);
    c.save();
    c.clipRRect(dome);
    a.wall(c, const Rect.fromLTRB(14, 17, 106, 80), color: a.brown, brick: 8);
    c.restore();
    c.drawRRect(dome, _stroke(a.woodDark, 1.6));
    a.box(c, 53, 15.5, 14, 4.5, a.woodDark, 2);
    final mouth = _arch(30, 30, 90, 80);
    c.drawRRect(mouth, a.fill(a.shade));
    c.save();
    c.clipRRect(mouth);
    c.drawRect(const Rect.fromLTRB(30, 28, 90, 80), a.fill(a.fire.withValues(alpha: 0.55)));
    a.flame(c, 40, 82, 40);
    a.flame(c, 80, 82, 40);
    a.flame(c, 58, 82, 52);
    // 사람 모양이 아닌 넓은 빛이 세 사람을 감싼다 — 불이 닿지 않음
    a.glow(c, 60, 62, 29);
    a.figure(c, 49, 77, 27, a.blue);
    a.figure(c, 60, 77, 27, a.green);
    a.figure(c, 71, 77, 27, a.purple);
    a.flame(c, 35, 81, 12);
    a.flame(c, 85, 81, 12);
    c.restore();
    c.drawRRect(mouth, _stroke(a.woodDark, 2.4));
  },

  // 사자굴 속의 다니엘, 입을 다문 사자들, 위에서 비치는 빛 (단 6:22)
  'daniel_lions': (Canvas c, KidsArt a) {
    c.drawRect(KidsArt.bounds, a.fill(a.shade));
    a.oval(c, 60, 50, 126, 100, a.stoneDark);
    a.oval(c, 60, 1, 36, 14, a.skyLow);
    a.rays(c, 60, 4, 76, 26, 56);
    a.ground(c, 72, color: a.stone);
    a.rock(c, 8, 76, 20, color: a.stoneDark);
    a.rock(c, 114, 75, 18, color: a.stoneDark);
    a.figure(c, 60, 80, 36, a.blue);
    _lion(c, a, 30, 86, 32);
    _lion(c, a, 92, 87, 30, left: true);
  },

  // 바다에 던져진 요나와 하나님이 보내신 큰 물고기, 위에는 배 (욘 1:15–17)
  'jonah': (Canvas c, KidsArt a) {
    a.sky(c, top: a.grey, bottom: a.skyLow);
    a.cloud(c, 26, 7, 40, color: a.grey);
    a.water(c, 24, waves: false);
    a.boat(c, 94, 28, 28);
    a.waves(c, 29, rows: 1);
    // 큰 물고기
    final col = Color.lerp(a.blue, a.ink, 0.3)!;
    const x = 45.0, y = 62.0, l = 76.0;
    final tail = Path()
      ..moveTo(x - l * 0.3, y)
      ..lineTo(x - l * 0.54, y - l * 0.2)
      ..quadraticBezierTo(x - l * 0.44, y, x - l * 0.54, y + l * 0.2)
      ..close();
    c.drawPath(tail, a.fill(col));
    final fin = Path()
      ..moveTo(x - l * 0.08, y - l * 0.17)
      ..quadraticBezierTo(x - l * 0.04, y - l * 0.32, x - l * 0.2, y - l * 0.3)
      ..lineTo(x - l * 0.2, y - l * 0.12)
      ..close();
    c.drawPath(fin, a.fill(col));
    final body = Rect.fromCenter(center: const Offset(x + l * 0.06, y), width: l * 0.8, height: l * 0.4);
    c.drawOval(body, a.fill(col));
    c.save();
    c.clipPath(Path()..addOval(body));
    a.oval(c, x + l * 0.06, y + l * 0.2, l * 0.8, l * 0.22, a.foam);
    // 벌린 입
    final mouth = Path()
      ..moveTo(x + l * 0.5, y - l * 0.1)
      ..lineTo(x + l * 0.27, y + l * 0.03)
      ..lineTo(x + l * 0.5, y + l * 0.1)
      ..close();
    c.drawPath(mouth, a.fill(a.seaDark));
    c.restore();
    c.drawCircle(const Offset(x + l * 0.27, y - l * 0.07), 2.2, a.fill(a.ink));
    // 가라앉는 요나
    c.save();
    c.translate(103, 49);
    c.rotate(0.6);
    a.figure(c, 0, 11, 23, a.red, armsUp: true);
    c.restore();
    for (final p in [(90.0, 40.0, 1.2), (114.0, 36.0, 0.9), (16.0, 44.0, 1.3), (22.0, 38.0, 0.9)]) {
      c.drawCircle(Offset(p.$1, p.$2), p.$3, _stroke(a.foam, 0.7));
    }
  },
};
