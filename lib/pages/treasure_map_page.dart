// lib/pages/treasure_map_page.dart
//
// Phase 1 v2: 세로 스크롤 + 영역 카드 패턴.
// - 상단: 전체 지도 썸네일 (탭 → 풀스크린 가로 모드)
// - 본문: 6개 영역 카드 (미니 지도 + 제목 + 부제 + 도시 수 + 방문 체크)
// - 세로 모드 유지 (LandscapeOrientationMixin 사용 안 함)
// - 방문 기록 SharedPreferences (visited_map_regions)
//
// 기존 구현: treasure_map_page_v1.dart 백업.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/map/overview_regions.dart';
import '../data/map/region_meta.dart';
import 'region/full_screen_map_page.dart';

class TreasureMapPage extends StatefulWidget {
  const TreasureMapPage({super.key});

  @override
  State<TreasureMapPage> createState() => _TreasureMapPageState();
}

class _TreasureMapPageState extends State<TreasureMapPage> {
  Set<String> _visited = {};
  static const _prefsKey = 'visited_map_regions';

  // 각 영역 미니맵 잘라낼 위치 (overview.png 0~1 정규화).
  static const Map<String, Rect> _miniMapCrops = {
    'greece_rome': Rect.fromLTWH(0.02, 0.10, 0.20, 0.30),
    'asia_minor': Rect.fromLTWH(0.20, 0.15, 0.20, 0.30),
    'canaan': Rect.fromLTWH(0.38, 0.25, 0.20, 0.35),
    'egypt_sinai': Rect.fromLTWH(0.10, 0.50, 0.20, 0.35),
    'mesopotamia': Rect.fromLTWH(0.50, 0.25, 0.22, 0.30),
    'persia': Rect.fromLTWH(0.72, 0.20, 0.22, 0.30),
  };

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

  void _openFullScreenMap() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const FullScreenMapPage(
          imagePath: 'assets/images/maps/overview.png',
          caption: '성경 세계 전체 지도',
        ),
      ),
    );
  }

  void _onRegionCardTap(OverviewRegion region) {
    HapticFeedback.selectionClick();
    _markVisited(region.id);
    Navigator.pushNamed(context, region.routeName);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg =
        isDark ? const Color(0xFF0D1B2A) : const Color(0xFFF7F9FC);
    final accent =
        isDark ? const Color(0xFFC9A84C) : const Color(0xFF1B4F72);
    const gold = Color(0xFFC9A84C);

    final activeRegions = OverviewRegion.active;
    final visitedActiveCount = _visited
        .where((id) => activeRegions.any((r) => r.id == id))
        .length;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        title: const Text('보물지도'),
        actions: [
          // 진행률 칩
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
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          // 1. 상단 전체 지도 썸네일
          SliverToBoxAdapter(
            child: _buildOverviewCard(isDark, accent),
          ),
          // 2. 6개 영역 카드
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final region = activeRegions[index];
                  return _buildRegionCard(region, isDark, accent);
                },
                childCount: activeRegions.length,
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  // ── 상단 전체 지도 썸네일 ───────────────────────────────────
  Widget _buildOverviewCard(bool isDark, Color accent) {
    final frameBorder =
        isDark ? const Color(0xFF6B5232) : const Color(0xFF8B6F3D);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Material(
        elevation: 2,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        color: isDark ? const Color(0xFF1B2D3F) : Colors.white,
        child: InkWell(
          onTap: _openFullScreenMap,
          child: Column(
            children: [
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: frameBorder, width: 1.5),
                ),
                // AR 1.3: 원본 1.5보다 살짝 세로 → 썸네일 크게.
                // cover로 좌우 살짝 잘리되 중앙(성지/예루살렘) 강조.
                // 풀버전은 우상단 풀스크린 아이콘으로 유도.
                child: AspectRatio(
                  aspectRatio: 1.3,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        'assets/images/maps/overview.png',
                        fit: BoxFit.cover,
                        alignment: Alignment.center,
                      ),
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
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Icon(Icons.touch_app_rounded,
                        size: 16, color: accent),
                    const SizedBox(width: 8),
                    Text(
                      '전체 지도 보기',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: isDark
                            ? const Color(0xFFE8E3D8)
                            : const Color(0xFF1A1A1A),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── 영역 카드 (가로형) ───────────────────────────────────────
  Widget _buildRegionCard(
      OverviewRegion region, bool isDark, Color accent) {
    final meta = regionMetaMap[region.id];
    if (meta == null) return const SizedBox.shrink();
    final isVisited = _visited.contains(region.id);
    const gold = Color(0xFFC9A84C);
    final sub =
        isDark ? const Color(0xFF7A90A4) : const Color(0xFF8E8E93);
    final textColor =
        isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final frameBorder =
        isDark ? const Color(0xFF6B5232) : const Color(0xFF8B6F3D);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Material(
        elevation: 1,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        color: isDark ? const Color(0xFF1B2D3F) : Colors.white,
        child: InkWell(
          onTap: () => _onRegionCardTap(region),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                // 좌측: 미니맵
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      border:
                          Border.all(color: frameBorder, width: 1),
                    ),
                    child: _buildMiniMap(region.id),
                  ),
                ),
                const SizedBox(width: 14),
                // 우측: 정보
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: const BoxDecoration(
                              color: gold,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              region.number,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              meta.titleKo,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isVisited)
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 18,
                              color: Color(0xFF4CAF50),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        meta.subtitle,
                        style: TextStyle(fontSize: 13, color: sub),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined,
                              size: 14, color: gold),
                          const SizedBox(width: 4),
                          Text(
                            '${meta.cityCount}개 영역',
                            style: const TextStyle(
                              fontSize: 12,
                              color: gold,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 14,
                            color: sub,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 전체 overview.png에서 region 영역만 크롭해 보여주기.
  /// Align의 widthFactor/heightFactor + alignment 트릭: 이미지 자체는
  /// 부모 크기와 무관하게 intrinsic으로 그려진 뒤, ClipRect가 cropRect 영역만
  /// 잘라내고 Align이 중심 정렬.
  Widget _buildMiniMap(String regionId) {
    final crop = _miniMapCrops[regionId];
    if (crop == null) {
      return const ColoredBox(color: Colors.transparent);
    }
    return ClipRect(
      child: Align(
        alignment: Alignment(
          (crop.center.dx - 0.5) * 2,
          (crop.center.dy - 0.5) * 2,
        ),
        widthFactor: crop.width,
        heightFactor: crop.height,
        child: Image.asset(
          'assets/images/maps/overview.png',
          fit: BoxFit.cover,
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
              bullet('상단 전체 지도 카드 → 풀스크린 가로 모드로 크게 보기'),
              bullet('영역 카드 탭 → 해당 지역 상세 페이지'),
              bullet('⋯ 메뉴 → 인물 여정: 예수·바울·출애굽 경로 지도'),
              bullet('방문한 영역은 ✓ 표시 + 상단 진행률에 반영'),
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

enum _MapMenuAction { journeys, help }
