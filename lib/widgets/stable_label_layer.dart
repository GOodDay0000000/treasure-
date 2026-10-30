// lib/widgets/stable_label_layer.dart
//
// InteractiveViewer **밖**에 그려지는 고정 크기 라벨 레이어.
// 지도 위 라벨이 줌 스케일에 같이 커지는 문제 방지.
//
// 사용법:
//   InteractiveTreasureMap(
//     ...
//     stableOverlayBuilder: (size, transform) => StableLabelLayer(
//       labels: [...],
//       size: size,
//       transform: transform,
//       isDark: isDark,
//     ),
//   )

import 'package:flutter/material.dart';

/// 지도 위에 띄울 고정 크기 라벨 하나.
/// position은 **지도 이미지 기준 0~1 정규화 좌표**.
class StableLabel {
  final Offset position;    // 0~1 정규화
  final String text;
  final double fontSize;
  final FontWeight fontWeight;
  final Color? color;       // 기본은 테마 기반
  final double alpha;       // 0~1 (LOD 페이드용)
  final double maxWidth;    // 텍스트 너비 제한

  /// 반투명 배경 칩으로 감쌀지 (중요 도시 가독성 향상).
  final bool boxed;
  /// 배경색. null이면 테마 기본 (라이트: 양피지, 다크: 가죽).
  final Color? boxColor;
  /// 배경 불투명도. 기본 0.78 (도시 라벨 하위 호환).
  final double boxOpacity;
  /// 카드 테두리 색. null이면 기본 얇은 외곽선 (도시 칩 스타일).
  final Color? boxBorderColor;
  /// 카드 테두리 두께. 기본 0.6 (도시 칩 스타일).
  final double boxBorderWidth;
  /// 카드 모서리 반경. 기본 4 (도시 칩 스타일).
  final double boxRadius;
  /// 카드 내부 패딩. null이면 (horizontal 5, vertical 2) 도시 칩 스타일.
  final EdgeInsetsGeometry? boxPadding;
  /// 카드 BoxShadow 목록. 영역 라벨 골드 글로우 등에 사용.
  final List<BoxShadow> boxShadows;

  /// shadows가 비어있지 않으면 stroke 외곽선 경로를 건너뛰고
  /// TextStyle.shadows로 대체. 시대 하이라이트의 골드 글로우 등에 사용.
  final List<Shadow> shadows;

  /// 기본 true. false면 stroke 외곽선 없이 plain Text 렌더.
  /// boxed 카드가 있는 영역 라벨처럼 카드 배경으로 대비가 충분할 때 사용.
  final bool useOutline;

  const StableLabel({
    required this.position,
    required this.text,
    this.fontSize = 12,
    this.fontWeight = FontWeight.w700,
    this.color,
    this.alpha = 1.0,
    this.maxWidth = 140,
    this.boxed = false,
    this.boxColor,
    this.boxOpacity = 0.78,
    this.boxBorderColor,
    this.boxBorderWidth = 0.6,
    this.boxRadius = 4,
    this.boxPadding,
    this.boxShadows = const [],
    this.shadows = const [],
    this.useOutline = true,
  });
}

class StableLabelLayer extends StatelessWidget {
  final List<StableLabel> labels;
  final Size size;          // viewport (InteractiveTreasureMap에서 전달)
  final Matrix4 transform;  // 현재 TransformationController.value
  final bool isDark;

  /// 상단 AppBar/시대 선택기 등 UI와 라벨이 겹치지 않도록 보호 영역.
  /// 라벨의 top이 이 값 아래로 clamp됨.
  final double topSafeArea;

  /// 하단 UI(진행률 카드 등) 보호 영역.
  final double bottomSafeArea;

  const StableLabelLayer({
    super.key,
    required this.labels,
    required this.size,
    required this.transform,
    required this.isDark,
    this.topSafeArea = 0,
    this.bottomSafeArea = 0,
  });

