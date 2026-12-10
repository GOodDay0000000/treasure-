// lib/pages/sheets/hymn_panel.dart
//
// 이 장 말씀에 바탕을 둔 찬송가 — 주석처럼 오른쪽에서 열리는 옆 패널.
// 가사·악보는 저작권 때문에 싣지 않고, 장 번호·제목·근거 구절과 유튜브 듣기 링크만.

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../l10n/app_strings.dart';
import '../../services/hymn_service.dart';

const _gold = Color(0xFFC9A84C);

Future<void> showHymnPanel(
  BuildContext context, {
  required String bookKey,
  required int chapter,
  int? highlightVerse,
  ValueChanged<int>? onOpenChapter,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '찬송 닫기',
    barrierColor: Colors.black.withValues(alpha: 0.35),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (ctx, _, __) {
      final w = MediaQuery.of(ctx).size.width;
      return Align(
        alignment: Alignment.centerRight,
        child: GestureDetector(
          onHorizontalDragEnd: (d) {
            if ((d.primaryVelocity ?? 0) > 250) Navigator.pop(ctx);
          },
          child: SizedBox(
            width: (w * 0.88).clamp(0.0, 460.0),
            height: double.infinity,
            child: HymnPanel(
              bookKey: bookKey,
              chapter: chapter,
              highlightVerse: highlightVerse,
              onOpenChapter: onOpenChapter,
            ),
          ),
        ),
      );
    },
    transitionBuilder: (_, anim, __, child) => SlideTransition(
      position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
          .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
      child: child,
    ),
  );
}

class HymnPanel extends StatelessWidget {
  final String bookKey;
  final int chapter;
  final int? highlightVerse;
  final ValueChanged<int>? onOpenChapter;

