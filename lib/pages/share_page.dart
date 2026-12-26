// lib/pages/share_page.dart
//
// '나눔' 탭 (옛 활동 탭 자리, 2026-12-18).
// 위: 오늘의 말씀(날마다 바뀌는 종이 한 장) · 나의 오늘(하루 한 절 남기기, daily_note_page.dart) · 소식(보물이 확인한 글만, 댓글 없음) · 새 찬양
// 말씀 카드 만들기(verse_card_page.dart)로 들어가는 길. 내 기록은 '마이' 탭(profile_page.dart)으로 옮김.
// 초대받은 사람끼리 나누는 '우리 방'은 로그인·서버를 정한 뒤에 넣는다 (시안 design/share_drafts.html).

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_strings.dart';
import '../models/verse_ref.dart';
import '../services/ccm_service.dart';
import '../services/daily_note_service.dart';
import '../services/news_service.dart';
import 'bible_read_page.dart';
import 'book_select_page.dart';
import 'daily_note_page.dart';
import 'helper_page.dart';
import 'sheets/card_scene.dart';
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

// 이 탭은 앱이 켜져 있는 동안 계속 살아 있다(IndexedStack). 날짜를 붙들어 두면 자정이 지나도 어제를 오늘로 알아
// 오늘의 말씀이 어제 것이고 '오늘에 남기기'가 어제 장을 덮어쓴다 → FreshToday가 날짜를 늘 새로 본다.
class _SharePageState extends State<SharePage> with WidgetsBindingObserver, FreshToday<SharePage> {
  @override
  DateTime? get fixedToday => widget.today;
  DateTime get _today => today;

  String? _verseDay; // _verse가 어느 날 것인지
  String? _verseVersion; // _verse를 어느 번역본으로 읽었는지 (다 읽은 뒤에 채워짐)
  late Future<DailyVerse?> _verse;

  /// 날이 바뀌었으면 오늘의 말씀을 다시 고른다
  void _ensureVerse() {
    final day = _today, key = DailyNotes.keyOf(day);
    if (key == _verseDay) return;
    _verseDay = key;
    _verseVersion = null;
    _verse = () async {
      final version =
          (await SharedPreferences.getInstance()).getString('last_version') ?? kDefaultVersion;
      final v = await DailyVerse.forDay(day, version) ?? await DailyVerse.forDay(day, kDefaultVersion);
      if (key == _verseDay) _verseVersion = version;
      return v;
    }();
  }

  /// 읽는 번역본이 바뀌었으면 오늘의 말씀을 그 번역본으로 다시 읽는다.
  /// (설정·홈·본문에서 번역본을 바꾸고 돌아와도 예전 번역본 글이 남아, '본문 펴기'와 카드·복사의 글이 서로 달랐다)
  Future<void> _recheckVersion() async {
    final now = (await SharedPreferences.getInstance()).getString('last_version') ?? kDefaultVersion;
    if (!mounted || _verseVersion == null || _verseVersion == now) return;
    setState(() => _verseDay = null); // 다음 그리기에서 _ensureVerse가 다시 읽는다
  }

  // 소식·새 찬양. 탭이 살아 있는 내내 처음 받은 것을 붙들지 않는다 → 탭이 다시 보일 때·앱으로 돌아올 때
  // 받은 지 오래되었으면(NewsService.stale) 다시 받고, 당겨서 새로 고칠 수도 있다.
  late Future<List<NewsItem>> _news = NewsService().items();
  late Future<List<CcmSong>> _songs = CcmService().latest(3);
  bool _refreshing = false;

  Future<void> _refreshFeeds({bool force = false}) async {
    final news = NewsService(), ccm = CcmService();
    if (_refreshing || (!force && !news.stale && !ccm.stale)) return;
    _refreshing = true;
    try {
      // 여기서는 새로 받은 것을 기다려 한 번에 바꿔 끼운다
      final n = news.items(refresh: true), s = ccm.latest(3, refresh: true);
      final items = await n, songs = await s;
      if (!mounted) return;
      // 다 받은 뒤에 한 번에 바꿔 끼운다 (받는 동안 '불러오고 있어요'로 깜빡이지 않게)
      setState(() {
        _news = SynchronousFuture(items);
        _songs = SynchronousFuture(songs);
      });
    } finally {
      _refreshing = false;
    }
  }

