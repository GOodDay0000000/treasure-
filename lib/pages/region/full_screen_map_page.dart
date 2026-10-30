// lib/pages/region/full_screen_map_page.dart
//
// 지도 이미지를 가로 모드 풀스크린으로 표시.
// - Positioned.fill + BoxFit.contain → 모든 카르투쉬 보이게 (위아래 작은 여백)
// - 두 손가락 확대로 디테일 확인. cover는 좌우 카르투쉬(1번/6번) 잘림 → contain 채택
// - LandscapeOrientationMixin: 진입 중 가로 강제, 닫히면 세로 복귀

import 'package:flutter/material.dart';
import '../../widgets/mixins/landscape_orientation_mixin.dart';

class FullScreenMapPage extends StatefulWidget {
  /// 표시할 지도 이미지 경로 (assets/images/maps/xxx.png).
  final String imagePath;

  /// (선택) 하단 캡션. null이면 기본 안내.
  final String? caption;

  const FullScreenMapPage({
    super.key,
    required this.imagePath,
    this.caption,
  });

  @override
  State<FullScreenMapPage> createState() => _FullScreenMapPageState();
}

class _FullScreenMapPageState extends State<FullScreenMapPage>
    with LandscapeOrientationMixin {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 지도 — 모든 카르투쉬가 보이도록 contain (위아래 작은 여백 OK).
          // 줌인 후 가장자리까지 팬 가능하도록 boundaryMargin 일부 유지.
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 1.0,
              maxScale: 5.0,
              boundaryMargin: const EdgeInsets.all(40),
              child: Image.asset(
                widget.imagePath,
                fit: BoxFit.contain,
              ),
            ),
          ),

          // 닫기 버튼 (SafeArea + 우상단)
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Material(
                  color: Colors.black.withOpacity(0.6),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.pop(context),
                    child: const SizedBox(
                      width: 40,
                      height: 40,
                      child: Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 하단 안내 (SafeArea + 중앙)
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    widget.caption ?? '두 손가락으로 확대 / 이동',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.85),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