  @override
  Widget build(BuildContext context) {
    final outline = isDark ? Colors.black : Colors.white;
    final fill = isDark ? Colors.white : const Color(0xFF1A1A1A);

    return IgnorePointer(
      child: SizedBox.fromSize(
        size: size,
        child: Stack(
          children: labels.where((l) => l.alpha > 0.02).map((l) {
            // 지도 픽셀 좌표 → 현재 transform 적용 → 화면 좌표
            final mapPx = Offset(
                l.position.dx * size.width, l.position.dy * size.height);
            final screenPx = MatrixUtils.transformPoint(transform, mapPx);

            // viewport 밖이면 그리지 않음 (성능·가독성)
            if (screenPx.dx < -200 ||
                screenPx.dy < -40 ||
                screenPx.dx > size.width + 200 ||
                screenPx.dy > size.height + 40) {
              return const SizedBox.shrink();
            }

            final color = l.color ?? fill;
            // 양피지 톤 기본 박스 색 (boxed=true 시 색 생략되면 사용)
            final defaultBoxColor = isDark
                ? const Color(0xFF2A1F15)
                : const Color(0xFFE8D5B7);

            // 외곽선 + 본문 2패스 — 흰색/검정 외곽선으로 배경 무관 가독성.
            // 외곽선 두께 3.5로 강화 (이전 3.0).
            Widget textWith(Paint? foreground, Color? fillColor) => Text(
                  l.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: l.fontSize,
                    fontWeight: l.fontWeight,
                    color: fillColor,
                    foreground: foreground,
                  ),
                );

            // 화면 경계 패딩 + AppBar/하단 UI safe area.
            // 라벨이 상단 AppBar 영역을 파고들지 않도록 top을 topSafeArea부터 clamp.
            const edgePadding = 8.0;
            final halfW = l.maxWidth / 2;
            final rawLeft = screenPx.dx - halfW;
            final rawTop = screenPx.dy - l.fontSize / 2;
            final minTop = edgePadding + topSafeArea;
            final maxLeft = size.width - l.maxWidth - edgePadding;
            final maxTop = size.height -
                l.fontSize * 2 -
                edgePadding -
                bottomSafeArea;
            final left = maxLeft < edgePadding
                ? rawLeft // viewport가 라벨보다 좁으면 그대로
                : rawLeft.clamp(edgePadding, maxLeft);
            final top = maxTop < minTop
                ? rawTop
                : rawTop.clamp(minTop, maxTop);

            // 텍스트 렌더 경로:
            //   1. shadows 있음 → TextStyle.shadows (글로우)
            //   2. useOutline=false → plain Text (카드 배경으로 대비 충분)
            //   3. 기본 → stroke 외곽선 스택 (지도 위 가독성)
            Widget textStack;
            if (l.shadows.isNotEmpty) {
              textStack = Text(
                l.text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: l.fontSize,
                  fontWeight: l.fontWeight,
                  color: color,
                  shadows: l.shadows,
                ),
              );
            } else if (!l.useOutline) {
              textStack = Text(
                l.text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: l.fontSize,
                  fontWeight: l.fontWeight,
                  color: color,
                ),
              );
            } else {
              textStack = Stack(
                alignment: Alignment.center,
                children: [
                  textWith(
                    Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = 3.5
                      ..color = outline,
                    null,
                  ),
                  textWith(null, color),
                ],
              );
            }

            // boxed=true면 Container 카드로 감쌈.
            // 기본값은 도시 칩 스타일 (opacity 0.78, 얇은 외곽선, 반경 4).
            // 영역 라벨은 필드 오버라이드로 크림 카드 + 골드 테두리 + 글로우.
            if (l.boxed) {
              textStack = Container(
                padding: l.boxPadding ??
                    const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: (l.boxColor ?? defaultBoxColor)
                      .withOpacity(l.boxOpacity),
                  borderRadius: BorderRadius.circular(l.boxRadius),
                  border: Border.all(
                    color: l.boxBorderColor ?? outline.withOpacity(0.25),
                    width: l.boxBorderWidth,
                  ),
                  boxShadow: l.boxShadows,
                ),
                child: textStack,
              );
            }

            return Positioned(
              left: left,
              top: top,
              width: l.maxWidth,
              child: Opacity(
                opacity: l.alpha,
                child: Align(
                  alignment: Alignment.center,
                  child: textStack,
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}
