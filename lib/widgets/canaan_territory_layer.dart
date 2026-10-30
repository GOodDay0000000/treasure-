// lib/widgets/canaan_territory_layer.dart
//
// 현재 시대의 영토만 반투명 polygon으로 그리는 CustomPaint 레이어.
// 라벨은 StableLabelLayer가 별도로 처리.

import 'package:flutter/material.dart';
import '../data/map/canaan/canaan_eras.dart';
import '../data/map/canaan/canaan_territories.dart';

class CanaanTerritoryLayer extends StatelessWidget {
  final CanaanEra era;
  final bool isDark;

  const CanaanTerritoryLayer({
    super.key,
    required this.era,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (_, c) => CustomPaint(
          size: Size(c.maxWidth, c.maxHeight),
          painter: _TerritoryPainter(era: era, isDark: isDark),
        ),
      ),
    );
  }
}

class _TerritoryPainter extends CustomPainter {
  final CanaanEra era;
  final bool isDark;
  _TerritoryPainter({required this.era, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final fillA = isDark ? 0.22 : 0.28;
    final strokeA = isDark ? 0.55 : 0.65;
    final territories = TerritoryData.forEra(era);
    for (final t in territories) {
      if (t.polygon.length < 3) continue;
      final path = Path();
      final first = Offset(
          t.polygon.first.dx * size.width, t.polygon.first.dy * size.height);
      path.moveTo(first.dx, first.dy);
      for (final p in t.polygon.skip(1)) {
        path.lineTo(p.dx * size.width, p.dy * size.height);
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.fill
          ..color = t.fillColor.withOpacity(fillA),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = t.fillColor.withOpacity(strokeA),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TerritoryPainter old) =>
      old.era != era || old.isDark != isDark;
}
