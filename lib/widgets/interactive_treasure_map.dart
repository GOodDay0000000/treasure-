// lib/widgets/interactive_treasure_map.dart
//
// Phase 2: 줌/팬 가능한 보물지도 베이스.
// InteractiveViewer + TransformationController로 스케일/이동 추적.
// 외부(GlobalKey)에서 zoomToRect / resetZoom / zoomIn / zoomOut 호출 가능.

import 'package:flutter/material.dart';

class InteractiveTreasureMap extends StatefulWidget {
  final Widget baseMap;
  final Widget Function(Size size)? overlayBuilder; // InteractiveViewer 안 (스케일 O)
  final Widget Function(Size size)? markersBuilder; // InteractiveViewer 안 (스케일 O)
  /// InteractiveViewer **밖**에 그려지는 레이어.
  /// 스케일 영향을 받지 않으므로 라벨 크기를 고정시키는 데 사용.
  /// 콜백은 현재 transform과 viewport size를 받아 Positioned 위젯 스택을 반환.
  final Widget Function(Size size, Matrix4 transform)? stableOverlayBuilder;
  final ValueChanged<double>? onScaleChanged;
  final double minScale;
  final double maxScale;

  const InteractiveTreasureMap({
    super.key,
    required this.baseMap,
    this.overlayBuilder,
    this.markersBuilder,
    this.stableOverlayBuilder,
    this.onScaleChanged,
    this.minScale = 1.0,
    this.maxScale = 8.0,
  });

  @override
  State<InteractiveTreasureMap> createState() =>
      InteractiveTreasureMapState();
}

