// lib/pages/sheets/reading_chrome.dart
//
// 본문 화면의 버튼들 (2026-12-10 새 배치).
// 읽는 동안엔 지금 자리를 보여 주는 작은 알약만, 여백을 탭하면 떠 있는 막대
// [성경] [듣기] [⋯] — 애플 북스의 읽기 메뉴 · iOS 26 떠 있는 막대에서 따옴.
// 장 끝에는 '이 장과 함께'(찬송·주석 미리보기)와 다음 장 카드 — 스포티파이 가사 카드 ·
// 유튜브 댓글 미리보기에서 따옴.

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/ccm_service.dart';
import '../../services/illustration_service.dart';
import 'illustration_view.dart';
import '../../services/commentary_service.dart';
import '../../services/hymn_service.dart';
import 'hymn_video_player.dart';
import 'audio_player_bar.dart';
import '../../services/audio_bible_service.dart';
import 'treasure_icons.dart';
import '../../services/map_service.dart';
import '../bible_map_page.dart';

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
              TIcon(TG.bible, size: 16, color: _sub(isDark)),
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
          _BarButton(icon: TG.bible, label: '성경', color: fg, onTap: onBible),
          _BarButton(
              icon: TG.listen,
              label: '듣기',
              color: fg,
              dot: hymnCount > 0,
              onTap: onListen),
          _BarButton(
              icon: TG.commentary,
              label: '주석',
              color: commentaryCount > 0 ? fg : _sub(isDark).withValues(alpha: 0.6),
              count: commentaryCount,
              onTap: onCommentary),
          _BarButton(icon: TG.ribbon, label: '책갈피', color: fg, onTap: onRibbons),
          _BarButton(
            icon: TG.more,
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
  final TG icon;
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
              child: TIcon(icon, size: 24, color: color),
            ),
            const SizedBox(height: 3),
            Text(label,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
          ]),
        ),
      );
}

/// 듣기를 누르면 막대 바로 위에 뜨는 재생목록 (애플 뮤직 '다음 재생' · 스포티파이 대기열처럼).
/// 위 두 칸 [말씀] [찬양]: 말씀 = 이 장부터 다음 장들, 찬양 = 이 장 말씀으로 지은 찬송 + CCM.
/// 찬송·CCM 녹음은 앱에 넣지 않고 유튜브에서 연다 (저작권).
class ListenPlaylist extends StatefulWidget {
  final bool isDark;
  final Color primary;
  final String bookKey, bookName;
  final int chapter, totalChapters, topVerse, hymnCount;
  final int? Function(int chapter) verseCount;
  final void Function(int chapter, int fromVerse) onPlay;
  final VoidCallback onHymns, onClose;

  const ListenPlaylist({
    super.key,
    required this.isDark,
    required this.primary,
    required this.bookKey,
    required this.bookName,
    required this.chapter,
    required this.totalChapters,
    required this.topVerse,
    required this.hymnCount,
    required this.verseCount,
    required this.onPlay,
    required this.onHymns,
    required this.onClose,
  });

  @override
  State<ListenPlaylist> createState() => _ListenPlaylistState();
}

class _ListenPlaylistState extends State<ListenPlaylist> {
  int _tab = 0; // 0 말씀 · 1 찬양
  late Future<List<ChapterHymn>> _hymns;
  late Future<(List<CcmSong>, List<CcmSong>)> _ccm;
  // 앱 안에서 재생 중인 찬송·CCM
  String? _playingId, _playingLabel;

  Future<void> _playHymn(ChapterHymn h) async {
    final id = await HymnService().videoFor(h.hymn.number);
    if (!mounted) return;
    if (id == null) {
      _open(h.hymn.listenUri); // 아직 영상을 못 고른 곡은 유튜브 검색으로
      return;
    }
    setState(() {
      _playingId = id;
      _playingLabel = '${h.hymn.number}장 ${h.hymn.title}';
    });
  }

  void _playCcm(CcmSong s) => setState(() {
        _playingId = s.id;
        _playingLabel = '${s.title} · ${s.team}';
      });

