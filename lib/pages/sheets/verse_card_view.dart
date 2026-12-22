// lib/pages/sheets/verse_card_view.dart
//
// 말씀 카드 한 장을 그린다. 바탕은 코드로 그린 것(저작권 걱정 없음) + 앱의 바다 그림 두 장 + 내 사진 + 말로 만든 바탕(card_scene.dart).
// 내가 적은 글(spec.isOwn)은 구절 표시와 장식 줄 없이 글만 적는다.
// 늘 너비 360짜리로 그린 뒤 FittedBox로 줄이거나 키우므로, 작은 목록에서도 큰 그림에서도 줄바꿈이 같다.

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../l10n/app_strings.dart';
import '../../services/verse_card_service.dart';
import 'card_scene.dart';

class CardBackground {
  final String id, name;
  final List<Color> colors; // 위 → 아래
  final Color ink; // 글자색
  final String? asset;
  final bool stars, frame, fiber;
  const CardBackground(this.id, this.name, this.colors, this.ink,
      {this.asset, this.stars = false, this.frame = false, this.fiber = false});
}

const kCardBackgrounds = <CardBackground>[
  CardBackground('paper', '종이', [Color(0xFFFAF4E4), Color(0xFFF1E7CF)], Color(0xFF2A2520), fiber: true),
  CardBackground('dawn', '새벽', [Color(0xFFFFE3C4), Color(0xFFF6C9C0), Color(0xFFA9C4E4)], Color(0xFF2B2A3A)),
  CardBackground('sea', '바다', [Color(0xFFDCEBF5), Color(0xFF9CC3DE)], Color(0xFF14324A),
      asset: 'assets/images/splash_light.png'),
  CardBackground('sky', '하늘', [Color(0xFFCFE6F7), Color(0xFFF7FBFE)], Color(0xFF17344D)),
  CardBackground('sunset', '노을', [Color(0xFF3B2A5C), Color(0xFFB5506B), Color(0xFFF2A65A)], Color(0xFFFFF6E8)),
  CardBackground('forest', '숲', [Color(0xFF2F5A47), Color(0xFF16332B)], Color(0xFFF1EBD8)),
  CardBackground('night', '밤하늘', [Color(0xFF0B1626), Color(0xFF1B3350)], Color(0xFFF0E2B4), stars: true),
  CardBackground('nightsea', '밤바다', [Color(0xFF0D1B2A), Color(0xFF1B2D3F)], Color(0xFFF2E6C0),
      asset: 'assets/images/splash_dark.png'),
  CardBackground('leather', '가죽', [Color(0xFF1B3B57), Color(0xFF122A40)], Color(0xFFE6CF8F), frame: true),
  CardBackground('ink', '먹', [Color(0xFF2B2B2E), Color(0xFF17171A)], Color(0xFFF2EEE6)),
];

const kPhotoBackground =
    CardBackground('photo', '내 사진', [Color(0xFF3A3A3A), Color(0xFF1E1E1E)], Color(0xFFFFFFFF));

CardBackground cardBackground(String id) {
  final scene = CardScene.fromId(id); // 말로 만든 바탕
  if (scene != null) return CardBackground(id, '만든 바탕', scene.colors, scene.ink);
  return _fixedBackground(id);
}

CardBackground _fixedBackground(String id) => id == 'photo'
    ? kPhotoBackground
    : kCardBackgrounds.firstWhere((b) => b.id == id, orElse: () => kCardBackgrounds.first);

class VerseCardView extends StatelessWidget {
  final VerseCardSpec spec;
  final Uint8List? photo; // spec.bg == 'photo'일 때
  const VerseCardView({super.key, required this.spec, this.photo});

  static const double w = 360;

