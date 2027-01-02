// 어린이 성경 그림 도구 — 이모지 대신 앱이 직접 그리는 그림 (그림 파일·인터넷 없음).
//
// 그림판: 가로 120 × 세로 90 (4:3). 왼쪽 위가 (0, 0). KidsScene이 크기에 맞춰 늘려 그린다.
// 작게(150×112)도 크게(340×255)도 보이므로 굵직하고 둥근 모양만 쓴다.
//
// 그림 규칙 (가장 중요)
//  - 하나님·예수님·성령님을 사람이나 얼굴로 그리지 않는다. 후광도 그리지 않는다.
//    본문이 말하는 것으로 나타낸다: 빛(glow·rays), 불붙은 떨기나무, 빈 십자가, 돌이 굴려진 빈 무덤,
//    침례 때 '비둘기같이', 오순절 불의 혀, 떡과 물고기, 잔잔한 물 위의 배.
//  - 다른 사람은 꼭 필요할 때만 얼굴 없는 둥근 모습(figure)으로. 천사는 그리지 않고 빛이나 별로.
//  - 이야기 글(kids_bible.json의 story)과 성경 본문에 있는 것만 그린다. 지어낸 것·바깥 상징·글자·숫자 금지.
//  - 색은 KidsArt의 색만 쓴다 (밝은 화면·어두운 화면 둘 다 맞춰 둠). Color(0xFF...)를 그림에 직접 적지 않는다.
//  - 그림마다 짜임과 주인공 물건이 달라야 한다 (양·불·물·떡이 여러 번 나온다).
//
// 도구 (모두 첫 인자가 Canvas, 자리는 그림판 단위)
//  바탕   sky · nightSky · ground · hill · mountain · water · waves · road
//  하늘   sun · moon · star · glow · rays · cloud · rainbow · rain · bird
//  땅     tree · palm · bush · flower · flame · rock
//  지은것 tent · house · wall · boat · cross
//  생물   fish · sheep · dove · figure
//  물건   bread · crown · scroll · book · jar · basket
//  밑그림 fill · line · oval · box (도구에 없는 것을 그릴 때)
//
// 그림 더하기: kids_scenes_N.dart의 kidsScenesN에 '이야기 id': (c, a) { ... } 를 넣는다.
//
// 한 장으로 모아 보기 (PNG, build/kids_art/sheet_<N>_light.png · _dark.png):
//   KIDS_ART_SHEET=1 /c/flutter/bin/flutter.bat test test/kids_art_sheet_test.dart
//   (1|2|3|4 = 그 파일의 그림, all = 64편 차례대로. 칸 차례는 화면에 id로 찍힌다)

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'kids_scenes_1.dart';
import 'kids_scenes_2.dart';
import 'kids_scenes_3.dart';
import 'kids_scenes_4.dart';

/// 그림 하나를 그리는 함수. 그림판은 120 × 90.
typedef KidsScenePaint = void Function(Canvas c, KidsArt a);

/// 이야기 id → 그림
final Map<String, KidsScenePaint> kKidsScenes = {
  ...kidsScenes1,
  ...kidsScenes2,
  ...kidsScenes3,
  ...kidsScenes4,
};

/// 색과 그리기 도구. 밝은 화면·어두운 화면마다 하나씩.
class KidsArt {
  KidsArt({required this.dark});

  final bool dark;

  static const double w = 120;
  static const double h = 90;
  static const Rect bounds = Rect.fromLTWH(0, 0, w, h);

  static const _navy = Color(0xFF0D1B2A);

  // 어두운 화면에서는 남색 쪽으로 가라앉힌다
  Color _m(int light, [double t = 0.26]) =>
      dark ? Color.lerp(Color(light), _navy, t)! : Color(light);

