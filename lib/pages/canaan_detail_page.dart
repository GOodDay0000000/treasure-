// lib/pages/canaan_detail_page.dart
//
// 가나안 상세 페이지 (Phase 1).
// - 베이스맵: CanaanPlaceholderMap (이미지 받으면 Image.asset으로 교체)
// - 시대 토글 3단계 (사사기/통일왕국/신약)
// - 영토 레이어 + 도시 마커 + 스케일 독립 라벨
// - 도시 탭 시 DraggableScrollableSheet 디테일 패널

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/map/canaan/canaan_cities.dart';
import '../data/map/canaan/canaan_eras.dart';
import '../data/map/canaan/canaan_territories.dart';
import '../data/map/eras.dart';
import '../widgets/canaan_era_toggle.dart';
import '../widgets/canaan_territory_layer.dart';
import '../widgets/city_detail_panel.dart';
import '../widgets/city_marker_layer.dart';
import '../widgets/interactive_treasure_map.dart';
import '../widgets/stable_label_layer.dart';

class CanaanDetailPage extends StatefulWidget {
  /// 메인 지도에서 강조된 시대를 전달받아 초기 시대 결정.
  final BiblicalEra? initialBiblicalEra;

  const CanaanDetailPage({super.key, this.initialBiblicalEra});

  @override
  State<CanaanDetailPage> createState() => _CanaanDetailPageState();
}

class _CanaanDetailPageState extends State<CanaanDetailPage> {
  final GlobalKey<InteractiveTreasureMapState> _mapKey = GlobalKey();
  late CanaanEra _currentEra;
  double _currentScale = 1.0;

  // 빈 영역 탭 → AppBar/시대 선택기/줌 컨트롤 fade out.
  // 메인 지도와 달리 진행률 카드는 현재 없으므로 토글 대상 = 전체 UI.
  bool _isUIVisible = true;
  void _toggleUI() {
    setState(() => _isUIVisible = !_isUIVisible);
  }

  @override
  void initState() {
    super.initState();
    _currentEra = _mapBiblicalToCanaan(widget.initialBiblicalEra);
  }

  /// 메인 지도의 BiblicalEra → CanaanEra 매핑.
  /// 해당 없으면 기본 judges.
  static CanaanEra _mapBiblicalToCanaan(BiblicalEra? b) {
    if (b == null) return CanaanEra.judges;
    switch (b) {
      case BiblicalEra.judges:
      case BiblicalEra.exodus:
      case BiblicalEra.patriarchs:
        return CanaanEra.judges;
      case BiblicalEra.unitedKingdom:
      case BiblicalEra.dividedKingdom:
      case BiblicalEra.exile:
        return CanaanEra.unitedKingdom;
      case BiblicalEra.jesus:
      case BiblicalEra.apostles:
      case BiblicalEra.intertestamental:
        return CanaanEra.newTestament;
    }
  }

  void _changeEra(CanaanEra e) {
    if (e == _currentEra) return;
    HapticFeedback.selectionClick();
    setState(() => _currentEra = e);
    _mapKey.currentState?.resetZoom();
  }

