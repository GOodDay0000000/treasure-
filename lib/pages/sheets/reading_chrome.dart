// lib/pages/sheets/reading_chrome.dart
//
// 본문 화면의 버튼들 (2026-12-10 새 배치).
// 읽는 동안엔 지금 자리를 보여 주는 작은 알약만, 여백을 탭하면 떠 있는 막대
// [성경] [듣기] [⋯] — 애플 북스의 읽기 메뉴 · iOS 26 떠 있는 막대에서 따옴.
// 장 끝에는 '이 장과 함께'(찬송·주석 미리보기)와 다음 장 카드 — 스포티파이 가사 카드 ·
// 유튜브 댓글 미리보기에서 따옴.

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/commentary_service.dart';
import '../../services/hymn_service.dart';

const _gold = Color(0xFFC9A84C);

enum ReadingMenuItem {
  hymns,
  commentary,
  ribbons,
  pen,
  search,
  viewSettings,
  verseMemos,
  marginNotes,
  meditation,
  help,
}

Color _surface(bool isDark) => isDark ? const Color(0xFF1B2D3F) : Colors.white;
Color _hair(bool isDark) =>
    isDark ? const Color(0xFF2C3E50) : const Color(0xFFE2DED6);
Color _ink(bool isDark) =>
    isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
Color _sub(bool isDark) =>
    isDark ? const Color(0xFF9AAABB) : const Color(0xFF6B6B70);

/// 아래 가운데에 떠 있는 막대. 접히면 '28:12' 알약.
class ReadingFloatingBar extends StatelessWidget {
  final bool expanded, isDark;
  final Color primary;
  final String position;
  final int hymnCount, commentaryCount;
  final VoidCallback onExpand, onBible, onListen, onCommentary, onRibbons;
  final ValueChanged<ReadingMenuItem> onMenu;

  const ReadingFloatingBar({
    super.key,
    required this.expanded,
    required this.isDark,
    required this.primary,
    required this.position,
    required this.hymnCount,
    required this.commentaryCount,
    required this.onExpand,
    required this.onBible,
    required this.onListen,
    required this.onCommentary,
    required this.onRibbons,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: Tween(begin: 0.9, end: 1.0).animate(anim), child: child),
      ),
      child: expanded ? _bar(context) : _pill(),
    );
  }

  Widget _shell({required Widget child, Key? key}) => Material(
        key: key,
        color: _surface(isDark),
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: isDark ? 0.5 : 0.18),
        shape: StadiumBorder(side: BorderSide(color: _hair(isDark), width: 0.6)),
        clipBehavior: Clip.antiAlias,
        child: child,
      );

  Widget _pill() => _shell(
        key: const ValueKey('pill'),
        child: InkWell(
          onTap: onExpand,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 7, 14, 7),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.menu_book_rounded, size: 15, color: _sub(isDark)),
              const SizedBox(width: 6),
              Text(position,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _sub(isDark),
                      fontFeatures: const [FontFeature.tabularFigures()])),
            ]),
          ),
        ),
      );

  Widget _bar(BuildContext context) {
    final fg = _ink(isDark);
    return _shell(
      key: const ValueKey('bar'),
      child: SizedBox(
        height: 58,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(width: 6),
          _BarButton(icon: Icons.auto_stories_rounded, label: '성경', color: fg, onTap: onBible),
          _BarButton(
              icon: Icons.headphones_rounded,
              label: '듣기',
              color: fg,
              dot: hymnCount > 0,
              onTap: onListen),
          _BarButton(
              icon: Icons.menu_book_rounded,
              label: '주석',
              color: commentaryCount > 0 ? fg : _sub(isDark).withValues(alpha: 0.6),
              count: commentaryCount,
              onTap: onCommentary),
          _BarButton(icon: Icons.bookmarks_rounded, label: '책갈피', color: fg, onTap: onRibbons),
          _BarButton(
            icon: Icons.more_horiz_rounded,
            label: '더 보기',
            color: fg,
            onTap: () async {
              final v = await showReadingMenuSheet(context, isDark: isDark, primary: primary);
              if (v != null) onMenu(v);
            },
          ),
          const SizedBox(width: 6),
        ]),
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final int count;
  final bool dot;
  const _BarButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.count = 0,
    this.dot = false,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: SizedBox(
          width: 58,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Badge(
              isLabelVisible: count > 0 || dot,
              label: count > 0 ? Text('$count', style: const TextStyle(fontSize: 9.5)) : null,
              smallSize: 7,
              backgroundColor: _gold,
              textColor: const Color(0xFF1A1A1A),
              offset: count > 0 ? const Offset(9, -5) : null,
              child: Icon(icon, size: 22, color: color),
            ),
            const SizedBox(height: 3),
            Text(label,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
          ]),
        ),
      );
}

