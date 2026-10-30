// lib/pages/region/placeholder_region_page.dart
//
// Phase 1 공용 placeholder. 7개 지역 + 3개 인물 여정 라우트 전부 이 페이지로.
// Phase 4부터 각 지역별 전용 페이지로 교체 예정.
//
// 세로 모드 유지 (가로 모드 강제 X). 지도 이미지를 상단에 AspectRatio로 표시,
// 탭 시 풀스크린 가로 모드(FullScreenMapPage)로 확대.

import 'package:flutter/material.dart';
import 'full_screen_map_page.dart';

class PlaceholderRegionPage extends StatelessWidget {
  /// 라우트 id (예: 'canaan', 'mesopotamia', 'jesus').
  final String regionId;

  /// AppBar 제목.
  final String regionTitle;

  /// assets/images/maps/xxx.png 경로 또는 null.
  /// null이면 빈 일러스트 자리.
  final String? backgroundImage;

  const PlaceholderRegionPage({
    super.key,
    required this.regionId,
    required this.regionTitle,
    required this.backgroundImage,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg =
        isDark ? const Color(0xFF0D1B2A) : const Color(0xFFF7F9FC);
    final cardBg =
        isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final textColor =
        isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub =
        isDark ? const Color(0xFF7A90A4) : const Color(0xFF8E8E93);
    final accent =
        isDark ? const Color(0xFFC9A84C) : const Color(0xFF1B4F72);
    const gold = Color(0xFFC9A84C);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        title: Text(regionTitle),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. 상단 지도 이미지 (탭 → 풀스크린)
          // AR 1.3 + cover로 화면 가득. 좌우 살짝 잘리지만 풀스크린 버튼 안내.
          if (backgroundImage != null)
            GestureDetector(
              onTap: () => _openFullScreen(context),
              child: Container(
                color: cardBg,
                child: AspectRatio(
                  aspectRatio: 1.3,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        backgroundImage!,
                        fit: BoxFit.cover,
                        alignment: Alignment.center,
                      ),
                      // 우상단 풀스크린 힌트
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Icon(
                            Icons.fullscreen_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            AspectRatio(
              aspectRatio: 1.3,
              child: Container(
                color: cardBg,
                alignment: Alignment.center,
                child: Icon(
                  Icons.map_outlined,
                  size: 64,
                  color: sub.withOpacity(0.3),
                ),
              ),
            ),

          // 2. 안내 영역
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.auto_awesome_rounded,
                        size: 32, color: gold),
                    const SizedBox(height: 14),
                    Text(
                      '이 지역은 곧 더 풍부한 콘텐츠로 업데이트됩니다',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        color: textColor,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '도시별 사건과 인물 정보가 추가됩니다',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: sub,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (backgroundImage != null)
                      TextButton.icon(
                        onPressed: () => _openFullScreen(context),
                        icon: const Icon(Icons.fullscreen_rounded,
                            size: 18),
                        label: const Text('지도 크게 보기'),
                        style: TextButton.styleFrom(
                          foregroundColor: accent,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openFullScreen(BuildContext context) {
    if (backgroundImage == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullScreenMapPage(
          imagePath: backgroundImage!,
          caption: regionTitle,
        ),
      ),
    );
  }
}
