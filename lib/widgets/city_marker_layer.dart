// lib/widgets/city_marker_layer.dart
//
// 도시 마커 레이어 — importance에 따라 크기/스타일 차등,
// 현재 시대의 relevantEras에 포함된 도시만 밝게, 그 외는 흐리게.
// 라벨은 StableLabelLayer가 별도 처리 (스케일 독립 고정 크기).

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/map/canaan/canaan_cities.dart';
import '../data/map/canaan/canaan_eras.dart';

class CityMarkerLayer extends StatelessWidget {
  final CanaanEra era;
  final bool isDark;
  final ValueChanged<CanaanCity>? onCityTap;
  /// 빈 영역 탭(도시 반경 밖) 시 호출.
  /// GestureArena에서 이 overlay가 innermost로 항상 승리하므로
  /// 외부 Stack의 GestureDetector가 못 받음 → 콜백으로 위임.
  final VoidCallback? onEmptyTap;

  const CityMarkerLayer({
    super.key,
    required this.era,
    required this.isDark,
    this.onCityTap,
    this.onEmptyTap,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapUp: (details) {
            final p = details.localPosition;
            final norm =
                Offset(p.dx / size.width, p.dy / size.height);
            // 현재 시대에 속한 도시만 탭 가능. 반경 0.035 이내 가장 가까움.
            CanaanCity? closest;
            double best = double.infinity;
            for (final c in CanaanCity.all) {
              if (!c.relevantEras.contains(era)) continue;
              final dx = c.position.dx - norm.dx;
              final dy = c.position.dy - norm.dy;
              final d = math.sqrt(dx * dx + dy * dy);
              if (d < best && d < 0.035) {
                best = d;
                closest = c;
              }
            }
            if (closest != null) {
              onCityTap?.call(closest);
            } else {
              onEmptyTap?.call();
            }
          },
          child: CustomPaint(
            size: size,
            painter: _CityPainter(era: era, isDark: isDark),
          ),
        );
      },
    );
  }
}

class _CityPainter extends CustomPainter {
  final CanaanEra era;
  final bool isDark;
  _CityPainter({required this.era, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    const gold = Color(0xFFC9A84C);
    const dark = Color(0xFF2C3E50);
    for (final c in CanaanCity.all) {
      final active = c.relevantEras.contains(era);
      // 비active는 alpha 0.5 + 크기 +1px (양피지 배경에서 체감 가시성 확보)
      final alpha = active ? 1.0 : 0.5;
      final sizeBump = active ? 0.0 : 1.0;
      final pos = Offset(c.position.dx * size.width, c.position.dy * size.height);
      switch (c.importance) {
        case CityImportance.capital:
          // 골드 별 (큰) — 다각형 근사 8포인트 별
          _drawStar(canvas, pos, 9.0 + sizeBump, gold.withOpacity(alpha),
              strokeColor: Colors.white.withOpacity(0.9 * alpha));
          break;
        case CityImportance.major:
          final r = 6.0 + sizeBump;
          canvas.drawCircle(pos, r, Paint()..color = gold.withOpacity(alpha));
          canvas.drawCircle(
              pos,
              r,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.2
                ..color = Colors.white.withOpacity(0.9 * alpha));
          break;
        case CityImportance.medium:
          final r = 4.0 + sizeBump;
          canvas.drawCircle(pos, r, Paint()..color = dark.withOpacity(alpha));
          canvas.drawCircle(
              pos,
              r,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 0.9
                ..color = Colors.white.withOpacity(0.85 * alpha));
          break;
        case CityImportance.minor:
          canvas.drawCircle(
              pos, 3.0 + sizeBump, Paint()..color = dark.withOpacity(alpha));
          break;
      }
    }
  }

  void _drawStar(Canvas canvas, Offset center, double radius, Color color,
      {Color? strokeColor}) {
    final path = Path();
    const points = 5;
    for (int i = 0; i < points * 2; i++) {
      final r = i.isEven ? radius : radius * 0.45;
      final angle = -math.pi / 2 + i * math.pi / points;
      final p = Offset(
        center.dx + r * math.cos(angle),
        center.dy + r * math.sin(angle),
      );
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
    if (strokeColor != null) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = strokeColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CityPainter old) =>
      old.era != era || old.isDark != isDark;
}