/// 듣기: 말씀 듣기 + 이 장 찬송 + CCM 찾기를 한곳에 (스포티파이 '다음 재생'처럼).
/// 찬송·CCM 녹음은 앱에 넣지 않고 유튜브 검색으로 연다 (저작권).
Future<void> showListenSheet(
  BuildContext context, {
  required bool isDark,
  required Color primary,
  required String bookName,
  required int chapter,
  required int topVerse,
  required List<ChapterHymn> hymns,
  required ValueChanged<int> onListenWord,
  required VoidCallback onOpenHymns,
}) {
  final fg = _ink(isDark), sub = _sub(isDark);
  final accent = isDark ? _gold : primary;
  final card = isDark ? const Color(0xFF16273A) : const Color(0xFFF5F2EC);

  Future<void> open(BuildContext ctx, Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && ctx.mounted) {
      ScaffoldMessenger.of(ctx)
          .showSnackBar(const SnackBar(content: Text('유튜브를 열 수 없어요')));
    }
  }

  Widget section(String title, {String? trailing}) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 8),
        child: Row(children: [
          Text(title,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: sub)),
          const Spacer(),
          if (trailing != null) Text(trailing, style: TextStyle(fontSize: 12, color: sub)),
        ]),
      );

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: _surface(isDark),
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) {
      final shown = hymns.take(3).toList();
      return SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.8),
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // ── 말씀 듣기 ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Material(
                  color: accent.withValues(alpha: isDark ? 0.16 : 0.08),
                  borderRadius: BorderRadius.circular(16),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      Navigator.pop(ctx);
                      onListenWord(1);
                    },
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
                      child: Row(children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                          child: Icon(Icons.play_arrow_rounded,
                              color: isDark ? const Color(0xFF0D1B2A) : Colors.white, size: 28),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('말씀 듣기',
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w700, color: fg)),
                            const SizedBox(height: 2),
                            Text('$bookName $chapter장 처음부터',
                                style: TextStyle(fontSize: 13, color: sub)),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
              if (topVerse > 1)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: ActionChip(
                      avatar: Icon(Icons.play_arrow_rounded, size: 18, color: accent),
                      label: Text('읽던 $chapter:$topVerse절부터'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        onListenWord(topVerse);
                      },
                    ),
                  ),
                ),

              // ── 이 장 찬송 ──
              section('이 장 말씀으로 지은 찬송',
                  trailing: hymns.isEmpty ? null : '${hymns.length}곡'),
              if (hymns.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Text('이 장에 바탕을 둔 찬송은 아직 없어요',
                      style: TextStyle(fontSize: 13.5, color: sub)),
                )
              else ...[
                for (final h in shown)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 18),
                    leading: Container(
                      width: 44,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: card,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text('${h.hymn.number}',
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700, color: _gold)),
                    ),
                    title: Text(h.hymn.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, color: fg)),
                    subtitle: Text(
                        h.ref.v1 == h.ref.v2
                            ? '${h.ref.chapter}:${h.ref.v1}'
                            : '${h.ref.chapter}:${h.ref.v1}–${h.ref.v2}',
                        style: TextStyle(fontSize: 12, color: sub)),
                    trailing: Icon(Icons.play_circle_outline_rounded, color: accent),
                    onTap: () => open(ctx, h.hymn.listenUri),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        onOpenHymns();
                      },
                      child: Text(
                          hymns.length > shown.length
                              ? '찬송 ${hymns.length}곡 모두 · 근거 말씀 보기'
                              : '근거 말씀 · 원곡 자세히 보기',
                          style: TextStyle(color: accent)),
                    ),
                  ),
                ),
              ],

              // ── CCM ──
              section('CCM'),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 18),
                leading: Icon(Icons.queue_music_rounded, color: fg),
                title: Text('$bookName $chapter장 CCM 찾아 듣기',
                    style: TextStyle(fontSize: 15, color: fg)),
                subtitle: Text('유튜브에서 열려요', style: TextStyle(fontSize: 12, color: sub)),
                trailing: Icon(Icons.open_in_new_rounded, size: 19, color: sub),
                onTap: () => open(
                    ctx,
                    Uri.https('www.youtube.com', '/results',
                        {'search_query': '$bookName $chapter장 CCM'})),
              ),
            ]),
          ),
        ),
      );
    },
  );
}