  const HymnPanel({
    super.key,
    required this.bookKey,
    required this.chapter,
    this.highlightVerse,
    this.onOpenChapter,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : Colors.white;
    final primary = Theme.of(context).colorScheme.primary;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    final divColor = isDark ? const Color(0xFF2C3E50) : const Color(0xFFE5E5EA);
    final bookName = BibleBookNames.get(bookKey, AppLocale.current);

    return Material(
      color: bg,
      borderRadius: const BorderRadius.horizontal(left: Radius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        left: false,
        child: Column(children: [
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.only(left: 20, right: 8),
            child: Row(children: [
              Icon(Icons.music_note_rounded, color: primary, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$bookName $chapter장 찬송',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold, color: text)),
                    const SizedBox(height: 2),
                    Text('이 말씀에 바탕을 둔 새찬송가 · 가사는 저작권 때문에 싣지 않아요',
                        style: TextStyle(fontSize: 11, color: sub)),
                  ],
                ),
              ),
              IconButton(
                tooltip: '닫기',
                icon: Icon(Icons.close_rounded, color: sub),
                onPressed: () => Navigator.pop(context),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: divColor),
          Expanded(
            child: FutureBuilder<List<ChapterHymn>>(
              future: HymnService().forChapter(bookKey, chapter),
              builder: (_, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                final all = snap.data ?? const <ChapterHymn>[];
                if (all.isEmpty) {
                  return _Empty(
                      bookKey: bookKey,
                      chapter: chapter,
                      onOpenChapter: onOpenChapter,
                      primary: primary,
                      sub: sub);
                }
                final hv = highlightVerse;
                bool hit(ChapterHymn c) => hv != null && c.ref.covers(hv);
                final focused = all.where(hit).toList();
                final rest = all.where((c) => !hit(c)).toList();
                final items = <Object>[
                  if (hv != null && focused.isEmpty) '$hv절과 이어진 찬송은 없어요 · 이 장 전체',
                  if (focused.isNotEmpty) '$hv절 찬송',
                  ...focused,
                  if (focused.isNotEmpty && rest.isNotEmpty) '이 장의 다른 찬송 ${rest.length}곡',
                  ...rest,
                ];
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final item = items[i];
                    if (item is String) {
                      return Padding(
                        padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
                        child: Text(item,
                            style: TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w700, color: sub)),
                      );
                    }
                    final c = item as ChapterHymn;
                    return HymnCard(
                      entry: c,
                      highlight: hit(c),
                      isDark: isDark,
                      primary: primary,
                      text: text,
                      sub: sub,
                    );
                  },
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

class HymnCard extends StatefulWidget {
  final ChapterHymn entry;
  final bool highlight, isDark;
  final Color primary, text, sub;
  const HymnCard({
    super.key,
    required this.entry,
    required this.highlight,
    required this.isDark,
    required this.primary,
    required this.text,
    required this.sub,
  });

  @override
  State<HymnCard> createState() => _HymnCardState();
}

class _HymnCardState extends State<HymnCard> {
  bool _showLyrics = false;

  Future<void> _listen() async {
    final ok = await launchUrl(widget.entry.hymn.listenUri,
        mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('유튜브를 열 수 없어요')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final h = w.entry.hymn, r = w.entry.ref;
    final range = r.v1 == r.v2 ? '${r.chapter}:${r.v1}' : '${r.chapter}:${r.v1}–${r.v2}';
    final origin = [
      if (h.enTitle != null) h.enTitle!,
      if (h.author != null) h.author!,
      if (h.year != null) '${h.year}',
    ].join(' · ');
    final numColor = w.isDark ? _gold : w.primary;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: w.highlight
            ? w.primary.withValues(alpha: w.isDark ? 0.15 : 0.08)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        border: w.highlight
            ? Border(left: BorderSide(color: w.primary, width: 3))
            : Border.all(color: w.sub.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: numColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text('${h.number}장',
                  style: TextStyle(
                      color: numColor, fontSize: 11.5, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(h.title,
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700, color: w.text, height: 1.3)),
            ),
          ]),
          const SizedBox(height: 6),
          Text('근거 말씀 $range',
              style: TextStyle(fontSize: 12, color: w.sub)),
          if (origin.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text('원곡 $origin',
                style: TextStyle(fontSize: 11.5, color: w.sub)),
          ],
          const SizedBox(height: 8),
          Row(children: [
            FilledButton.tonalIcon(
              onPressed: _listen,
              icon: const Icon(Icons.play_circle_outline_rounded, size: 18),
              label: const Text('유튜브에서 듣기'),
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
            const Spacer(),
            if (h.enLyrics != null)
              TextButton(
                onPressed: () => setState(() => _showLyrics = !_showLyrics),
                child: Text(_showLyrics ? '원곡 가사 접기' : '원곡 가사',
                    style: const TextStyle(fontSize: 12)),
              ),
          ]),
          if (_showLyrics && h.enLyrics != null) ...[
            const SizedBox(height: 4),
            Text(h.enLyrics!,
                style: TextStyle(fontSize: 12.5, color: w.sub, height: 1.6)),
            const SizedBox(height: 4),
            Text('영어 원곡 첫 절 (공개 도메인)',
                style: TextStyle(fontSize: 10.5, color: w.sub.withValues(alpha: 0.8))),
          ],
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final String bookKey;
  final int chapter;
  final ValueChanged<int>? onOpenChapter;
  final Color primary, sub;
  const _Empty({
    required this.bookKey,
    required this.chapter,
    required this.onOpenChapter,
    required this.primary,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<int>>(
      future: HymnService().chaptersOf(bookKey),
      builder: (_, snap) {
        final have = [...?snap.data]
          ..sort((a, b) => (a - chapter).abs().compareTo((b - chapter).abs()));
        final nearby = have.take(6).toList()..sort();
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.music_off_rounded, size: 48, color: sub.withValues(alpha: 0.5)),
              const SizedBox(height: 12),
              Text('이 장과 이어진 찬송가는 아직 없어요',
                  style: TextStyle(color: sub, fontSize: 15, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text('말씀에 바탕을 둔 찬송가를 조금씩 채우고 있어요.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: sub, fontSize: 12.5, height: 1.6)),
              if (nearby.isNotEmpty && onOpenChapter != null) ...[
                const SizedBox(height: 18),
                Text('이 책에서 찬송이 있는 장', style: TextStyle(color: sub, fontSize: 12)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final c in nearby)
                      ActionChip(
                        label: Text('$c장'),
                        labelStyle: TextStyle(color: primary, fontWeight: FontWeight.w600),
                        onPressed: () => onOpenChapter!(c),
                      ),
                  ],
                ),
              ],
            ]),
          ),
        );
      },
    );
  }
}