  void _onCityTap(CanaanCity c) {
    HapticFeedback.selectionClick();
    // showModalBottomSheet로 띄워 아래가 barrier로 자연스럽게 덮임
    showCityDetail(context, c);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : const Color(0xFFF7F9FC);
    const gold = Color(0xFFC9A84C);
    final topInset = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: bg,
      body: Stack(
        children: [
          // ── 지도 ─────────────────────────────────────────
          // 빈 영역 탭 토글은 CityMarkerLayer.onEmptyTap으로 처리.
          // (arena innermost 승리 → 외부 GestureDetector는 탭을 못 받음)
          Positioned.fill(
            child: ColoredBox(
              color: isDark
                  ? const Color(0xFF1A0F08)
                  : const Color(0xFFC9A876),
              child: InteractiveTreasureMap(
                  key: _mapKey,
                  minScale: 1.0,
                  maxScale: 6.0,
                  onScaleChanged: (s) {
                    if ((s - _currentScale).abs() > 0.02) {
                      setState(() => _currentScale = s);
                    }
                  },
                  // 가나안 상세 양피지 이미지 (GPT 생성, 4:5 비율)
                  baseMap: ColorFiltered(
                    colorFilter: isDark
                        ? const ColorFilter.mode(
                            Color(0x33000000), BlendMode.darken)
                        : const ColorFilter.mode(
                            Colors.transparent, BlendMode.dst),
                    child: Image.asset(
                      'assets/images/canaan_detail.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                  // 영토 → 도시 마커 순서. 마커 탭이 영토 위에 있도록.
                  overlayBuilder: (_) => Stack(
                    fit: StackFit.expand,
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        switchInCurve: Curves.easeOut,
                        switchOutCurve: Curves.easeIn,
                        child: CanaanTerritoryLayer(
                          key: ValueKey(_currentEra),
                          era: _currentEra,
                          isDark: isDark,
                        ),
                      ),
                      CityMarkerLayer(
                        era: _currentEra,
                        isDark: isDark,
                        onCityTap: _onCityTap,
                        // 빈 영역 탭 → UI 토글
                        onEmptyTap: _toggleUI,
                      ),
                    ],
                  ),
                  // 도시명 + 영토명 스케일 독립 라벨
                  stableOverlayBuilder: (size, transform) {
                    final labels = <StableLabel>[];
                    // 영토 이름 (현재 placeholder 숨김 상태 → 빈 리스트)
                    for (final t in TerritoryData.forEra(_currentEra)) {
                      labels.add(StableLabel(
                        position: t.centroid,
                        text: t.nameKo,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: t.fillColor,
                      ));
                    }
                    // 도시 이름:
                    //   - capital/major: 항상 표시 + 반투명 배경 칩
                    //   - medium/minor : scale >= 1.4 일 때 공개 (완화)
                    //   - 현재 시대 무관 도시는 alpha 0.35 + scale >= 1.8
                    for (final c in CanaanCity.all) {
                      final active = c.relevantEras.contains(_currentEra);
                      final isImportant =
                          c.importance == CityImportance.capital ||
                              c.importance == CityImportance.major;
                      if (!isImportant && _currentScale < 1.4) continue;
                      if (!active && _currentScale < 1.8) continue;
                      // 도시의 labelOffset을 반영 (겹침 방지 수동 조정 값)
                      final labelPos = Offset(
                        c.position.dx + c.labelOffset.dx,
                        c.position.dy + c.labelOffset.dy,
                      );
                      labels.add(StableLabel(
                        position: labelPos,
                        text: c.nameKo,
                        fontSize: c.importance == CityImportance.capital
                            ? 13
                            : (c.importance == CityImportance.major
                                ? 11
                                : 10),
                        fontWeight: c.importance == CityImportance.capital
                            ? FontWeight.w800
                            : FontWeight.w700,
                        color: isDark
                            ? const Color(0xFFE8E3D8)
                            : const Color(0xFF1A1A1A),
                        alpha: active ? 1.0 : 0.35,
                        // 중요 도시에만 양피지 톤 배경 칩 (가독성)
                        boxed: isImportant,
                      ));
                    }
                    return StableLabelLayer(
                      size: size,
                      transform: transform,
                      isDark: isDark,
                      // AppBar + EraToggle 영역 침범 방지
                      topSafeArea: MediaQuery.of(context).padding.top + 120,
                      bottomSafeArea: 40,
                      labels: labels,
                    );
                  },
                ),
              ),
            ),
          // ── 상단 AppBar 대체 (양피지 톤) — UI 토글 대상 ──
          // Positioned는 Stack 직계 자식, IgnorePointer/AnimatedOpacity는 안쪽.
          Positioned(
            top: 0, left: 0, right: 0,
            child: IgnorePointer(
              ignoring: !_isUIVisible,
              child: AnimatedOpacity(
                opacity: _isUIVisible ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 250),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        (isDark ? Colors.black : Colors.white)
                            .withOpacity(isDark ? 0.80 : 0.70),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  padding: EdgeInsets.fromLTRB(4, topInset + 4, 12, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            icon: Icon(Icons.arrow_back_ios_new_rounded,
                                color: gold, size: 20),
                            onPressed: () => Navigator.pop(context),
                          ),
                          const Icon(Icons.anchor_rounded,
                              color: gold, size: 18),
                          const SizedBox(width: 6),
                          const Text(
                            '가나안',
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: gold),
                          ),
                          const Spacer(),
                        ],
                      ),
                      // 시대 토글
                      CanaanEraToggle(
                        current: _currentEra,
                        onChanged: _changeEra,
                        isDark: isDark,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // ── 줌 컨트롤 — UI 토글 대상 ────────────────────
          // Positioned는 Stack 직계 자식으로 유지 (이전 버그 방지).
          Positioned(
            top: topInset + 140,
            right: 14,
            child: IgnorePointer(
              ignoring: !_isUIVisible,
              child: AnimatedOpacity(
                opacity: _isUIVisible ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 250),
                child: _buildZoomControls(isDark),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 줌 컨트롤 Column만 반환. Positioned는 호출부에서.
  Widget _buildZoomControls(bool isDark) {
    const gold = Color(0xFFC9A84C);
    final bg = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final iconColor =
        isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);

    Widget btn(IconData icon, VoidCallback onTap, String tip) => Tooltip(
          message: tip,
          child: Material(
            color: bg,
            shape: const CircleBorder(),
            elevation: 3,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(
                width: 40,
                height: 40,
                child: Icon(icon, size: 18, color: iconColor),
              ),
            ),
          ),
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        btn(Icons.add_rounded, () => _mapKey.currentState?.zoomIn(), '확대'),
        const SizedBox(height: 8),
        btn(Icons.remove_rounded,
            () => _mapKey.currentState?.zoomOut(), '축소'),
        const SizedBox(height: 8),
        btn(Icons.home_rounded,
            () => _mapKey.currentState?.resetZoom(), '전체 보기'),
        const SizedBox(height: 8),
        Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: gold.withOpacity(0.15),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: gold.withOpacity(0.4)),
          ),
          child: Text(
            '×${_currentScale.toStringAsFixed(1)}',
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: gold,
            ),
          ),
        ),
      ],
    );
  }
}
