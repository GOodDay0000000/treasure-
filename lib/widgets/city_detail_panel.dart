// lib/widgets/city_detail_panel.dart
//
// 도시 디테일 content 빌더 — TreasureDetailSheet.show()로 열린다.
// 내부 스크롤/드래그/배경은 TreasureDetailSheet가 담당하므로
// 이 파일은 본문 위젯 + 진입점(showCityDetail)만 제공.

import 'package:flutter/material.dart';
import '../data/map/canaan/canaan_cities.dart';
import '../l10n/app_strings.dart';
import '../pages/bible_read_page.dart';
import '../pages/book_select_page.dart';
import 'treasure_detail_sheet.dart';

/// 도시 탭 시 호출.
/// showModalBottomSheet + DraggableScrollableSheet로 하단에서 뜨고,
/// 아래쪽은 barrier로 지도가 비쳐 보임.
Future<void> showCityDetail(BuildContext context, CanaanCity city) {
  final subtitleParts = <String>[];
  if (city.nameHe != null) subtitleParts.add(city.nameHe!);
  if (city.meaning != null) subtitleParts.add('"${city.meaning!}"');
  return TreasureDetailSheet.show(
    context,
    title: city.nameKo,
    subtitle: subtitleParts.isEmpty ? null : subtitleParts.join('  ·  '),
    leadingIcon: Icons.anchor_rounded,
    content: _CityContent(city: city),
  );
}

class _CityContent extends StatelessWidget {
  final CanaanCity city;
  const _CityContent({required this.city});

  void _openBook(BuildContext context, String bookKey) {
    final bookName = BibleBookNames.get(bookKey, AppLocale.current);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BibleReadPage(
          version: 'krv',
          bookKey: bookKey,
          bookName: bookName,
          chapter: 1,
          totalChapters: BookSelectPage.getChapterCount(bookKey),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text =
        isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? const Color(0xFF7A90A4) : Colors.grey.shade600;
    final chipBg =
        isDark ? const Color(0xFF0D1B2A) : const Color(0xFFF2E6D0);
    const gold = Color(0xFFC9A84C);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 짧은 설명
        Text(
          city.shortDesc,
          style: TextStyle(fontSize: 14, color: text, height: 1.55),
        ),
        // 주요 사건
        if (city.biblicalEvents.isNotEmpty) ...[
          const SizedBox(height: 18),
          _SectionLabel('📖 주요 사건', sub: sub),
          const SizedBox(height: 6),
          ...city.biblicalEvents.map(
            (e) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('•  ',
                      style: TextStyle(fontSize: 13, color: gold)),
                  Expanded(
                    child: Text(
                      e,
                      style: TextStyle(
                          fontSize: 13, color: text, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        // 관련 성경
        if (city.relatedBookKeys.isNotEmpty) ...[
          const SizedBox(height: 18),
          _SectionLabel('📚 관련 성경', sub: sub),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: city.relatedBookKeys.map((k) {
              final name = BibleBookNames.get(k, AppLocale.current);
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _openBook(context, k),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: chipBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: gold.withOpacity(0.4)),
                    ),
                    child: Text(
                      name,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: gold,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => _openBook(context, city.relatedBookKeys.first),
              icon: const Icon(Icons.menu_book_rounded, size: 16),
              label: const Text('관련 성경으로 이동'),
              style: FilledButton.styleFrom(
                backgroundColor: gold,
                foregroundColor: const Color(0xFF0D1B2A),
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  final Color sub;
  const _SectionLabel(this.text, {required this.sub});

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: sub,
          letterSpacing: 0.5,
        ),
      );
}
