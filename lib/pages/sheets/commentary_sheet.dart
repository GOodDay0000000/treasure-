// lib/pages/sheets/commentary_sheet.dart

import 'package:flutter/material.dart';
import '../../services/commentary_service.dart';
import '../../services/experience_service.dart';
import '../../l10n/app_strings.dart';
import 'illustration_view.dart';

/// 특정 장의 주석을 보여주는 DraggableScrollableSheet.
///
/// 사용:
///   showModalBottomSheet(
///     context: context,
///     backgroundColor: Colors.transparent,
///     isScrollControlled: true,
///     builder: (_) => CommentarySheet(
///       bookKey: 'genesis', chapter: 1, highlightVerse: 3),
///   );
class CommentarySheet extends StatelessWidget {
  final String bookKey;
  final int chapter;
  final int? highlightVerse;
  /// 읽는 번역본 — 주석의 절 번호를 이 번역본에 맞춘다. 없으면 지금 읽는 번역본('last_version').
  final String? version;
  /// 주석이 없는 장일 때 가까운 '주석 있는 장'으로 이동.
  final ValueChanged<int>? onOpenChapter;

  /// true면 오른쪽에서 열리는 옆 패널 모양 (showCommentaryPanel).
  final bool side;

  const CommentarySheet({
    super.key,
    required this.bookKey,
    required this.chapter,
    this.highlightVerse,
    this.version,
    this.onOpenChapter,
    this.side = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : Colors.white;
    if (side) {
      // 오른쪽 옆 패널: 화면 높이 전체, 왼쪽 모서리만 둥글게
      return Material(
        color: bg,
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          left: false,
          child: _content(context, null, isDark, bg),
        ),
      );
    }
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, ctrl) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: _content(context, ctrl, isDark, bg),
      ),
    );
  }

  Widget _content(
      BuildContext context, ScrollController? ctrl, bool isDark, Color bg) {
    final primary = Theme.of(context).colorScheme.primary;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    final divColor = isDark ? const Color(0xFF2C3E50) : const Color(0xFFE5E5EA);
    final bookName = BibleBookNames.get(bookKey, AppLocale.current);

    return Column(
          children: [
            if (!side) ...[
              const SizedBox(height: 10),
              Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: sub.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ] else
              const SizedBox(height: 6),
            const SizedBox(height: 12),
            // 헤더
            Padding(
              padding: EdgeInsets.only(left: 20, right: side ? 8 : 20),
              child: Row(children: [
                Icon(Icons.menu_book_rounded, color: primary, size: 22),
                const SizedBox(width: 10),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$bookName $chapter장 주석',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: text)),
                    const SizedBox(height: 2),
                    FutureBuilder<ChapterCommentary?>(
                      future: CommentaryService().getChapter(bookKey, chapter, version: version),
                      builder: (_, snap) => Text(
                          _sourceLabel(snap.data),
                          style: TextStyle(fontSize: 11, color: sub)),
                    ),
                  ],
                )),
                if (side)
                  IconButton(
                    tooltip: '닫기',
                    icon: Icon(Icons.close_rounded, color: sub),
                    onPressed: () => Navigator.pop(context),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            Divider(height: 1, color: divColor),
            // 본문
            Expanded(
              child: FutureBuilder<ChapterCommentary?>(
                future: CommentaryService().getChapter(bookKey, chapter, version: version),
                builder: (_, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(
                        child: CircularProgressIndicator());
                  }
                  final ch = snap.data;
                  final strip = ChapterIllustrationStrip(
                      bookKey: bookKey, chapter: chapter, highlightVerse: highlightVerse);
                  if (ch == null) {
                    return Column(
                      children: [
                        Padding(padding: const EdgeInsets.fromLTRB(20, 14, 20, 0), child: strip),
                        Expanded(child: _EmptyChapter(
                      bookKey: bookKey,
                      chapter: chapter,
                      onOpenChapter: onOpenChapter,
                      primary: primary,
                      sub: sub,
                    ))],
                    );
                  }
                  // 고른 절의 주석을 맨 위에, 나머지는 장 순서대로.
                  final all = ch.sortedEntries();
                  final focused = all.where((e) => _matchHighlight(e.key)).toList();
                  final rest = focused.isEmpty
                      ? all
                      : all.where((e) => !_matchHighlight(e.key)).toList();
                  final hv = highlightVerse;
                  final items = <Object>[
                    strip,
                    if (hv != null && focused.isEmpty) '$hv절에는 주석이 없어요 · 이 장 전체 주석',
                    if (focused.isNotEmpty) '$hv절 주석',
                    ...focused,
                    if (focused.isNotEmpty && rest.isNotEmpty) '이 장의 다른 주석 ${rest.length}개',
                    ...rest,
                  ];
                  return ListView.separated(
                    controller: ctrl,
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
                    itemCount: items.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: 14),
                    itemBuilder: (_, i) {
                      final item = items[i];
                      if (item is Widget) return item;
                      if (item is String) {
                        return Padding(
                          padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
                          child: Text(item,
                              style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: sub)),
                        );
                      }
                      final e = item as MapEntry<String, String>;
                      final isHighlight = _matchHighlight(e.key);
                      return _VerseEntry(
                        label: e.key,
                        body: e.value,
                        // 한글 요약이 보일 때만 영어 원문을 접어서 제공
                        original: ch.isKorean(e.key) ? ch.verses[e.key] : null,
                        note: ch.notes[e.key],
                        attribution: _attributionLabel(ch.attributions[e.key]),
                        isHighlight: isHighlight,
                        primary: primary,
                        text: text,
                        sub: sub,
                        isDark: isDark,
                      );
                    },
                  );
                },
              ),
            ),
          ],
        );
  }

  static const _fatherNames = {
    'John Chrysostom': '요한 크리소스토무스',
    'Augustine of Hippo': '아우구스티누스',
    'Gregory the Dialogist': '대 그레고리우스',
    'Bede': '비드',
    'Cyril of Alexandria': '알렉산드리아의 키릴로스',
    'Tertullian': '테르툴리아누스',
    'Ambrose of Milan': '암브로시우스',
    'Jerome': '히에로니무스',
    'Theophylact of Ohrid': '테오필락트',
    'Origen of Alexandria': '오리게네스',
    'Irenaeus': '이레나이우스',
    'Theodoret of Cyrus': '테오도레투스',
    'Matthew Henry': '매튜 헨리',
  };

  static const _workNames = {
    'Commentary on the Whole Bible': '성경 주석 (1706–1721)',
  };

  /// 헤더 아래 출처 한 줄 — 장마다 주석 출처가 다르다.
  static String _sourceLabel(ChapterCommentary? ch) {
    if (ch == null) return '교부 주석 · 매튜 헨리 주석 (공개 도메인)';
    if (ch.source.startsWith('Matthew Henry')) {
      return '매튜 헨리 주석 · 한글 요약 (원문: 1706–1721, 공개 도메인)';
    }
    return '교부 주석 · 한글 요약 (원문: 19세기 공개 도메인 영역본)';
  }

  /// "Augustine of Hippo|Tractates on John 11" → "아우구스티누스 · Tractates on John 11"
  String? _attributionLabel(String? raw) {
    if (raw == null) return null;
    final bar = raw.indexOf('|');
    if (bar < 0) return raw;
    final father = raw.substring(0, bar);
    final work = raw.substring(bar + 1);
    return '${_fatherNames[father] ?? father} · ${_workNames[work] ?? work}';
  }

  bool _matchHighlight(String key) {
    final hv = highlightVerse;
    return hv != null && ChapterCommentary.keyCovers(key, hv);
  }
}

