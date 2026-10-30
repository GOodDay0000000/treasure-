// lib/widgets/canaan_era_toggle.dart
//
// 가나안 상세 페이지 상단 3칩 시대 토글.
// 현재 선택 칩: 골드 배경 + 펄스 글로우.

import 'package:flutter/material.dart';
import '../data/map/canaan/canaan_eras.dart';

class CanaanEraToggle extends StatelessWidget {
  final CanaanEra current;
  final ValueChanged<CanaanEra> onChanged;
  final bool isDark;

  const CanaanEraToggle({
    super.key,
    required this.current,
    required this.onChanged,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    // 칩 내부 2줄 텍스트 + padding을 넉넉히 수용.
    // 13pt + 2 gap + 10pt 텍스트 + padding 14 + border 4 ≈ 46
    // 외부 vertical padding 4 * 2 = 8 → 총 54. 여유 있게 72.
    return SizedBox(
      height: 72,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        itemCount: CanaanEraInfo.all.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final info = CanaanEraInfo.all[i];
          return _EraChip(
            info: info,
            selected: info.era == current,
            isDark: isDark,
            onTap: () => onChanged(info.era),
          );
        },
      ),
    );
  }
}

class _EraChip extends StatefulWidget {
  final CanaanEraInfo info;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _EraChip({
    required this.info,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_EraChip> createState() => _EraChipState();
}

class _EraChipState extends State<_EraChip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFC9A84C);
    final info = widget.info;
    final bg = widget.isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final text =
        widget.isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = widget.isDark ? Colors.white54 : Colors.black45;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (_, __) {
            final glow = widget.selected ? 0.25 + _pulse.value * 0.35 : 0.0;
            return Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: widget.selected ? gold : bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: widget.selected
                      ? gold
                      : (widget.isDark ? Colors.white12 : Colors.black12),
                  width: widget.selected ? 2 : 1,
                ),
                boxShadow: widget.selected
                    ? [
                        BoxShadow(
                            color: gold.withOpacity(glow), blurRadius: 12),
                      ]
                    : null,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    info.nameKo,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: widget.selected
                          ? const Color(0xFF0D1B2A)
                          : text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    info.periodKo,
                    style: TextStyle(
                      fontSize: 10,
                      color: widget.selected
                          ? const Color(0xFF0D1B2A).withOpacity(0.72)
                          : sub,
                    ),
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