  // ── 색 ──
  Color get skyTop => dark ? const Color(0xFF24476A) : const Color(0xFFAED8F2);
  Color get skyLow => dark ? const Color(0xFF3A6488) : const Color(0xFFE3F2FB);
  Color get dawn => dark ? const Color(0xFF8A6A62) : const Color(0xFFFFDDB8); // 새벽·노을 하늘
  Color get nightTop => dark ? const Color(0xFF0A1524) : const Color(0xFF1D3152);
  Color get nightLow => dark ? const Color(0xFF1C3350) : const Color(0xFF3B5A86);
  Color get gold => dark ? const Color(0xFFD8B85C) : const Color(0xFFC9A84C);
  Color get sunColor => dark ? const Color(0xFFE6C66A) : const Color(0xFFF3C64B);
  Color get light => dark ? const Color(0xFFF3E3B0) : const Color(0xFFFFF3C8); // 빛
  Color get sand => _m(0xFFEBD3A0);
  Color get sandDark => _m(0xFFD4B47A);
  Color get grass => _m(0xFF9CC77C);
  Color get grassDark => _m(0xFF74A862);
  Color get leaf => _m(0xFF6FA863);
  Color get leafDark => _m(0xFF4F8A52);
  Color get sea => _m(0xFF6FB3DC);
  Color get seaDark => _m(0xFF4A8FC0);
  Color get foam => dark ? const Color(0xFFB9D3E6) : const Color(0xFFE9F5FC);
  Color get wood => _m(0xFFB08458);
  Color get woodDark => _m(0xFF8A6240);
  Color get stone => _m(0xFFC3BCB0);
  Color get stoneDark => _m(0xFF9C9488);
  Color get fire => _m(0xFFEE8A3C, 0.1);
  Color get fireCore => _m(0xFFF8D25A, 0.08);
  Color get cloudColor => dark ? const Color(0xFFC6D3DF) : const Color(0xFFFFFFFF);
  Color get wool => dark ? const Color(0xFFE2E0D8) : const Color(0xFFFFFDF7);
  Color get paper => dark ? const Color(0xFFE3D9C0) : const Color(0xFFFBF3DC);
  Color get ink => dark ? const Color(0xFF14202E) : const Color(0xFF4A3B2A); // 어두운 선·문
  Color get shade => dark ? const Color(0xFF0D1B2A) : const Color(0xFF5A4A3A); // 동굴·그늘
  Color get skin => _m(0xFFE6C3A0, 0.18); // 얼굴 없는 머리
  // 옷 색
  Color get red => _m(0xFFD9736A, 0.2);
  Color get blue => _m(0xFF5B86C0, 0.2);
  Color get green => _m(0xFF6E9E7A, 0.2);
  Color get purple => _m(0xFF8E78B8, 0.2);
  Color get brown => _m(0xFFA97C5A, 0.2);
  Color get cream => _m(0xFFF0E4CC, 0.2);
  Color get grey => _m(0xFF9AA3AD, 0.2);

  // ── 밑그림 ──
  Paint fill(Color color) => Paint()
    ..color = color
    ..isAntiAlias = true;

  Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// 끝이 둥근 선
  void line(Canvas c, double x1, double y1, double x2, double y2, Color color,
      [double width = 1.6]) {
    c.drawLine(Offset(x1, y1), Offset(x2, y2), _stroke(color, width));
  }