/// 주석을 오른쪽에서 밀려 나오는 옆 패널로 연다.
/// 바깥을 누르거나, 오른쪽으로 밀거나, 닫기 버튼으로 닫는다.
Future<void> showCommentaryPanel(
  BuildContext context, {
  required String bookKey,
  required int chapter,
  int? highlightVerse,
  String? version,
  ValueChanged<int>? onOpenChapter,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '주석 닫기',
    barrierColor: Colors.black.withValues(alpha: 0.35),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (ctx, _, __) {
      final w = MediaQuery.of(ctx).size.width;
      return Align(
        alignment: Alignment.centerRight,
        child: GestureDetector(
          // 오른쪽으로 밀면 닫기
          onHorizontalDragEnd: (d) {
            if ((d.primaryVelocity ?? 0) > 250) Navigator.pop(ctx);
          },
          child: SizedBox(
            width: (w * 0.88).clamp(0.0, 460.0),
            height: double.infinity,
            child: CommentarySheet(
              bookKey: bookKey,
              chapter: chapter,
              highlightVerse: highlightVerse,
              version: version,
              onOpenChapter: onOpenChapter,
              side: true,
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

/// 주석이 없는 장 — 같은 책에서 가까운 '주석 있는 장'을 보여 준다.
class _EmptyChapter extends StatelessWidget {
  final String bookKey;
  final int chapter;
  final ValueChanged<int>? onOpenChapter;
  final Color primary, sub;
  const _EmptyChapter({
    required this.bookKey,
    required this.chapter,
    required this.onOpenChapter,
    required this.primary,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, Set<int>>>(
      future: CommentaryService().loadIndex(),
      builder: (_, snap) {
        final have = (snap.data?[bookKey] ?? const <int>{}).toList()
          ..sort((a, b) => (a - chapter).abs().compareTo((b - chapter).abs()));
        final nearby = have.take(6).toList()..sort();
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.inbox_rounded, size: 48, color: sub.withValues(alpha: 0.5)),
                const SizedBox(height: 12),
                Text('이 장은 아직 주석이 없어요',
                    style: TextStyle(color: sub, fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text('공개 도메인 주석을 조금씩 채우고 있어요.\n장 고르기에서 점이 찍힌 장은 주석이 있어요.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: sub, fontSize: 12.5, height: 1.6)),
                if (nearby.isNotEmpty && onOpenChapter != null) ...[
                  const SizedBox(height: 18),
                  Text('이 책에서 주석이 있는 가까운 장',
                      style: TextStyle(color: sub, fontSize: 12)),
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
              ],
            ),
          ),
        );
      },
    );
  }
}

class _VerseEntry extends StatefulWidget {
  final String label, body;
  final String? original;     // 한글 요약일 때의 영어 원문
  final String? note;         // 편집 주
  final String? attribution;
  final bool isHighlight, isDark;
  final Color primary, text, sub;

  const _VerseEntry({
    required this.label,
    required this.body,
    this.original,
    this.note,
    this.attribution,
    required this.isHighlight,
    required this.isDark,
    required this.primary,
    required this.text,
    required this.sub,
  });

  @override
  State<_VerseEntry> createState() => _VerseEntryState();
}

class _VerseEntryState extends State<_VerseEntry> {
  bool _showOriginal = false;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final isHighlight = w.isHighlight, isDark = w.isDark;
    final primary = w.primary, text = w.text, sub = w.sub;
    final label = w.label, body = w.body, attribution = w.attribution;
    final original = w.original;
    final bg = isHighlight
        ? primary.withOpacity(isDark ? 0.15 : 0.08)
        : Colors.transparent;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: isHighlight
            ? Border(left: BorderSide(color: primary, width: 3))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: primary.withOpacity(0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text('$label절',
                style: TextStyle(
                    color: primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 8),
          Text(body,
              style: TextStyle(
                  fontSize: 13.5,
                  color: text,
                  height: 1.65)),
          if (attribution != null) ...[
            const SizedBox(height: 6),
            Text('— $attribution',
                style: TextStyle(fontSize: 11.5, color: sub)),
          ],
          if (w.note != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: primary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('편집 주 · ${w.note}',
                  style: TextStyle(fontSize: 12, color: text, height: 1.5)),
            ),
          ],
          if (original != null) ...[
            const SizedBox(height: 6),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _showOriginal = !_showOriginal),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(_showOriginal ? '원문 접기' : '원문 보기',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: primary)),
              ),
            ),
            if (_showOriginal)
              Text(original,
                  style: TextStyle(fontSize: 12.5, color: sub, height: 1.6)),
          ],
        ],
      ),
    );
  }
}

