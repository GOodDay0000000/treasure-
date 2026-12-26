// lib/pages/sheets/cross_reference_sheet.dart
//
// 특정 구절의 교차참조 목록을 보여주는 바텀 시트.
// 탭하면 onSelect(ref) 콜백 호출 — 부모가 네비게이션 처리.

import 'package:flutter/material.dart';
import '../../services/cross_reference_service.dart';
import '../../services/verse_numbering.dart';
import '../../l10n/app_strings.dart';

class CrossReferenceSheet extends StatefulWidget {
  final String version;      // 현재 번역본
  final String bookKey;
  final int chapter;
  final int verse;
  final void Function(CrossRef) onSelect;

  const CrossReferenceSheet({
    super.key,
    required this.version,
    required this.bookKey,
    required this.chapter,
    required this.verse,
    required this.onSelect,
  });

  @override
  State<CrossReferenceSheet> createState() => _CrossReferenceSheetState();
}

class _CrossReferenceSheetState extends State<CrossReferenceSheet> {
  // 참조와 본문을 한 번만 읽는다 (자료의 KJV 절 번호 → 이 번역본 절 번호, 말씀 없는 참조는 뺌)
  late final Future<List<CrossRefCard>> _cards = CrossReferenceService()
      .getCards(widget.version, widget.bookKey, widget.chapter, widget.verse);

  @override
  Widget build(BuildContext context) {
    final version = widget.version, bookKey = widget.bookKey;
    final chapter = widget.chapter;
    final onSelect = widget.onSelect;
    // 합쳐진 절이면 '7:8–9'처럼 함께 다루는 범위를 그대로 밝힌다
    final verse = VerseNumbering.sourceSpan(
            version, bookKey, chapter, widget.verse)
        .label;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : Colors.white;
    final primary = Theme.of(context).colorScheme.primary;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    final divColor = isDark ? const Color(0xFF2C3E50) : const Color(0xFFE5E5EA);
    final cardBg = isDark ? const Color(0xFF16213E) : const Color(0xFFF7F9FC);
    final bookName = BibleBookNames.get(bookKey, AppLocale.current);

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.35,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, ctrl) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                color: sub.withOpacity(0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(children: [
                Icon(Icons.hub_rounded, color: primary, size: 22),
                const SizedBox(width: 10),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('교차 참조',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: text)),
                    const SizedBox(height: 2),
                    Text('$bookName $chapter:$verse 과 연결된 구절',
                        style: TextStyle(fontSize: 11, color: sub)),
                    // CC BY 4.0 조건: 출처 표시
                    Text('출처: OpenBible.info (CC BY 4.0)',
                        style: TextStyle(fontSize: 10, color: sub)),
                  ],
                )),
              ]),
            ),
            const SizedBox(height: 12),
            Divider(height: 1, color: divColor),
            Expanded(
              child: FutureBuilder<List<CrossRefCard>>(
                future: _cards,
                builder: (_, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final refs = snap.data ?? const [];
                  if (refs.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.link_off_rounded,
                                size: 48, color: sub.withOpacity(0.5)),
                            const SizedBox(height: 12),
                            Text('이 구절의 교차참조가 없어요',
                                style: TextStyle(color: sub, fontSize: 14)),
                          ],
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    controller: ctrl,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
                    itemCount: refs.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) => _RefCard(
                      card: refs[i],
                      cardBg: cardBg,
                      primary: primary,
                      text: text,
                      sub: sub,
                      onTap: () => onSelect(refs[i].ref),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RefCard extends StatelessWidget {
  final CrossRefCard card;
  final Color cardBg, primary, text, sub;
  final VoidCallback onTap;

  const _RefCard({
    required this.card,
    required this.cardBg,
    required this.primary,
    required this.text,
    required this.sub,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ref = card.ref;
    final bookName = BibleBookNames.get(ref.bookKey, AppLocale.current);
    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.arrow_forward_rounded, size: 14, color: primary),
              const SizedBox(width: 8),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$bookName ${ref.chapter}:${ref.verseLabel}',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: primary)),
                  const SizedBox(height: 4),
                  // 장을 불러오지 못하면 말씀처럼 보이지 않게 안내 글로
                  card.failed
                      ? Text('불러올 수 없어요',
                          style: TextStyle(fontSize: 12, color: sub, height: 1.5))
                      : Text(card.text ?? '',
                          style: TextStyle(
                              fontSize: 12, color: text, height: 1.5),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis),
                ],
              )),
              Icon(Icons.chevron_right_rounded, color: sub, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
