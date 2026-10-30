// lib/widgets/territory_detail_panel.dart
//
// 영토 탭 시 하단에서 슬라이드 업되는 디테일 패널.
// 색상 칩 + 히브리어/의미 + 설명 + 도시 목록 + 성경 이동 버튼.
//
// 구조: AnimatedSlide(bottom sheet 모방) + Material.

import 'package:flutter/material.dart';
import '../data/map/era_overlay_data.dart';

class TerritoryDetailPanel extends StatelessWidget {
  final TerritoryRegion territory;
  final VoidCallback onClose;
  final ValueChanged<String>? onCityTap;
  final VoidCallback? onOpenBible;
  final bool isDark;

  const TerritoryDetailPanel({
    super.key,
    required this.territory,
    required this.onClose,
    required this.isDark,
    this.onCityTap,
    this.onOpenBible,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF0D1B2A) : Colors.white;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? const Color(0xFF7A90A4) : Colors.grey.shade600;
    final chipBg = isDark ? const Color(0xFF1B2D3F) : const Color(0xFFF2F4F7);
    const gold = Color(0xFFC9A84C);

    return Material(
      color: Colors.transparent,
      child: Container(
        margin: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bg.withOpacity(0.97),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: territory.fillColor.withOpacity(0.5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.4 : 0.12),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 10, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── 드래그 핸들 + 닫기 ─────────────────
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: sub.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // ── 헤더: 색상칩 + 이름 + 닫기 ──────────
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: territory.fillColor.withOpacity(0.25),
                        border: Border.all(
                          color: territory.fillColor,
                          width: 2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            territory.name,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: text,
                            ),
                          ),
                          if (territory.hebrew != null ||
                              territory.meaning != null) ...[
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                if (territory.hebrew != null)
                                  Text(
                                    territory.hebrew!,
                                    textDirection: TextDirection.rtl,
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: sub,
                                    ),
                                  ),
                                if (territory.hebrew != null &&
                                    territory.meaning != null)
                                  Text('  ·  ',
                                      style:
                                          TextStyle(fontSize: 13, color: sub)),
                                if (territory.meaning != null)
                                  Text(
                                    '"${territory.meaning!}"',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: gold,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: sub),
                      onPressed: onClose,
                      tooltip: '닫기',
                    ),
                  ],
                ),
                // ── 설명 ──────────────────────────────
                if (territory.shortDesc != null) ...[
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      territory.shortDesc!,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.55,
                        color: text,
                      ),
                    ),
                  ),
                ],
                // ── 주요 도시 ────────────────────────
                if (territory.cities.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      '주요 도시',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: sub,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: territory.cities.map((c) {
                      final isCapital = c == territory.capitalCity;
                      return GestureDetector(
                        onTap: onCityTap == null ? null : () => onCityTap!(c),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: isCapital
                                ? gold.withOpacity(0.18)
                                : chipBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isCapital
                                  ? gold.withOpacity(0.5)
                                  : (isDark
                                      ? Colors.white12
                                      : Colors.black12),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isCapital) ...[
                                Icon(Icons.star_rounded,
                                    size: 12, color: gold),
                                const SizedBox(width: 3),
                              ],
                              Text(
                                c,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: isCapital ? gold : text,
                                  fontWeight: isCapital
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                // ── 성경 보기 버튼 ────────────────────
                if (onOpenBible != null && territory.bookKey != null) ...[
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: onOpenBible,
                        icon: const Icon(Icons.menu_book_rounded, size: 16),
                        label: const Text('관련 성경 보기'),
                        style: FilledButton.styleFrom(
                          backgroundColor: gold,
                          foregroundColor: const Color(0xFF0D1B2A),
                          padding:
                              const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
