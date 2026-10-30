// lib/widgets/region/cartouche_pulse.dart
//
// 미방문 카르투쉬 주변에 부드러운 골드 글로우 펄스.
// - 1.5초 주기, reverse 반복.
// - IgnorePointer로 감싸 아래 GestureDetector의 탭 이벤트를 가로채지 않음.
// - 방문한 카르투쉬는 펄스 제거 (isVisited == true → SizedBox.shrink).

import 'package:flutter/material.dart';

class CartouchePulse extends StatefulWidget {
  /// 카르투쉬 탭 영역 (0~1 정규화).
  final Rect tapAreaNormalized;

  /// Stack(부모) 실제 크기. normalized → pixel 변환용.
  final Size containerSize;

  /// 방문한 카르투쉬면 펄스 표시 안 함.
  final bool isVisited;

  const CartouchePulse({
    super.key,
    required this.tapAreaNormalized,
    required this.containerSize,
    required this.isVisited,
  });

  @override
  State<CartouchePulse> createState() => _CartouchePulseState();
}

class _CartouchePulseState extends State<CartouchePulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isVisited) return const SizedBox.shrink();

    final rect = Rect.fromLTWH(
      widget.tapAreaNormalized.left * widget.containerSize.width,
      widget.tapAreaNormalized.top * widget.containerSize.height,
      widget.tapAreaNormalized.width * widget.containerSize.width,
      widget.tapAreaNormalized.height * widget.containerSize.height,
    );

    return Positioned.fromRect(
      rect: rect,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) {
            final glow = _ctrl.value * 0.35; // 0.0 ~ 0.35
            return Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFC9A84C).withOpacity(glow),
                    blurRadius: 24,
                    spreadRadius: 4,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
