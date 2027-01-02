// 어린이 성경 그림 3 — 이야기 차례 35–49.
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

/// 꼭짓점을 이은 모양 (x, y, x, y, ...)
void _poly(Canvas c, KidsArt a, List<double> p, Color color) {
  final path = Path()..moveTo(p[0], p[1]);
  for (var i = 2; i < p.length; i += 2) {
    path.lineTo(p[i], p[i + 1]);
  }
  path.close();
  c.drawPath(path, a.fill(color));
}

/// 큰 물결 — y 높이에서 출렁이며 아래를 채운다
void _swell(Canvas c, KidsArt a, double y, double amp, double len, double phase, Color color,
    {bool crest = true}) {
  double at(double x) => y + math.sin(x / len * 2 * math.pi + phase) * amp;
  final top = Path()..moveTo(0, at(0));
  for (var x = 2.0; x <= KidsArt.w; x += 2) {
    top.lineTo(x, at(x));
  }
  final p = Path.from(top)
    ..lineTo(KidsArt.w, KidsArt.h)
    ..lineTo(0, KidsArt.h)
    ..close();
  c.drawPath(p, a.fill(color));
  if (crest) c.drawPath(top, _stroke(a.foam.withValues(alpha: 0.85), 1.4));
}

/// 나귀. 발밑 가운데 (x, y), 몸 너비 w, 오른쪽을 봄
void _donkey(Canvas c, KidsArt a, double x, double y, double w) {
  final col = a.grey;
  final lw = w * 0.09;
  for (final dx in [-0.32, -0.2, 0.2, 0.32]) {
    a.line(c, x + dx * w, y - w * 0.3, x + dx * w, y - lw / 2, a.ink, lw);
  }
  a.line(c, x - w * 0.42, y - w * 0.52, x - w * 0.5, y - w * 0.28, a.ink, w * 0.05);
  c.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTRB(x - w * 0.44, y - w * 0.6, x + w * 0.4, y - w * 0.24),
          Radius.circular(w * 0.17)),
      a.fill(col));
  a.line(c, x + w * 0.3, y - w * 0.48, x + w * 0.48, y - w * 0.74, col, w * 0.18);
  a.line(c, x + w * 0.45, y - w * 0.8, x + w * 0.4, y - w * 1.02, col, w * 0.07);
  a.line(c, x + w * 0.52, y - w * 0.82, x + w * 0.52, y - w * 1.04, col, w * 0.07);
  c.save();
  c.translate(x + w * 0.56, y - w * 0.72);
  c.rotate(0.45);
  a.oval(c, 0, 0, w * 0.34, w * 0.17, col);
  c.restore();
}

/// 돌기둥. 밑 가운데 (x, y), 너비 w 높이 h
void _pillar(Canvas c, KidsArt a, double x, double y, double w, double h) {
  a.box(c, x - w / 2, y - h, w, h, a.paper, 1);
  a.box(c, x - w * 0.7, y - h, w * 1.4, 2.4, a.stone, 1);
  a.box(c, x - w * 0.7, y - 2.4, w * 1.4, 2.4, a.stone, 1);
}

