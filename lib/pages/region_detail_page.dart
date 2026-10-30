// lib/pages/region_detail_page.dart
//
// 메인 지도에서 영역 탭 → 이 페이지로 진입.
// 기본 골격: 상단 영역 이름 · 중앙 상세 지도 · 하단 시대 선택기.
//
// 이번 세션: 가나안(canaan)만 12지파 색상 그리드 placeholder.
// 다른 영역은 '준비중'.

import 'package:flutter/material.dart';
import '../data/map/era_overlay_data.dart';
import '../data/map/eras.dart';
import '../data/map/main_map_regions.dart';
import '../data/map/overlays/judges_era.dart';
import '../widgets/territory_detail_panel.dart';

class RegionDetailPage extends StatefulWidget {
  final MainMapRegion region;
  final BiblicalEra? initialEra;

  const RegionDetailPage({
    super.key,
    required this.region,
    this.initialEra,
  });

  @override
  State<RegionDetailPage> createState() => _RegionDetailPageState();
}

class _RegionDetailPageState extends State<RegionDetailPage> {
  late BiblicalEra _currentEra;
  TerritoryRegion? _selectedTerritory;

  @override
  void initState() {
    super.initState();
    _currentEra = widget.initialEra ??
        (widget.region.relevantEras.isNotEmpty
            ? widget.region.relevantEras.first
            : BiblicalEra.judges);
  }

  void _changeEra(BiblicalEra era) {
    setState(() {
      _currentEra = era;
      _selectedTerritory = null;
    });
  }

  // 해당 영역에서 의미 있는 시대만 선택기에 노출
  List<BiblicalEra> get _filteredEras => widget.region.relevantEras;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : const Color(0xFFF7F9FC);
    const gold = Color(0xFFC9A84C);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded,
              color: gold, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(widget.region.icon, color: gold, size: 18),
            const SizedBox(width: 8),
            Text(widget.region.nameKo,
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: gold)),
          ],
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // ── 메인: 가나안은 12지파 placeholder, 그 외는 준비중 ──
          Expanded(
            child: widget.region.id == 'canaan'
                ? _CanaanPlaceholder(
                    isDark: isDark,
                    onTerritoryTap: (t) =>
                        setState(() => _selectedTerritory = t),
                  )
                : _ComingSoon(region: widget.region, isDark: isDark),
          ),
          // ── 하단: 그 영역에 의미 있는 시대만 필터 노출 ──
          if (_filteredEras.isNotEmpty) ...[
            const SizedBox(height: 8),
            _FilteredEraSelector(
              current: _currentEra,
              allowedEras: _filteredEras,
              isDark: isDark,
              onChanged: _changeEra,
            ),
            const SizedBox(height: 8),
          ],
          // ── 영토 디테일 패널 (가나안 + 지파 선택 시) ──
          if (_selectedTerritory != null)
            TerritoryDetailPanel(
              territory: _selectedTerritory!,
              isDark: isDark,
              onClose: () => setState(() => _selectedTerritory = null),
            ),
        ],
      ),
    );
  }
}

// ── 가나안 전용 placeholder: 12지파 색상 그리드 ──
class _CanaanPlaceholder extends StatelessWidget {
  final bool isDark;
  final ValueChanged<TerritoryRegion>? onTerritoryTap;
  const _CanaanPlaceholder({
    required this.isDark,
    this.onTerritoryTap,
  });

  @override
  Widget build(BuildContext context) {
    final tribes = judgesEraOverlay.territories;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('가나안 · 12지파',
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: text)),
          const SizedBox(height: 4),
          Text('여호수아 13~19장의 영토 분할',
              style: TextStyle(fontSize: 12, color: sub)),
          const SizedBox(height: 16),
          Text('칩을 탭하면 지파 상세를 볼 수 있어요 — 실제 지도 비주얼은 다음 업데이트에서',
              style: TextStyle(fontSize: 11, color: sub, height: 1.5)),
          const SizedBox(height: 14),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.05,
              ),
              itemCount: tribes.length,
              itemBuilder: (_, i) {
                final t = tribes[i];
                return _TribeChip(
                  territory: t,
                  isDark: isDark,
                  onTap: () => onTerritoryTap?.call(t),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TribeChip extends StatelessWidget {
  final TerritoryRegion territory;
  final bool isDark;
  final VoidCallback onTap;
  const _TribeChip({
    required this.territory,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;

    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: territory.fillColor.withOpacity(0.6), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: territory.fillColor.withOpacity(0.3),
                  border: Border.all(color: territory.fillColor, width: 2),
                ),
              ),
              const Spacer(),
              Text(
                territory.name,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: text,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (territory.meaning != null)
                Text(
                  '"${territory.meaning!}"',
                  style: TextStyle(fontSize: 10, color: sub),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── 다른 영역 — 준비중 ─────────────────────────────────
class _ComingSoon extends StatelessWidget {
  final MainMapRegion region;
  final bool isDark;
  const _ComingSoon({required this.region, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(region.icon, size: 72, color: region.themeColor),
            const SizedBox(height: 18),
            Text('${region.nameKo} 상세 지도',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: text)),
            const SizedBox(height: 6),
            Text(region.shortDesc,
                style: TextStyle(fontSize: 12, color: sub)),
            const SizedBox(height: 20),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: region.themeColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: region.themeColor.withOpacity(0.4)),
              ),
              child: Text('준비중',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: region.themeColor)),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 영역별 시대 필터 선택기 (일부 시대만) ────────────────
class _FilteredEraSelector extends StatelessWidget {
  final BiblicalEra current;
  final List<BiblicalEra> allowedEras;
  final bool isDark;
  final ValueChanged<BiblicalEra> onChanged;

  const _FilteredEraSelector({
    required this.current,
    required this.allowedEras,
    required this.isDark,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    // allowedEras만 필터링한 가상 EraSelector 효과:
    // — 전체 EraSelector의 칩 렌더 로직을 단순 Wrap으로 축약
    const gold = Color(0xFFC9A84C);
    final cardBg = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.white54 : Colors.black45;

    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: allowedEras.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final e = allowedEras[i];
          final info = EraInfo.byEra(e);
          final sel = e == current;
          return Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => onChanged(e),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: sel ? gold : cardBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: sel ? gold : (isDark ? Colors.white12 : Colors.black12),
                    width: sel ? 2 : 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(info.nameKo,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color:
                                sel ? const Color(0xFF0D1B2A) : text)),
                    Text(info.periodKo,
                        style: TextStyle(
                            fontSize: 9,
                            color: sel
                                ? const Color(0xFF0D1B2A).withOpacity(0.7)
                                : sub)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
