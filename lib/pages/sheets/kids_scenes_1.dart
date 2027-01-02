// 어린이 성경 그림 1 — 이야기 차례 1–16.
// 규칙과 도구는 kids_art.dart 머리말. 아래 'creation'이 본보기.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'kids_art.dart';

// ── 이 파일에서만 쓰는 모양 ──

Paint _st(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

// 밤 그림의 땅 색 (낮 색을 밤하늘 쪽으로 가라앉힘)
Color _night(KidsArt a, Color color) => Color.lerp(color, a.nightTop, 0.55)!;

// 벗어 둔 신 한 짝, 위에서 본 모습. 가운데 (x, y), 길이 18. mirror = 오른발
void _sandal(Canvas c, KidsArt a, double x, double y, double tilt, bool mirror) {
  Path sole(double k) => Path()
    ..moveTo(0.4 * k, -8.5 * k)
    ..cubicTo(3.8 * k, -8.5 * k, 4.9 * k, -5.4 * k, 4.5 * k, -2.4 * k)
    ..cubicTo(4.1 * k, 0.4 * k, 2.7 * k, 2.4 * k, 2.7 * k, 5.2 * k)
    ..cubicTo(2.7 * k, 7.4 * k, 1.7 * k, 8.5 * k, 0, 8.5 * k)
    ..cubicTo(-1.8 * k, 8.5 * k, -2.8 * k, 7.4 * k, -2.8 * k, 5.2 * k)
    ..cubicTo(-2.8 * k, 2.6 * k, -4.4 * k, 0.4 * k, -4.6 * k, -2.8 * k)
    ..cubicTo(-4.8 * k, -6.0 * k, -3.0 * k, -8.5 * k, 0.4 * k, -8.5 * k)
    ..close();
  c.save();
  c.translate(x, y);
  c.rotate(tilt);
  c.scale(mirror ? -1.06 : 1.06, 1.06);
  c.drawPath(sole(1), a.fill(a.woodDark));
  c.drawPath(sole(0.82), a.fill(a.cream));
  // Y자 끈: 발가락 사이 기둥에서 양옆으로
  final strap = Path()
    ..moveTo(-3.7, 1.2)
    ..quadraticBezierTo(-1.8, -2.4, 0.5, -4.4)
    ..quadraticBezierTo(2.4, -2.2, 3.5, 1.4);
  c.drawPath(strap, _st(a.red, 1.6));
  c.drawCircle(const Offset(0.5, -4.7), 1.1, a.fill(a.red));
  c.restore();
}

// 곡식 단. 밑 가운데 (x, y), 높이 h, tilt = 기울기
void _sheaf(Canvas c, KidsArt a, double x, double y, double h, [double tilt = 0]) {
  c.save();
  c.translate(x, y);
  c.rotate(tilt);
  final p = Path()
    ..moveTo(-h * 0.24, 0)
    ..lineTo(-h * 0.08, -h * 0.45)
    ..lineTo(-h * 0.3, -h * 0.92)
    ..quadraticBezierTo(0, -h * 1.14, h * 0.3, -h * 0.92)
    ..lineTo(h * 0.08, -h * 0.45)
    ..lineTo(h * 0.24, 0)
    ..close();
  c.drawPath(p, a.fill(a.sunColor));
  c.drawPath(p, _st(a.sunColor, h * 0.06));
  a.line(c, -h * 0.12, -h * 0.8, -h * 0.04, -h * 0.5, a.gold, h * 0.05);
  a.line(c, h * 0.12, -h * 0.8, h * 0.04, -h * 0.5, a.gold, h * 0.05);
  a.box(c, -h * 0.12, -h * 0.5, h * 0.24, h * 0.1, a.woodDark, h * 0.04);
  c.restore();
}

// 곡식이 가득 든 자루. 밑 가운데 (x, y)
void _sack(Canvas c, KidsArt a, double x, double y, double w, double h) {
  a.oval(c, x, y - h, w * 0.82, h * 0.46, a.sunColor);
  final p = Path()
    ..moveTo(x - w * 0.42, y - h)
    ..cubicTo(x - w * 0.62, y - h * 0.5, x - w * 0.6, y, x - w * 0.3, y)
    ..lineTo(x + w * 0.3, y)
    ..cubicTo(x + w * 0.6, y, x + w * 0.62, y - h * 0.5, x + w * 0.42, y - h)
    ..close();
  c.drawPath(p, a.fill(a.cream));
  c.drawPath(
      Path()
        ..moveTo(x - w * 0.42, y - h)
        ..quadraticBezierTo(x, y - h + h * 0.16, x + w * 0.42, y - h),
      _st(a.brown, math.max(0.9, w * 0.07)));
  a.line(c, x - w * 0.12, y - h * 0.55, x - w * 0.16, y - h * 0.15, a.sandDark, 0.9);
  a.line(c, x + w * 0.14, y - h * 0.6, x + w * 0.18, y - h * 0.2, a.sandDark, 0.9);
}

// 갈대. 밑 (x, y), 높이 h, lean = 끝이 기우는 만큼
void _reed(Canvas c, KidsArt a, double x, double y, double h, [double lean = 0]) {
  a.line(c, x, y, x + lean, y - h, a.leafDark, 1.5);
  c.drawPath(
      Path()
        ..moveTo(x, y)
        ..quadraticBezierTo(x - lean - 1, y - h * 0.5, x - lean * 1.6 - 4, y - h * 0.62),
      _st(a.leaf, 1.5));
  a.oval(c, x + lean, y - h - 2.5, 3, 8, a.woodDark);
}

final Map<String, KidsScenePaint> kidsScenes1 = {
  // 창 1장 — 해는 낮을, 달과 별은 밤을 비추고, 바다와 땅, 열매 나무, 물고기와 새
  'creation': (Canvas c, KidsArt a) {
    a.sky(c);
    // 오른쪽은 밤: 비스듬히 나눈 하늘
    c.save();
    c.clipPath(Path()
      ..moveTo(70, 0)
      ..quadraticBezierTo(56, 30, 66, 60)
      ..lineTo(120, 60)
      ..lineTo(120, 0)
      ..close());
    a.nightSky(c, stars: 9, seed: 4, starsBelow: 40);
    a.moon(c, 98, 17, 8);
    a.star(c, 80, 12, 2.6);
    a.star(c, 110, 34, 2);
    c.restore();
    a.sun(c, 25, 20, 9);
    a.bird(c, 48, 14, 7);
    a.bird(c, 57, 21, 5);
    // 바다(왼쪽)와 땅(오른쪽)
    a.water(c, 56);
    a.hill(c, 96, 44, 96, color: a.grassDark);
    a.hill(c, 78, 58, 80);
    a.tree(c, 92, 60, 30, fruit: true);
    a.flower(c, 70, 72, 8);
    a.flower(c, 108, 70, 7, color: a.sunColor);
    a.fish(c, 22, 72, 15);
    a.fish(c, 40, 82, 10, color: a.sunColor, left: true);
  },

  // 창 3:1–6 — 동산 한가운데 열매 나무와 나무를 감은 뱀
  'garden': (Canvas c, KidsArt a) {
    a.sky(c);
    a.hill(c, 20, 50, 110, color: a.grassDark);
    a.hill(c, 104, 54, 100, color: a.grassDark);
    a.ground(c, 66);
    a.bush(c, 14, 68, 24);
    a.bush(c, 106, 68, 26);
    a.tree(c, 60, 80, 64, fruit: true);
    // 뱀: 줄기를 감고 올라가 오른쪽으로 머리를 내밈
    final snake = Path()
      ..moveTo(46, 82)
      ..cubicTo(56, 84, 68, 78, 64, 72)
      ..cubicTo(60, 66, 50, 68, 55, 61)
      ..cubicTo(59, 55, 70, 60, 76, 54);
    c.drawPath(snake, _st(a.purple, 3.4));
    a.oval(c, 78, 53, 7.5, 5, a.purple);
    c.drawCircle(const Offset(79.5, 52), 0.8, a.fill(a.light));
    a.flower(c, 30, 82, 9);
    a.flower(c, 92, 84, 8, color: a.sunColor);
    a.flower(c, 20, 88, 7, color: a.sunColor);
  },

  // 창 4:2–4 — 가인의 밭과 땅에서 거둔 것, 아벨의 양과 첫 새끼
  'cain_abel': (Canvas c, KidsArt a) {
    a.sky(c);
    a.cloud(c, 88, 16, 24);
    a.hill(c, 90, 44, 130, color: a.grassDark);
    a.ground(c, 58);
    // 왼쪽: 갈아 놓은 밭
    final field = Path()
      ..moveTo(0, 50)
      ..lineTo(50, 50)
      ..quadraticBezierTo(60, 70, 52, 90)
      ..lineTo(0, 90)
      ..close();
    c.drawPath(field, a.fill(a.brown));
    c.save();
    c.clipPath(field);
    for (var y = 56.0; y < 90; y += 7) {
      a.line(c, -2, y, 60, y, a.leaf, 2.2);
    }
    c.restore();
    _sheaf(c, a, 12, 58, 18);
    _sheaf(c, a, 30, 60, 20);
    // 거둔 것을 담은 바구니
    a.oval(c, 20, 72, 7, 7, a.red);
    a.oval(c, 27, 70.5, 7, 7, a.sunColor);
    a.oval(c, 33, 72, 6.5, 6.5, a.fire);
    a.basket(c, 26, 88, 26);
    // 오른쪽: 풀밭의 양과 어린 양
    a.sheep(c, 88, 66, 22);
    a.sheep(c, 104, 84, 22, left: true);
    a.sheep(c, 74, 86, 13);
  },

  // 창 8:11, 9:13 — 마른 땅에 선 큰 배, 잎사귀를 문 비둘기, 구름 사이 무지개
  'noah': (Canvas c, KidsArt a) {
    a.sky(c);
    a.rainbow(c, 60, 68, 54, band: 3.2);
    a.cloud(c, 12, 48, 30);
    a.cloud(c, 108, 50, 28);
    a.ground(c, 66);
    a.oval(c, 18, 82, 40, 7, a.sea);
    a.oval(c, 104, 85, 34, 6, a.sea);
    // 배
    a.box(c, 39, 41, 42, 13, a.wood, 1.5);
    c.drawPath(
        Path()
          ..moveTo(34, 42)
          ..lineTo(60, 32)
          ..lineTo(86, 42)
          ..close(),
        a.fill(a.woodDark));
    a.box(c, 46, 45, 5, 5, a.ink, 1);
    a.box(c, 57.5, 45, 5, 5, a.ink, 1);
    a.box(c, 69, 45, 5, 5, a.ink, 1);
    c.drawPath(
        Path()
          ..moveTo(24, 53)
          ..lineTo(96, 53)
          ..quadraticBezierTo(92, 70, 80, 70)
          ..lineTo(40, 70)
          ..quadraticBezierTo(28, 70, 24, 53)
          ..close(),
        a.fill(a.woodDark));
    a.line(c, 29, 59, 91, 59, a.wood, 1.2);
    a.line(c, 33, 64.5, 87, 64.5, a.wood, 1.2);
    a.box(c, 55, 58, 10, 12, a.ink, 1.5);
    // 비둘기와 새 잎사귀
    a.dove(c, 16, 15, 17);
    a.oval(c, 27, 14.5, 6, 3.2, a.leafDark);
  },

  // 창 11:3–4 — 들판에 벽돌로 쌓다 만 높은 탑과 도시
  'babel': (Canvas c, KidsArt a) {
    a.sky(c);
    a.ground(c, 70, color: a.sand);
    a.house(c, 16, 72, 20, 13);
    a.house(c, 102, 72, 22, 15);
    // 탑: 위로 갈수록 좁아지고 꼭대기는 덜 쌓임
    a.wall(c, const Rect.fromLTRB(30, 58, 90, 74), color: a.sandDark, brick: 7);
    a.wall(c, const Rect.fromLTRB(37, 44, 83, 58), color: a.wood, brick: 7);
    a.wall(c, const Rect.fromLTRB(43, 31, 77, 44), color: a.sandDark, brick: 7);
    a.wall(c, const Rect.fromLTRB(49, 20, 71, 31), color: a.wood, brick: 7);
    a.wall(c, const Rect.fromLTRB(49, 12, 58, 20), color: a.sandDark, brick: 7);
    a.wall(c, const Rect.fromLTRB(58, 16, 64, 20), color: a.sandDark, brick: 7);
    a.box(c, 28, 57, 64, 2.4, a.woodDark, 1);
    a.box(c, 35, 43, 50, 2.4, a.woodDark, 1);
    a.box(c, 41, 30, 38, 2.4, a.woodDark, 1);
    c.drawRRect(
        RRect.fromRectAndCorners(const Rect.fromLTRB(55, 62, 65, 74),
            topLeft: const Radius.circular(5), topRight: const Radius.circular(5)),
        a.fill(a.ink));
    a.cloud(c, 86, 20, 26);
    a.cloud(c, 24, 30, 20);
    // 쌓다 둔 벽돌
    a.box(c, 70, 80, 8, 4, a.wood, 0.8);
    a.box(c, 79, 80, 8, 4, a.sandDark, 0.8);
    a.box(c, 74.5, 76, 8, 4, a.sandDark, 0.8);
    a.box(c, 38, 82, 8, 4, a.wood, 0.8);
  },

  // 창 15:5 — 밤에 장막 밖에서 셀 수 없는 별을 올려다보는 아브람
  'abraham': (Canvas c, KidsArt a) {
    a.nightSky(c, stars: 34, seed: 6, starsBelow: 58);
    a.star(c, 22, 14, 3.4);
    a.star(c, 46, 26, 2.4);
    a.star(c, 64, 10, 2.8);
    a.star(c, 84, 22, 3.6);
    a.star(c, 104, 12, 2.4);
    a.star(c, 34, 40, 2);
    a.star(c, 108, 38, 2.6);
    a.star(c, 12, 34, 2.2);
    a.hill(c, 100, 60, 150, color: _night(a, a.sandDark));
    a.hill(c, 30, 68, 130, color: _night(a, a.sand));
    a.tent(c, 28, 84, 38);
    a.figure(c, 84, 82, 28, a.brown);
  },

  // 창 22:9, 13 — 산 위에 쌓은 제단과 나무, 뿔이 수풀에 걸린 숫양
  'isaac': (Canvas c, KidsArt a) {
    a.sky(c);
    a.mountain(c, 22, 20, 70, 70, color: a.stoneDark);
    a.mountain(c, 104, 30, 60, 70, color: a.stone);
    a.hill(c, 60, 52, 230, color: a.sandDark);
    // 제단과 그 위의 나무
    a.wall(c, const Rect.fromLTRB(12, 62, 44, 80), brick: 8);
    a.line(c, 13, 60, 43, 60, a.woodDark, 3);
    a.line(c, 16, 56.5, 40, 56.5, a.wood, 3);
    a.line(c, 20, 53, 37, 53, a.woodDark, 3);
    // 수풀과 숫양
    a.bush(c, 102, 84, 42, color: a.leaf);
    a.sheep(c, 74, 84, 28);
    // 뿔: 머리 위에서 수풀 쪽으로 말려 들어감
    c.drawPath(
        Path()
          ..moveTo(84, 66)
          ..cubicTo(84, 56, 97, 55, 97, 63)
          ..cubicTo(97, 68, 91, 68, 91.5, 64),
        _st(a.cream, 2.6));
    c.drawCircle(const Offset(101, 62), 5, a.fill(a.leafDark));
    c.drawCircle(const Offset(96, 71), 3.6, a.fill(a.leaf));
  },

  // 창 25:27–34 — 장막 앞에서 끓는 붉은 죽과 사냥꾼 에서의 활
  'jacob_esau': (Canvas c, KidsArt a) {
    a.sky(c);
    a.hill(c, 30, 46, 140, color: a.grassDark);
    a.ground(c, 64, color: a.sand);
    a.tent(c, 90, 70, 54);
    // 활과 화살
    c.drawPath(
        Path()
          ..moveTo(10, 50)
          ..quadraticBezierTo(28, 66, 10, 84),
        _st(a.woodDark, 2.4));
    a.line(c, 10, 50, 10, 84, a.cream, 0.9);
    a.line(c, 4, 67, 26, 67, a.wood, 1.4);
    c.drawPath(
        Path()
          ..moveTo(30, 67)
          ..lineTo(25, 64.2)
          ..lineTo(25, 69.8)
          ..close(),
        a.fill(a.stoneDark));
    // 불 위의 솥과 붉은 죽
    a.flame(c, 40, 89, 11);
    a.flame(c, 48, 89, 14);
    a.flame(c, 56, 89, 11);
    c.drawRRect(
        RRect.fromRectAndCorners(const Rect.fromLTRB(33, 60, 63, 81),
            bottomLeft: const Radius.circular(13), bottomRight: const Radius.circular(13)),
        a.fill(a.ink));
    a.oval(c, 48, 60, 30, 8, a.ink);
    a.oval(c, 48, 60, 25, 5.4, a.red);
    final steam = _st(a.foam.withValues(alpha: 0.8), 1.3);
    c.drawPath(
        Path()
          ..moveTo(43, 53)
          ..quadraticBezierTo(40, 49, 43, 45)
          ..quadraticBezierTo(46, 41, 43, 37),
        steam);
    c.drawPath(
        Path()
          ..moveTo(53, 52)
          ..quadraticBezierTo(50, 48, 53, 44)
          ..quadraticBezierTo(56, 40, 53, 36),
        steam);
    // 죽 한 그릇
    c.drawArc(const Rect.fromLTRB(70, 74, 86, 90), 0, math.pi, true, a.fill(a.brown));
    a.oval(c, 78, 82, 16, 4, a.red);
  },

  // 창 28:11–12 — 돌을 베고 잠든 야곱과 땅에서 하늘까지 닿은 사다리
  'jacob_dream': (Canvas c, KidsArt a) {
    a.nightSky(c, stars: 12, seed: 9, starsBelow: 50);
    a.glow(c, 98, 2, 34);
    a.hill(c, 50, 66, 220, color: _night(a, a.sandDark));
    // 사다리 (오르내리는 천사는 빛으로)
    const x1 = 56.0, y1 = 76.0, x2 = 92.0, y2 = 2.0;
    a.line(c, x1, y1, x2, y2, a.gold, 2);
    a.line(c, x1 + 11, y1, x2 + 11, y2, a.gold, 2);
    for (var i = 1; i <= 8; i++) {
      final t = i / 9;
      final x = x1 + (x2 - x1) * t, y = y1 + (y2 - y1) * t;
      a.line(c, x, y, x + 11, y, a.gold, 1.5);
    }
    a.glow(c, 73.5, 51, 7);
    a.glow(c, 85.5, 26.5, 6);
    // 돌베개와 누운 야곱
    a.rock(c, 44, 87, 15);
    c.save();
    c.translate(15, 81);
    c.rotate(math.pi / 2);
    a.figure(c, 0, 0, 27, a.brown);
    c.restore();
  },

  // 창 37:3, 7 — 아버지가 지어 준 고운 옷과 꿈에 본 곡식 단
  'joseph_coat': (Canvas c, KidsArt a) {
    a.sky(c);
    a.hill(c, 96, 52, 120, color: a.grassDark);
    a.hill(c, 30, 60, 150);
    // 옷: 넓게 펼친 모양에 색 줄무늬
    const cx = 42.0;
    final coat = Path()
      ..moveTo(cx - 6, 14)
      ..lineTo(cx - 14, 16)
      ..lineTo(cx - 32, 34)
      ..lineTo(cx - 25, 43)
      ..lineTo(cx - 14, 33)
      ..lineTo(cx - 18, 76)
      ..lineTo(cx + 18, 76)
      ..lineTo(cx + 14, 33)
      ..lineTo(cx + 25, 43)
      ..lineTo(cx + 32, 34)
      ..lineTo(cx + 14, 16)
      ..lineTo(cx + 6, 14)
      ..quadraticBezierTo(cx, 22, cx - 6, 14)
      ..close();
    final stripes = [a.red, a.sunColor, a.blue, a.green, a.purple];
    c.save();
    c.clipPath(coat);
    for (var i = 0; i < 11; i++) {
      c.drawRect(Rect.fromLTWH(cx - 33 + i * 6.0, 10, 6.1, 70), a.fill(stripes[i % 5]));
    }
    c.drawRect(const Rect.fromLTWH(0, 71, 120, 6), a.fill(a.gold));
    c.restore();
    // 곡식 단: 가운데 단은 서고 양옆의 단은 그쪽으로 몸을 숙여 절함 (잘리지 않게 안쪽에)
    _sheaf(c, a, 72, 85, 17, 0.62);
    _sheaf(c, a, 113, 85, 17, -0.62);
    _sheaf(c, a, 93, 81, 26);
  },

  // 창 41:48–49, 45:14–15 — 풍년에 모아 둔 곡식과 자루 앞에서, 요셉(자주 옷)과 형이 서로 안음
  // (얼굴 없는 두 사람. 용서·다시 만남이 보이도록 사람을 넣음 — 곡식 단은 다른 그림과 겹쳐서 뺌)
  'joseph_forgives': (Canvas c, KidsArt a) {
    a.sky(c);
    a.sun(c, 98, 15, 7);
    a.ground(c, 66, color: a.sand);
    // 곡식 창고
    a.house(c, 22, 72, 36, 38, color: a.cream, door: false);
    c.drawRRect(
        RRect.fromRectAndCorners(const Rect.fromLTRB(14, 50, 30, 72),
            topLeft: const Radius.circular(8), topRight: const Radius.circular(8)),
        a.fill(a.ink));
    // 쌓아 둔 곡식 더미 (뒤쪽)
    final heap = Path()
      ..moveTo(72, 70)
      ..quadraticBezierTo(97, 22, 122, 70)
      ..close();
    c.drawPath(heap, a.fill(a.sunColor));
    final rnd = math.Random(5);
    c.save();
    c.clipPath(heap);
    for (var i = 0; i < 20; i++) {
      c.drawCircle(Offset(78 + rnd.nextDouble() * 40, 46 + rnd.nextDouble() * 20), 0.9,
          a.fill(a.gold));
    }
    c.restore();
    _sack(c, a, 22, 89, 19, 18);
    _sack(c, a, 97, 88, 26, 25);
    // 서로 안은 두 사람: 형(갈색 옷)과 요셉(자주 옷)
    a.figure(c, 66, 88, 37, a.brown);
    a.figure(c, 53, 89, 40, a.purple);
    a.line(c, 59, 66, 47, 71, a.brown, 3.6);
    a.line(c, 58, 63.5, 71, 68, a.purple, 3.8);
  },

  // 출 2:3 — 나일 강가 갈대 사이에 놓인 갈대 바구니와 아기
  'baby_moses': (Canvas c, KidsArt a) {
    a.sky(c);
    a.ground(c, 30, color: a.grassDark);
    a.water(c, 38);
    // 뒤쪽 갈대
    for (var i = 0; i < 5; i++) {
      _reed(c, a, 6 + i * 6.0, 62, 30 + (i.isEven ? 6 : 0), i.isEven ? 2 : -1);
      _reed(c, a, 92 + i * 6.0, 58, 28 + (i.isOdd ? 6 : 0), i.isEven ? -2 : 1);
    }
    // 아기와 바구니
    a.oval(c, 60, 76, 52, 7, a.seaDark);
    a.oval(c, 64, 52, 28, 15, a.cream);
    c.drawCircle(const Offset(50, 48.5), 5.8, a.fill(a.skin));
    a.basket(c, 60, 76, 42);
    // 앞쪽 갈대
    _reed(c, a, 8, 92, 40, 3);
    _reed(c, a, 18, 94, 32, -2);
    _reed(c, a, 104, 94, 34, 2);
    _reed(c, a, 114, 92, 42, -3);
  },

  // 출 3:2, 5 — 불이 붙었으나 타서 없어지지 않는 떨기나무와 벗어 둔 신
  'burning_bush': (Canvas c, KidsArt a) {
    a.sky(c, bottom: a.dawn);
    a.mountain(c, 92, 12, 90, 64, color: a.stone);
    a.mountain(c, 18, 34, 56, 64, color: a.stoneDark);
    a.ground(c, 62, color: a.sand);
    a.glow(c, 54, 50, 34);
    a.flame(c, 40, 66, 26);
    a.flame(c, 55, 62, 38);
    a.flame(c, 70, 66, 24);
    a.bush(c, 55, 80, 46);
    a.flame(c, 44, 74, 12);
    a.flame(c, 57, 68, 13);
    a.flame(c, 67, 76, 11);
    a.rock(c, 14, 84, 14);
    // 벗어 둔 신 한 켤레 (출 3:5): 위에서 본 모습 — 발 모양 밑창(앞이 넓고 뒤꿈치가 좁음) + 발가락 사이 Y자 끈
    _sandal(c, a, 92, 76.5, -0.16, false);
    _sandal(c, a, 106, 76.5, 0.16, true);
  },

  // 출 12:7, 22 — 밤, 문 기둥과 문 위에 피를 바른 집
  'plagues_passover': (Canvas c, KidsArt a) {
    a.nightSky(c, stars: 12, seed: 2, starsBelow: 14);
    a.box(c, 8, 18, 104, 80, a.cream, 2);
    a.box(c, 4, 14, 112, 7, a.sandDark, 2);
    // 불 켜진 창
    a.box(c, 16, 40, 16, 16, a.ink, 2);
    a.box(c, 18, 42, 12, 12, a.light, 1);
    // 문과 문틀
    a.box(c, 46, 36, 28, 60, a.wood, 1);
    a.line(c, 55.5, 38, 55.5, 90, a.woodDark, 0.9);
    a.line(c, 64.5, 38, 64.5, 90, a.woodDark, 0.9);
    c.drawCircle(const Offset(69.5, 64), 1.5, a.fill(a.ink));
    a.box(c, 39, 34, 8, 60, a.stone, 1);
    a.box(c, 73, 34, 8, 60, a.stone, 1);
    a.box(c, 36, 27, 48, 9, a.stone, 1.5);
    // 문 기둥과 문 위에 바른 피
    a.line(c, 43, 42, 43, 58, a.red, 4);
    a.line(c, 43, 63, 43, 66, a.red, 3);
    a.line(c, 77, 41, 77, 56, a.red, 4);
    a.line(c, 77, 61, 77, 65, a.red, 3);
    a.line(c, 50, 31.5, 70, 31.5, a.red, 4);
    // 길 떠날 지팡이
    a.line(c, 96, 90, 92, 48, a.woodDark, 2);
  },

  // 출 14:21–22 — 물이 좌우에 벽처럼 서고 가운데 마른 길로 건너는 백성
  'red_sea': (Canvas c, KidsArt a) {
    a.sky(c, bottom: a.dawn);
    a.hill(c, 60, 26, 70, color: a.sandDark);
    // 마른 길
    c.drawPath(
        Path()
          ..moveTo(50, 36)
          ..lineTo(70, 36)
          ..lineTo(114, 90)
          ..lineTo(6, 90)
          ..close(),
        a.fill(a.sand));
    // 좌우의 물 벽
    final left = Path()
      ..moveTo(0, 8)
      ..quadraticBezierTo(34, 10, 54, 33)
      ..lineTo(51, 36)
      ..lineTo(7, 90)
      ..lineTo(0, 90)
      ..close();
    final right = Path()
      ..moveTo(120, 8)
      ..quadraticBezierTo(86, 10, 66, 33)
      ..lineTo(69, 36)
      ..lineTo(113, 90)
      ..lineTo(120, 90)
      ..close();
    final seaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [a.sea, a.seaDark],
      ).createShader(KidsArt.bounds);
    c.drawPath(left, seaPaint);
    c.drawPath(right, seaPaint);
    a.line(c, 52, 36, 8, 90, a.seaDark, 2.4);
    a.line(c, 68, 36, 112, 90, a.seaDark, 2.4);
    c.drawPath(
        Path()
          ..moveTo(0, 8)
          ..quadraticBezierTo(34, 10, 54, 33),
        _st(a.foam, 3));
    c.drawPath(
        Path()
          ..moveTo(120, 8)
          ..quadraticBezierTo(86, 10, 66, 33),
        _st(a.foam, 3));
    for (var i = 0; i < 4; i++) {
      final y = 30.0 + i * 15;
      final edge = 52 - (y - 36) * 44 / 54; // 그 높이에서 왼쪽 벽의 안쪽 끝
      a.waves(c, y, rows: 1, from: -8 + (i.isOdd ? 6 : 0), to: edge - 1);
      a.waves(c, y, rows: 1, from: 120 - edge - 3 + (i.isOdd ? 6 : 0), to: 132);
    }
    // 건너는 사람들 (뒤에서 본 모습)
    a.figure(c, 55, 56, 10, a.blue);
    a.figure(c, 65, 59, 11, a.cream);
    a.figure(c, 47, 68, 15, a.green);
    a.figure(c, 72, 71, 16, a.red);
    a.figure(c, 58, 82, 21, a.brown);
    a.line(c, 66.5, 84, 66.5, 59, a.woodDark, 1.6);
  },

  // 출 16:13–18 — 아침, 진 둘레 땅을 덮은 작고 둥글고 흰 만나와 가득 거둔 바구니
  'manna': (Canvas c, KidsArt a) {
    a.sky(c, top: a.skyLow, bottom: a.dawn);
    a.sun(c, 98, 43, 9);
    a.ground(c, 50, color: a.sandDark);
    a.tent(c, 20, 58, 28);
    a.tent(c, 50, 55, 20, color: a.sand);
    a.tent(c, 80, 58, 24);
    final rnd = math.Random(7);
    final dot = a.fill(a.wool);
    for (var i = 0; i < 70; i++) {
      final y = 62 + rnd.nextDouble() * 27;
      c.drawCircle(Offset(2 + rnd.nextDouble() * 116, y), 0.9 + (y - 62) / 27 * 1.1, dot);
    }
    // 그날 먹을 만큼 거둔 바구니
    a.oval(c, 60, 88, 46, 6, a.wood.withValues(alpha: 0.35));
    a.oval(c, 60, 70, 32, 15, a.wool);
    c.drawCircle(const Offset(50, 66), 3.4, dot);
    c.drawCircle(const Offset(58, 62.5), 3.8, dot);
    c.drawCircle(const Offset(67, 63.5), 3.6, dot);
    c.drawCircle(const Offset(73, 67), 3, dot);
    a.basket(c, 60, 88, 38);
  },
};
