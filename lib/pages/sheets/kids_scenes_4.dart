// 어린이 성경 그림 4 — 이야기 차례 50–64.
// 규칙과 도구는 kids_art.dart 머리말, 본보기는 kids_scenes_1.dart의 'creation'.
// 예수님은 그리지 않는다 — 그 장면의 물건·자리·사람들로 나타낸다.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'kids_art.dart';

// ── 이 파일에서만 쓰는 모양 ──

// 나귀·말. 발밑 가운데 (x, y), 몸 길이 w. 오른쪽을 봄
void _beast(Canvas c, KidsArt a, double x, double y, double w, Color col,
    {bool left = false, bool longEars = true}) {
  c.save();
  c.translate(x, y);
  if (left) c.scale(-1, 1);
  final dk = Color.lerp(col, a.ink, 0.45)!;
  final lw = w * 0.085;
  for (final dx in <double>[-0.3, -0.16, 0.14, 0.28]) {
    a.line(c, w * dx, -w * 0.3, w * dx, -lw / 2, dk, lw);
  }
  // 꼬리
  a.line(c, -w * 0.38, -w * 0.5, -w * 0.47, -w * 0.28, dk, w * 0.05);
  c.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTRB(-w * 0.4, -w * 0.6, w * 0.36, -w * 0.26), Radius.circular(w * 0.16)),
      a.fill(col));
  // 목과 머리
  a.line(c, w * 0.26, -w * 0.48, w * 0.42, -w * 0.74, col, w * 0.17);
  if (longEars) {
    a.line(c, w * 0.4, -w * 0.82, w * 0.36, -w * 1.0, dk, w * 0.055);
    a.line(c, w * 0.46, -w * 0.82, w * 0.47, -w * 1.0, col, w * 0.055);
  } else {
    a.line(c, w * 0.41, -w * 0.84, w * 0.4, -w * 0.93, col, w * 0.05);
    // 갈기
    a.line(c, w * 0.24, -w * 0.58, w * 0.36, -w * 0.8, dk, w * 0.05);
  }
  c.save();
  c.translate(w * 0.5, -w * 0.72);
  c.rotate(0.45);
  a.oval(c, 0, 0, w * 0.36, w * 0.19, col);
  c.restore();
  c.drawCircle(Offset(w * 0.5, -w * 0.75), math.max(0.5, w * 0.022), a.fill(a.ink));
  c.restore();
}

// 바위 무덤. 어귀 밑 가운데 (x, y), 어귀 너비 w. 안은 어둡다
void _tombMouth(Canvas c, KidsArt a, double x, double y, double w, double h) {
  c.drawRRect(
      RRect.fromRectAndCorners(Rect.fromLTWH(x - w / 2, y - h, w, h),
          topLeft: Radius.circular(w / 2), topRight: Radius.circular(w / 2)),
      a.fill(a.shade));
}

// 굴려 놓은 둥근 돌
void _roundStone(Canvas c, KidsArt a, double x, double y, double r) {
  c.drawCircle(Offset(x, y), r, a.fill(a.stoneDark));
  c.drawCircle(Offset(x - r * 0.12, y - r * 0.12), r * 0.78, a.fill(a.stone));
}

// 잎 달린 나뭇가지. 밑동 (x, y)에서 각도 t 쪽으로 길이 len
void _branch(Canvas c, KidsArt a, double x, double y, double len, double t) {
  c.save();
  c.translate(x, y);
  c.rotate(t);
  a.line(c, 0, 0, len, 0, a.leafDark, math.max(0.8, len * 0.07));
  for (var i = 1; i <= 4; i++) {
    final px = len * (0.18 + i * 0.2);
    final s = len * 0.26;
    c.save();
    c.translate(px, 0);
    c.rotate(-0.7);
    a.oval(c, s * 0.4, 0, s, s * 0.42, a.leaf);
    c.restore();
    c.save();
    c.translate(px, 0);
    c.rotate(0.7);
    a.oval(c, s * 0.4, 0, s, s * 0.42, a.leafDark);
    c.restore();
  }
  c.restore();
}

// 누운 사람. 발 (x, y)에서 머리가 오른쪽(또는 왼쪽)
void _lying(Canvas c, KidsArt a, double x, double y, double h, Color robe, {bool left = false}) {
  c.save();
  c.translate(x, y);
  c.rotate(left ? -math.pi / 2 : math.pi / 2);
  a.figure(c, 0, 0, h, robe);
  c.restore();
}

