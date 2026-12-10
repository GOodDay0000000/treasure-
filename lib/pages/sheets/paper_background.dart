import 'dart:math';
import 'package:flutter/material.dart';

/// 성경 종이: 흰 바탕에 아주 옅은 섬유 결 + 오른쪽 가장자리 금박.
/// 무늬는 고정된 씨앗으로 한 번만 그려 RepaintBoundary로 묶는다.
class PaperBackground extends StatelessWidget {
  final bool isDark;
  final Widget child;
  const PaperBackground({super.key, required this.isDark, required this.child});

  static const lightPaper = Color(0xFFFFFFFF);
  static const darkPaper = Color(0xFF1A2535);

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: CustomPaint(painter: _PaperPainter(isDark)),
        ),
      ),
      child,
    ]);
  }
}

class _PaperPainter extends CustomPainter {
  final bool isDark;
  _PaperPainter(this.isDark);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size,
        Paint()..color = isDark ? PaperBackground.darkPaper : PaperBackground.lightPaper);

    // 종이 섬유: 짧고 옅은 결
    final rnd = Random(7);
    final fiber = Paint()
      ..strokeWidth = 0.6
      ..strokeCap = StrokeCap.round;
    final count = (size.width * size.height / 900).round();
    for (var i = 0; i < count; i++) {
      final x = rnd.nextDouble() * size.width;
      final y = rnd.nextDouble() * size.height;
      final len = 2 + rnd.nextDouble() * 5;
      final a = rnd.nextDouble() * pi;
      fiber.color = (isDark ? Colors.white : const Color(0xFF8A7A5C))
          .withValues(alpha: isDark ? 0.018 : 0.035 + rnd.nextDouble() * 0.03);
      canvas.drawLine(Offset(x, y), Offset(x + cos(a) * len, y + sin(a) * len), fiber);
    }

    // 오른쪽 가장자리 금박 (책 배 쪽)
    const gold = Color(0xFFC9A84C);
    final edge = Rect.fromLTWH(size.width - 4, 0, 4, size.height);
    canvas.drawRect(
      edge,
      Paint()
        ..shader = LinearGradient(
          colors: [
            gold.withValues(alpha: 0),
            gold.withValues(alpha: isDark ? 0.35 : 0.5),
          ],
        ).createShader(edge),
    );
  }

  @override
  bool shouldRepaint(_PaperPainter old) => old.isDark != isDark;
}