  /// 가운데 (x, y), 가로 w 세로 h 타원
  void oval(Canvas c, double x, double y, double w, double h, Color color) {
    c.drawOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h), fill(color));
  }

  /// 왼쪽 위 (x, y)에서 시작하는 둥근 네모
  void box(Canvas c, double x, double y, double w, double h, Color color, [double r = 2]) {
    c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)), fill(color));
  }

  // ── 바탕 ──
  /// 낮 하늘 (그림판 전체)
  void sky(Canvas c, {Color? top, Color? bottom}) {
    c.drawRect(
        bounds,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [top ?? skyTop, bottom ?? skyLow],
          ).createShader(bounds));
  }

  /// 밤하늘 + 작은 별 (seed가 같으면 별 자리도 같다)
  void nightSky(Canvas c, {int stars = 12, int seed = 1, double starsBelow = 55}) {
    sky(c, top: nightTop, bottom: nightLow);
    final rnd = math.Random(seed);
    for (var i = 0; i < stars; i++) {
      final x = 4 + rnd.nextDouble() * (w - 8);
      final y = 4 + rnd.nextDouble() * (starsBelow - 4);
      final r = 0.45 + rnd.nextDouble() * 0.5;
      c.drawCircle(Offset(x, y), r, fill(light.withValues(alpha: 0.9)));
    }
  }

  /// y부터 아래를 채우는 평평한 땅
  void ground(Canvas c, double y, {Color? color}) {
    c.drawRect(Rect.fromLTRB(0, y, w, h), fill(color ?? grass));
  }

  /// 둥근 언덕. 꼭대기 (cx, top), 밑너비 width, 아래는 그림판 끝까지
  void hill(Canvas c, double cx, double top, double width, {Color? color}) {
    final p = Path()
      ..moveTo(cx - width / 2, h)
      ..cubicTo(cx - width * 0.28, h, cx - width * 0.3, top, cx, top)
      ..cubicTo(cx + width * 0.3, top, cx + width * 0.28, h, cx + width / 2, h)
      ..close();
    c.drawPath(p, fill(color ?? grass));
  }

  /// 산. 꼭대기 (cx, top), 밑변은 base 높이에서 너비 width
  void mountain(Canvas c, double cx, double top, double width, double base, {Color? color}) {
    final r = width * 0.07;
    final p = Path()
      ..moveTo(cx - width / 2, base)
      ..lineTo(cx - r, top + r * 1.6)
      ..quadraticBezierTo(cx, top, cx + r, top + r * 1.6)
      ..lineTo(cx + width / 2, base)
      ..close();
    c.drawPath(p, fill(color ?? stone));
  }

  /// y부터 아래를 채우는 물 (+ 물결)
  void water(Canvas c, double y, {Color? color, bool waves = true}) {
    final r = Rect.fromLTRB(0, y, w, h);
    c.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color ?? sea, color ?? seaDark],
          ).createShader(r));
    if (waves) this.waves(c, y + 5, rows: math.max(1, ((h - y) / 12).floor()));
  }

  /// 작은 물결 줄. from~to 사이에만 그릴 수도 있다
  void waves(Canvas c, double y, {int rows = 2, Color? color, double from = 0, double to = w}) {
    final paint = _stroke((color ?? foam).withValues(alpha: 0.75), 1.1);
    for (var row = 0; row < rows; row++) {
      final yy = y + row * 11.0;
      for (var x = from + 6 + (row.isOdd ? 12.0 : 0); x < to - 10; x += 26) {
        final p = Path()
          ..moveTo(x, yy)
          ..quadraticBezierTo(x + 3, yy - 2.6, x + 6, yy)
          ..quadraticBezierTo(x + 9, yy - 2.6, x + 12, yy);
        c.drawPath(p, paint);
      }
    }
  }

  /// 길. (x1, y1)에서 (x2, y2)로 넓어지며 이어지는 흙길
  void road(Canvas c, double x1, double y1, double w1, double x2, double y2, double w2,
      {Color? color}) {
    final mid = (y1 + y2) / 2;
    final p = Path()
      ..moveTo(x1 - w1 / 2, y1)
      ..cubicTo(x1 - w1 / 2, mid, x2 - w2 / 2, mid, x2 - w2 / 2, y2)
      ..lineTo(x2 + w2 / 2, y2)
      ..cubicTo(x2 + w2 / 2, mid, x1 + w1 / 2, mid, x1 + w1 / 2, y1)
      ..close();
    c.drawPath(p, fill(color ?? sand));
  }

  // ── 하늘 ──
  /// 해
  void sun(Canvas c, double x, double y, double r, {bool rays = true}) {
    c.drawCircle(Offset(x, y), r * 1.7, fill(light.withValues(alpha: dark ? 0.12 : 0.35)));
    if (rays) {
      final paint = _stroke(sunColor, r * 0.22);
      for (var i = 0; i < 8; i++) {
        final t = i * math.pi / 4;
        c.drawLine(
          Offset(x + math.cos(t) * r * 1.35, y + math.sin(t) * r * 1.35),
          Offset(x + math.cos(t) * r * 1.75, y + math.sin(t) * r * 1.75),
          paint,
        );
      }
    }
    c.drawCircle(Offset(x, y), r, fill(sunColor));
  }

  /// 초승달
  void moon(Canvas c, double x, double y, double r) {
    final full = Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
    final cut = Path()
      ..addOval(Rect.fromCircle(center: Offset(x + r * 0.45, y - r * 0.25), radius: r * 0.85));
    c.drawPath(Path.combine(PathOperation.difference, full, cut), fill(light));
  }

  /// 네 갈래 별 (앱의 금빛 별)
  void star(Canvas c, double x, double y, double r, {Color? color}) {
    final k = r * 0.22;
    final p = Path()
      ..moveTo(x, y - r)
      ..quadraticBezierTo(x + k, y - k, x + r, y)
      ..quadraticBezierTo(x + k, y + k, x, y + r)
      ..quadraticBezierTo(x - k, y + k, x - r, y)
      ..quadraticBezierTo(x - k, y - k, x, y - r)
      ..close();
    c.drawPath(p, fill(color ?? gold));
  }

  /// 부드러운 빛 (하나님의 임재·천사를 사람 대신 나타낼 때)
  void glow(Canvas c, double x, double y, double r, {Color? color}) {
    final col = color ?? light;
    final rect = Rect.fromCircle(center: Offset(x, y), radius: r);
    c.drawCircle(
        Offset(x, y),
        r,
        Paint()
          ..shader = RadialGradient(colors: [
            col.withValues(alpha: dark ? 0.85 : 0.95),
            col.withValues(alpha: dark ? 0.35 : 0.5),
            col.withValues(alpha: 0),
          ], stops: const [
            0,
            0.45,
            1
          ]).createShader(rect));
  }

  /// 위에서 내려오는 빛줄기. (x, y0)에서 너비 topW → y1에서 너비 botW
  void rays(Canvas c, double x, double y0, double y1, double topW, double botW,
      {Color? color, double dx = 0}) {
    final col = color ?? light;
    final p = Path()
      ..moveTo(x - topW / 2, y0)
      ..lineTo(x + topW / 2, y0)
      ..lineTo(x + dx + botW / 2, y1)
      ..lineTo(x + dx - botW / 2, y1)
      ..close();
    final rect = Rect.fromLTRB(0, y0, w, y1);
    c.drawPath(
        p,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [col.withValues(alpha: dark ? 0.55 : 0.8), col.withValues(alpha: 0.08)],
          ).createShader(rect));
  }

  /// 구름. 가운데 (x, y), 너비 w
  void cloud(Canvas c, double x, double y, double w, {Color? color}) {
    final paint = fill(color ?? cloudColor);
    final u = w / 10;
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTRB(x - u * 5, y - u * 0.4, x + u * 5, y + u * 2), Radius.circular(u * 1.2)),
        paint);
    c.drawCircle(Offset(x - u * 2.2, y - u * 0.4), u * 2, paint);
    c.drawCircle(Offset(x + u * 0.8, y - u * 1.3), u * 2.6, paint);
    c.drawCircle(Offset(x + u * 3.1, y), u * 1.7, paint);
  }

  /// 무지개. 가운데 (cx, cy), 바깥 반지름 r
  void rainbow(Canvas c, double cx, double cy, double r, {double band = 2.6}) {
    final colors = [red, fire, sunColor, leaf, blue];
    for (var i = 0; i < colors.length; i++) {
      final rr = r - i * band;
      c.drawArc(
        Rect.fromCircle(center: Offset(cx, cy), radius: rr),
        math.pi,
        math.pi,
        false,
        Paint()
          ..color = colors[i].withValues(alpha: 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = band + 0.2,
      );
    }
  }

  /// 비. area 안에 빗줄기
  void rain(Canvas c, {Rect area = bounds, int drops = 26, int seed = 3, Color? color}) {
    final rnd = math.Random(seed);
    final paint = _stroke((color ?? (dark ? foam : sea)).withValues(alpha: 0.85), 1);
    for (var i = 0; i < drops; i++) {
      final x = area.left + rnd.nextDouble() * area.width;
      final y = area.top + rnd.nextDouble() * (area.height - 5);
      c.drawLine(Offset(x, y), Offset(x - 1.4, y + 4.6), paint);
    }
  }

  /// 멀리 나는 새. 가운데 (x, y), 날개 너비 w
  void bird(Canvas c, double x, double y, double w, {Color? color}) {
    final p = Path()
      ..moveTo(x - w / 2, y)
      ..quadraticBezierTo(x - w / 4, y - w * 0.4, x, y + w * 0.08)
      ..quadraticBezierTo(x + w / 4, y - w * 0.4, x + w / 2, y);
    c.drawPath(p, _stroke(color ?? ink, math.max(0.9, w * 0.16)));
  }

  // ── 땅 ──
  /// 나무. 밑동 가운데 (x, y), 높이 h
  void tree(Canvas c, double x, double y, double h, {Color? leaf, bool fruit = false}) {
    final tw = h * 0.13;
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTRB(x - tw / 2, y - h * 0.5, x + tw / 2, y), Radius.circular(tw * 0.3)),
        fill(woodDark));
    final col = leaf ?? this.leaf;
    final r = h * 0.27;
    final cy = y - h * 0.66;
    c.drawCircle(Offset(x - r * 0.75, cy + r * 0.25), r * 0.85, fill(leafDark));
    c.drawCircle(Offset(x + r * 0.75, cy + r * 0.25), r * 0.85, fill(col));
    c.drawCircle(Offset(x, cy - r * 0.3), r, fill(col));
    if (fruit) {
      final f = fill(red);
      final fr = math.max(0.9, h * 0.045);
      c.drawCircle(Offset(x - r * 0.7, cy + r * 0.3), fr, f);
      c.drawCircle(Offset(x + r * 0.2, cy - r * 0.45), fr, f);
      c.drawCircle(Offset(x + r * 0.85, cy + r * 0.4), fr, f);
    }
  }

  /// 종려나무. 밑동 (x, y), 높이 h
  void palm(Canvas c, double x, double y, double h) {
    final top = Offset(x + h * 0.1, y - h * 0.82);
    final trunk = Path()
      ..moveTo(x, y)
      ..quadraticBezierTo(x - h * 0.06, y - h * 0.45, top.dx, top.dy);
    c.drawPath(trunk, _stroke(wood, h * 0.09));
    final l = h * 0.44;
    const fronds = [(-1.0, 0.42), (-0.8, -0.3), (-0.12, -0.7), (0.62, -0.48), (1.0, 0.3)];
    for (var i = 0; i < fronds.length; i++) {
      final end = Offset(top.dx + fronds[i].$1 * l, top.dy + fronds[i].$2 * l);
      final mid = Offset((top.dx + end.dx) / 2, (top.dy + end.dy) / 2);
      final p = Path()
        ..moveTo(top.dx, top.dy)
        ..quadraticBezierTo(mid.dx, mid.dy - l * 0.5, end.dx, end.dy)
        ..quadraticBezierTo(mid.dx, mid.dy - l * 0.1, top.dx, top.dy)
        ..close();
      c.drawPath(p, fill(i.isEven ? leafDark : leaf));
    }
    c.drawCircle(top, h * 0.06, fill(leafDark));
  }

  /// 덤불. 밑 가운데 (x, y), 너비 w
  void bush(Canvas c, double x, double y, double w, {Color? color}) {
    final col = color ?? leaf;
    final r = w * 0.27;
    c.save();
    c.clipRect(Rect.fromLTRB(x - w, y - w, x + w, y));
    c.drawCircle(Offset(x - w * 0.27, y - r * 0.4), r, fill(leafDark));
    c.drawCircle(Offset(x + w * 0.27, y - r * 0.4), r, fill(col));
    c.drawCircle(Offset(x, y - r * 0.95), r * 1.15, fill(col));
    c.restore();
  }

  /// 꽃. 줄기 밑 (x, y), 높이 h
  void flower(Canvas c, double x, double y, double h, {Color? color}) {
    line(c, x, y, x, y - h * 0.7, leafDark, math.max(0.7, h * 0.1));
    final r = h * 0.17;
    final p = fill(color ?? red);
    for (var i = 0; i < 5; i++) {
      final t = i * math.pi * 2 / 5 - math.pi / 2;
      c.drawCircle(Offset(x + math.cos(t) * r, y - h * 0.8 + math.sin(t) * r), r * 0.8, p);
    }
    c.drawCircle(Offset(x, y - h * 0.8), r * 0.7, fill(sunColor));
  }

  /// 불꽃. 밑 가운데 (x, y), 높이 h
  void flame(Canvas c, double x, double y, double h) {
    Path drop(double hh, double ww) => Path()
      ..moveTo(x, y - hh)
      ..cubicTo(x + ww * 0.25, y - hh * 0.62, x + ww * 0.62, y - hh * 0.45, x + ww * 0.5, y - hh * 0.2)
      ..cubicTo(x + ww * 0.42, y, x - ww * 0.42, y, x - ww * 0.5, y - hh * 0.2)
      ..cubicTo(x - ww * 0.62, y - hh * 0.5, x - ww * 0.12, y - hh * 0.6, x, y - hh)
      ..close();
    c.drawPath(drop(h, h * 0.62), fill(fire));
    c.drawPath(drop(h * 0.58, h * 0.34), fill(fireCore));
  }

  /// 바위. 밑 가운데 (x, y), 너비 w
  void rock(Canvas c, double x, double y, double w, {Color? color}) {
    final hh = w * 0.62;
    final p = Path()
      ..moveTo(x - w / 2, y)
      ..cubicTo(x - w * 0.55, y - hh * 0.7, x - w * 0.22, y - hh * 1.05, x + w * 0.05, y - hh)
      ..cubicTo(x + w * 0.4, y - hh * 0.95, x + w * 0.56, y - hh * 0.45, x + w / 2, y)
      ..close();
    c.drawPath(p, fill(color ?? stone));
    final hi = Path()
      ..moveTo(x - w * 0.2, y - hh * 0.72)
      ..quadraticBezierTo(x, y - hh * 0.88, x + w * 0.16, y - hh * 0.72);
    c.drawPath(hi, _stroke(foam.withValues(alpha: dark ? 0.25 : 0.55), math.max(0.7, w * 0.05)));
  }

  // ── 지은 것 ──
  /// 장막. 밑 가운데 (x, y), 너비 w
  void tent(Canvas c, double x, double y, double w, {Color? color}) {
    final hh = w * 0.68;
    final p = Path()
      ..moveTo(x - w / 2, y)
      ..lineTo(x - w * 0.06, y - hh + w * 0.05)
      ..quadraticBezierTo(x, y - hh - w * 0.02, x + w * 0.06, y - hh + w * 0.05)
      ..lineTo(x + w / 2, y)
      ..close();
    c.drawPath(p, fill(color ?? cream));
    final door = Path()
      ..moveTo(x, y - hh * 0.62)
      ..lineTo(x + w * 0.13, y)
      ..lineTo(x - w * 0.13, y)
      ..close();
    c.drawPath(door, fill(ink));
    line(c, x, y - hh - w * 0.1, x, y - hh + w * 0.04, woodDark, math.max(0.8, w * 0.035));
  }

  /// 지붕이 평평한 집. 밑 가운데 (x, y), 너비 w 높이 h
  void house(Canvas c, double x, double y, double w, double h, {Color? color, bool door = true}) {
    final col = color ?? cream;
    box(c, x - w / 2, y - h, w, h, col, w * 0.04);
    box(c, x - w * 0.56, y - h - h * 0.06, w * 1.12, h * 0.14, sandDark, h * 0.06);
    if (door) {
      final dw = w * 0.24;
      final dh = h * 0.5;
      c.drawRRect(
          RRect.fromRectAndCorners(Rect.fromLTWH(x - dw / 2, y - dh, dw, dh),
              topLeft: Radius.circular(dw / 2), topRight: Radius.circular(dw / 2)),
          fill(ink));
      box(c, x + w * 0.22, y - h * 0.68, w * 0.14, h * 0.18, ink, w * 0.03);
    }
  }

  /// 돌담·성벽 (벽돌 줄 무늬)
  void wall(Canvas c, Rect r, {Color? color, double brick = 6}) {
    c.drawRect(r, fill(color ?? stone));
    final paint = _stroke(stoneDark, 0.7);
    c.save();
    c.clipRect(r);
    var row = 0;
    for (var y = r.top + brick * 0.6; y < r.bottom; y += brick * 0.6, row++) {
      c.drawLine(Offset(r.left, y), Offset(r.right, y), paint);
      for (var x = r.left + (row.isOdd ? brick / 2 : brick); x < r.right; x += brick) {
        c.drawLine(Offset(x, y - brick * 0.6), Offset(x, y), paint);
      }
    }
    c.restore();
  }

  /// 배. 물에 닿는 밑 가운데 (x, y), 너비 w
  void boat(Canvas c, double x, double y, double w, {bool sail = true, Color? sailColor}) {
    final hh = w * 0.22;
    if (sail) {
      line(c, x, y - hh, x, y - w * 0.78, woodDark, math.max(0.9, w * 0.04));
      final s = Path()
        ..moveTo(x + w * 0.04, y - w * 0.76)
        ..quadraticBezierTo(x + w * 0.42, y - w * 0.5, x + w * 0.36, y - hh - w * 0.06)
        ..lineTo(x + w * 0.04, y - hh - w * 0.06)
        ..close();
      c.drawPath(s, fill(sailColor ?? wool));
    }
    final hull = Path()
      ..moveTo(x - w / 2, y - hh)
      ..lineTo(x + w / 2, y - hh)
      ..quadraticBezierTo(x + w * 0.4, y, x + w * 0.26, y)
      ..lineTo(x - w * 0.26, y)
      ..quadraticBezierTo(x - w * 0.4, y, x - w / 2, y - hh)
      ..close();
    c.drawPath(hull, fill(wood));
    line(c, x - w * 0.44, y - hh + 0.4, x + w * 0.44, y - hh + 0.4, woodDark, math.max(0.8, w * 0.04));
  }

  /// 빈 십자가. 밑 가운데 (x, y), 높이 h
  void cross(Canvas c, double x, double y, double h, {Color? color}) {
    final t = h * 0.1;
    final col = color ?? woodDark;
    box(c, x - t / 2, y - h, t, h, col, t * 0.25);
    box(c, x - h * 0.27, y - h * 0.74, h * 0.54, t, col, t * 0.25);
  }

  // ── 생물 ──
  /// 물고기. 가운데 (x, y), 길이 w. left = 왼쪽을 봄
  void fish(Canvas c, double x, double y, double w, {Color? color, bool left = false}) {
    c.save();
    c.translate(x, y);
    if (left) c.scale(-1, 1);
    final col = color ?? fire;
    final tail = Path()
      ..moveTo(-w * 0.22, 0)
      ..lineTo(-w * 0.5, -w * 0.2)
      ..quadraticBezierTo(-w * 0.4, 0, -w * 0.5, w * 0.2)
      ..close();
    c.drawPath(tail, fill(col));
    c.drawOval(Rect.fromCenter(center: Offset(w * 0.1, 0), width: w * 0.78, height: w * 0.42), fill(col));
    c.drawCircle(Offset(w * 0.3, -w * 0.04), math.max(0.5, w * 0.045), fill(ink));
    c.restore();
  }

  /// 양. 발밑 가운데 (x, y), 몸 너비 w. left = 왼쪽을 봄
  void sheep(Canvas c, double x, double y, double w, {bool left = false, Color? color}) {
    c.save();
    c.translate(x, y);
    if (left) c.scale(-1, 1);
    final lw = math.max(0.9, w * 0.09);
    line(c, -w * 0.2, -w * 0.18, -w * 0.2, -lw / 2, ink, lw);
    line(c, w * 0.16, -w * 0.18, w * 0.16, -lw / 2, ink, lw);
    final body = fill(color ?? wool);
    c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(-w * 0.42, -w * 0.62, w * 0.34, -w * 0.14),
            Radius.circular(w * 0.24)),
        body);
    c.drawCircle(Offset(-w * 0.3, -w * 0.56), w * 0.14, body);
    c.drawCircle(Offset(-w * 0.06, -w * 0.64), w * 0.16, body);
    c.drawCircle(Offset(w * 0.18, -w * 0.58), w * 0.14, body);
    c.drawOval(
        Rect.fromCenter(center: Offset(w * 0.4, -w * 0.5), width: w * 0.26, height: w * 0.3), fill(ink));
    c.restore();
  }

  /// 비둘기 (나는 모습). 가운데 (x, y), 길이 w. left = 왼쪽을 봄
  void dove(Canvas c, double x, double y, double w, {bool left = false, Color? color}) {
    c.save();
    c.translate(x, y);
    if (left) c.scale(-1, 1);
    final col = fill(color ?? wool);
    final tail = Path()
      ..moveTo(-w * 0.2, 0)
      ..lineTo(-w * 0.52, -w * 0.12)
      ..lineTo(-w * 0.48, w * 0.1)
      ..close();
    c.drawPath(tail, col);
    c.drawOval(Rect.fromCenter(center: Offset.zero, width: w * 0.62, height: w * 0.3), col);
    c.drawCircle(Offset(w * 0.32, -w * 0.08), w * 0.13, col);
    final wing = Path()
      ..moveTo(-w * 0.12, -w * 0.04)
      ..quadraticBezierTo(-w * 0.28, -w * 0.5, w * 0.06, -w * 0.52)
      ..quadraticBezierTo(w * 0.12, -w * 0.22, w * 0.16, -w * 0.04)
      ..close();
    c.drawPath(wing, col);
    final beak = Path()
      ..moveTo(w * 0.43, -w * 0.1)
      ..lineTo(w * 0.54, -w * 0.05)
      ..lineTo(w * 0.43, -w * 0.02)
      ..close();
    c.drawPath(beak, fill(gold));
    c.restore();
  }

  /// 사람 — 얼굴 없는 머리와 옷. 발밑 가운데 (x, y), 키 h.
  /// armsUp = 두 팔을 든 모습. 하나님·예수님·성령님·천사에는 쓰지 않는다.
  void figure(Canvas c, double x, double y, double h, Color robe,
      {Color? head, bool armsUp = false}) {
    final r = h * 0.15;
    final top = y - h + r * 1.75; // 어깨
    final sw = h * 0.13; // 어깨 반 너비
    final bw = h * 0.21; // 옷자락 반 너비
    if (armsUp) {
      final arm = _stroke(robe, h * 0.085);
      c.drawLine(Offset(x - sw * 0.7, top + h * 0.1), Offset(x - sw - h * 0.14, top - h * 0.1), arm);
      c.drawLine(Offset(x + sw * 0.7, top + h * 0.1), Offset(x + sw + h * 0.14, top - h * 0.1), arm);
    }
    final p = Path()
      ..moveTo(x - bw, y)
      ..quadraticBezierTo(x - bw, top + h * 0.12, x - sw, top + h * 0.04)
      ..quadraticBezierTo(x, top - h * 0.05, x + sw, top + h * 0.04)
      ..quadraticBezierTo(x + bw, top + h * 0.12, x + bw, y)
      ..quadraticBezierTo(x, y + h * 0.03, x - bw, y)
      ..close();
    c.drawPath(p, fill(robe));
    c.drawCircle(Offset(x, y - h + r), r, fill(head ?? skin));
  }

  // ── 물건 ──
  /// 떡. 가운데 (x, y), 너비 w
  void bread(Canvas c, double x, double y, double w, {Color? color}) {
    c.drawOval(Rect.fromCenter(center: Offset(x, y), width: w, height: w * 0.62), fill(color ?? sandDark));
    c.drawOval(
        Rect.fromCenter(center: Offset(x, y - w * 0.05), width: w * 0.82, height: w * 0.44),
        fill(Color.lerp(color ?? sandDark, wood, 0.45)!));
    final s = _stroke(sand, math.max(0.6, w * 0.06));
    c.drawLine(Offset(x - w * 0.16, y - w * 0.14), Offset(x - w * 0.06, y + w * 0.04), s);
    c.drawLine(Offset(x + w * 0.06, y - w * 0.14), Offset(x + w * 0.16, y + w * 0.04), s);
  }

  /// 왕관. 밑 가운데 (x, y), 너비 w
  void crown(Canvas c, double x, double y, double w) {
    final hh = w * 0.62;
    final p = Path()
      ..moveTo(x - w / 2, y)
      ..lineTo(x - w / 2, y - hh * 0.78)
      ..lineTo(x - w * 0.24, y - hh * 0.42)
      ..lineTo(x, y - hh)
      ..lineTo(x + w * 0.24, y - hh * 0.42)
      ..lineTo(x + w / 2, y - hh * 0.78)
      ..lineTo(x + w / 2, y)
      ..close();
    c.drawPath(
        p,
        fill(sunColor)
          ..style = PaintingStyle.fill
          ..strokeJoin = StrokeJoin.round);
    c.drawPath(p, _stroke(sunColor, w * 0.07));
    box(c, x - w / 2 - w * 0.035, y - hh * 0.2, w * 1.07, hh * 0.24, gold, w * 0.04);
    c.drawCircle(Offset(x, y - hh * 0.08), w * 0.05, fill(red));
  }

  /// 두루마리. 가운데 (x, y), 너비 w (글자는 없이 줄만)
  void scroll(Canvas c, double x, double y, double w) {
    final hh = w * 0.6;
    box(c, x - w * 0.42, y - hh / 2, w * 0.84, hh, paper, 1);
    final s = _stroke(stoneDark.withValues(alpha: 0.7), math.max(0.5, w * 0.03));
    for (var i = -1; i <= 1; i++) {
      c.drawLine(Offset(x - w * 0.26, y + i * hh * 0.22), Offset(x + w * 0.26, y + i * hh * 0.22), s);
    }
    final rw = w * 0.12;
    box(c, x - w / 2, y - hh * 0.62, rw, hh * 1.24, wood, rw / 2);
    box(c, x + w / 2 - rw, y - hh * 0.62, rw, hh * 1.24, wood, rw / 2);
  }

  /// 펼친 책. 가운데 (x, y), 너비 w
  void book(Canvas c, double x, double y, double w) {
    final hh = w * 0.56;
    box(c, x - w / 2, y - hh / 2 + hh * 0.08, w, hh, woodDark, w * 0.05);
    final l = Path()
      ..moveTo(x, y - hh * 0.42)
      ..quadraticBezierTo(x - w * 0.24, y - hh * 0.58, x - w * 0.45, y - hh * 0.44)
      ..lineTo(x - w * 0.45, y + hh * 0.44)
      ..quadraticBezierTo(x - w * 0.24, y + hh * 0.3, x, y + hh * 0.46)
      ..close();
    final r = Path()
      ..moveTo(x, y - hh * 0.42)
      ..quadraticBezierTo(x + w * 0.24, y - hh * 0.58, x + w * 0.45, y - hh * 0.44)
      ..lineTo(x + w * 0.45, y + hh * 0.44)
      ..quadraticBezierTo(x + w * 0.24, y + hh * 0.3, x, y + hh * 0.46)
      ..close();
    c.drawPath(l, fill(paper));
    c.drawPath(r, fill(paper));
    line(c, x, y - hh * 0.4, x, y + hh * 0.44, stoneDark, math.max(0.5, w * 0.025));
  }

  /// 항아리. 밑 가운데 (x, y), 높이 h
  void jar(Canvas c, double x, double y, double h, {Color? color}) {
    final bw = h * 0.36; // 배 반 너비
    final nw = h * 0.15; // 목 반 너비
    final p = Path()
      ..moveTo(x - nw, y - h)
      ..lineTo(x + nw, y - h)
      ..lineTo(x + nw, y - h * 0.84)
      ..cubicTo(x + bw * 1.25, y - h * 0.68, x + bw * 1.15, y - h * 0.08, x + bw * 0.5, y)
      ..lineTo(x - bw * 0.5, y)
      ..cubicTo(x - bw * 1.15, y - h * 0.08, x - bw * 1.25, y - h * 0.68, x - nw, y - h * 0.84)
      ..close();
    final col = color ?? wood;
    c.drawPath(p, fill(col));
    box(c, x - nw * 1.35, y - h * 1.02, nw * 2.7, h * 0.1, Color.lerp(col, ink, 0.25)!, h * 0.04);
  }

  /// 바구니. 밑 가운데 (x, y), 너비 w
  void basket(Canvas c, double x, double y, double w, {Color? color}) {
    final hh = w * 0.5;
    final col = color ?? wood;
    final p = Path()
      ..moveTo(x - w / 2, y - hh)
      ..lineTo(x + w / 2, y - hh)
      ..quadraticBezierTo(x + w * 0.46, y, x + w * 0.28, y)
      ..lineTo(x - w * 0.28, y)
      ..quadraticBezierTo(x - w * 0.46, y, x - w / 2, y - hh)
      ..close();
    c.drawPath(p, fill(col));
    c.save();
    c.clipPath(p);
    final s = _stroke(woodDark, math.max(0.5, w * 0.035));
    for (var i = 1; i <= 2; i++) {
      c.drawLine(Offset(x - w / 2, y - hh + hh * i / 3), Offset(x + w / 2, y - hh + hh * i / 3), s);
    }
    for (var i = -2; i <= 2; i++) {
      c.drawLine(Offset(x + i * w * 0.16, y - hh), Offset(x + i * w * 0.14, y), s);
    }
    c.restore();
    box(c, x - w * 0.54, y - hh - hh * 0.1, w * 1.08, hh * 0.22, woodDark, hh * 0.1);
  }

  /// 모르는 id일 때의 그림 — 하늘, 언덕, 금빛 별 하나
  void fallback(Canvas c) {
    sky(c);
    hill(c, 30, 62, 130, color: grassDark);
    hill(c, 92, 56, 120);
    star(c, 60, 28, 9);
  }
}

/// 이야기 그림 한 장. 부모 너비에 맞춰 4:3으로 그린다.
class KidsScene extends StatelessWidget {
  const KidsScene({super.key, required this.id, this.radius = 16});

  final String id;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AspectRatio(
      aspectRatio: KidsArt.w / KidsArt.h,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: RepaintBoundary(
          child: CustomPaint(
            painter: KidsScenePainter(id: id, dark: dark),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

/// 그림판(120×90)을 주어진 크기에 맞춰 그린다.
class KidsScenePainter extends CustomPainter {
  const KidsScenePainter({required this.id, required this.dark});

  final String id;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final a = KidsArt(dark: dark);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / KidsArt.w, size.height / KidsArt.h);
    final scene = kKidsScenes[id];
    if (scene == null) {
      a.fallback(canvas);
    } else {
      scene(canvas, a);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(KidsScenePainter old) => old.id != id || old.dark != dark;
}