// 길에 깔거나 벗어 둔 겉옷
void _cloak(Canvas c, KidsArt a, double x, double y, double w, Color col) {
  final p = Path()
    ..moveTo(x - w * 0.5, y)
    ..quadraticBezierTo(x - w * 0.42, y - w * 0.22, x - w * 0.12, y - w * 0.2)
    ..quadraticBezierTo(x + w * 0.1, y - w * 0.3, x + w * 0.38, y - w * 0.16)
    ..quadraticBezierTo(x + w * 0.56, y - w * 0.04, x + w * 0.46, y + w * 0.06)
    ..quadraticBezierTo(x, y + w * 0.14, x - w * 0.5, y)
    ..close();
  c.drawPath(p, a.fill(col));
  a.line(c, x - w * 0.2, y - w * 0.1, x + w * 0.2, y - w * 0.04, Color.lerp(col, a.ink, 0.3)!,
      math.max(0.6, w * 0.035));
}

// 집 안 (벽과 바닥)
void _room(Canvas c, KidsArt a, double floorY, {Color? wall, Color? floor}) {
  a.sky(c, top: wall ?? a.sandDark, bottom: Color.lerp(wall ?? a.sandDark, a.sand, 0.7));
  a.ground(c, floorY, color: floor ?? a.wood);
  a.line(c, 0, floorY, KidsArt.w, floorY, a.woodDark, 1.2);
}