/// ⋯ 메뉴: 위에 자주 쓰는 넷(찬송·주석·책갈피·펜)을 큰 칸으로, 아래는 목록 —
/// iOS 공유 시트처럼. 고른 항목을 돌려준다.
Future<ReadingMenuItem?> showReadingMenuSheet(
  BuildContext context, {
  required bool isDark,
  required Color primary,
}) {
  final fg = _ink(isDark), sub = _sub(isDark);
  return showModalBottomSheet<ReadingMenuItem>(
    context: context,
    backgroundColor: _surface(isDark),
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) {
      Widget tile(ReadingMenuItem v, IconData icon, String label, {int? count}) {
        final has = count == null || count > 0;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Material(
              color: isDark ? const Color(0xFF16273A) : const Color(0xFFF5F2EC),
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.pop(ctx, v),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Column(children: [
                    Badge(
                      isLabelVisible: count != null && count > 0,
                      label: Text('$count', style: const TextStyle(fontSize: 10)),
                      backgroundColor: _gold,
                      textColor: const Color(0xFF1A1A1A),
                      offset: const Offset(10, -6),
                      child: Icon(icon,
                          size: 26, color: has ? fg : sub.withValues(alpha: 0.55)),
                    ),
                    const SizedBox(height: 7),
                    Text(label,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: has ? fg : sub.withValues(alpha: 0.7))),
                  ]),
                ),
              ),
            ),
          ),
        );
      }

      Widget row(ReadingMenuItem v, IconData icon, String label, {String? hint}) => ListTile(
            dense: true,
            visualDensity: const VisualDensity(vertical: -1),
            contentPadding: const EdgeInsets.symmetric(horizontal: 22),
            leading: Icon(icon, size: 21, color: fg),
            title: Text(label, style: TextStyle(fontSize: 15, color: fg)),
            trailing: hint == null
                ? null
                : Text(hint, style: TextStyle(fontSize: 12.5, color: sub)),
            onTap: () => Navigator.pop(ctx, v),
          );

      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(children: [
                tile(ReadingMenuItem.pen, Icons.edit_outlined, '펜'),
                tile(ReadingMenuItem.search, Icons.search_rounded, '검색'),
                tile(ReadingMenuItem.viewSettings, Icons.text_fields_rounded, '보기 설정'),
                tile(ReadingMenuItem.verseMemos, Icons.edit_note_rounded, '말씀메모'),
              ]),
            ),
            const SizedBox(height: 10),
            Divider(height: 1, indent: 22, endIndent: 22, color: _hair(isDark)),
            const SizedBox(height: 4),
            row(ReadingMenuItem.marginNotes, Icons.draw_outlined, '여백 노트'),
            row(ReadingMenuItem.meditation, Icons.swipe_up_rounded, '한 절씩 묵상'),
            row(ReadingMenuItem.help, Icons.help_outline_rounded, '도움말'),
          ]),
        ),
      );
    },
  );
}