class InteractiveTreasureMapState extends State<InteractiveTreasureMap>
    with SingleTickerProviderStateMixin {
  final TransformationController _controller = TransformationController();
  late final AnimationController _animCtrl;
  Animation<Matrix4>? _matrixAnim;
  Size _viewport = Size.zero;
  double _lastScale = 1.0;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    )..addListener(() {
        if (_matrixAnim != null) {
          _controller.value = _matrixAnim!.value;
        }
      });
    _controller.addListener(_onTransform);
  }

  @override
  void dispose() {
    _controller.removeListener(_onTransform);
    _animCtrl.dispose();
    _controller.dispose();
    super.dispose();
  }

  bool _clamping = false;

  void _onTransform() {
    final s = _controller.value.getMaxScaleOnAxis();
    if ((s - _lastScale).abs() > 0.01) {
      _lastScale = s;
      widget.onScaleChanged?.call(s);
    }
    // 경계 clamp — translation이 지도 바깥으로 빠져나가면 안쪽으로 당김.
    // re-entrancy 방지 가드.
    if (_clamping || _animCtrl.isAnimating) return;
    if (_viewport == Size.zero) return;
    final m = _controller.value;
    final scale = s;
    final scaledW = _viewport.width * scale;
    final scaledH = _viewport.height * scale;
    final t = m.getTranslation();
    final tx = t.x;
    final ty = t.y;
    // translation 허용 범위
    //   좌/상단: 0 이하로 가면 지도 왼쪽/위 공백 노출
    //   우/하단: viewport - scaledSize 이상으로 가면 오른쪽/아래 공백 노출
    final maxX = 0.0;
    final minX = _viewport.width - scaledW;
    final maxY = 0.0;
    final minY = _viewport.height - scaledH;
    final clampedX = tx.clamp(minX, maxX);
    final clampedY = ty.clamp(minY, maxY);
    if ((clampedX - tx).abs() > 0.5 || (clampedY - ty).abs() > 0.5) {
      _clamping = true;
      final fixed = m.clone()..setTranslationRaw(clampedX, clampedY, 0);
      _controller.value = fixed;
      _clamping = false;
    }
  }

  /// 현재 스케일 (외부 조회용).
  double get currentScale => _lastScale;

  /// 현재 viewport 내에서 보이는 정규화 사각형 (미니맵용).
  /// 반환 Rect는 지도 이미지 기준 0~1 좌표.
  Rect get normalizedViewport {
    if (_viewport == Size.zero) return const Rect.fromLTRB(0, 0, 1, 1);
    final inv = Matrix4.inverted(_controller.value);
    final topLeft = MatrixUtils.transformPoint(inv, Offset.zero);
    final bottomRight = MatrixUtils.transformPoint(
        inv, Offset(_viewport.width, _viewport.height));
    return Rect.fromLTRB(
      (topLeft.dx / _viewport.width).clamp(0.0, 1.0),
      (topLeft.dy / _viewport.height).clamp(0.0, 1.0),
      (bottomRight.dx / _viewport.width).clamp(0.0, 1.0),
      (bottomRight.dy / _viewport.height).clamp(0.0, 1.0),
    );
  }

  /// 정규화 사각형(0~1)으로 부드럽게 줌인. 15% 여백.
  void zoomToRect(Rect normalizedRect,
      {Duration duration = const Duration(milliseconds: 400)}) {
    if (_viewport == Size.zero) return;
    if (normalizedRect.width <= 0 || normalizedRect.height <= 0) return;

    final pixelRect = Rect.fromLTRB(
      normalizedRect.left * _viewport.width,
      normalizedRect.top * _viewport.height,
      normalizedRect.right * _viewport.width,
      normalizedRect.bottom * _viewport.height,
    );
    final scaleX = _viewport.width / pixelRect.width;
    final scaleY = _viewport.height / pixelRect.height;
    var scale = scaleX < scaleY ? scaleX : scaleY;
    scale *= 0.85; // 15% 여백
    scale = scale.clamp(widget.minScale, widget.maxScale);

    final center = pixelRect.center;
    final tx = _viewport.width / 2 - center.dx * scale;
    final ty = _viewport.height / 2 - center.dy * scale;
    final target = Matrix4.identity()
      ..translate(tx, ty)
      ..scale(scale);

    _animateTo(target, duration);
  }

  /// 스케일 1.0으로 리셋.
  void resetZoom(
      {Duration duration = const Duration(milliseconds: 400)}) {
    _animateTo(Matrix4.identity(), duration);
  }

  /// 현재 viewport 중심 기준 1.5배 확대.
  void zoomIn() => _stepZoom(1.5);

  /// 현재 viewport 중심 기준 1/1.5배 축소.
  void zoomOut() => _stepZoom(1 / 1.5);

  void _stepZoom(double factor) {
    if (_viewport == Size.zero) return;
    final curScale = _controller.value.getMaxScaleOnAxis();
    final newScale =
        (curScale * factor).clamp(widget.minScale, widget.maxScale);
    if ((newScale - curScale).abs() < 0.01) return;

    // 현재 viewport 중심의 지도 좌표
    final inv = Matrix4.inverted(_controller.value);
    final mapCenter = MatrixUtils.transformPoint(
        inv, Offset(_viewport.width / 2, _viewport.height / 2));
    final tx = _viewport.width / 2 - mapCenter.dx * newScale;
    final ty = _viewport.height / 2 - mapCenter.dy * newScale;
    final target = Matrix4.identity()
      ..translate(tx, ty)
      ..scale(newScale);
    _animateTo(target, const Duration(milliseconds: 220));
  }

  void _animateTo(Matrix4 target, Duration duration) {
    _animCtrl.stop();
    _matrixAnim = Matrix4Tween(
      begin: _controller.value,
      end: target,
    ).animate(CurvedAnimation(
      parent: _animCtrl,
      curve: Curves.easeInOutCubic,
    ));
    _animCtrl.duration = duration;
    _animCtrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        if (size != _viewport) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _viewport = size);
          });
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            InteractiveViewer(
              transformationController: _controller,
              minScale: widget.minScale,
              maxScale: widget.maxScale,
              // 경계 밖 팬 방지 — translation clamp listener와 세트.
              // 약간의 margin은 살짝 튕기는 느낌을 위해 남김.
              boundaryMargin: const EdgeInsets.all(20),
              panEnabled: true,
              scaleEnabled: true,
              child: SizedBox(
                width: size.width,
                height: size.height,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    widget.baseMap,
                    if (widget.overlayBuilder != null)
                      widget.overlayBuilder!(size),
                    if (widget.markersBuilder != null)
                      widget.markersBuilder!(size),
                  ],
                ),
              ),
            ),
            // 스케일 영향 없는 고정 크기 라벨 레이어.
            // controller가 바뀔 때마다 리빌드되어 위치만 업데이트.
            if (widget.stableOverlayBuilder != null)
              IgnorePointer(
                ignoring: false,
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (_, __) => widget.stableOverlayBuilder!(
                    size,
                    _controller.value,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