  @override
  Widget build(BuildContext context) {
    final bg = cardBackground(spec.bg);
    final h = spec.tall ? w * 16 / 9 : w;
    final scene = CardScene.fromId(spec.bg);
    final hasImage = bg.asset != null || (spec.bg == 'photo' && photo != null);
    final lightInk = bg.ink.computeLuminance() > 0.5;
    final ref = spec.isOwn ? '' : '${BibleBookNames.get(spec.book, AppLocale.current)} ${spec.chapter}:${spec.verses}';
    // 긴 말씀일수록 조금 작게
    final n = spec.text.length;
    final base = (n < 40 ? 25.0 : n < 80 ? 22.0 : n < 130 ? 19.5 : 17.0) * (spec.tall ? 1.08 : 1) * spec.scale;
    final shadow = hasImage || scene != null
        ? [Shadow(color: (lightInk ? Colors.black : Colors.white).withValues(alpha: 0.45), blurRadius: 8)]
        : null;

    return AspectRatio(
      aspectRatio: w / h,
      child: FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: w, height: h,
          child: Stack(fit: StackFit.expand, children: [
            DecoratedBox(
              decoration: BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: bg.colors)),
            ),
            if (spec.bg == 'photo' && photo != null)
              Image.memory(photo!, fit: BoxFit.cover, gaplessPlayback: true)
            else if (bg.asset != null)
              // 바다 그림은 위쪽(하늘과 배)만 쓴다 — 아래쪽에는 로고가 있다
              Image.asset(bg.asset!, fit: BoxFit.cover, alignment: const Alignment(0, -0.55),
                  errorBuilder: (_, _, _) => const SizedBox.shrink()),
            if (hasImage)
              // 글씨가 읽히도록 사진 위에 옅은 막
              ColoredBox(color: (lightInk ? Colors.black : Colors.white).withValues(alpha: spec.bg == 'photo' ? 0.34 : 0.26)),
            if (scene != null) ClipRect(child: CustomPaint(painter: CardScenePainter(scene))),
            if (bg.stars || bg.fiber || bg.frame)
              CustomPaint(painter: _CardDecor(bg, spec.created ^ spec.text.length)),
            Padding(
              // 그린 풍경은 아래쪽에 땅·바다가 있으니 글을 조금 위로
              padding: EdgeInsets.fromLTRB(34, spec.tall ? 70 : 34, 34, scene != null ? h * 0.25 : spec.tall ? 70 : 30),
              // 긴 말씀도 카드 밖으로 넘치지 않게, 넘치면 통째로 줄인다
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: w - 68,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (!spec.isOwn) Container(width: 26, height: 1.6, color: bg.ink.withValues(alpha: 0.55)),
                if (!spec.isOwn) const SizedBox(height: 18),
                Text(keepWords(spec.text),
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                        fontFamily: spec.serif ? 'NanumMyeongjo' : null,
                        fontSize: base, height: 1.72, color: bg.ink,
                        fontWeight: spec.serif ? FontWeight.w700 : FontWeight.w500,
                        shadows: shadow)),
                if (!spec.isOwn) const SizedBox(height: 18),
                if (!spec.isOwn)
                Text(ref,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                        fontSize: 13.5, letterSpacing: 0.4, fontWeight: FontWeight.w600,
                        color: bg.ink.withValues(alpha: 0.85), shadows: shadow)),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// 낱말 가운데에서 줄이 바뀌지 않게 글자 사이에 '붙임표'(U+2060)를 넣는다 — 한글은 그냥 두면 아무 데서나 끊긴다
/// 글자 단위(characters)로 나눈다 — 코드 단위로 나누면 이모지가 반으로 쪼개져 깨진다
String keepWords(String text) => text.split(' ').map((w) {
      final c = w.characters;
      return c.length > 9 ? w : c.join('\u2060');
    }).join(' ');

class _CardDecor extends CustomPainter {
  final CardBackground bg;
  final int seed;
  _CardDecor(this.bg, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(7); // 늘 같은 자리에
    if (bg.stars) {
      for (var i = 0; i < 70; i++) {
        final p = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
        canvas.drawCircle(p, 0.5 + rnd.nextDouble() * 1.1,
            Paint()..color = Colors.white.withValues(alpha: 0.25 + rnd.nextDouble() * 0.6));
      }
    }
    if (bg.fiber) {
      final paint = Paint()
        ..color = const Color(0xFF8A7650).withValues(alpha: 0.10)
        ..strokeWidth = 0.6;
      for (var i = 0; i < 90; i++) {
        final p = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
        final a = rnd.nextDouble() * math.pi;
        final l = 4 + rnd.nextDouble() * 9;
        canvas.drawLine(p, p + Offset(math.cos(a) * l, math.sin(a) * l), paint);
      }
    }
    if (bg.frame) {
      final gold = Paint()
        ..color = const Color(0xFFD9B95E).withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(14, 14, size.width - 28, size.height - 28), const Radius.circular(6)), gold);
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(19, 19, size.width - 38, size.height - 38), const Radius.circular(3)),
          gold..strokeWidth = 0.5);
    }
  }

  @override
  bool shouldRepaint(_CardDecor old) => old.bg.id != bg.id;
}