/// 장 끝: '이 장과 함께' 찬송·주석 미리보기 + 앞뒤 장으로.
class ChapterEndSection extends StatelessWidget {
  final String bookKey;
  final int chapter, totalChapters;
  final bool isDark;
  final Color primary;
  final VoidCallback onHymns, onCommentary;
  final VoidCallback? onPrev, onNext;

  const ChapterEndSection({
    super.key,
    required this.bookKey,
    required this.chapter,
    required this.totalChapters,
    required this.isDark,
    required this.primary,
    required this.onHymns,
    required this.onCommentary,
    this.onPrev,
    this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final sub = _sub(isDark);
    return FutureBuilder<(List<ChapterHymn>, ChapterCommentary?)>(
      future: () async {
        final h = await HymnService().forChapter(bookKey, chapter);
        final c = await CommentaryService().getChapter(bookKey, chapter);
        return (h, c);
      }(),
      builder: (_, snap) {
        final hymns = snap.data?.$1 ?? const <ChapterHymn>[];
        final com = snap.data?.$2;
        final comFirst = (com?.sortedEntries() ?? const []).cast<MapEntry<String, String>>();
        return Padding(
          padding: const EdgeInsets.only(top: 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(width: 44, height: 0.8, color: _hair(isDark)),
            ),
            if (hymns.isNotEmpty || comFirst.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text('이 장과 함께',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: sub)),
              const SizedBox(height: 10),
            ],
            if (hymns.isNotEmpty)
              _TeaserCard(
                isDark: isDark,
                icon: Icons.music_note_rounded,
                label: '찬송 ${hymns.length}',
                title: '${hymns.first.hymn.number}장 ${hymns.first.hymn.title}',
                more: hymns.length > 1 ? '외 ${hymns.length - 1}곡' : null,
                onTap: onHymns,
              ),
            if (comFirst.isNotEmpty)
              _TeaserCard(
                isDark: isDark,
                icon: Icons.menu_book_rounded,
                label: '주석 ${com!.entryCount}',
                title: '${comFirst.first.key}절 · ${comFirst.first.value.replaceAll('\n', ' ')}',
                muted: true,
                onTap: onCommentary,
              ),
            const SizedBox(height: 14),
            if (onNext != null)
              Material(
                color: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: primary.withValues(alpha: 0.35)),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onNext,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                    child: Row(children: [
                      Text('${chapter + 1}장 계속 읽기',
                          style: TextStyle(
                              fontSize: 15.5, fontWeight: FontWeight.w700, color: isDark ? _gold : primary)),
                      const Spacer(),
                      Icon(Icons.arrow_forward_rounded, color: isDark ? _gold : primary),
                    ]),
                  ),
                ),
              )
            else
              Center(
                child: Text('이 책의 끝이에요',
                    style: TextStyle(fontSize: 13, color: sub)),
              ),
            if (onPrev != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: onPrev,
                  icon: Icon(Icons.arrow_back_rounded, size: 16, color: sub),
                  label: Text('${chapter - 1}장', style: TextStyle(fontSize: 13, color: sub)),
                ),
              ),
          ]),
        );
      },
    );
  }
}

class _TeaserCard extends StatelessWidget {
  final bool isDark, muted;
  final IconData icon;
  final String label, title;
  final String? more;
  final VoidCallback onTap;
  const _TeaserCard({
    required this.isDark,
    required this.icon,
    required this.label,
    required this.title,
    required this.onTap,
    this.more,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: isDark ? const Color(0xFF16273A) : const Color(0xFFF7F4EE),
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(icon, size: 13, color: _gold),
                    const SizedBox(width: 4),
                    Text(label,
                        style: const TextStyle(
                            fontSize: 11.5, fontWeight: FontWeight.w700, color: _gold)),
                    if (more != null) ...[
                      const SizedBox(width: 6),
                      Text(more!, style: TextStyle(fontSize: 11.5, color: _sub(isDark))),
                    ],
                  ]),
                  const SizedBox(height: 3),
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 14,
                          color: muted ? _sub(isDark) : _ink(isDark),
                          fontWeight: muted ? FontWeight.w400 : FontWeight.w600)),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: _sub(isDark)),
            ]),
          ),
        ),
      ),
    );
  }
}
