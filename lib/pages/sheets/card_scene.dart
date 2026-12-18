// lib/pages/sheets/card_scene.dart
//
// 말로 만드는 카드 바탕 (2026-12-18, 사용자 요청: 대화로 배경 만들기).
// AI 그림이 아니다 — 적은 말에서 아는 낱말(노을·바다·별·산·십자가…)을 찾아 앱이 직접 그린다.
// 그래서 인터넷·비용·저작권 걱정이 없고, 카드에는 'made:{모양 번호}:{적은 말}'만 저장해 볼 때마다 다시 그린다.

import 'dart:math' as math;

import 'package:flutter/material.dart';

class _Sky {
  final String name;
  final List<String> keys;
  final List<Color> colors;
  final Color ink;
  const _Sky(this.name, this.keys, this.colors, this.ink);
  bool get dark => ink.computeLuminance() > 0.5;
}

const _skies = <_Sky>[
  _Sky('노을', ['노을', '저녁', '석양', '해질', '해 질', '황혼'], [Color(0xFF3B2A5C), Color(0xFFB5506B), Color(0xFFF2A65A)],
      Color(0xFFFFF6E8)),
  _Sky('밤', ['밤', '은하수', '어둠', '캄캄'], [Color(0xFF081222), Color(0xFF14294A), Color(0xFF27466B)], Color(0xFFF0E2B4)),
  _Sky('새벽', ['새벽', '아침', '일출', '동틀', '해돋이', '여명'], [Color(0xFFA9C4E4), Color(0xFFF3C5C4), Color(0xFFFFE3C4)],
      Color(0xFF2B2A3A)),
  _Sky('맑은 하늘', ['맑', '하늘', '파란', '푸른', '낮', '여름'], [Color(0xFF8EC5EE), Color(0xFFCFE6F7), Color(0xFFF4FAFE)],
      Color(0xFF17344D)),
  _Sky('금빛', ['금빛', '황금', '영광', '빛', '햇살', '가을'], [Color(0xFFFFF4D6), Color(0xFFF6D892), Color(0xFFE9B866)],
      Color(0xFF3A2A10)),
  _Sky('봄빛', ['봄', '분홍', '벚꽃', '꽃'], [Color(0xFFE8E4F4), Color(0xFFF9D5DE), Color(0xFFFBE7EC)], Color(0xFF4A2A3A)),
  _Sky('보랏빛', ['보라', '보랏'], [Color(0xFF2D2350), Color(0xFF6C4A93), Color(0xFFC9A3D6)], Color(0xFFFBF3FF)),
  _Sky('풀빛', ['초록', '풀', '들판', '초원', '푸른 초장', '초장'], [Color(0xFFCFE6F0), Color(0xFFE4F0DC), Color(0xFFF3F6E6)],
      Color(0xFF22382A)),
  _Sky('안개', ['안개', '흐린', '비', '겨울', '눈'], [Color(0xFFB9C4CC), Color(0xFFD6DDE1), Color(0xFFEDEFF0)], Color(0xFF2A333A)),
];

class _Thing {
  final String id, name;
  final List<String> keys;
  const _Thing(this.id, this.name, this.keys);
}

const _things = <_Thing>[
  _Thing('sun', '해', ['해', '태양', '일출', '해돋이', '햇살', '노을', '석양']),
  _Thing('moon', '달', ['달']),
  _Thing('stars', '별', ['별', '은하수']),
  _Thing('clouds', '구름', ['구름']),
  _Thing('mountains', '산', ['산']),
  _Thing('hills', '언덕', ['언덕', '들판', '초원', '초장', '들', '동산', '길']),
  _Thing('sea', '바다', ['바다', '물', '호수', '강', '파도', '시내', '물가']),
  _Thing('trees', '숲', ['숲', '나무']),
  _Thing('cross', '십자가', ['십자가']),
  _Thing('snow', '눈', ['눈 ', '눈이', '눈내', '눈 내', '함박눈', '겨울']),
  _Thing('flowers', '꽃', ['꽃', '봄', '백합']),
];

const kSceneExamples = ['노을 지는 바다', '별이 많은 밤 산', '새벽 언덕 위 십자가', '맑은 하늘과 구름', '눈 내리는 숲', '봄 꽃 핀 들판'];

class CardScene {
  final String words;
  final int variant;
  final String skyName;
  final List<Color> colors;
  final Color ink;
  final Set<String> things;
  final List<String> understood; // 알아들은 것 (사람에게 보여 줄 이름)
  const CardScene._(this.words, this.variant, this.skyName, this.colors, this.ink, this.things, this.understood);

  static bool isScene(String bg) => bg.startsWith('made:');
  static String idOf(String words, int variant) => 'made:$variant:${words.trim()}';