  @override
  void initState() {
    super.initState();
    _hymns = HymnService().forChapter(widget.bookKey, widget.chapter);
    _ccm = () async {
      final s = CcmService();
      return (await s.forChapter(widget.bookKey, widget.chapter), await s.latest(12));
    }();
  }

  bool get isDark => widget.isDark;

  Future<void> _open(Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('유튜브를 열 수 없어요')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final fg = _ink(isDark), sub = _sub(isDark);
    final accent = isDark ? _gold : widget.primary;

    Widget seg(int i, String label, {bool dot = false}) {
      final on = _tab == i;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _tab = i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? _surface(isDark) : Colors.transparent,
              borderRadius: BorderRadius.circular(17),
              boxShadow: on
                  ? [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.08), blurRadius: 4, offset: const Offset(0, 1))]
                  : null,
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                      color: on ? fg : sub)),
              if (dot) ...[
                const SizedBox(width: 5),
                Container(width: 6, height: 6, decoration: const BoxDecoration(color: _gold, shape: BoxShape.circle)),
              ],
            ]),
          ),
        ),
      );
    }

    return Material(
      color: _surface(isDark),
      elevation: 10,
      shadowColor: Colors.black.withValues(alpha: isDark ? 0.55 : 0.2),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: _hair(isDark), width: 0.6),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 6),
          child: Row(children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF13233A) : const Color(0xFFF0ECE4),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(children: [
                  seg(0, '말씀'),
                  seg(1, '찬양', dot: widget.hymnCount > 0),
                ]),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: '닫기',
              icon: Icon(Icons.close_rounded, size: 20, color: sub),
              onPressed: widget.onClose,
            ),
          ]),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.bottomCenter,
          child: _tab == 0 ? _word(fg, sub, accent) : _praise(fg, sub, accent),
        ),
      ]),
    );
  }

  Widget _word(Color fg, Color sub, Color accent) {
    final w = widget;
    final last = (w.chapter + 4).clamp(w.chapter, w.totalChapters);
    final rest = w.totalChapters - last;

    Widget row(int ch) {
      final now = ch == w.chapter;
      final n = w.verseCount(ch);
      return InkWell(
        onTap: () => w.onPlay(ch, 1),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
          child: Row(children: [
            SizedBox(
              width: 30,
              child: now
                  ? Icon(Icons.play_circle_fill_rounded, color: accent, size: 26)
                  : Text('${ch - w.chapter + 1}',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: sub,
                          fontFeatures: const [FontFeature.tabularFigures()])),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${w.bookName} $ch장',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: now ? FontWeight.w700 : FontWeight.w500,
                        color: now ? accent : fg)),
                if (now || n != null)
                  Text([if (now) '지금 펼친 장', if (n != null) '$n절'].join(' · '),
                      style: TextStyle(fontSize: 12, color: sub)),
              ]),
            ),
            if (now && n != null)
              TextButton(
                key: const ValueKey('listen-pick-verse'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: accent,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: _pickVerse,
                child: const Text('절 골라 듣기', style: TextStyle(fontSize: 14)),
              ),
          ]),
        ),
      );
    }

    // 읽던 절부터 이어 듣기
    Widget fromHere() => InkWell(
          onTap: () => w.onPlay(w.chapter, w.topVerse),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(54, 9, 16, 11),
            child: Text('읽던 ${w.topVerse}절부터 듣기',
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w600, color: accent)),
          ),
        );

    return Column(key: const ValueKey('word'), mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var ch = w.chapter; ch <= last; ch++) ...[
        row(ch),
        if (ch == w.chapter && w.topVerse > 1) fromHere(),
      ],
      Padding(
        padding: const EdgeInsets.fromLTRB(54, 2, 16, 12),
        child: Text(
            rest > 0 ? '장 끝에서 다음 장으로 이어져요 · 뒤로 $rest장 더' : '${w.bookName} 끝까지 이어져요',
            style: TextStyle(fontSize: 12.5, color: sub)),
      ),
      Divider(height: 1, color: _hair(isDark)),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
        child: AudioOptionsRow(
            audio: AudioBible.instance, isDark: isDark, onPickVerse: _pickVerse),
      ),
    ]);
  }

  void _pickVerse() {
    final w = widget;
    final n = w.verseCount(w.chapter);
    if (n == null) return;
    showVersePicker(context,
        title: '${w.bookName} ${w.chapter}장, 몇 절부터 들을까요?',
        count: n,
        current: w.topVerse,
        onPick: (v) => w.onPlay(w.chapter, v));
  }

  Widget _praise(Color fg, Color sub, Color accent) {
    final w = widget;
    final chip = isDark ? const Color(0xFF16273A) : const Color(0xFFF5F2EC);

    Widget label(String t, String? trailing) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
          child: Row(children: [
            Text(t, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: sub)),
            const Spacer(),
            if (trailing != null) Text(trailing, style: TextStyle(fontSize: 11.5, color: sub)),
          ]),
        );

    return FutureBuilder<List<ChapterHymn>>(
      key: const ValueKey('praise'),
      future: _hymns,
      builder: (_, snap) {
        final hymns = snap.data ?? const <ChapterHymn>[];
        if (_playingId != null) {
          return HymnVideoView(
            key: ValueKey(_playingId),
            videoId: _playingId!,
            label: _playingLabel ?? '',
            isDark: isDark,
            accent: accent,
            onBack: () => setState(() {
              _playingId = null;
              _playingLabel = null;
            }),
          );
        }
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          label('찬송가 · 이 장 말씀으로 지은 곡', hymns.isEmpty ? null : '${hymns.length}곡'),
          if (snap.connectionState != ConnectionState.done)
            const Padding(padding: EdgeInsets.all(16), child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))))
          else if (hymns.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Text('이 장에 바탕을 둔 찬송은 아직 없어요',
                  style: TextStyle(fontSize: 13.5, color: sub)),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 236),
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  for (final h in hymns)
                    InkWell(
                      onTap: () => _playHymn(h),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
                        child: Row(children: [
                          Container(
                            width: 42,
                            height: 30,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: chip, borderRadius: BorderRadius.circular(8)),
                            child: Text('${h.hymn.number}',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _gold)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(h.hymn.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: fg)),
                              Text(
                                  h.ref.v1 == h.ref.v2
                                      ? '${h.ref.chapter}:${h.ref.v1}'
                                      : '${h.ref.chapter}:${h.ref.v1}–${h.ref.v2}',
                                  style: TextStyle(fontSize: 12, color: sub)),
                            ]),
                          ),
                          Icon(Icons.play_circle_outline_rounded, color: accent, size: 24),
                        ]),
                      ),
                    ),
                ],
              ),
            ),
          if (hymns.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 6),
                child: TextButton(
                  onPressed: w.onHymns,
                  child: Text('근거 말씀 · 원곡 자세히', style: TextStyle(fontSize: 12.5, color: accent)),
                ),
              ),
            ),
          Divider(height: 1, indent: 16, endIndent: 16, color: _hair(isDark)),
          _ccmSection(fg, sub, accent, label),
        ]);
      },
    );
  }

  // CCM: 이 장 말씀으로 만든 곡 + 새로 올라온 곡 (찬양팀 채널을 매일 모은 것)
  Widget _ccmSection(Color fg, Color sub, Color accent, Widget Function(String, String?) label) {
    final w = widget;
    final now = DateTime.now();

    Widget song(CcmSong s, {bool showRef = false}) {
      final ref = s.refs.where((r) => r.book == w.bookKey && r.chapter == w.chapter).firstOrNull;
      return InkWell(
        onTap: () => _playCcm(s),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 7, 12, 7),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                'https://i.ytimg.com/vi/${s.id}/mqdefault.jpg',
                width: 64,
                height: 36,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  width: 64,
                  height: 36,
                  color: isDark ? const Color(0xFF16273A) : const Color(0xFFF0ECE4),
                  child: Icon(Icons.graphic_eq_rounded, size: 18, color: accent),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: fg)),
                Text(
                    [s.team, if (showRef && ref != null) ref.label else s.agoFrom(now)].join(' · '),
                    style: TextStyle(fontSize: 12, color: sub)),
              ]),
            ),
            Icon(Icons.play_circle_outline_rounded, color: accent, size: 24),
          ]),
        ),
      );
    }

    return FutureBuilder<(List<CcmSong>, List<CcmSong>)>(
      future: _ccm,
      builder: (_, snap) {
        final here = snap.data?.$1 ?? const <CcmSong>[];
        final fresh = (snap.data?.$2 ?? const <CcmSong>[])
            .where((s) => !here.any((h) => h.id == s.id))
            .toList();
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (here.isNotEmpty) ...[
            label('CCM · 이 장 말씀으로 만든 곡', '${here.length}곡'),
            for (final s in here.take(5)) song(s, showRef: true),
            const SizedBox(height: 4),
          ],
          label('새로 올라온 찬양', null),
          if (snap.connectionState != ConnectionState.done)
            const Padding(
                padding: EdgeInsets.all(14),
                child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))))
          else if (fresh.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
              child: Text('아직 불러오지 못했어요', style: TextStyle(fontSize: 13, color: sub)),
            )
          else
            SizedBox(
              height: 168,
              child: ListView(
                padding: EdgeInsets.zero,
                children: [for (final s in fresh) song(s)],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
            child: Text('마커스워십 · 어노인팅 · 제이어스 · 위러브 · 예수전도단 채널에서 매일 모아요',
                style: TextStyle(fontSize: 11, color: sub.withValues(alpha: 0.8))),
          ),
        ]);
      },
    );
  }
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
      Widget tile(ReadingMenuItem v, TG icon, String label, {int? count}) {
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
                      child: TIcon(icon,
                          size: 28, color: has ? fg : sub.withValues(alpha: 0.55)),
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

      Widget row(ReadingMenuItem v, TG icon, String label, {String? hint}) => ListTile(
            dense: true,
            visualDensity: const VisualDensity(vertical: -1),
            contentPadding: const EdgeInsets.symmetric(horizontal: 22),
            leading: TIcon(icon, size: 23, color: fg),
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
                tile(ReadingMenuItem.pen, TG.pen, '펜'),
                tile(ReadingMenuItem.search, TG.find, '검색'),
                tile(ReadingMenuItem.viewSettings, TG.text, '보기 설정'),
                tile(ReadingMenuItem.verseMemos, TG.memo, '말씀메모'),
              ]),
            ),
            const SizedBox(height: 10),
            Divider(height: 1, indent: 22, endIndent: 22, color: _hair(isDark)),
            const SizedBox(height: 4),
            row(ReadingMenuItem.marginNotes, TG.margin, '여백 노트'),
            row(ReadingMenuItem.meditation, TG.meditate, '한 절씩 묵상'),
            row(ReadingMenuItem.help, TG.help, '도움말'),
          ]),
        ),
      );
    },
  );
}