final Map<String, KidsScenePaint> kidsScenes3 = {
  // 밤의 외양간과 짚이 깔린 구유 — 아기는 그리지 않고 빛으로 (눅 2:7)
  'jesus_born': (Canvas c, KidsArt a) {
    a.nightSky(c, stars: 12, seed: 5, starsBelow: 26);
    a.ground(c, 72, color: a.sandDark);
    // 외양간 안
    a.box(c, 18, 26, 84, 48, a.shade, 0);
    a.glow(c, 58, 54, 30);
    // 지붕과 기둥
    _poly(c, a, [8, 30, 60, 8, 112, 30, 106, 34, 60, 15, 14, 34], a.woodDark);
    a.box(c, 16, 28, 5, 48, a.wood, 1);
    a.box(c, 99, 28, 5, 48, a.wood, 1);
    // 구유: 짚, 포대기 천, 나무 그릇
    a.line(c, 44, 66, 39, 78, a.woodDark, 2.4);
    a.line(c, 72, 66, 77, 78, a.woodDark, 2.4);
    final straw = _stroke(a.sunColor, 1.2);
    for (var i = 0; i < 11; i++) {
      final x = 41 + i * 3.4;
      c.drawLine(Offset(x + 1.5, 56), Offset(x + (i.isEven ? -1.5 : 2.5), 47 - (i % 3) * 1.6), straw);
    }
    a.oval(c, 58, 53, 34, 8, a.sunColor);
    _poly(c, a, [36, 54, 80, 54, 74, 68, 42, 68], a.wood);
    a.line(c, 36, 54, 80, 54, a.woodDark, 2);
    _poly(c, a, [50, 53, 66, 53, 64, 62, 58, 59, 52, 62], a.cream);
    // 곁의 양
    a.sheep(c, 90, 80, 15, left: true);
  },

  // 별이 멈춘 집과 예물을 든 박사들 — 본문은 사람 수를 말하지 않아 예물 셋(황금·유향·몰약)에 맞춰 세 사람 (마 2:9–11)
  'wise_men': (Canvas c, KidsArt a) {
    a.nightSky(c, stars: 14, seed: 9, starsBelow: 40);
    a.hill(c, 24, 50, 150, color: a.sandDark);
    a.ground(c, 70, color: a.sand);
    a.road(c, 92, 66, 8, 40, 90, 44, color: a.cream);
    // 별빛이 집 위에
    a.rays(c, 92, 22, 50, 3, 22);
    a.glow(c, 92, 18, 14);
    a.star(c, 92, 18, 10);
    a.house(c, 92, 68, 28, 20, door: false);
    a.box(c, 88, 56, 8, 12, a.light, 3);
    // 박사들과 예물: 황금 상자 · 유향 그릇 · 몰약 병
    final robes = [a.purple, a.red, a.green];
    for (var i = 0; i < 3; i++) {
      a.figure(c, 16.0 + i * 19, 84.0 - i * 2, 28, robes[i]);
    }
    for (var i = 0; i < 3; i++) {
      final x = 16.0 + i * 19;
      final y = 84.0 - i * 2;
      final gx = x + 8.5;
      final gy = y - 11;
      if (i == 0) {
        a.box(c, gx - 4, gy - 6, 8, 6, a.gold, 1);
        a.box(c, gx - 4.6, gy - 7.2, 9.2, 2.2, a.sunColor, 0.8);
      } else if (i == 1) {
        _poly(c, a, [gx - 4.5, gy - 6, gx + 4.5, gy - 6, gx + 2.6, gy, gx - 2.6, gy], a.cream);
        a.oval(c, gx, gy - 6, 9, 2.4, a.paper);
      } else {
        a.jar(c, gx, gy, 9, color: a.purple);
      }
    }
  },

  // 성전 기둥 사이의 빛(소년 예수님 자리)과 둘러앉은 선생들, 찾아온 부모 — 본문에 없는 두루마리는 뺌 (눅 2:46)
  'boy_jesus': (Canvas c, KidsArt a) {
    a.sky(c);
    a.ground(c, 70, color: a.sand);
    // 성전
    a.box(c, 24, 22, 84, 42, a.shade, 0);
    a.glow(c, 66, 50, 22);
    a.rays(c, 66, 24, 64, 8, 18);
    for (final x in [30.0, 42.0, 90.0, 102.0]) {
      _pillar(c, a, x, 64, 6, 40);
    }
    a.box(c, 20, 14, 92, 10, a.stone, 1);
    a.box(c, 20, 13, 92, 2.4, a.gold, 1);
    // 둘러앉은 선생들 (가운데 자리는 빛만)
    a.figure(c, 50, 65, 19, a.grey);
    a.figure(c, 82, 65, 19, a.green);
    a.figure(c, 57, 66, 19, a.purple);
    a.figure(c, 75, 66, 19, a.red);
    a.box(c, 18, 64, 96, 5, a.stone, 1);
    a.box(c, 12, 69, 108, 5, a.stoneDark, 1);
    // 부모
    a.figure(c, 10, 88, 24, a.blue);
    a.figure(c, 23, 89, 26, a.brown);
  },

  // 요단강 위로 열린 하늘과 비둘기같이 내려오는 모습 (마 3:16)
  'baptism': (Canvas c, KidsArt a) {
    a.sky(c);
    a.glow(c, 60, 2, 34);
    a.rays(c, 60, 0, 66, 12, 50);
    a.hill(c, 14, 40, 100, color: a.sandDark);
    a.hill(c, 108, 44, 110, color: a.sand);
    a.ground(c, 56, color: a.sand);
    // 강
    a.road(c, 60, 52, 22, 60, 90, 96, color: a.sea);
    a.waves(c, 66, rows: 1, from: 38, to: 86);
    a.waves(c, 80, rows: 1, from: 20, to: 104);
    a.bush(c, 14, 72, 20);
    a.bush(c, 106, 70, 18, color: a.grassDark);
    a.line(c, 24, 80, 24, 66, a.leafDark, 1.2);
    a.line(c, 27, 80, 28, 69, a.leafDark, 1.2);
    a.line(c, 96, 78, 95, 66, a.leafDark, 1.2);
    // 비둘기
    c.save();
    c.translate(60, 30);
    c.rotate(0.35);
    a.dove(c, 0, 0, 30);
    c.restore();
  },

  // 세 시험: 광야의 빵 덩이만 한 돌들, 멀리 성전 꼭대기, 아주 높은 산 — 사람은 없음 (마 4:3, 5, 8)
  'temptation': (Canvas c, KidsArt a) {
    a.sky(c, top: a.skyLow, bottom: a.dawn);
    // 아주 높은 산
    a.mountain(c, 88, -4, 72, 64, color: a.stoneDark);
    // 멀리 성전
    a.hill(c, 24, 50, 80, color: a.sandDark);
    a.box(c, 9, 34, 30, 17, a.shade, 0.6);
    for (final x in [11.0, 18.0, 30.0, 37.0]) {
      a.box(c, x - 1.6, 34, 3.2, 17, a.paper, 0.6);
    }
    a.box(c, 6, 29, 36, 5, a.stone, 0.8);
    a.box(c, 6, 28.2, 36, 1.8, a.gold, 0.6);
    a.box(c, 5, 51, 38, 3, a.stone, 0.8);
    a.ground(c, 60, color: a.sand);
    a.hill(c, 40, 66, 150, color: a.sandDark);
    // 돌들
    a.rock(c, 58, 74, 26, color: a.stoneDark);
    a.rock(c, 38, 86, 34);
    a.rock(c, 76, 87, 32);
    a.rock(c, 104, 80, 14, color: a.stoneDark);
  },

  // 물고기가 가득 든 그물과 두 배 (눅 5:6–7)
  'fishers': (Canvas c, KidsArt a) {
    a.sky(c);
    a.sun(c, 18, 16, 7);
    a.hill(c, 96, 26, 120, color: a.grassDark);
    a.water(c, 40);
    a.boat(c, 100, 52, 26, sailColor: a.cream);
    // 앞의 배와 배에 쌓인 물고기
    a.fish(c, 18, 53, 15, color: a.grey);
    a.fish(c, 29, 51, 15);
    a.fish(c, 52, 52, 15, color: a.gold, left: true);
    a.boat(c, 38, 68, 58);
    // 그물
    final net = Path()
      ..moveTo(62, 60)
      ..lineTo(98, 60)
      ..quadraticBezierTo(100, 88, 80, 88)
      ..quadraticBezierTo(60, 88, 62, 60)
      ..close();
    c.drawPath(net, a.fill(a.foam.withValues(alpha: 0.35)));
    c.save();
    c.clipPath(net);
    a.fish(c, 73, 67, 18);
    a.fish(c, 88, 71, 17, color: a.gold, left: true);
    a.fish(c, 75, 79, 17, color: a.wool, left: true);
    a.fish(c, 89, 82, 14);
    final mesh = _stroke(a.ink.withValues(alpha: 0.5), 0.6);
    for (var i = -4; i < 6; i++) {
      c.drawLine(Offset(56.0 + i * 9, 58), Offset(86.0 + i * 9, 90), mesh);
      c.drawLine(Offset(104.0 - i * 9, 58), Offset(74.0 - i * 9, 90), mesh);
    }
    c.restore();
    c.drawPath(net, _stroke(a.ink, 1.1));
    a.line(c, 62, 60, 58, 54, a.ink, 1.1);
    a.line(c, 98, 60, 66, 54, a.ink, 1.1);
  },

  // 돌항아리 여섯 개와 포도주가 담긴 잔 (요 2:6–9)
  'cana': (Canvas c, KidsArt a) {
    c.drawRect(KidsArt.bounds, a.fill(a.cream));
    a.box(c, 44, 8, 32, 34, a.skyTop, 16);
    a.box(c, 44, 40, 32, 3, a.sandDark, 1);
    a.ground(c, 62, color: a.wood);
    a.box(c, 0, 62, 120, 2, a.woodDark, 0);
    // 항아리 여섯
    for (var i = 0; i < 6; i++) {
      final back = i.isOdd;
      final x = 13.0 + i * 18.8;
      final y = back ? 64.0 : 72.0;
      a.jar(c, x, y, back ? 24 : 27, color: back ? a.stoneDark : a.stone);
      a.oval(c, x, y - (back ? 24 : 27) * 0.97, 7, 2.2, a.purple);
    }
    // 떠 온 잔
    a.oval(c, 96, 88, 14, 3, a.woodDark);
    a.box(c, 94.4, 81, 3.2, 7, a.woodDark, 1);
    _poly(c, a, [85, 71, 107, 71, 101, 82, 91, 82], a.sandDark);
    a.oval(c, 96, 71, 22, 5.4, a.sandDark);
    a.oval(c, 96, 71, 18, 3.6, a.purple);
  },

  // 지붕에 구멍을 내고 친구가 누운 자리를 달아 내리는 네 사람, 집 안에 꽉 찬 사람들 — 자리 아래 가운데는 빛만 (막 2:2–4)
  'four_friends': (Canvas c, KidsArt a) {
    a.sky(c);
    a.ground(c, 80, color: a.sand);
    // 집과 안쪽
    a.box(c, 16, 38, 88, 52, a.cream, 1);
    a.box(c, 26, 42, 68, 48, a.shade, 1);
    a.rays(c, 60, 40, 90, 20, 30);
    a.glow(c, 60, 86, 14);
    // 안에 가득한 사람들 (양옆으로, 아래는 잘림)
    c.save();
    c.clipRect(const Rect.fromLTWH(26, 42, 68, 48));
    a.figure(c, 31, 95, 25, a.grey);
    a.figure(c, 41, 95, 23, a.green);
    a.figure(c, 79, 95, 23, a.brown);
    a.figure(c, 89, 95, 25, a.blue);
    a.figure(c, 36, 100, 19, a.red);
    a.figure(c, 46, 101, 18, a.purple);
    a.figure(c, 74, 101, 18, a.grey);
    a.figure(c, 84, 100, 19, a.purple);
    c.restore();
    // 지붕과 구멍
    a.box(c, 10, 32, 100, 8, a.sandDark, 2);
    a.box(c, 49, 32, 22, 8, a.shade, 0);
    // 네 친구
    a.figure(c, 24, 33, 20, a.red);
    a.figure(c, 40, 33, 20, a.blue);
    a.figure(c, 80, 33, 20, a.green);
    a.figure(c, 96, 33, 20, a.purple);
    // 줄과 자리
    a.line(c, 44, 26, 48, 62, a.wood, 1);
    a.line(c, 50, 32, 54, 62, a.wood, 1);
    a.line(c, 70, 32, 66, 62, a.wood, 1);
    a.line(c, 76, 26, 72, 62, a.wood, 1);
    a.box(c, 45, 62, 30, 4, a.wood, 2);
    a.box(c, 53, 57, 20, 5.4, a.cream, 2.5);
    c.drawCircle(const Offset(50.5, 59), 2.8, a.fill(a.skin));
  },

  // 큰 바람과 물결에 기울어진 배 (막 4:37)
  'storm': (Canvas c, KidsArt a) {
    a.sky(c, top: a.nightLow, bottom: a.grey);
    a.cloud(c, 28, 12, 56, color: a.stoneDark);
    a.cloud(c, 92, 8, 60, color: a.grey);
    a.cloud(c, 64, 20, 40, color: a.stoneDark);
    // 바람
    final wind = _stroke(a.foam.withValues(alpha: 0.7), 1.2);
    for (final y in [30.0, 38.0]) {
      final p = Path()
        ..moveTo(y == 30 ? 8 : 70, y)
        ..quadraticBezierTo(y == 30 ? 26 : 88, y - 5, y == 30 ? 44 : 110, y + 1);
      c.drawPath(p, wind);
    }
    _swell(c, a, 52, 7, 60, 0.6, a.seaDark);
    c.save();
    c.translate(58, 64);
    c.rotate(-0.3);
    a.boat(c, 0, 0, 50, sailColor: a.cream);
    c.restore();
    _swell(c, a, 66, 8, 52, 2.4, a.sea);
    _swell(c, a, 80, 5, 40, 4.4, a.seaDark);
  },

  // 자리에서 일어나 앉은 소녀와 부모 (막 5:40–42)
  'jairus': (Canvas c, KidsArt a) {
    c.drawRect(KidsArt.bounds, a.fill(a.cream));
    a.ground(c, 70, color: a.sandDark);
    // 창
    a.box(c, 14, 10, 26, 26, a.skyTop, 3);
    a.rays(c, 27, 36, 60, 24, 44);
    // 침상
    a.box(c, 12, 62, 4, 16, a.woodDark, 1);
    a.box(c, 72, 62, 4, 16, a.woodDark, 1);
    a.box(c, 10, 40, 5, 28, a.woodDark, 2);
    a.box(c, 10, 60, 68, 7, a.wood, 2);
    a.box(c, 14, 53, 64, 9, a.paper, 3);
    a.oval(c, 23, 52, 14, 6, a.wool);
    // 일어나 앉은 소녀와 걷힌 이불
    a.figure(c, 40, 62, 24, a.red, armsUp: true);
    a.box(c, 44, 52, 34, 12, a.blue, 4);
    // 부모
    a.figure(c, 92, 86, 34, a.green);
    a.figure(c, 108, 87, 32, a.purple);
  },

  // 풀밭 위의 보리떡 다섯 개와 물고기 두 마리 (요 6:9–10)
  'five_loaves': (Canvas c, KidsArt a) {
    a.sky(c);
    a.box(c, 0, 34, 120, 14, a.sea, 0);
    a.mountain(c, 96, 12, 90, 50, color: a.grassDark);
    a.hill(c, 20, 40, 130, color: a.grassDark);
    a.ground(c, 56);
    // 풀
    for (final p in [(8.0, 66.0), (20.0, 82.0), (104.0, 70.0), (112.0, 84.0), (96.0, 60.0)]) {
      a.line(c, p.$1, p.$2, p.$1 - 1.5, p.$2 - 5, a.leafDark, 1.1);
      a.line(c, p.$1 + 2, p.$2, p.$1 + 3.5, p.$2 - 4.5, a.leafDark, 1.1);
    }
    // 바구니에 담긴 떡과 물고기
    a.oval(c, 52, 86, 62, 7, a.grassDark);
    a.bread(c, 36, 50, 18);
    a.bread(c, 52, 46, 18);
    a.bread(c, 68, 50, 18);
    a.bread(c, 43, 58, 18);
    a.bread(c, 61, 58, 18);
    a.basket(c, 52, 86, 48);
    a.oval(c, 98, 80, 34, 16, a.cream);
    a.fish(c, 98, 76, 24, color: a.blue, left: true);
    a.fish(c, 99, 83, 24, color: a.grey);
  },

  // 새벽 물결 위의 배와 제자들, 물 위에 비친 빛 — 물 위에는 사람을 그리지 않음 (마 14:24–27)
  'walk_on_water': (Canvas c, KidsArt a) {
    a.sky(c, top: a.nightTop, bottom: a.dawn);
    for (final p in [(12.0, 10.0), (34.0, 20.0), (58.0, 8.0), (80.0, 18.0), (108.0, 26.0), (22.0, 30.0)]) {
      c.drawCircle(Offset(p.$1, p.$2), 0.8, a.fill(a.light));
    }
    a.moon(c, 100, 12, 6);
    _swell(c, a, 48, 2.5, 40, 0, a.seaDark, crest: false);
    a.boat(c, 30, 64, 44, sailColor: a.cream);
    a.figure(c, 16, 56, 14, a.green);
    a.figure(c, 40, 56, 14, a.brown);
    a.figure(c, 48, 56, 14, a.blue, armsUp: true);
    _swell(c, a, 64, 3, 36, 1.5, a.sea);
    _swell(c, a, 82, 2.5, 30, 3, a.seaDark);
    // 물 위로 길게 비친 빛
    a.glow(c, 92, 60, 20);
    for (final b in const [(92.0, 56.0, 16.0), (90.0, 63.0, 24.0), (88.0, 71.0, 32.0), (86.0, 80.0, 40.0)]) {
      a.oval(c, b.$1, b.$2, b.$3, 2.4, a.light.withValues(alpha: 0.8));
    }
  },

  // 다친 사람을 나귀에 태워 여관으로 가는 사마리아 사람 (눅 10:34)
  'good_samaritan': (Canvas c, KidsArt a) {
    a.sky(c, top: a.skyTop, bottom: a.dawn);
    a.mountain(c, 22, 16, 80, 64, color: a.sandDark);
    a.mountain(c, 70, 30, 70, 64, color: a.stone);
    a.ground(c, 58, color: a.sand);
    a.road(c, 100, 56, 8, 50, 90, 60, color: a.cream);
    // 여관
    a.house(c, 100, 56, 24, 18);
    a.rock(c, 10, 74, 16, color: a.stoneDark);
    a.rock(c, 112, 86, 14);
    // 나귀에 탄 다친 사람
    c.save();
    c.translate(42, 72);
    c.rotate(0.3);
    a.figure(c, 0, 0, 26, a.purple);
    c.restore();
    _donkey(c, a, 44, 86, 34);
    // 이끄는 사마리아 사람
    a.line(c, 64, 62, 76, 68, a.ink, 0.9);
    a.figure(c, 80, 86, 30, a.green);
  },

  // 바위틈에 혼자 떨어진 양 한 마리와 멀리 들판의 양 떼 (눅 15:4)
  'lost_sheep': (Canvas c, KidsArt a) {
    a.sky(c, top: a.skyTop, bottom: a.dawn);
    a.hill(c, 92, 30, 130);
    // 멀리 있는 양 떼
    for (final p in [
      (70.0, 46.0), (80.0, 42.0), (90.0, 47.0), (100.0, 43.0), (110.0, 48.0),
      (76.0, 52.0), (87.0, 54.0), (98.0, 52.0), (108.0, 56.0),
    ]) {
      a.sheep(c, p.$1, p.$2, 6.5, left: p.$1 > 90);
    }
    // 바위 골짜기
    a.mountain(c, 14, 24, 64, 90, color: a.stoneDark);
    a.ground(c, 72, color: a.sandDark);
    a.rock(c, 86, 80, 30);
    a.rock(c, 110, 88, 22, color: a.stoneDark);
    a.bush(c, 18, 78, 22, color: a.grassDark);
    a.rock(c, 26, 90, 26);
    // 길 잃은 양
    a.sheep(c, 56, 84, 30);
  },

  // 먼 길에서 돌아오는 아들과 문이 열린 아버지 집 (눅 15:20)
  'prodigal_son': (Canvas c, KidsArt a) {
    a.sky(c, top: a.skyTop, bottom: a.dawn);
    a.sun(c, 20, 18, 7);
    a.hill(c, 20, 44, 150, color: a.grassDark);
    a.hill(c, 96, 40, 130);
    a.ground(c, 64);
    a.road(c, 88, 48, 7, 34, 90, 40);
    // 집
    a.tree(c, 110, 48, 24);
    a.glow(c, 88, 42, 16);
    a.house(c, 88, 48, 30, 22, door: false);
    a.box(c, 84, 35, 8, 13, a.light, 4);
    a.box(c, 97, 33, 4, 4, a.light, 1);
    // 아들
    a.figure(c, 38, 84, 28, a.brown);
  },
};