  /// 아는 낱말이 하나도 없으면 null
  static CardScene? fromWords(String words, [int variant = 0]) {
    final w = ' ${words.trim()} ';
    if (w.trim().isEmpty) return null;
    _Sky? sky;
    var at = 1 << 30;
    for (final s in _skies) {
      for (final k in s.keys) {
        final i = w.indexOf(k);
        // '눈'·'비'·'해' 같은 한 글자 말은 다른 낱말 속에서 잘못 잡히지 않게 낱말 첫머리일 때만
        if (i >= 0 && (k.length > 1 || w[i - 1] == ' ') && i < at) {
          sky = s;
          at = i;
        }
      }
    }
    final things = <String>{};
    final names = <String>[];
    for (final t in _things) {
      for (final k in t.keys) {
        final i = w.indexOf(k);
        if (i >= 0 && (k.trim().length > 1 || w[i - 1] == ' ')) {
          things.add(t.id);
          names.add(t.name);
          break;
        }
      }
    }
    if (sky == null && things.isEmpty) return null;
    // 하늘을 말하지 않았으면 그린 것에 어울리게
    sky ??= things.contains('stars') || things.contains('moon')
        ? _skies[1]
        : things.contains('snow')
            ? _skies[8]
            : things.contains('flowers')
                ? _skies[5]
                : things.contains('sea')
                    ? _skies[3]
                    : _skies[2];
    if (sky.name == '밤' && !things.contains('moon')) things.add('stars');
    if (sky.name == '밤' || sky.name == '안개') things.remove('sun');
    if (things.contains('moon')) things.remove('sun');
    return CardScene._(words.trim(), variant, sky.name, sky.colors, sky.ink, things,
        [sky.name, for (final n in names) if (n != sky.name) n]);
  }

  static CardScene? fromId(String bg) {
    if (!isScene(bg)) return null;
    final rest = bg.substring(5);
    final i = rest.indexOf(':');
    if (i < 0) return null;
    return fromWords(rest.substring(i + 1), int.tryParse(rest.substring(0, i)) ?? 0);
  }

  bool get darkSky => ink.computeLuminance() > 0.5;
}

class CardScenePainter extends CustomPainter {
  final CardScene scene;
  CardScenePainter(this.scene);

  @override
  void paint(Canvas canvas, Size size) {
    final s = scene, w = size.width, h = size.height;
    final rnd = math.Random(s.words.hashCode ^ (s.variant * 7919));
    final dark = s.darkSky;
    final low = s.colors.last;
    final shade = dark ? const Color(0xFF060B14) : const Color(0xFF35506A);
    final has = s.things.contains;
    final land = has('mountains') || has('hills') || has('trees') || has('cross') || has('flowers');
    final horizon = h * (has('sea') && land ? 0.80 : 0.76);
    final sunX = w * (0.24 + rnd.nextDouble() * 0.52);

    if (has('stars')) {
      for (var i = 0; i < 90; i++) {
        final p = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h * 0.7);
        canvas.drawCircle(p, 0.5 + rnd.nextDouble() * 1.2,
            Paint()..color = Colors.white.withValues(alpha: 0.25 + rnd.nextDouble() * 0.65));
      }
    }
    if (has('sun')) {
      final high = s.skyName == '맑은 하늘' || s.skyName == '풀빛' || s.skyName == '봄빛';
      final c = Offset(high ? w * 0.80 : sunX, high ? h * 0.13 : horizon - h * 0.02);
      final r = w * (high ? 0.07 : 0.10);
      canvas.drawCircle(
          c,
          r * 3.4,
          Paint()
            ..shader = RadialGradient(colors: [
              const Color(0xFFFFF3C8).withValues(alpha: 0.75),
              const Color(0xFFFFF3C8).withValues(alpha: 0)
            ]).createShader(Rect.fromCircle(center: c, radius: r * 3.4)));
      canvas.drawCircle(c, r, Paint()..color = const Color(0xFFFFF7DC));
    }
    if (has('moon')) {
      final c = Offset(w * (0.2 + rnd.nextDouble() * 0.6), h * 0.13);
      final r = w * 0.055;
      canvas.drawCircle(c, r * 2.6, Paint()..color = Colors.white.withValues(alpha: 0.08));
      canvas.drawCircle(c, r, Paint()..color = const Color(0xFFFBF3D6));
      canvas.drawCircle(c + Offset(r * 0.45, -r * 0.25), r * 0.88, Paint()..color = s.colors.first);
    }
    if (has('clouds')) {
      final paint = Paint()..color = Colors.white.withValues(alpha: dark ? 0.16 : 0.62);
      for (var i = 0; i < 4; i++) {
        final c = Offset(rnd.nextDouble() * w, h * (0.06 + rnd.nextDouble() * 0.2));
        final r = w * (0.07 + rnd.nextDouble() * 0.05);
        for (final o in const [Offset(-1.1, 0.25), Offset(0, 0), Offset(1.1, 0.2), Offset(0.5, -0.45), Offset(-0.4, -0.3)]) {
          canvas.drawOval(Rect.fromCenter(center: c + o * r, width: r * 1.9, height: r * 1.2), paint);
        }
      }
    }

