// lib/widgets/era_selector.dart
//
// 보물지도 상단 시대 선택기 — 가로 스크롤 칩 리스트.
// 현재 시대는 골드 배경 + 펄스 글로우. 미구현 시대는 흐리게 + '준비중' 뱃지.

import 'package:flutter/material.dart';
import '../data/map/eras.dart';

class EraSelector extends StatelessWidget {
  /// null이면 어떤 시대도 강조되지 않은 상태 — 모든 칩이 기본 모양.
  final BiblicalEra? current;
  final ValueChanged<BiblicalEra> onEraChanged;
  final bool isDark;

  const EraSelector({
    super.key,
    required this.current,
    required this.onEraChanged,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 72,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        itemCount: EraInfo.all.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final info = EraInfo.all[i];
          return _EraChip(
            info: info,
            selected: info.era == current,
            isDark: isDark,
            onTap: () => onEraChanged(info.era),
          );
        },
      ),
    );
  }
}

class _EraChip extends StatefulWidget {
  final EraInfo info;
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
    final enabled = info.implemented;

    final bg = widget.isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final textColor = widget.isDark
        ? (enabled ? const Color(0xFFE8E3D8) : Colors.white38)
        : (enabled ? const Color(0xFF1A1A1A) : Colors.black38);
    final subColor = widget.isDark ? Colors.white54 : Colors.black45;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (_, __) {
            final glow = widget.selected ? 0.25 + _pulse.value * 0.35 : 0.0;
            return Opacity(
              opacity: enabled || widget.selected ? 1.0 : 0.55,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 8),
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
                              color: gold.withOpacity(glow), blurRadius: 12)
                        ]
                      : null,
                ),
                // 이름은 단독 Text로 두어야 "분열왕국" 같은 긴 이름이
                // 같은 Row의 "준비중" 배지에 끌려 잘리지 않음.
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      info.nameKo,
                      maxLines: 1,
                      overflow: TextOverflow.visible,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: widget.selected
                            ? const Color(0xFF0D1B2A)
                            : textColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          info.periodKo,
                          style: TextStyle(
                            fontSize: 10,
                            color: widget.selected
                                ? const Color(0xFF0D1B2A).withOpacity(0.72)
                                : subColor,
                          ),
                        ),
                        if (!enabled) ...[
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: widget.selected
                                  ? const Color(0xFF0D1B2A).withOpacity(0.18)
                                  : subColor.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '준비중',
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w700,
                                color: widget.selected
                                    ? const Color(0xFF0D1B2A).withOpacity(0.7)
                                    : subColor,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