  // 이 탭이 다시 보일 때 (IndexedStack이 가려 둔 탭은 Visibility.of가 false)
  bool _shown = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = Visibility.of(context);
    if (shown && !_shown) {
      _recheckVersion();
      _refreshFeeds();
    }
    _shown = shown;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _recheckVersion();
      _refreshFeeds();
    }
  }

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
                  ))).then((_) => _recheckVersion()); // 본문에서 번역본을 바꾸고 돌아왔을 수 있다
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
    _ensureVerse();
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
      body: RefreshIndicator(
        key: const ValueKey('share-refresh'),
        onRefresh: () async {
          refreshToday();
          await _recheckVersion();
          await _refreshFeeds(force: true);
        },
        child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
        children: [
          // ── 바로 가기 (동그란 단추 한 줄) ──
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              _Quick(key: const ValueKey('share-quick-today'), label: '나의 오늘', icon: TG.verses, isDark: isDark,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DailyNotesPage(today: widget.today)))),
              _Quick(key: const ValueKey('share-make-card'), label: '말씀 카드', icon: TG.card, isDark: isDark,
                  onTap: () => openVerseCardMaker(context)),
              _Quick(key: const ValueKey('share-own-card'), label: '내 글 카드', icon: TG.pen, isDark: isDark,
                  onTap: () => openVerseCardMaker(context, start: const VerseCardSpec.own(''))),
              _Quick(key: const ValueKey('share-ask'), label: '물어보기', icon: TG.find, isDark: isDark,
                  onTap: () => openHelper(context)),
            ]),
          ),
          // ── 오늘의 말씀 ──
          FutureBuilder<DailyVerse?>(
            key: ValueKey('share-daily-of-$_verseDay'),
            future: _verse,
            builder: (_, snap) {
              final v = snap.data;
              // 날이 바뀐 직후 새 말씀을 읽는 동안 어제 말씀을 오늘 날짜로 보여 주지 않는다
              if (v == null || snap.connectionState != ConnectionState.done) return const SizedBox(height: 8);
              // 날마다 다른 풍경 (앱이 직접 그린 바탕 — card_scene.dart)
              const looks = ['새벽 언덕 구름', '노을 지는 바다', '별이 많은 밤 산', '맑은 하늘과 구름 들판', '금빛 햇살 언덕', '보랏빛 밤 바다 달', '봄 꽃 핀 들판'];
              final day = DateTime(_today.year, _today.month, _today.day).difference(DateTime(2026)).inDays;
              final look = CardScene.idOf(looks[day.abs() % looks.length], 0);
              return _DailyVerseCard(
                key: const ValueKey('share-daily'),
                label: '오늘의 말씀 · ${_bookName(v.book)} ${v.chapter}:${v.verses}',
                date: '${_today.month}월 ${_today.day}일',
                text: v.text,
                scene: CardScene.fromId(look)!,
                isDark: isDark,
                onOpen: () => _openBible(v.book, v.chapter, v.v1),
                onKeep: () {
                  // 적는 날은 여는 그때의 오늘 (탭을 어제 열어 두었어도 어제 장을 덮어쓰지 않게)
                  refreshToday();
                  openDailyNoteEditor(context,
                      today: widget.today,
                      start: VerseCardSpec(book: v.book, chapter: v.chapter, v1: v.v1, v2: v.v2, text: v.text));
                },
                onCard: () => openVerseCardMaker(context,
                    start: VerseCardSpec(
                        book: v.book, chapter: v.chapter, v1: v.v1, v2: v.v2, text: v.text, bg: look)),
                onCopy: () {
                  Clipboard.setData(ClipboardData(
                      text: '${v.text}\n— ${_bookName(v.book)} ${v.chapter}:${v.verses}'));
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('말씀을 복사했어요')));
                },
              );
            },
          ),
          const SizedBox(height: 18),

          // ── 나의 오늘 (하루 한 절, 색종이 한 장) ──
          DailyNoteSection(today: widget.today),
          const SizedBox(height: 18),

          // ── 새 찬양 (옆으로 넘기는 줄) ──
          FutureBuilder<List<CcmSong>>(
            future: _songs,
            builder: (_, snap) {
              final songs = snap.data ?? const <CcmSong>[];
              if (songs.isEmpty) return const SizedBox.shrink();
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                heading('새 찬양', '찬양팀 채널에 올라온 곡'),
                const SizedBox(height: 8),
                SizedBox(
                  height: 206,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    itemCount: songs.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, i) {
                      final s = songs[i];
                      return Semantics(
                        button: true,
                        label: '${s.title}, ${s.team}, 듣기',
                        child: InkWell(
                          key: ValueKey('share-song-${s.id}'),
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _play(s),
                          child: ExcludeSemantics(
                            child: SizedBox(
                              width: 236,
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Stack(alignment: Alignment.center, children: [
                                    Image.network(
                                      'https://i.ytimg.com/vi/${s.id}/mqdefault.jpg',
                                      width: 236, height: 133, fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => Container(
                                          width: 236, height: 133, color: line,
                                          child: TIcon(TG.hymn, size: 30, color: sub)),
                                    ),
                                    Container(
                                      width: 44, height: 44,
                                      decoration: BoxDecoration(
                                          color: Colors.black.withValues(alpha: 0.55), shape: BoxShape.circle),
                                      child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 30),
                                    ),
                                  ]),
                                ),
                                const SizedBox(height: 8),
                                Text(s.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 14.5, height: 1.3, fontWeight: FontWeight.w600, color: ink)),
                                const SizedBox(height: 2),
                                Text('${s.team} · ${s.agoFrom(_today)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 13, color: sub)),
                              ]),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 22),
              ]);
            },
          ),

          // ── 소식 ──
          heading('소식', '보물이 확인한 글만 올라와요'),
          const SizedBox(height: 8),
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
                for (final n in items.take(8))
                  _NewsTile(
                    key: ValueKey('share-news-${n.id}'),
                    item: n,
                    ago: n.agoFrom(_today),
                    ink: ink, sub: sub, gold: gold,
                    line: isDark ? const Color(0xFF16213E) : Colors.white,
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

        ],
      ),
      ),
    );
  }
}

