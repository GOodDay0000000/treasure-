// lib/pages/treasure_map_page.dart
//
// Phase 1: 새 overview.png 기반 보물지도 메인 허브.
// - 양피지 액자 프레임 안에 지도가 박힌 연출
// - ParchmentBaseMap(overview.png) + 6개 카르투쉬 탭 영역 (arabia 비활성)
// - 미방문 카르투쉬엔 골드 펄스 글로우 (1.5초 주기)
// - 카르투쉬 탭 다운 → 골드 하이라이트 (150ms)
// - 진행률 (방문 / active) + ⋯ 메뉴 (인물 여정 / 도움말 / 디버그 박스 토글)
// - 가로 모드 강제 (LandscapeOrientationMixin)
//
// 기존 구현은 treasure_map_page_old.dart 백업.

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/map/overview_regions.dart';
import '../widgets/mixins/landscape_orientation_mixin.dart';
import '../widgets/parchment_base_map.dart';
import '../widgets/region/cartouche_pulse.dart';

class TreasureMapPage extends StatefulWidget {
  const TreasureMapPage({super.key});

  @override
  State<TreasureMapPage> createState() => _TreasureMapPageState();
}

class _TreasureMapPageState extends State<TreasureMapPage>
    with LandscapeOrientationMixin {
  // 방문한 영역 id 집합. SharedPrefs 저장.
  Set<String> _visited = {};
  static const _prefsKey = 'visited_map_regions';

  // 현재 탭-다운 중인 카르투쉬 (골드 하이라이트용).
  String? _pressedRegionId;

  // 디버그 탭 박스 토글 (⋯ 메뉴에서 on/off, 기본 off).
  bool _showDebugBoxes = false;

  /// overview.png 원본: 1536×1024 = 1.5 (3:2 landscape).
  static const double _overviewAspectRatio = 1.5;

  @override
  void initState() {
    super.initState();
    _loadVisited();
  }

  Future<void> _loadVisited() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_prefsKey) ?? const [];
    if (!mounted) return;
    setState(() => _visited = list.toSet());
  }

  Future<void> _markVisited(String id) async {
    if (_visited.contains(id)) return;
    final prefs = await SharedPreferences.getInstance();
    final next = {..._visited, id};
    await prefs.setStringList(_prefsKey, next.toList());
    if (!mounted) return;
    setState(() => _visited = next);
  }

  void _onRegionTap(OverviewRegion region) {
    HapticFeedback.selectionClick();
    _markVisited(region.id);
    Navigator.pushNamed(context, region.routeName);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // 양피지 엣지/프레임 색상
    final scaffoldBg =
        isDark ? const Color(0xFF1A1410) : const Color(0xFFE8DCC4);
    final frameBorder =
        isDark ? const Color(0xFF6B5232) : const Color(0xFF8B6F3D);
    final appBarFg =
        isDark ? const Color(0xFFE8E3D8) : const Color(0xFF3D2817);
    const gold = Color(0xFFC9A84C);

    final activeRegions = OverviewRegion.active;
    final visitedActiveCount = _visited
        .where((id) => activeRegions.any((r) => r.id == id))
        .length;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: scaffoldBg,
        foregroundColor: appBarFg,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 44,
        title: const Text(
          '보물지도',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.5,
          ),
        ),
        actions: [
          // 진행률 칩 (방문 / active)
          Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(
                horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: gold.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: gold.withOpacity(0.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.diamond_outlined,
                    size: 14, color: gold),
                const SizedBox(width: 4),
                Text(
                  '$visitedActiveCount / ${activeRegions.length}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: gold,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<_MapMenuAction>(
            tooltip: '더보기',
            icon: const Icon(Icons.more_vert_rounded, size: 20),
            onSelected: _onMenuSelected,
            itemBuilder: (_) => [
              PopupMenuItem<_MapMenuAction>(
                value: _MapMenuAction.journeys,
                child: Row(children: const [
                  Icon(Icons.route_rounded, size: 18),
                  SizedBox(width: 10),
                  Text('인물 여정'),
                ]),
              ),
              const PopupMenuDivider(),
              PopupMenuItem<_MapMenuAction>(
                value: _MapMenuAction.help,
                child: Row(children: const [
                  Icon(Icons.help_outline_rounded, size: 18),
                  SizedBox(width: 10),
                  Text('도움말'),
                ]),
              ),
              if (kDebugMode) const PopupMenuDivider(),
              if (kDebugMode)
                PopupMenuItem<_MapMenuAction>(
                  value: _MapMenuAction.toggleDebug,
                  child: Row(children: [
                    Icon(
                      _showDebugBoxes
                          ? Icons.check_box
                          : Icons.check_box_outline_blank,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    const Text('탭 영역 보기'),
                  ]),
                ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: Container(
            margin: const EdgeInsets.symmetric(
                horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              border: Border.all(color: frameBorder, width: 2),
              borderRadius: BorderRadius.circular(6),
              boxShadow: [
                // 안쪽 깊이감
                BoxShadow(
                  color: Colors.black
                      .withOpacity(isDark ? 0.5 : 0.25),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                  spreadRadius: -2,
                ),
                // 위쪽 부드러운 골드 빛
                BoxShadow(
                  color: gold.withOpacity(0.1),
                  blurRadius: 20,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: AspectRatio(
                aspectRatio: _overviewAspectRatio,
                child: InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 4.0,
                  boundaryMargin: const EdgeInsets.all(20),
                  child: LayoutBuilder(
                    builder: (_, innerC) {
                      final size = Size(
                          innerC.maxWidth, innerC.maxHeight);
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          // 1. 베이스맵
                          ParchmentBaseMap(
                            brightness: isDark
                                ? Brightness.dark
                                : Brightness.light,
                            imagePath:
                                'assets/images/maps/overview.png',
                          ),
                          // 2. 미방문 카르투쉬 펄스 (IgnorePointer 내부)
                          for (final r in activeRegions)
                            CartouchePulse(
                              key: ValueKey('pulse-${r.id}'),
                              tapAreaNormalized: r.tapArea,
                              containerSize: size,
                              isVisited: _visited.contains(r.id),
                            ),
                          // 3. 탭 감지 + 다운 골드 하이라이트
                          for (final r in activeRegions)
                            _buildTapArea(r, size),
                          // 4. 디버그 박스 (토글)
                          if (kDebugMode && _showDebugBoxes)
                            for (final r in activeRegions)
                              _buildDebugBox(r, size),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTapArea(OverviewRegion region, Size size) {
    const gold = Color(0xFFC9A84C);
    final rect = Rect.fromLTWH(
      region.tapArea.left * size.width,
      region.tapArea.top * size.height,
      region.tapArea.width * size.width,
      region.tapArea.height * size.height,
    );
    final isPressed = _pressedRegionId == region.id;
    return Positioned.fromRect(
      rect: rect,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressedRegionId = region.id),
        onTapUp: (_) => setState(() => _pressedRegionId = null),
        onTapCancel: () => setState(() => _pressedRegionId = null),
        onTap: () => _onRegionTap(region),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: isPressed ? gold.withOpacity(0.25) : Colors.transparent,
          ),
        ),
      ),
    );
  }

  Widget _buildDebugBox(OverviewRegion region, Size size) {
    final rect = Rect.fromLTWH(
      region.tapArea.left * size.width,
      region.tapArea.top * size.height,
      region.tapArea.width * size.width,
      region.tapArea.height * size.height,
    );
    return Positioned.fromRect(
      rect: rect,
      child: IgnorePointer(
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: Colors.red.withOpacity(0.7),
              width: 2,
            ),
            borderRadius: BorderRadius.circular(4),
          ),
          alignment: Alignment.topLeft,
          padding: const EdgeInsets.all(2),
          child: Text(
            region.number,
            style: const TextStyle(
              fontSize: 10,
              color: Colors.red,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  // ── ⋯ 메뉴 액션 ────────────────────────────────────────────
  void _onMenuSelected(_MapMenuAction action) {
    switch (action) {
      case _MapMenuAction.journeys:
        _showJourneysSheet();
        break;
      case _MapMenuAction.help:
        _showHelpDialog();
        break;
      case _MapMenuAction.toggleDebug:
        setState(() => _showDebugBoxes = !_showDebugBoxes);
        break;
    }
  }

  void _showJourneysSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final textColor =
        isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub =
        isDark ? const Color(0xFF7A90A4) : const Color(0xFF8E8E93);
    final accent =
        isDark ? const Color(0xFFC9A84C) : const Color(0xFF1B4F72);

    Widget tile({
      required IconData icon,
      required String title,
      required String desc,
      required String routeName,
    }) {
      return ListTile(
        leading: Icon(icon, color: accent),
        title: Text(title,
            style:
                TextStyle(fontWeight: FontWeight.w700, color: textColor)),
        subtitle: Text(desc,
            style: TextStyle(fontSize: 12, color: sub)),
        onTap: () {
          Navigator.pop(context);
          Navigator.pushNamed(context, routeName);
        },
      );
    }

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: sub.withOpacity(0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(children: [
                Icon(Icons.route_rounded, color: accent, size: 20),
                const SizedBox(width: 8),
                Text('인물 여정',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: textColor)),
              ]),
            ),
            const SizedBox(height: 6),
            tile(
              icon: Icons.person_rounded,
              title: '예수의 사역',
              desc: '갈릴리 · 사마리아 · 유대 · 부활 후',
              routeName: '/journey/jesus',
            ),
            tile(
              icon: Icons.directions_boat_rounded,
              title: '바울의 전도여행',
              desc: '1~3차 + 로마행',
              routeName: '/journey/paul',
            ),
            tile(
              icon: Icons.landscape_rounded,
              title: '출애굽 경로',
              desc: '애굽 → 시내산 → 가나안',
              routeName: '/journey/exodus',
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  void _showHelpDialog() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final textColor =
        isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final accent =
        isDark ? const Color(0xFFC9A84C) : const Color(0xFF1B4F72);

    Widget bullet(String t) => Padding(
          padding: const EdgeInsets.only(left: 14, bottom: 6),
          child: Text('• $t',
              style: TextStyle(
                  fontSize: 13, color: textColor, height: 1.5)),
        );

    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: bg,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(Icons.help_outline_rounded,
                    color: accent, size: 22),
                const SizedBox(width: 8),
                Text('보물지도 도움말',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: textColor)),
              ]),
              const SizedBox(height: 14),
              bullet('카르투쉬(번호 상자)를 탭해 각 지역 지도로 진입'),
              bullet('미방문 카르투쉬엔 골드 글로우가 부드럽게 빛남'),
              bullet('지도를 꼬집어 확대 / 두 손가락으로 이동'),
              bullet('⋯ 메뉴 → 인물 여정: 예수·바울·출애굽 경로 지도'),
              bullet('방문한 영역은 우측 상단 진행률에 반영'),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('닫기',
                      style: TextStyle(
                          color: accent, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── ⋯ 메뉴 액션 ────────────────────────────────────────────────
enum _MapMenuAction {
  journeys,
  help,
  toggleDebug,
}
