// lib/widgets/canaan_placeholder_map.dart
//
// 이미지 받기 전 임시 베이스맵.
// 양피지 배경 + 해안선/요단강/갈릴리호수/사해/산맥을 CustomPaint로.
// 이미지 받으면 CanaanDetailPage에서 이 위젯을 Image.asset으로 교체만 하면 됨.

import 'package:flutter/material.dart';

class CanaanPlaceholderMap extends StatelessWidget {
  final Brightness brightness;
  final bool showHint;

  const CanaanPlaceholderMap({
    super.key,
    required this.brightness,
    this.showHint = true,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (_, c) {
          final size = Size(c.maxWidth, c.maxHeight);
          return Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                size: size,
                painter: _PlaceholderPainter(brightness: brightness),
              ),
              if (showHint)
                Positioned(
                  top: 8,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.35),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'PLACEHOLDER · 양피지 이미지 대기 중',
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.white70,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PlaceholderPainter extends CustomPainter {
  final Brightness brightness;
  _PlaceholderPainter({required this.brightness});

  bool get _dark => brightness == Brightness.dark;

  Color get _base =>
      _dark ? const Color(0xFF2A1F15) : const Color(0xFFE8D5B7);
  Color get _edge =>
      _dark ? const Color(0xFF1A0F08) : const Color(0xFF8B6F47);
  Color get _sea =>
      _dark ? const Color(0xFF1F3A4D) : const Color(0xFF5B8FA8);
  Color get _river =>
      _dark ? const Color(0xFF2E5A7A) : const Color(0xFF7DA8C4);
  Color get _deadSea =>
      _dark ? const Color(0xFF2E4050) : const Color(0xFF8CA0B0);
  Color get _mountain =>
      _dark ? const Color(0xFF8B6F47) : const Color(0xFF6B4423);
  Color get _ink =>
      _dark ? const Color(0xFFC9A84C) : const Color(0xFF5C3D1F);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 양피지 베이스
    canvas.drawRect(rect, Paint()..color = _base);
    // 약간의 vignette
    final radial = RadialGradient(
      center: Alignment.center,
      radius: 0.95,
      colors: [Colors.transparent, _edge.withOpacity(_dark ? 0.35 : 0.22)],
      stops: const [0.7, 1.0],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = radial);

    // 지중해 (좌측 ~40%)
    final med = Path()
      ..moveTo(0, 0)
      ..lineTo(0, size.height)
      ..lineTo(size.width * 0.28, size.height * 0.96)
      ..lineTo(size.width * 0.32, size.height * 0.82)
      ..lineTo(size.width * 0.34, size.height * 0.60)
      ..lineTo(size.width * 0.36, size.height * 0.40)
      ..lineTo(size.width * 0.38, size.height * 0.22)
      ..lineTo(size.width * 0.40, 0)
      ..close();
    canvas.drawPath(med, Paint()..color = _sea.withOpacity(0.70));
    canvas.drawPath(
        med,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = _edge.withOpacity(0.45));

    // 갈릴리 호수 (상단 중앙 타원)
    final galilee = Rect.fromCenter(
      center: Offset(size.width * 0.60, size.height * 0.32),
      width: size.width * 0.08,
      height: size.height * 0.07,
    );
    canvas.drawOval(galilee, Paint()..color = _sea.withOpacity(0.80));
    canvas.drawOval(
        galilee,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = _edge.withOpacity(0.55));

    // 사해 (하단 중앙 세로 타원)
    final deadSea = Rect.fromCenter(
      center: Offset(size.width * 0.62, size.height * 0.78),
      width: size.width * 0.06,
      height: size.height * 0.14,
    );
    canvas.drawOval(deadSea, Paint()..color = _deadSea.withOpacity(0.85));
    canvas.drawOval(
        deadSea,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = _edge.withOpacity(0.55));

    // 요단강 (갈릴리 → 사해)
    final jordan = Path()
      ..moveTo(size.width * 0.60, size.height * 0.36)
      ..quadraticBezierTo(size.width * 0.58, size.height * 0.48,
          size.width * 0.60, size.height * 0.60)
      ..quadraticBezierTo(size.width * 0.63, size.height * 0.68,
          size.width * 0.62, size.height * 0.72);
    canvas.drawPath(
        jordan,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..color = _river.withOpacity(0.85));

    // 산맥 (요단 동편 + 유다 산지)
    final mountains = [
      // 요단 동편
      [0.75, 0.45], [0.78, 0.48], [0.80, 0.55], [0.82, 0.62], [0.79, 0.70],
      // 유다 산지
      [0.48, 0.78], [0.52, 0.82], [0.50, 0.86],
    ];
    final mPaint = Paint()..color = _mountain.withOpacity(0.7);
    final mEdge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = _edge.withOpacity(0.55);
    for (final m in mountains) {
      final cx = m[0] * size.width;
      final cy = m[1] * size.height;
      const h = 8.0;
      const w = 11.0;
      final path = Path()
        ..moveTo(cx - w / 2, cy)
        ..lineTo(cx, cy - h)
        ..lineTo(cx + w / 2, cy)
        ..close();
      canvas.drawPath(path, mPaint);
      canvas.drawPath(path, mEdge);
    }

    // "CANAAN" 라벨 (중앙 상단 은은하게)
    final labelTp = TextPainter(
      text: TextSpan(
        text: 'CANAAN',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          letterSpacing: 3.0,
          color: _ink.withOpacity(0.3),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    labelTp.paint(
        canvas,
        Offset(size.width / 2 - labelTp.width / 2,
            size.height * 0.05));
  }

  @override
  bool shouldRepaint(covariant _PlaceholderPainter old) =>
      old.brightness != brightness;
}
