// lib/pages/share_page.dart
//
// '나눔' 탭 (옛 활동 탭 자리, 2026-12-18).
// 위: 오늘의 말씀(날마다 바뀌는 종이 한 장) · 소식(보물이 확인한 글만, 댓글 없음) · 새 찬양
// 말씀 카드 만들기(verse_card_page.dart)로 들어가는 길. 내 기록은 '마이' 탭(profile_page.dart)으로 옮김.
// 초대받은 사람끼리 나누는 '우리 방'은 로그인·서버를 정한 뒤에 넣는다 (시안 design/share_drafts.html).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_strings.dart';
import '../models/verse_ref.dart';
import '../services/ccm_service.dart';
import '../services/news_service.dart';
import 'bible_read_page.dart';
import 'book_select_page.dart';
import 'verse_card_page.dart';
import '../services/verse_card_service.dart';
import 'sheets/hymn_video_player.dart';
import 'sheets/treasure_icons.dart';

class SharePage extends StatefulWidget {
  /// 시험에서 날짜를 고정하려고
  final DateTime? today;
  const SharePage({super.key, this.today});

  @override
  State<SharePage> createState() => _SharePageState();
}

class _SharePageState extends State<SharePage> {
  late final DateTime _today = widget.today ?? DateTime.now();
  late final Future<DailyVerse?> _verse = () async {
    final version =
        (await SharedPreferences.getInstance()).getString('last_version') ?? kDefaultVersion;
    return await DailyVerse.forDay(_today, version) ??
        await DailyVerse.forDay(_today, kDefaultVersion);
  }();
  late final Future<List<NewsItem>> _news = NewsService().items();
  late final Future<List<CcmSong>> _songs = CcmService().latest(3);

  String _bookName(String key) => BibleBookNames.get(key, AppLocale.current);

  void _openBible(String book, int chapter, int? verse) {
    final b = BookSelectPage.allBooks.where((e) => e['key'] == book).firstOrNull;
    if (b == null) return;
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => BibleReadPage(
                    version: p.getString('last_version') ?? kDefaultVersion,
                    bookKey: book,
                    bookName: _bookName(book),
                    chapter: chapter,
                    totalChapters: b['chapters'] as int,
                    highlightVerse: verse,
                  )));
    });
  }

  void _play(CcmSong s) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1B2D3F) : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: HymnVideoView(
            videoId: s.id,
            label: '${s.title} · ${s.team}',
            isDark: isDark,
            accent: Theme.of(context).colorScheme.primary,
            onBack: () => Navigator.pop(sheet),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final bg = isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF2F2F7);
    final ink = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? const Color(0xFF9DACBA) : const Color(0xFF666660);
    final line = isDark ? const Color(0xFF2C3E50) : const Color(0xFFE0DCD2);
    final gold = isDark ? const Color(0xFFD9B95E) : const Color(0xFF8A6A1C);

    Widget heading(String t, [String? note]) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 2),
          child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Expanded(
                child: Text(t,
                    style: TextStyle(
                        fontFamily: 'NanumMyeongjo', fontSize: 19, fontWeight: FontWeight.w700, color: ink))),
            if (note != null) Text(note, style: TextStyle(fontSize: 13, color: sub)),
          ]),
        );

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: false,
        title: Text('나눔',
            style: TextStyle(
                fontFamily: 'NanumMyeongjo', fontSize: 24, fontWeight: FontWeight.w700, color: ink)),
        actions: [
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
        children: [
          // ── 오늘의 말씀 ──
          FutureBuilder<DailyVerse?>(
            future: _verse,
            builder: (_, snap) {
              final v = snap.data;
              if (v == null) return const SizedBox(height: 8);
              return _DailyVerseCard(
                key: const ValueKey('share-daily'),
                label: '오늘의 말씀 · ${_bookName(v.book)} ${v.chapter}:${v.verses}',
                text: v.text,
                isDark: isDark,
                onOpen: () => _openBible(v.book, v.chapter, v.v1),
                onCard: () => openVerseCardMaker(context,
                    start: VerseCardSpec(book: v.book, chapter: v.chapter, v1: v.v1, v2: v.v2, text: v.text)),
                onCopy: () {
                  Clipboard.setData(ClipboardData(
                      text: '${v.text}\n— ${_bookName(v.book)} ${v.chapter}:${v.verses}'));
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('말씀을 복사했어요')));
                },
              );
            },
          ),
          const SizedBox(height: 12),

          // ── 말씀 카드 만들기 ──
          Material(
            color: isDark ? const Color(0xFF16213E) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              key: const ValueKey('share-make-card'),
              borderRadius: BorderRadius.circular(16),
              onTap: () => openVerseCardMaker(context),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                child: Row(children: [
                  Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(
                        color: primary.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(12)),
                    child: TIcon(TG.card, size: 25, color: primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('말씀 카드 만들기',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink)),
                      const SizedBox(height: 2),
                      Text('와닿은 말씀을 예쁜 바탕에 적어 프로필 사진으로, 지인에게',
                          style: TextStyle(fontSize: 13, height: 1.4, color: sub)),
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, color: sub),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 26),

          // ── 소식 ──
          heading('소식', '보물이 확인한 글만 올라와요'),
          FutureBuilder<List<NewsItem>>(
            future: _news,
            builder: (_, snap) {
              final items = snap.data ?? const <NewsItem>[];
              if (snap.connectionState != ConnectionState.done) {
                return Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text('소식을 불러오고 있어요…', style: TextStyle(fontSize: 14, color: sub)));
              }
              if (items.isEmpty) {
                return Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text('아직 올라온 소식이 없어요', style: TextStyle(fontSize: 14, color: sub)));
              }
              return Column(children: [
                for (final (i, n) in items.take(8).indexed)
                  _NewsTile(
                    key: ValueKey('share-news-${n.id}'),
                    item: n,
                    ago: n.agoFrom(_today),
                    ink: ink, sub: sub, gold: gold,
                    line: i == 0 ? Colors.transparent : line,
                    refLabel: n.book == null || n.chapter == null
                        ? null
                        : '${_bookName(n.book!)} ${n.chapter}${n.verse == null ? '장' : ':${n.verse}'} 펴기',
                    onRef: n.book == null || n.chapter == null
                        ? null
                        : () => _openBible(n.book!, n.chapter!, n.verse),
                  ),
              ]);
            },
          ),

          // ── 새 찬양 ──
          FutureBuilder<List<CcmSong>>(
            future: _songs,
            builder: (_, snap) {
              final songs = snap.data ?? const <CcmSong>[];
              if (songs.isEmpty) return const SizedBox.shrink();
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SizedBox(height: 22),
                heading('새 찬양', '찬양팀 채널에 올라온 곡'),
                const SizedBox(height: 6),
                for (final s in songs)
                  InkWell(
                    key: ValueKey('share-song-${s.id}'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _play(s),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                      child: Row(children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            'https://i.ytimg.com/vi/${s.id}/mqdefault.jpg',
                            width: 80, height: 45, fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                                width: 80, height: 45,
                                color: line,
                                child: TIcon(TG.hymn, size: 22, color: sub)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(s.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 15, height: 1.35, color: ink)),
                            const SizedBox(height: 2),
                            Text('${s.team} · ${s.agoFrom(_today)}',
                                style: TextStyle(fontSize: 13, color: sub)),
                          ]),
                        ),
                      ]),
                    ),
                  ),
              ]);
            },
          ),
        ],
      ),
    );
  }
}