/// 둥근 바로 가기 단추 (금빛 테두리 고리)
class _Quick extends StatelessWidget {
  final String label;
  final TG icon;
  final bool isDark;
  final VoidCallback onTap;
  const _Quick({super.key, required this.label, required this.icon, required this.isDark, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final ink = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: ExcludeSemantics(
          child: SizedBox(
            width: 78,
            child: Column(children: [
              Container(
                width: 62, height: 62,
                padding: const EdgeInsets.all(2.4),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFE2C46A), Color(0xFFC9A84C), Color(0xFF1B4F72)]),
                ),
                child: Container(
                  decoration: BoxDecoration(
                      shape: BoxShape.circle, color: isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF2F2F7)),
                  alignment: Alignment.center,
                  child: TIcon(icon, size: 27, color: isDark ? const Color(0xFFD9B95E) : const Color(0xFF1B4F72)),
                ),
              ),
              const SizedBox(height: 6),
              Text(label, maxLines: 1, style: TextStyle(fontSize: 13, color: ink)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// 오늘의 말씀: 날마다 다른 풍경 위에 본문 그대로, 아래에 단추 줄 (사진 글 한 장처럼).
class _DailyVerseCard extends StatelessWidget {
  final String label, date, text;
  final CardScene scene;
  final bool isDark;
  final VoidCallback onOpen, onCopy, onCard, onKeep;
  const _DailyVerseCard(
      {super.key, required this.label, required this.date, required this.text, required this.scene,
      required this.isDark, required this.onOpen, required this.onCopy, required this.onCard, required this.onKeep});

  @override
  Widget build(BuildContext context) {
    final ink = scene.ink;
    final action = isDark ? const Color(0xFFD9B95E) : const Color(0xFF1B4F72);
    final shadow = [Shadow(color: (scene.darkSky ? Colors.black : Colors.white).withValues(alpha: 0.5), blurRadius: 8)];
    Widget btn(String t, TG g, VoidCallback f) => Expanded(
          child: InkWell(
            onTap: f,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TIcon(g, size: 21, color: action),
                const SizedBox(height: 3),
                Text(t, maxLines: 1, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: action)),
              ]),
            ),
          ),
        );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF16213E) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.10), blurRadius: 14, offset: const Offset(0, 4))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Stack(children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: scene.colors)),
              child: ClipRect(child: CustomPaint(painter: CardScenePainter(scene))),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 330),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(26, 18, 26, 96),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                  decoration: BoxDecoration(
                      color: (scene.darkSky ? Colors.black : Colors.white).withValues(alpha: 0.32),
                      borderRadius: BorderRadius.circular(99)),
                  child: Text(date, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ink)),
                ),
                const SizedBox(height: 26),
                Text(text,
                    style: TextStyle(
                        fontFamily: 'NanumMyeongjo', fontSize: 21, height: 1.72, fontWeight: FontWeight.w700,
                        color: ink, shadows: shadow)),
                const SizedBox(height: 14),
                Text(label,
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700, color: ink.withValues(alpha: 0.9), shadows: shadow)),
              ]),
            ),
          ),
        ]),
        Row(children: [
          btn('본문 펴기', TG.bible, onOpen),
          btn('오늘에 남기기', TG.verses, onKeep),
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
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(color: line, borderRadius: BorderRadius.circular(16)), // line = 카드 색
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
