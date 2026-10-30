// lib/widgets/era_overlay_layer.dart
//
// 시대별 지도 오버레이 — LOD + 탭 감지.
// 줌 scale에 따라 디테일 레벨이 바뀌고 라벨이 부드럽게 페이드.
//
// LOD 단계:
//   scale < 1.8           : 통합 영역 1개 + '12지파의 땅' 라벨
//   scale 1.8 ~ 3.5       : 개별 지파 영역 + 지파명
//   scale 3.5 ~ 6.0       : + 주요 도시 점/이름
//   scale > 6.0           : 동일 (차후 마을/유적 확장 자리)

import 'package:flutter/material.dart';
import '../data/map/era_overlay_data.dart';

class EraOverlayLayer extends StatelessWidget {
  final EraOverlay? overlay;
  final bool isDark;
  final double currentScale;
  final ValueChanged<TerritoryRegion>? onTerritoryTap;

  const EraOverlayLayer({
    super.key,
    required this.overlay,
    required this.isDark,
    this.currentScale = 1.0,
    this.onTerritoryTap,
  });

  @override
  Widget build(BuildContext context) {
    if (overlay == null ||
        (overlay!.territories.isEmpty &&
            overlay!.places.isEmpty &&
            overlay!.borders.isEmpty)) {
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (_, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapUp: (details) {
            if (onTerritoryTap == null) return;
            // LOD 0에서는 통합 영역이라 개별 탭 비활성 → LOD 1+ 에서만
            if (currentScale < 1.8) return;
            final pos = details.localPosition;
            final norm = Offset(pos.dx / size.width, pos.dy / size.height);
            for (final t in overlay!.territories) {
              if (_pointInPolygon(norm, t.polygon)) {
                onTerritoryTap!(t);
                return;
              }
            }
          },
          child: CustomPaint(
            size: size,
            painter: _EraPainter(
              overlay: overlay!,
              isDark: isDark,
              scale: currentScale,
            ),
          ),
        );
      },
    );
  }

  static bool _pointInPolygon(Offset p, List<Offset> poly) {
    bool inside = false;
    final n = poly.length;
    for (int i = 0, j = n - 1; i < n; j = i++) {
      final xi = poly[i].dx, yi = poly[i].dy;
      final xj = poly[j].dx, yj = poly[j].dy;
      final denom = (yj - yi);
      if (denom == 0) continue;
      if (((yi > p.dy) != (yj > p.dy)) &&
          (p.dx < (xj - xi) * (p.dy - yi) / denom + xi)) {
        inside = !inside;
      }
    }
    return inside;
  }
}

// ── LOD 알파 계산 (공용) ────────────────────────────────────
// StableLabelLayer도 같은 공식 사용하도록 외부화
double eraUnifiedAlpha(double scale) =>
    (1.0 - ((scale - 1.5) / 0.3).clamp(0.0, 1.0));
double eraTribeAlpha(double scale) =>
    ((scale - 1.5) / 0.3).clamp(0.0, 1.0);
double eraCityAlpha(double scale) =>
    ((scale - 3.2) / 0.4).clamp(0.0, 1.0);

class _EraPainter extends CustomPainter {
  final EraOverlay overlay;
  final bool isDark;
  final double scale;

  _EraPainter({
    required this.overlay,
    required this.isDark,
    required this.scale,
  });

  // LOD 투명도 (부드러운 페이드)
  double get _unifiedAlpha => eraUnifiedAlpha(scale);
  double get _tribeAlpha => eraTribeAlpha(scale);
  double get _cityAlpha => eraCityAlpha(scale);