/// 종이 한 장에 적힌 오늘의 말씀. 밝은 화면·어두운 화면 모두 종이는 미색, 글씨는 먹색.
class _DailyVerseCard extends StatelessWidget {
  final String label, text;
  final bool isDark;
  final VoidCallback onOpen, onCopy, onCard;
  const _DailyVerseCard(
      {super.key, required this.label, required this.text, required this.isDark,
      required this.onOpen, required this.onCopy, required this.onCard});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF2A2520);
    const refInk = Color(0xFF7A5C14);
    const action = Color(0xFF1B4F72);
    Widget btn(String t, TG g, VoidCallback f) => InkWell(
          onTap: f,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              TIcon(g, size: 19, color: action),
              const SizedBox(width: 5),
              Text(t, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: action)),
            ]),
          ),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 14, 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFFE9DFC6) : const Color(0xFFF6EFDD),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFDCCFAE)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 3))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: refInk)),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: Text(text,
              style: const TextStyle(
                  fontFamily: 'NanumMyeongjo', fontSize: 19, height: 1.7, color: ink)),
        ),
        const SizedBox(height: 6),
        Row(children: [
          btn('본문 펴기', TG.bible, onOpen),
          const Spacer(),
          btn('카드', TG.card, onCard),
          btn('복사', TG.copy, onCopy),
        ]),
      ]),
    );
  }
}

class _NewsTile extends StatelessWidget {
  final NewsItem item;
  final String ago;
  final Color ink, sub, gold, line;
  final String? refLabel;
  final VoidCallback? onRef;
  const _NewsTile(
      {super.key, required this.item, required this.ago, required this.ink, required this.sub,
      required this.gold, required this.line, this.refLabel, this.onRef});

  @override
  Widget build(BuildContext context) {
    final n = item;
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 15, 4, 15),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: line))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(n.by ?? '보물', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: ink)),
          if (n.by != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                  border: Border.all(color: gold), borderRadius: BorderRadius.circular(5)),
              child: Text('확인됨', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: gold)),
            ),
          Text([if (n.church != null) n.church!, n.kind, ago].join(' · '),
              style: TextStyle(fontSize: 13, color: sub)),
        ]),
        const SizedBox(height: 6),
        Text(n.title,
            style: TextStyle(
                fontFamily: 'NanumMyeongjo', fontSize: 17.5, height: 1.4, fontWeight: FontWeight.w700, color: ink)),
        if (n.body.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(n.body, style: TextStyle(fontSize: 15, height: 1.6, color: ink.withValues(alpha: 0.86))),
        ],
        if (refLabel != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: InkWell(
              onTap: onRef,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(refLabel!, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: gold)),
              ),
            ),
          ),
      ]),
    );
  }
}