    // 바다는 땅 뒤에
    if (has('sea')) {
      final top = horizon - (land ? h * 0.07 : 0);
      final deep = Color.lerp(low, dark ? const Color(0xFF14233F) : const Color(0xFF3F7FB0), dark ? 0.86 : 0.55)!;
      canvas.drawRect(
          Rect.fromLTRB(0, top, w, h),
          Paint()
            ..shader = LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color.lerp(low, deep, dark ? 0.66 : 0.45)!, deep])
                .createShader(Rect.fromLTRB(0, top, w, h)));
      final glint = Paint()
        ..color = Colors.white.withValues(alpha: dark ? 0.22 : 0.42)
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 26; i++) {
        final y = top + 4 + rnd.nextDouble() * (h - top - 6);
        final near = (y - top) / (h - top);
        final x = has('sun') ? sunX + (rnd.nextDouble() - 0.5) * w * (0.18 + near * 0.5) : rnd.nextDouble() * w;
        final l = 5 + near * 16 * rnd.nextDouble();
        canvas.drawLine(Offset(x - l, y), Offset(x + l, y), glint);
      }
    }

    Path ridge(double base, double rise, int peaks, bool sharp) {
      final p = Path()..moveTo(0, h);
      final step = w / peaks;
      var y = base - rise * (0.3 + rnd.nextDouble() * 0.5);
      p.lineTo(0, y);
      for (var i = 0; i < peaks; i++) {
        final x1 = step * (i + 0.5), x2 = step * (i + 1);
        final top = base - rise * (0.55 + rnd.nextDouble() * 0.45);
        final next = base - rise * (0.15 + rnd.nextDouble() * 0.4);
        if (sharp) {
          p.lineTo(x1, top);
          p.lineTo(x2, next);
        } else {
          p.quadraticBezierTo(x1, top - rise * 0.2, x2, next);
        }
        y = next;
      }
      return p
        ..lineTo(w, h)
        ..close();
    }

    if (has('mountains')) {
      canvas.drawPath(ridge(horizon + h * 0.02, h * 0.20, 3, true), Paint()..color = Color.lerp(low, shade, 0.42)!);
      canvas.drawPath(ridge(horizon + h * 0.07, h * 0.13, 4, true), Paint()..color = Color.lerp(low, shade, 0.68)!);
    }
    final ground = has('hills') || has('trees') || has('cross') || has('flowers');
    final hillTop = h * 0.88;
    if (ground) {
      final green = s.skyName == '풀빛' || s.skyName == '봄빛' || s.skyName == '맑은 하늘';
      final c = green ? const Color(0xFF6F9A63) : Color.lerp(low, shade, 0.84)!;
      // 가운데가 봉긋한 언덕 하나 (십자가가 설 자리)
      final p = Path()
        ..moveTo(0, h)
        ..lineTo(0, hillTop + h * 0.03)
        ..quadraticBezierTo(w * 0.35, hillTop - h * 0.02, w * 0.68, hillTop - h * 0.05)
        ..quadraticBezierTo(w * 0.86, hillTop - h * 0.05, w, hillTop + h * 0.01)
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(p, Paint()..color = c);
      if (has('trees')) {
        final tree = Paint()..color = Color.lerp(c, const Color(0xFF0D1F18), 0.45)!;
        for (var i = 0; i < 13; i++) {
          final x = w * (i + rnd.nextDouble() * 0.7) / 13;
          if (has('cross') && (x - w * 0.70).abs() < w * 0.07) continue;
          final th = h * (0.05 + rnd.nextDouble() * 0.06), base = hillTop + h * 0.02;
          canvas.drawPath(
              Path()
                ..moveTo(x, base - th)
                ..lineTo(x - th * 0.32, base)
                ..lineTo(x + th * 0.32, base)
                ..close(),
              tree);
        }
      }
      if (has('cross')) {
        final paint = Paint()
          ..color = dark ? const Color(0xFF05080F) : const Color(0xFF3A2A1C)
          ..strokeWidth = w * 0.012
          ..strokeCap = StrokeCap.square;
        final x = w * 0.70, foot = hillTop - h * 0.045, ch = h * 0.115;
        canvas.drawLine(Offset(x, foot), Offset(x, foot - ch), paint);
        canvas.drawLine(Offset(x - ch * 0.3, foot - ch * 0.68), Offset(x + ch * 0.3, foot - ch * 0.68), paint);
      }
      if (has('flowers')) {
        const petals = [Color(0xFFFFF6F0), Color(0xFFF8B7C8), Color(0xFFFFE08A), Color(0xFFD9C2F0)];
        for (var i = 0; i < 46; i++) {
          final p = Offset(rnd.nextDouble() * w, hillTop + h * 0.02 + rnd.nextDouble() * (h - hillTop - h * 0.02));
          canvas.drawCircle(p, 1.4 + rnd.nextDouble() * 1.6, Paint()..color = petals[i % 4].withValues(alpha: 0.9));
        }
      }
    }
    if (has('snow')) {
      for (var i = 0; i < 80; i++) {
        final p = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h);
        canvas.drawCircle(p, 0.9 + rnd.nextDouble() * 1.8, Paint()..color = Colors.white.withValues(alpha: 0.55 + rnd.nextDouble() * 0.4));
      }
    }
  }

  @override
  bool shouldRepaint(CardScenePainter old) => old.scene.words != scene.words || old.scene.variant != scene.variant;
}