final Map<String, KidsScenePaint> kidsScenes4 = {
  // 눅 17:14–16 — 아홉은 멀리 길을 가고, 한 사람만 돌아서서 두 팔을 들고 온다 (길 앞쪽은 빛만)
  'ten_lepers': (Canvas c, KidsArt a) {
    a.sky(c);
    a.cloud(c, 26, 16, 22);
    a.hill(c, 30, 40, 120, color: a.grassDark);
    a.ground(c, 50);
    a.road(c, 96, 50, 10, 46, 90, 52);
    // 멀리 가는 아홉 사람
    final robes = [a.grey, a.brown, a.blue, a.green, a.purple, a.grey, a.brown, a.blue, a.green];
    const xs = <double>[86.0, 92, 98, 104, 110, 89, 95, 101, 107];
    for (var i = 0; i < 9; i++) {
      a.figure(c, xs[i], i < 5 ? 51 : 55, 10, robes[i]);
    }
    a.bush(c, 14, 62, 16);
    a.flower(c, 100, 80, 8, color: a.sunColor);
    // 돌아오는 한 사람 — 길 가운데
    a.figure(c, 72, 70, 22, a.red, armsUp: true);
    a.glow(c, 34, 90, 26);
  },

  // 막 10:13–14 — 데려온 어른 둘은 나무 곁에 서 있고, 아이 셋이 해가 비치는 풀밭 쪽으로 달려간다
  // (아이들이 가는 쪽에는 사람을 두지 않는다 — 거기 선 어른은 예수님으로 읽힌다)
  'children_blessed': (Canvas c, KidsArt a) {
    a.sky(c);
    a.sun(c, 100, 16, 8);
    a.cloud(c, 44, 14, 20);
    a.hill(c, 84, 40, 130, color: a.grassDark);
    a.ground(c, 56);
    a.glow(c, 104, 62, 24);
    a.tree(c, 10, 64, 38);
    // 데려온 어른 둘 (보내는 쪽)
    a.figure(c, 22, 76, 34, a.blue);
    a.figure(c, 37, 78, 32, a.brown);
    // 달려가는 아이 셋
    void child(double x, double y, double h, Color robe, bool up) {
      c.save();
      c.translate(x, y);
      c.rotate(0.14);
      a.figure(c, 0, 0, h, robe, armsUp: up);
      c.restore();
    }

    child(56, 84, 19, a.red, true);
    child(70, 80, 17, a.sunColor, false);
    child(84, 84, 20, a.green, true);
    a.flower(c, 8, 88, 8);
    a.flower(c, 100, 78, 9, color: a.red);
    a.flower(c, 110, 86, 9, color: a.purple);
    a.flower(c, 96, 88, 6, color: a.sunColor);
    a.flower(c, 114, 70, 6, color: a.wool);
  },

  // 막 10:46, 50 — 멀리 여리고 성과 종려나무, 길가에 겉옷을 내던지고 일어난 바디매오
  // (겉옷은 빨강·크게, 성은 멀리 작게 — 종려 주일 그림과 갈리게)
  'bartimaeus': (Canvas c, KidsArt a) {
    a.sky(c);
    a.cloud(c, 92, 12, 20);
    a.hill(c, 96, 40, 90, color: a.sandDark);
    a.ground(c, 50, color: a.sand);
    // 멀리 여리고 성벽과 성문
    a.wall(c, const Rect.fromLTRB(0, 36, 46, 52), brick: 5);
    for (var x = 1.0; x < 44; x += 8) {
      a.box(c, x, 33, 5, 4, a.stone, 0.8);
    }
    c.drawRRect(
        RRect.fromRectAndCorners(const Rect.fromLTWH(18, 42, 10, 10),
            topLeft: const Radius.circular(5), topRight: const Radius.circular(5)),
        a.fill(a.shade));
    a.road(c, 23, 52, 10, 64, 90, 76, color: a.sandDark);
    a.palm(c, 58, 56, 34);
    a.palm(c, 108, 60, 26);
    a.rock(c, 14, 70, 14);
    // 내던진 겉옷
    _cloak(c, a, 34, 84, 44, a.red);
    a.figure(c, 84, 86, 38, a.green, armsUp: true);
  },

  // 눅 19:3–4 — 사람들 뒤에서 뽕나무에 올라간 키 작은 삭개오
  'zacchaeus': (Canvas c, KidsArt a) {
    a.sky(c);
    a.ground(c, 70, color: a.sand);
    a.hill(c, 14, 58, 70, color: a.grass);
    a.hill(c, 112, 60, 60, color: a.grass);
    // 큰 뽕나무
    a.box(c, 55, 40, 10, 44, a.woodDark, 3);
    a.line(c, 60, 52, 80, 40, a.woodDark, 5);
    a.line(c, 60, 56, 40, 42, a.woodDark, 5);
    c.drawCircle(const Offset(34, 34), 17, a.fill(a.leafDark));
    c.drawCircle(const Offset(88, 32), 18, a.fill(a.leafDark));
    c.drawCircle(const Offset(60, 22), 22, a.fill(a.leaf));
    // 가지에 앉은 삭개오
    a.figure(c, 62, 42, 27, a.purple);
    c.drawCircle(const Offset(88, 44), 9, a.fill(a.leaf));
    c.drawCircle(const Offset(50, 43), 7, a.fill(a.leaf));
    c.drawCircle(const Offset(73, 44), 6.5, a.fill(a.leafDark));
    c.drawCircle(const Offset(36, 44), 10, a.fill(a.leaf));
    // 길에 모인 사람들
    a.figure(c, 14, 88, 24, a.blue);
    a.figure(c, 28, 90, 22, a.brown);
    a.figure(c, 96, 90, 23, a.red);
    a.figure(c, 110, 88, 24, a.grey);
  },

  // 요 11:41–44 — 옮겨 놓은 돌(납작한 돌판), 천에 감긴 채 무덤 밖으로 걸어 나온 나사로, 마르다와 마리아
  // (얼굴은 감싸지 않는다 — 어린아이에게 무섭게 보이지 않게. 무덤은 오른쪽 끝, 부활 그림과 갈리게)
  'lazarus': (Canvas c, KidsArt a) {
    a.sky(c);
    a.sun(c, 20, 16, 7);
    a.cloud(c, 50, 12, 20);
    a.hill(c, 30, 52, 90, color: a.grassDark);
    a.hill(c, 100, 6, 100, color: a.stone);
    a.ground(c, 68, color: a.sand);
    _tombMouth(c, a, 100, 68, 26, 34);
    // 옮겨 놓은 돌판 (바위에 비스듬히 기대어 있음)
    c.save();
    c.translate(70, 69);
    c.rotate(-0.32);
    a.box(c, -5, -26, 11, 27, a.stoneDark, 3);
    a.box(c, -3.6, -24.6, 7, 23, Color.lerp(a.stone, a.stoneDark, 0.45)!, 2.4);
    c.restore();
    // 천에 감긴 채 걸어 나온 나사로
    a.figure(c, 92, 80, 30, a.wool);
    for (var i = 0; i < 4; i++) {
      a.line(c, 87.4 - i * 0.5, 61 + i * 4.6, 96.6 + i * 0.5, 62.6 + i * 4.6, a.sandDark, 1);
    }
    // 마르다와 마리아
    a.figure(c, 20, 84, 32, a.red, armsUp: true);
    a.figure(c, 40, 82, 30, a.blue);
    a.bush(c, 112, 82, 12);
  },

  // 마 21:7–8 — 겉옷을 얹은 나귀와 어린 나귀, 길에 깐 겉옷과 나뭇가지
  'palm_sunday': (Canvas c, KidsArt a) {
    a.sky(c);
    // 예루살렘 성
    a.wall(c, const Rect.fromLTRB(64, 20, 120, 50), brick: 8);
    for (var x = 66.0; x < 120; x += 12) {
      a.box(c, x, 15, 7, 6, a.stone, 1);
    }
    c.drawRRect(
        RRect.fromRectAndCorners(const Rect.fromLTWH(84, 28, 18, 22),
            topLeft: const Radius.circular(9), topRight: const Radius.circular(9)),
        a.fill(a.shade));
    a.hill(c, 20, 34, 100, color: a.grassDark);
    a.ground(c, 50, color: a.sand);
    // 길에 깐 겉옷과 가지
    _cloak(c, a, 24, 84, 30, a.blue);
    _cloak(c, a, 96, 84, 28, a.purple);
    _branch(c, a, 46, 86, 20, -0.15);
    _branch(c, a, 104, 70, 14, 0.3);
    // 어린 나귀와 어미 나귀
    _beast(c, a, 90, 66, 20, a.stone);
    _beast(c, a, 58, 76, 40, a.grey);
    // 나귀 등에 얹은 겉옷
    c.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTRB(47, 50, 66, 64), const Radius.circular(4)),
        a.fill(a.red));
    a.line(c, 47.5, 60, 65.5, 60, a.sunColor, 1);
    // 가지를 흔드는 사람들
    a.figure(c, 14, 66, 26, a.green, armsUp: true);
    _branch(c, a, 7.5, 46, 14, -1.9);
    a.figure(c, 30, 62, 22, a.brown, armsUp: true);
    _branch(c, a, 36.5, 45, 12, -1.2);
  },

  // 요 13:4–5 — 물 담은 대야와 수건 (뒤 상에는 떡과 잔, 눅 22:19–20)
  'last_supper': (Canvas c, KidsArt a) {
    _room(c, a, 58);
    // 뒤쪽 낮은 상: 떡과 잔
    a.box(c, 8, 38, 50, 5, a.woodDark, 2);
    a.box(c, 12, 43, 4, 15, a.woodDark, 1);
    a.box(c, 50, 43, 4, 15, a.woodDark, 1);
    a.bread(c, 24, 34, 15);
    final cup = Path()
      ..moveTo(39, 26)
      ..lineTo(49, 26)
      ..quadraticBezierTo(49, 33, 44, 33)
      ..quadraticBezierTo(39, 33, 39, 26)
      ..close();
    c.drawPath(cup, a.fill(a.stoneDark));
    a.box(c, 43.2, 32.5, 1.6, 4, a.stoneDark, 0.5);
    a.box(c, 40.5, 36, 7, 2, a.stoneDark, 1);
    // 수건 (벽 못에 걸림)
    a.line(c, 84, 14, 108, 14, a.woodDark, 2);
    final towel = Path()
      ..moveTo(88, 14)
      ..lineTo(104, 14)
      ..lineTo(104, 44)
      ..quadraticBezierTo(96, 41, 88, 46)
      ..close();
    c.drawPath(towel, a.fill(a.wool));
    a.line(c, 89, 36, 103, 35, a.blue, 1.4);
    a.line(c, 89, 40, 103, 39, a.blue, 1.4);
    // 물 항아리
    a.jar(c, 98, 78, 24, color: a.brown);
    // 대야와 물
    final basin = Path()
      ..moveTo(24, 66)
      ..lineTo(78, 66)
      ..quadraticBezierTo(74, 84, 62, 84)
      ..lineTo(40, 84)
      ..quadraticBezierTo(28, 84, 24, 66)
      ..close();
    c.drawPath(basin, a.fill(a.stoneDark));
    a.oval(c, 51, 66, 56, 10, a.stone);
    a.oval(c, 51, 66.6, 48, 7, a.sea);
    a.line(c, 40, 66, 46, 66, a.foam, 1);
    a.line(c, 54, 68, 62, 68, a.foam, 1);
  },

  // 마 26:39–40, 43 — 겟세마네의 밤, 한 나무 아래 모여 잠든 세 제자
  // (엎드린 사람은 그리지 않는다 — '조금 더 나아가신' 오른쪽 자리는 달빛만 비치는 빈 풀밭)
  'gethsemane': (Canvas c, KidsArt a) {
    a.nightSky(c, stars: 14, seed: 7, starsBelow: 36);
    a.moon(c, 98, 16, 8);
    a.hill(c, 30, 44, 140, color: a.leafDark);
    a.ground(c, 64, color: a.grassDark);
    // 감람나무
    a.tree(c, 104, 62, 30, leaf: a.green);
    a.tree(c, 70, 60, 22, leaf: a.green);
    a.tree(c, 30, 70, 54, leaf: a.green);
    // 달빛이 비치는 빈 자리
    c.save();
    c.clipRect(const Rect.fromLTRB(0, 64, 120, 90));
    c.translate(92, 79);
    c.scale(1, 0.42);
    a.glow(c, 0, 0, 30, color: a.light.withValues(alpha: 0.5));
    c.restore();
    a.bush(c, 114, 86, 12, color: a.leafDark);
    // 나무에 기대어 잠든 세 제자
    void asleep(double x, double y, double h, double t, Color robe) {
      c.save();
      c.translate(x, y);
      c.rotate(t);
      a.figure(c, 0, 0, h, robe);
      c.restore();
    }

    asleep(12, 84, 22, 0.5, a.blue);
    asleep(30, 86, 23, -0.12, a.red);
    asleep(50, 84, 22, -0.55, a.brown);
  },

  // 눅 23:33, 44 — 해가 빛을 잃은 어두운 하늘, 언덕 위 세 십자가
  'cross': (Canvas c, KidsArt a) {
    a.sky(c, top: a.nightTop, bottom: a.grey);
    // 빛을 잃은 해
    c.drawCircle(const Offset(96, 18), 8, a.fill(a.stoneDark));
    a.cloud(c, 28, 16, 30, color: a.stoneDark);
    a.cloud(c, 84, 30, 24, color: a.stoneDark);
    a.hill(c, 60, 52, 170, color: a.brown);
    a.hill(c, 60, 60, 110, color: a.sandDark);
    a.cross(c, 30, 70, 30, color: a.ink);
    a.cross(c, 90, 70, 30, color: a.ink);
    a.cross(c, 60, 66, 46, color: a.ink);
    a.rock(c, 14, 86, 14, color: a.stoneDark);
    a.rock(c, 104, 88, 12, color: a.stoneDark);
  },

  // 눅 24:1–3, 12 — 이른 새벽, 돌이 굴려진 빈 무덤과 놓여 있는 천, 여인들의 향품
  'risen': (Canvas c, KidsArt a) {
    a.sky(c, top: a.skyTop, bottom: a.dawn);
    a.sun(c, 18, 50, 11);
    a.hill(c, 14, 50, 90, color: a.grassDark);
    a.hill(c, 70, 12, 110, color: a.stone);
    a.ground(c, 70, color: a.grass);
    _tombMouth(c, a, 64, 70, 34, 38);
    // 빈 무덤 안의 빛과 개어 놓인 천
    a.glow(c, 64, 52, 17);
    a.box(c, 53, 63, 22, 4, a.stoneDark, 1);
    a.box(c, 56, 59.5, 13, 4, a.wool, 2);
    a.line(c, 58, 61.5, 67, 61.5, a.stoneDark, 0.7);
    _roundStone(c, a, 98, 58, 15);
    // 향품 그릇
    a.jar(c, 22, 84, 13, color: a.brown);
    a.jar(c, 33, 86, 10, color: a.purple);
    a.flower(c, 106, 86, 9, color: a.red);
    a.flower(c, 114, 84, 7, color: a.sunColor);
    a.flower(c, 8, 86, 7, color: a.wool);
  },

  // 눅 24:29–31 — 날이 저무는 엠마오 집, 상 위에 떼어 놓은 떡과 두 제자
  'emmaus': (Canvas c, KidsArt a) {
    _room(c, a, 70, wall: a.brown, floor: a.woodDark);
    // 저녁 하늘이 보이는 창
    a.box(c, 44, 8, 32, 26, a.woodDark, 3);
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(
        const Rect.fromLTWH(46.5, 10.5, 27, 21), const Radius.circular(2)));
    a.sky(c, top: a.nightLow, bottom: a.dawn);
    c.drawCircle(const Offset(60, 33), 7, a.fill(a.fire));
    c.restore();
    // 마주 앉은 두 제자
    a.figure(c, 18, 80, 42, a.green, armsUp: true);
    a.figure(c, 102, 80, 42, a.blue, armsUp: true);
    // 상
    a.box(c, 22, 56, 76, 7, a.wood, 2.5);
    a.box(c, 28, 63, 6, 24, a.wood, 1.5);
    a.box(c, 86, 63, 6, 24, a.wood, 1.5);
    // 떼어 놓은 떡
    a.oval(c, 60, 53.5, 50, 6, a.paper);
    c.save();
    c.clipRect(const Rect.fromLTRB(36, 30, 54, 60));
    a.bread(c, 54, 48, 22);
    c.restore();
    c.save();
    c.clipRect(const Rect.fromLTRB(66, 30, 88, 60));
    a.bread(c, 66, 48, 22);
    c.restore();
    c.drawCircle(const Offset(58.5, 51.5), 0.9, a.fill(a.sandDark));
    c.drawCircle(const Offset(61.5, 50), 0.8, a.fill(a.sandDark));
  },

  // 행 2:1–4 — 한곳에 모인 제자들 위에 하나씩 내려앉은 불꽃 같은 것
  'pentecost': (Canvas c, KidsArt a) {
    _room(c, a, 72, wall: a.nightLow, floor: a.woodDark);
    // 방 위쪽의 넓은 빛 하나 (머리마다 둥근 빛을 두면 후광처럼 보인다)
    a.glow(c, 60, 4, 56);
    // 뒷줄 셋
    const back = <double>[30.0, 60, 90];
    final backRobe = [a.purple, a.brown, a.green];
    for (var i = 0; i < 3; i++) {
      a.flame(c, back[i], 29, 13);
      a.figure(c, back[i], 70, 38, backRobe[i], armsUp: i == 1);
    }
    // 앞줄 넷
    const front = <double>[15.0, 45, 75, 105];
    final frontRobe = [a.red, a.blue, a.cream, a.grey];
    for (var i = 0; i < 4; i++) {
      a.flame(c, front[i], 47, 12);
      a.figure(c, front[i], 90, 40, frontRobe[i], armsUp: i.isOdd);
    }
  },

  // 행 8:28–30, 36 — 광야 길, 수레에서 이사야의 글을 읽는 신하와 달려오는 빌립, 길가의 물
  'ethiopian': (Canvas c, KidsArt a) {
    a.sky(c);
    a.sun(c, 18, 14, 7);
    a.hill(c, 90, 36, 150, color: a.sandDark);
    a.ground(c, 52, color: a.sand);
    a.road(c, 120, 60, 16, 60, 90, 130, color: a.sandDark);
    // 길가의 물
    a.oval(c, 20, 84, 48, 14, a.seaDark);
    a.oval(c, 20, 83, 42, 10, a.sea);
    a.waves(c, 84, rows: 1, from: 2, to: 40);
    a.bush(c, 42, 82, 10);
    // 말
    _beast(c, a, 98, 74, 30, a.brown, longEars: false);
    a.line(c, 70, 60, 90, 60, a.woodDark, 1.6);
    // 수레에 앉은 신하
    a.figure(c, 58, 64, 28, a.purple);
    a.scroll(c, 68, 48, 14);
    a.box(c, 44, 52, 30, 14, a.wood, 3);
    a.line(c, 46, 56, 72, 56, a.woodDark, 1.2);
    // 바퀴
    c.drawCircle(const Offset(58, 68), 9, a.fill(a.woodDark));
    c.drawCircle(const Offset(58, 68), 6.4, a.fill(a.sand));
    for (var i = 0; i < 4; i++) {
      final t = i * math.pi / 4;
      a.line(c, 58 - math.cos(t) * 7, 68 - math.sin(t) * 7, 58 + math.cos(t) * 7,
          68 + math.sin(t) * 7, a.woodDark, 1.1);
    }
    c.drawCircle(const Offset(58, 68), 1.8, a.fill(a.woodDark));
    // 달려오는 빌립
    c.save();
    c.translate(26, 70);
    c.rotate(0.16);
    a.figure(c, 0, 0, 26, a.green);
    c.restore();
  },

  // 행 9:3–4, 7 — 다메섹 가까운 길, 하늘에서 비친 빛에 엎드러진 사울
  'paul': (Canvas c, KidsArt a) {
    a.sky(c);
    a.hill(c, 20, 42, 120, color: a.sandDark);
    a.ground(c, 54, color: a.sand);
    // 멀리 다메섹 성
    a.wall(c, const Rect.fromLTRB(86, 38, 120, 54), brick: 6);
    a.house(c, 96, 38, 10, 8, door: false);
    a.house(c, 110, 38, 12, 11, door: false);
    c.drawRRect(
        RRect.fromRectAndCorners(const Rect.fromLTWH(99, 44, 8, 10),
            topLeft: const Radius.circular(4), topRight: const Radius.circular(4)),
        a.fill(a.shade));
    a.road(c, 103, 54, 8, 50, 90, 80, color: a.sandDark);
    // 하늘에서 비친 빛
    a.glow(c, 56, 2, 26);
    a.rays(c, 56, 0, 80, 14, 66);
    a.oval(c, 56, 78, 60, 12, a.light.withValues(alpha: 0.55));
    // 함께 가던 사람들
    a.figure(c, 14, 74, 28, a.grey);
    a.figure(c, 28, 70, 26, a.brown);
    // 땅에 엎드러진 사울
    _lying(c, a, 40, 76, 32, a.red);
  },

  // 행 16:25–26 — 한밤중 감옥, 찬송하는 바울과 실라, 열린 문과 풀린 사슬·나무틀
  'philippi_jail': (Canvas c, KidsArt a) {
    a.wall(c, KidsArt.bounds, color: a.stoneDark, brick: 12);
    a.ground(c, 68, color: a.stone);
    a.line(c, 0, 68, 120, 68, a.ink, 1);
    // 쇠창살 창으로 보이는 밤
    a.box(c, 6.8, 8.8, 26.4, 22.4, a.stone, 2.6);
    a.box(c, 8, 10, 24, 20, a.ink, 2);
    c.save();
    c.clipRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(10, 12, 20, 16), const Radius.circular(1)));
    a.nightSky(c, stars: 0);
    c.restore();
    a.star(c, 24, 18, 2.4);
    for (var x = 15.0; x < 30; x += 5) {
      a.line(c, x, 12, x, 28, a.stone, 1.6);
    }
    // 열린 문
    c.drawRRect(
        RRect.fromRectAndCorners(const Rect.fromLTWH(82, 18, 24, 50),
            topLeft: const Radius.circular(3), topRight: const Radius.circular(3)),
        a.fill(a.nightTop));
    a.star(c, 92, 30, 2);
    final door = Path()
      ..moveTo(106, 18)
      ..lineTo(118, 24)
      ..lineTo(118, 76)
      ..lineTo(106, 68)
      ..close();
    c.drawPath(door, a.fill(a.wood));
    a.line(c, 110, 21, 110, 70, a.woodDark, 1);
    a.line(c, 114, 23, 114, 73, a.woodDark, 1);
    // 찬송하는 바울과 실라
    a.figure(c, 40, 80, 38, a.green, armsUp: true);
    a.figure(c, 62, 82, 36, a.blue, armsUp: true);
    // 열린 나무틀
    a.box(c, 4, 80, 30, 6, a.wood, 1.5);
    c.drawCircle(const Offset(13, 80), 3, a.fill(a.stone));
    c.drawCircle(const Offset(25, 80), 3, a.fill(a.stone));
    c.save();
    c.translate(4, 79);
    c.rotate(-0.5);
    a.box(c, 0, -6, 30, 6, a.woodDark, 1.5);
    c.drawCircle(const Offset(9, 0), 3, a.fill(a.stone));
    c.drawCircle(const Offset(21, 0), 3, a.fill(a.stone));
    c.restore();
    // 풀린 사슬
    final link = Paint()
      ..color = a.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    for (var i = 0; i < 5; i++) {
      c.drawOval(
          Rect.fromCenter(
              center: Offset(76 + i * 4.6, 84 + (i.isOdd ? 1.2 : 0)), width: 5.6, height: 3.4),
          link);
    }
    c.drawArc(const Rect.fromLTWH(97, 80, 8, 8), 0.6, 4.6, false, link..strokeWidth = 1.6);
  },
};