  @override
  void paint(Canvas canvas, Size size) {
    final unified = _unifiedAlpha;
    final tribe = _tribeAlpha;
    final city = _cityAlpha;

    // ── LOD 0: 통합 영역 (색칠만, 라벨은 StableLabelLayer) ──
    if (unified > 0.01 && overlay.territories.isNotEmpty) {
      final boundsN = _unifiedBounds();
      final rect = Rect.fromLTRB(
        boundsN.left * size.width,
        boundsN.top * size.height,
        boundsN.right * size.width,
        boundsN.bottom * size.height,
      );
      const gold = Color(0xFFC9A84C);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(8)),
        Paint()
          ..style = PaintingStyle.fill
          ..color = gold
              .withOpacity((isDark ? 0.30 : 0.35) * unified),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(8)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = gold.withOpacity(0.7 * unified),
      );
    }

    // ── LOD 1+: 개별 지파 영토 (다각형 색칠) ─────
    if (tribe > 0.01) {
      final fillBase = isDark ? 0.32 : 0.42;
      final strokeBase = isDark ? 0.60 : 0.70;

      for (final t in overlay.territories) {
        if (t.polygon.length < 3) continue;
        final path = Path();
        final first = _toPixel(t.polygon.first, size);
        path.moveTo(first.dx, first.dy);
        for (final p in t.polygon.skip(1)) {
          final px = _toPixel(p, size);
          path.lineTo(px.dx, px.dy);
        }
        path.close();

        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.fill
            ..color = t.fillColor.withOpacity(fillBase * tribe),
        );
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0
            ..color = t.fillColor.withOpacity(strokeBase * tribe),
        );
      }
    }

    // ── 국경선 ─────────────────────────────────
    if (tribe > 0.01) {
      for (final b in overlay.borders) {
        if (b.path.length < 2) continue;
        final path = Path();
        final first = _toPixel(b.path.first, size);
        path.moveTo(first.dx, first.dy);
        for (final p in b.path.skip(1)) {
          final px = _toPixel(p, size);
          path.lineTo(px.dx, px.dy);
        }
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = b.color.withOpacity(tribe)
            ..strokeWidth = b.strokeWidth,
        );
      }
    }

    // ── LOD 2+: 도시 점만 (이름 라벨은 StableLabelLayer) ──
    if (city > 0.01) {
      for (final p in overlay.places) {
        final px = _toPixel(p.position, size);
        final isCapital = p.type == PlaceType.capital;
        final dotColor = (isCapital
                ? const Color(0xFFE74C3C)
                : const Color(0xFF2C3E50))
            .withOpacity(city);
        canvas.drawCircle(
          px,
          isCapital ? 3.8 : 2.6,
          Paint()..color = dotColor,
        );
        canvas.drawCircle(
          px,
          isCapital ? 3.8 : 2.6,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8
            ..color = Colors.white.withOpacity(0.9 * city),
        );
      }
    }
  }

  Rect _unifiedBounds() {
    // 전체 영토를 둘러싸는 정규화 bounding box
    double minX = double.infinity, minY = double.infinity;
    double maxX = -double.infinity, maxY = -double.infinity;
    for (final t in overlay.territories) {
      for (final p in t.polygon) {
        if (p.dx < minX) minX = p.dx;
        if (p.dx > maxX) maxX = p.dx;
        if (p.dy < minY) minY = p.dy;
        if (p.dy > maxY) maxY = p.dy;
      }
    }
    if (minX == double.infinity) return const Rect.fromLTRB(0, 0, 1, 1);
    // 살짝 패딩
    return Rect.fromLTRB(
      (minX - 0.005).clamp(0.0, 1.0),
      (minY - 0.005).clamp(0.0, 1.0),
      (maxX + 0.005).clamp(0.0, 1.0),
      (maxY + 0.005).clamp(0.0, 1.0),
    );
  }

  Offset _toPixel(Offset relative, Size size) =>
      Offset(relative.dx * size.width, relative.dy * size.height);

  @override
  bool shouldRepaint(covariant _EraPainter old) =>
      old.overlay != overlay ||
      old.isDark != isDark ||
      (old.scale - scale).abs() > 0.02;
}