// ── 장 고르기 화면용: 주석 있는 장 표시 ─────────────────────────
const _commentaryGold = Color(0xFFC9A84C);

/// 장 번호 + (주석 있으면) 아래 작은 금색 점.
/// 장 고르기 격자에 필요한 표시: 주석 있는 장(책별)과 이미 펼쳐 본 장("book:chapter").
Future<({Map<String, Set<int>> commentary, Set<String> read})> loadChapterMarks() async {
  final results = await Future.wait([
    CommentaryService().loadIndex(),
    ExperienceService.getReadChapters(),
  ]);
  return (
    commentary: results[0] as Map<String, Set<int>>,
    read: results[1] as Set<String>,
  );
}

/// 한 권에서 펼쳐 본 장 번호들.
Set<int> readChaptersOf(Set<String> read, String bookKey) => {
      for (final k in read)
        if (k.startsWith('$bookKey:')) int.tryParse(k.substring(bookKey.length + 1)) ?? 0,
    }..remove(0);

class ChapterCellLabel extends StatelessWidget {
  final int chapter;
  final double fontSize;
  final bool hasCommentary, bold;
  final bool read;            // 펼쳐 본 장 — 종이 성경의 손때처럼 작게 표시
  final Color color;
  const ChapterCellLabel({
    super.key,
    required this.chapter,
    required this.fontSize,
    required this.hasCommentary,
    required this.color,
    this.bold = false,
    this.read = false,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(alignment: Alignment.center, children: [
      Text('$chapter',
          style: TextStyle(
              fontSize: fontSize,
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              color: color)),
      if (read)
        Positioned(
          top: 5,
          right: 6,
          child: Icon(Icons.check_rounded, size: 12, color: _readMark),
        ),
      if (hasCommentary)
        Positioned(
          bottom: 8,
          child: Container(
            width: 5, height: 5,
            decoration: const BoxDecoration(
                color: _commentaryGold, shape: BoxShape.circle),
          ),
        ),
    ]);
  }
}

const _readMark = Color(0xFF6B9E7A);

/// 격자 위 안내 줄: "• 주석 있는 장 12 / 50    ✓ 읽은 장 3".
class CommentaryLegend extends StatelessWidget {
  final int count, total;
  final int readCount;
  const CommentaryLegend({super.key, required this.count, required this.total, this.readCount = 0});

  @override
  Widget build(BuildContext context) {
    const sub = Color(0xFF8E8E93);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        Container(
          width: 6, height: 6,
          decoration: const BoxDecoration(color: _commentaryGold, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(count == 0
                ? '이 책은 아직 주석이 없어요'
                : count >= total
                    ? '모든 장에 주석이 있어요'
                    : '주석 있는 장 $count / $total',
            style: const TextStyle(fontSize: 12, color: sub)),
        const Spacer(),
        if (readCount > 0) ...[
          const Icon(Icons.check_rounded, size: 13, color: _readMark),
          const SizedBox(width: 3),
          Text(readCount == total ? '다 읽은 책' : '읽은 장 $readCount',
              style: const TextStyle(fontSize: 12, color: sub)),
        ],
      ]),
    );
  }
}
