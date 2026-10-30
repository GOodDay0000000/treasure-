// lib/widgets/parchment_base_map.dart
//
// 메인 보물지도 베이스맵 = 양피지 일러스트 이미지 (GPT 생성).
// BoxFit.cover로 viewport 꽉 채우고, 가장자리는 RadialGradient로 양피지 톤 페이드.
// 컨테이너 배경색(treasure_map_page에서 감쌈)과 자연스럽게 연속됨.

import 'package:flutter/material.dart';
import '../data/map/eras.dart';

class ParchmentBaseMap extends StatelessWidget {
  /// size 지정 시 SizedBox로 강제 — 미니맵처럼 작은 썸네일 용도.
  /// 생략 시 부모 제약을 채움 (InteractiveTreasureMap 기본 경로).
  final Size? size;
  final Brightness brightness;
  final BiblicalEra? era;

  /// 베이스 이미지 경로. Phase 1부터 maps/overview.png 등 새 지도 사용.
  /// 기본값은 기존 treasure_map_main.png (하위 호환 유지, Phase 2 종료 후 제거 예정).
  final String imagePath;

  /// 가장자리 페이드 오버레이 적용 여부.
  /// - 메인 지도(true): 가장자리가 양피지 톤으로 녹아들어 컨테이너 배경과 연속
  /// - 미니맵(false): 작은 박스가 더 작아 보이지 않도록 페이드 생략
  final bool edgeFade;

  /// 이미지 맞춤 방식.
  /// - 기본 BoxFit.cover: AspectRatio 내부에서 꽉 채움 (treasure_map_page 사용)
  /// - BoxFit.contain: 비율 유지하며 전체 표시 (placeholder 페이지 사용)
  final BoxFit fit;

  const ParchmentBaseMap({
    super.key,
    this.size,
    required this.brightness,
    this.era,
    this.imagePath = 'assets/images/treasure_map_main.png',
    this.edgeFade = true,
    this.fit = BoxFit.cover,
  });

  Color get _parchmentEdge => brightness == Brightness.dark
      ? const Color(0xFF1A0F08) // 가죽 톤
      : const Color(0xFFC9A876); // 어두운 양피지

  Widget _buildContent(double w, double h) {
    // 베이스 이미지 + 다크모드 필터
    Widget img = Image.asset(
      imagePath,
      fit: fit,
      width: w,
      height: h,
    );
    if (brightness == Brightness.dark) {
      // 일러스트 디테일을 살리는 가벼운 톤 다운 (~20%)
      img = ColorFiltered(
        colorFilter: const ColorFilter.mode(
          Color(0x33000000),
          BlendMode.darken,
        ),
        child: img,
      );
    }

    if (!edgeFade) return img;

    // 가장자리 RadialGradient 페이드 — 바깥쪽은 양피지 엣지 색으로 녹아들고
    // 컨테이너 배경색(동일 톤)과 자연스럽게 연속됨
    return Stack(
      fit: StackFit.expand,
      children: [
        img,
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.center,
                radius: 0.95,
                colors: [
                  _parchmentEdge.withOpacity(0.0),
                  _parchmentEdge.withOpacity(0.0),
                  _parchmentEdge.withOpacity(0.45),
                  _parchmentEdge.withOpacity(0.85),
                ],
                stops: const [0.0, 0.65, 0.85, 1.0],
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (size != null) {
      return RepaintBoundary(
        child: SizedBox(
          width: size!.width,
          height: size!.height,
          child: _buildContent(size!.width, size!.height),
        ),
      );
    }
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (_, c) => _buildContent(c.maxWidth, c.maxHeight),
      ),
    );
  }
}
