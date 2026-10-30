// lib/widgets/main_map_overlay.dart
//
// 메인 지도 오버레이 v2 — 이미지 일러스트 기반으로 단순화.
// - 영역 채움 색 사각형 / 큰 아이콘 ❌ (이미 이미지에 있음)
// - 시대 강조 모드: 관련 없는 영역만 어두운 반투명 마스크
// - 영역 탭 직후: 그 영역에 골드 펄스 윤곽선 (260ms)

import 'package:flutter/material.dart';
import '../data/map/eras.dart';
import '../data/map/main_map_regions.dart';

class MainMapOverlay extends StatefulWidget {
  final bool isDark;
  final BiblicalEra? highlightedEra;
  final String? selectedRegionId;
  final ValueChanged<MainMapRegion>? onRegionTap;
  /// 지역이 없는 빈 영역 탭 시 호출.
  /// InteractiveViewer 내부에서 GestureArena를 이 overlay가 독점하기 때문에
  /// 외부 Stack의 GestureDetector는 빈 탭을 못 받음 → 콜백으로 명시 위임.
  final VoidCallback? onEmptyTap;

  const MainMapOverlay({
    super.key,
    required this.isDark,
    this.highlightedEra,
    this.selectedRegionId,
    this.onRegionTap,
    this.onEmptyTap,
  });

  @override
  State<MainMapOverlay> createState() => _MainMapOverlayState();
}

class _MainMapOverlayState extends State<MainMapOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void didUpdateWidget(MainMapOverlay old) {
    super.didUpdateWidget(old);
    // selectedRegionId가 새로 들어오면 펄스 시작
    if (widget.selectedRegionId != null &&
        widget.selectedRegionId != old.selectedRegionId) {
      _pulseCtrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapUp: (details) {
            final pos = details.localPosition;
            final norm = Offset(pos.dx / size.width, pos.dy / size.height);
            // 작은 영역 우선 매칭 (겹침 대비)
            for (final r in MainMapRegion.all.reversed) {
              if (r.bounds.contains(norm)) {
                widget.onRegionTap?.call(r);
                return;
              }
            }
            // 매칭 실패 = 빈 영역 탭 → 상위로 위임
            widget.onEmptyTap?.call();
          },
          child: AnimatedBuilder(
            animation: _pulseCtrl,
            builder: (_, __) => CustomPaint(
              size: size,
              painter: _MainMapPainter(
                isDark: widget.isDark,
                selectedRegionId: widget.selectedRegionId,
                pulseValue: _pulseCtrl.value,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MainMapPainter extends CustomPainter {
  final bool isDark;
  final String? selectedRegionId;
  final double pulseValue;

  _MainMapPainter({
    required this.isDark,
    required this.selectedRegionId,
    required this.pulseValue,
  });

  Rect _rectOf(MainMapRegion r, Size size) => Rect.fromLTRB(
        r.bounds.left * size.width,
        r.bounds.top * size.height,
        r.bounds.right * size.width,
        r.bounds.bottom * size.height,
      );

  @override
  void paint(Canvas canvas, Size size) {
    // 시대 강조는 이제 영역 라벨의 텍스트 스타일로만 표현 (treasure_map_page).
    // 지도 위 오버레이 사각형은 일러스트와 어울리지 않아 완전 제거.

    // ── 2) 선택 펄스: 해당 영역에 골드 윤곽선 (확장 + 페이드아웃) ──
    if (selectedRegionId != null && pulseValue > 0.0 && pulseValue < 1.0) {
      final r = MainMapRegion.byId(selectedRegionId!);
      if (r != null) {
        const gold = Color(0xFFC9A84C);
        final rect = _rectOf(r, size);
        // 펄스가 진행될수록 확장 + 투명해짐
        final expand = 2.0 + pulseValue * 10.0;
        final inflated = rect.inflate(expand);
        final alpha = (1.0 - pulseValue).clamp(0.0, 1.0);
        // 외부 글로우
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              inflated, Radius.circular(14 + expand)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.0
            ..color = gold.withOpacity(alpha * 0.85),
        );
        // 내부 강한 윤곽선 (초기 프레임 강조)
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(14)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..color = gold.withOpacity(alpha),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MainMapPainter old) =>
      old.isDark != isDark ||
      old.selectedRegionId != selectedRegionId ||
      (old.pulseValue - pulseValue).abs() > 0.01;
}