/// 장 끝: '이 장과 함께' 찬송·주석 미리보기 + 앞뒤 장으로.
class ChapterEndSection extends StatelessWidget {
  final String? version; // 읽는 번역본 (주석 절 번호를 그 번역본에 맞춘다)
  final String bookKey;
  final int chapter, totalChapters;
  final bool isDark;
  final Color primary;
  final VoidCallback onHymns, onCommentary;
  final VoidCallback? onPrev, onNext;

  const ChapterEndSection({
    super.key,
    this.version,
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
    final actionColor = isDark ? _gold : primary;
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(width: 44, height: 0.8, color: _hair(isDark)),
          ),
          const SizedBox(height: 22),
          if (onNext != null)
            FilledButton(
              onPressed: onNext,
              style: FilledButton.styleFrom(
                backgroundColor: actionColor.withValues(alpha: 0.10),
                foregroundColor: actionColor,
                minimumSize: const Size.fromHeight(52),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${chapter + 1}장 계속 읽기',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Icon(Icons.arrow_forward_rounded),
                ],
              ),
            )
          else
            Text(
              '이 책의 끝이에요',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: sub),
            ),
          if (onPrev != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onPrev,
                icon: const Icon(Icons.arrow_back_rounded, size: 16),
                label: Text('${chapter - 1}장'),
                style: TextButton.styleFrom(foregroundColor: sub),
              ),
            ),
          FutureBuilder<(List<ChapterHymn>, ChapterCommentary?, List<BibleIllustration>, List<(String, int)>)>(
            future: () async {
              final hymns = await HymnService().forChapter(bookKey, chapter);
              final commentary = await CommentaryService().getChapter(bookKey, chapter, version: version);
              final pictures = await IllustrationService().forChapter(bookKey, chapter);
              final places = await MapChapters.of(bookKey, chapter);
              return (hymns, commentary, pictures, places);
            }(),
            builder: (ctx, snapshot) {
              final hymns = snapshot.data?.$1 ?? const <ChapterHymn>[];
              final commentary = snapshot.data?.$2;
              final entries = commentary?.sortedEntries() ?? const [];
              final pictures = snapshot.data?.$3 ?? const <BibleIllustration>[];
              final places = snapshot.data?.$4 ?? const <(String, int)>[];
              if (hymns.isEmpty && entries.isEmpty && pictures.isEmpty && places.isEmpty) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '이 장과 함께',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: sub,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (pictures.isNotEmpty)
                      _TeaserCard(
                        isDark: isDark,
                        icon: Icons.image_outlined,
                        label: '그림 ${pictures.length}',
                        title: '${pictures.first.ref}절 · ${pictures.first.title}',
                        more: pictures.length > 1 ? '외 ${pictures.length - 1}점' : null,
                        onTap: () => showIllustration(ctx, pictures.first),
                      ),
                    if (hymns.isNotEmpty)
                      _TeaserCard(
                        isDark: isDark,
                        icon: Icons.music_note_rounded,
                        label: '찬송 ${hymns.length}',
                        title: '${hymns.first.hymn.number}장 ${hymns.first.hymn.title}',
                        more: hymns.length > 1 ? '외 ${hymns.length - 1}곡' : null,
                        onTap: onHymns,
                      ),
                    if (commentary != null && entries.isNotEmpty)
                      _TeaserCard(
                        isDark: isDark,
                        icon: Icons.menu_book_rounded,
                        label: '주석 ${commentary.entryCount}',
                        title: "${entries.first.key}절 · ${entries.first.value.replaceAll('\n', ' ')}",
                        muted: true,
                        onTap: onCommentary,
                      ),
                    if (places.isNotEmpty)
                      _TeaserCard(
                        key: const ValueKey('chapter-places'),
                        isDark: isDark,
                        icon: Icons.place_outlined,
                        label: '지도 · 곳 ${places.length}',
                        title: places.map((e) => e.$1).join(' · '),
                        onTap: () => places.length == 1
                            ? _openMap(ctx, places.first.$1)
                            : _showChapterPlaces(ctx, places, isDark),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

void _openMap(BuildContext context, String place) => Navigator.push(
    context, MaterialPageRoute(builder: (_) => BibleMapPage(focus: place)));

/// 이 장에 나오는 곳 — 누르면 지도가 그 곳을 가운데에 두고 열린다.
void _showChapterPlaces(BuildContext context, List<(String, int)> places, bool isDark) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: isDark ? const Color(0xFF1B2D3F) : Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (sheet) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(sheet).size.height * 0.7),
        child: ListView(
          key: const ValueKey('chapter-places-sheet'),
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(8, 18, 8, 12),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 2),
              child: Text('이 장에 나오는 곳',
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700, color: _ink(isDark))),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Text('누르면 지도에서 보여요',
                  style: TextStyle(fontSize: 12.5, color: _sub(isDark))),
            ),
            for (final (name, verse) in places)
              ListTile(
                key: ValueKey('chapter-place-$name'),
                dense: true,
                leading: const Icon(Icons.place_outlined, size: 20, color: _gold),
                title: Text(name,
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600, color: _ink(isDark))),
                trailing: Text('$verse절',
                    style: TextStyle(fontSize: 12.5, color: _sub(isDark))),
                onTap: () {
                  Navigator.pop(sheet);
                  _openMap(context, name);
                },
              ),
          ],
        ),
      ),
    ),
  );
}

class _TeaserCard extends StatelessWidget {
  final bool isDark, muted;
  final IconData icon;
  final String label, title;
  final String? more;
  final VoidCallback onTap;
  const _TeaserCard({
    super.key,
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
