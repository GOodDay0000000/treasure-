// lib/pages/kids_bible_page.dart
//
// 어린이 성경 — 창조부터 바울까지 48편의 이야기.
// 이야기 글은 성경 본문을 바탕으로 이 앱을 위해 새로 쓴 것 (assets/data/kids_bible.json,
// tools/kids_bible/). 다른 어린이 성경을 옮기지 않아 저작권 걱정이 없다.
// 외울 말씀은 개역한글(공개 도메인) 본문에서 그대로 불러온다.
// 들려주기는 음성 성경(AudioBible, 기기 음성)을 그대로 쓴다.
// SharedPreferences 'kids_read' = 다 읽은 이야기 id 목록

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_strings.dart';
import '../models/verse_ref.dart';
import '../services/audio_bible_service.dart';
import 'bible_read_page.dart';
import 'book_select_page.dart';

class KidsStory {
  final String id;
  final int order;
  final bool newTestament;
  final String title;
  final String emoji;
  final String book;
  final int chapter, verse, chapterEnd, verseEnd;
  final List<String> story;
  final String memBook;
  final int memChapter, memVerse;
  final List<String> think;
  final String prayer;
  /// 이야기 속 핵심 구절 (개역한글 그대로 보여 줌)
  final List<(String book, int chapter, int verse)> keyVerses;

  KidsStory.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        order = j['order'],
        newTestament = j['testament'] == 'nt',
        title = j['title'],
        emoji = j['emoji'],
        book = j['ref']['book'],
        chapter = j['ref']['chapter'],
        verse = j['ref']['verse'],
        chapterEnd = j['ref']['chapterEnd'],
        verseEnd = j['ref']['verseEnd'],
        story = (j['story'] as List).cast<String>(),
        memBook = j['memory']['book'],
        memChapter = j['memory']['chapter'],
        memVerse = j['memory']['verse'],
        think = (j['think'] as List).cast<String>(),
        prayer = j['prayer'],
        keyVerses = [
          for (final v in (j['verses'] as List? ?? const []))
            (v['book'] as String, v['chapter'] as int, v['verse'] as int),
        ];

  String refLabel() {
    final name = BibleBookNames.get(book, AppLocale.current);
    if (chapter == chapterEnd) return '$name $chapter:$verse–$verseEnd';
    return '$name $chapter:$verse–$chapterEnd:$verseEnd';
  }

  static String verseLabel((String, int, int) v) =>
      '${BibleBookNames.get(v.$1, AppLocale.current)} ${v.$2}:${v.$3}';

  String memLabel() => '${BibleBookNames.get(memBook, AppLocale.current)} $memChapter:$memVerse';

  static List<KidsStory>? _cache;
  static Future<List<KidsStory>> loadAll() async {
    if (_cache != null) return _cache!;
    final raw = await rootBundle.loadString('assets/data/kids_bible.json');
    final list = (jsonDecode(raw)['stories'] as List)
        .map((e) => KidsStory.fromJson(e as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    return _cache = list;
  }
}

const _kidsGold = Color(0xFFC9A84C);
const _sky = Color(0xFF5BA4D9);

// ── 이야기 목록 ─────────────────────────────────────────────
class KidsBiblePage extends StatefulWidget {
  const KidsBiblePage({super.key});
  @override
  State<KidsBiblePage> createState() => _KidsBiblePageState();
}

class _KidsBiblePageState extends State<KidsBiblePage> {
  List<KidsStory> _stories = [];
  Set<String> _read = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool _failed = false;

  Future<void> _load() async {
    List<KidsStory> s;
    try {
      s = await KidsStory.loadAll();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _stories = s;
      _read = (prefs.getStringList('kids_read') ?? <String>[]).toSet();
    });
  }

  void _open(int index) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => KidsStoryPage(stories: _stories, index: index)),
    ).then((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : const Color(0xFFFFFBF2);
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF3A2E1F);
    final sub = isDark ? const Color(0xFF7A90A4) : const Color(0xFF8A7A62);
    final ot = _stories.where((s) => !s.newTestament).toList();
    final nt = _stories.where((s) => s.newTestament).toList();
    final nextIdx = _stories.indexWhere((s) => !_read.contains(s.id));

    Widget grid(List<KidsStory> list) => SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 200,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.92,
            ),
            delegate: SliverChildBuilderDelegate(
              (_, i) {
                final s = list[i];
                return _StoryCard(
                  story: s,
                  read: _read.contains(s.id),
                  isDark: isDark,
                  onTap: () => _open(_stories.indexOf(s)),
                );
              },
              childCount: list.length,
            ),
          ),
        );

    Widget header(String t, String note) => SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(t, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: text)),
              const SizedBox(width: 8),
              Text(note, style: TextStyle(fontSize: 12.5, color: sub)),
            ]),
          ),
        );

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        title: Text('어린이 성경', style: TextStyle(fontWeight: FontWeight.w900, color: text)),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: '이 이야기들은',
            icon: Icon(Icons.info_outline_rounded, color: sub),
            onPressed: () => showDialog(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('어린이 성경 이야기'),
                content: const Text(
                  '성경 본문을 바탕으로 이 앱을 위해 새로 쓴 이야기예요. '
                  '다른 어린이 성경 책을 옮기지 않았어요.\n\n'
                  '이야기마다 성경 어디에 나오는지 적혀 있으니, 아이와 함께 본문도 펼쳐 보세요. '
                  '외울 말씀은 개역한글 성경 그대로예요.\n\n'
                  '들려주기는 기기에 있는 음성으로 읽어 줘요.',
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('알겠어요')),
                ],
              ),
            ),
          ),
        ],
      ),
      body: _stories.isEmpty
          ? Center(
              child: _failed
                  ? Text('이야기를 불러오지 못했어요', style: TextStyle(color: sub))
                  : const CircularProgressIndicator())
          : CustomScrollView(slivers: [
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isDark
                          ? const [Color(0xFF1B2D3F), Color(0xFF243B55)]
                          : const [Color(0xFFFFF1CC), Color(0xFFDDEEFF)],
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(children: [
                    const Text('⛵', style: TextStyle(fontSize: 40)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('성경 이야기 보물찾기',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: text)),
                        const SizedBox(height: 4),
                        Text('${_read.length} / ${_stories.length}개 이야기를 찾았어요',
                            style: TextStyle(fontSize: 13, color: sub)),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: _read.length / _stories.length,
                            minHeight: 8,
                            backgroundColor: Colors.white.withValues(alpha: isDark ? 0.08 : 0.7),
                            valueColor: const AlwaysStoppedAnimation(_kidsGold),
                          ),
                        ),
                        if (nextIdx >= 0) ...[
                          const SizedBox(height: 10),
                          FilledButton.icon(
                            onPressed: () => _open(nextIdx),
                            icon: const Icon(Icons.auto_stories_rounded, size: 18),
                            label: Text('${_stories[nextIdx].order}. ${_stories[nextIdx].title}',
                                overflow: TextOverflow.ellipsis),
                            style: FilledButton.styleFrom(
                              backgroundColor: _kidsGold,
                              foregroundColor: const Color(0xFF0D1B2A),
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        ],
                      ]),
                    ),
                  ]),
                ),
              ),
              header('구약 이야기', '${ot.length}편 · 창조부터 다니엘까지'),
              grid(ot),
              header('신약 이야기', '${nt.length}편 · 예수님과 교회'),
              grid(nt),
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ]),
    );
  }
}

class _StoryCard extends StatelessWidget {
  final KidsStory story;
  final bool read;
  final bool isDark;
  final VoidCallback onTap;
  const _StoryCard({
    required this.story,
    required this.read,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF3A2E1F);
    final sub = isDark ? const Color(0xFF7A90A4) : const Color(0xFF8A7A62);
    final tint = story.newTestament ? _sky : _kidsGold;
    return Material(
      color: isDark ? const Color(0xFF1B2D3F) : Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: read ? _kidsGold : tint.withValues(alpha: isDark ? 0.25 : 0.3),
                width: read ? 1.6 : 1),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('${story.order}',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: tint)),
              ),
              const Spacer(),
              if (read) const Icon(Icons.star_rounded, color: _kidsGold, size: 20),
            ]),
            Expanded(
              child: Center(child: Text(story.emoji, style: const TextStyle(fontSize: 42))),
            ),
            Text(story.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w800, color: text, height: 1.3)),
            const SizedBox(height: 3),
            Text(story.refLabel(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: sub)),
          ]),
        ),
      ),
    );
  }
}

// ── 이야기 한 편 ────────────────────────────────────────────
class KidsStoryPage extends StatefulWidget {
  final List<KidsStory> stories;
  final int index;
  const KidsStoryPage({super.key, required this.stories, required this.index});
  @override
  State<KidsStoryPage> createState() => _KidsStoryPageState();
}

class _KidsStoryPageState extends State<KidsStoryPage> {
  late int _index = widget.index;
  final _audio = AudioBible.instance;
  final _scroll = ScrollController();
  final _paraKeys = <int, GlobalKey>{};
  String? _memText;
  List<String?> _keyTexts = [];
  bool _read = false;
  double _fontSize = 20;

  KidsStory get _s => widget.stories[_index];
  String get _audioKey => 'kids:${_s.id}';
  int get _speaking => _audio.active && _audio.bookKey == _audioKey ? _audio.verse : 0;

  @override
  void initState() {
    super.initState();
    _audio.addListener(_onAudio);
    _loadStory();
  }

  @override
  void dispose() {
    _audio.removeListener(_onAudio);
    if (_audio.bookKey.startsWith('kids:')) _audio.stop();
    _scroll.dispose();
    super.dispose();
  }

  int _shown = 0;
  void _onAudio() {
    if (!mounted) return;
    setState(() {});
    final v = _speaking;
    if (v > 0 && v != _shown) {
      _shown = v;
      final ctx = _paraKeys[v]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx,
            duration: const Duration(milliseconds: 400), alignment: 0.2, curve: Curves.easeOut);
      }
    }
  }

  Future<void> _loadStory() async {
    // 기다리는 사이에 다른 이야기로 넘어가면 이 결과는 버린다 —
    // 앞 이야기의 말씀이 지금 이야기의 구절 표시 아래에 놓이지 않게.
    final s = _s;
    final prefs = await SharedPreferences.getInstance();
    final read = (prefs.getStringList('kids_read') ?? <String>[]).contains(s.id);
    final mem = await _verseText((s.memBook, s.memChapter, s.memVerse));
    final keys = [for (final v in s.keyVerses) await _verseText(v)];
    if (!mounted || s.id != _s.id) return;
    setState(() {
      _read = read;
      _memText = mem;
      _keyTexts = keys;
      _fontSize = prefs.getDouble('kids_font_size') ?? 20;
    });
  }

  // 개역한글(기본 번역본) 본문에서 그 절을 그대로 읽어 온다
  final Map<String, List<String>> _chapters = {};
  Future<String?> _verseText((String, int, int) v) async {
    try {
      final key = '${v.$1}/${v.$2}';
      final list = _chapters[key] ??= (jsonDecode(await rootBundle
                  .loadString('assets/bible/$kDefaultVersion/$key.json')) as List)
          .map((e) => e.toString())
          .toList();
      return v.$3 <= list.length ? list[v.$3 - 1].trim() : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _markRead() async {
    final s = _s; // 누른 그 이야기 (저장하는 사이 다른 이야기로 넘어가도 섞이지 않게)
    final prefs = await SharedPreferences.getInstance();
    final set = (prefs.getStringList('kids_read') ?? <String>[]).toSet()..add(s.id);
    await prefs.setStringList('kids_read', set.toList());
    if (!mounted) return;
    if (s.id == _s.id) setState(() => _read = true);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('⭐ 「${s.title}」 보물을 찾았어요!'),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 2),
    ));
  }

  void _go(int i) {
    if (_audio.bookKey.startsWith('kids:')) _audio.stop();
    setState(() {
      _index = i;
      _memText = null;
      _keyTexts = [];
      _paraKeys.clear();
      _shown = 0;
    });
    _scroll.jumpTo(0);
    _loadStory();
  }

  void _listen() {
    if (_speaking > 0) {
      _audio.playing ? _audio.pause() : _audio.resume();
      return;
    }
    _audio.onChapterEnd = null;
    _shown = 0;
    _audio.start(
      version: kDefaultVersion,
      bookKey: _audioKey,
      bookName: '',
      chapter: 1,
      verses: _s.story,
      heading: '${_s.title}.',
    );
  }

  void _openBible() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BibleReadPage(
          version: kDefaultVersion,
          bookKey: _s.book,
          bookName: BibleBookNames.get(_s.book, AppLocale.current),
          chapter: _s.chapter,
          totalChapters: BookSelectPage.getChapterCount(_s.book),
          highlightVerse: _s.verse,
        ),
      ),
    );
  }

  Future<void> _setFont(double d) async {
    final v = (_fontSize + d).clamp(16.0, 30.0);
    setState(() => _fontSize = v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('kids_font_size', v);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1A2535) : const Color(0xFFFFFBF2);
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF3A2E1F);
    final sub = isDark ? const Color(0xFF7A90A4) : const Color(0xFF8A7A62);
    final card = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final s = _s;
    final tint = s.newTestament ? _sky : _kidsGold;
    final speaking = _speaking;

    Widget box(String title, IconData icon, Color color, Widget child) => Container(
          margin: const EdgeInsets.only(top: 18),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Text(title,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: color)),
            ]),
            const SizedBox(height: 8),
            child,
          ]),
        );

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        title: Text('${s.order} / ${widget.stories.length}',
            style: TextStyle(fontSize: 15, color: sub, fontWeight: FontWeight.w700)),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: '글자 작게',
            icon: Icon(Icons.text_decrease_rounded, color: sub),
            onPressed: () => _setFont(-2),
          ),
          IconButton(
            tooltip: '글자 크게',
            icon: Icon(Icons.text_increase_rounded, color: sub),
            onPressed: () => _setFont(2),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _listen,
        backgroundColor: _kidsGold,
        foregroundColor: const Color(0xFF0D1B2A),
        icon: Icon(speaking > 0 && _audio.playing ? Icons.pause_rounded : Icons.headphones_rounded),
        label: Text(speaking > 0 ? (_audio.playing ? '멈추기' : '이어 듣기') : '들려주기'),
      ),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
        children: [
          Center(child: Text(s.emoji, style: const TextStyle(fontSize: 64))),
          const SizedBox(height: 8),
          Text(s.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: _fontSize + 5, fontWeight: FontWeight.w900, color: text, height: 1.3)),
          const SizedBox(height: 8),
          Center(
            child: ActionChip(
              avatar: Icon(Icons.menu_book_rounded, size: 16, color: tint),
              label: Text('성경에서 읽기 · ${s.refLabel()}'),
              onPressed: _openBible,
              side: BorderSide(color: tint.withValues(alpha: 0.4)),
              backgroundColor: tint.withValues(alpha: 0.08),
            ),
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < s.story.length; i++)
            AnimatedContainer(
              key: _paraKeys.putIfAbsent(i + 1, () => GlobalKey()),
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: speaking == i + 1 ? _kidsGold.withValues(alpha: isDark ? 0.18 : 0.16) : null,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(s.story[i],
                  style: TextStyle(fontSize: _fontSize, height: 1.75, color: text)),
            ),
          if (s.keyVerses.isNotEmpty)
            box(
              '성경은 이렇게 말해요',
              Icons.menu_book_rounded,
              tint,
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (var i = 0; i < s.keyVerses.length; i++)
                  Padding(
                    padding: EdgeInsets.only(bottom: i == s.keyVerses.length - 1 ? 0 : 14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(i < _keyTexts.length ? (_keyTexts[i] ?? '') : '…',
                          style: TextStyle(
                              fontSize: _fontSize - 2,
                              height: 1.75,
                              color: text,
                              fontFamily: 'NanumMyeongjo')),
                      const SizedBox(height: 2),
                      Text('— ${KidsStory.verseLabel(s.keyVerses[i])}',
                          style: TextStyle(fontSize: 12, color: sub)),
                    ]),
                  ),
                const SizedBox(height: 8),
                Text('개역한글 성경 그대로예요',
                    style: TextStyle(fontSize: 11, color: sub.withValues(alpha: 0.8))),
              ]),
            ),
          box(
            '외울 말씀',
            Icons.favorite_rounded,
            const Color(0xFFE57373),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_memText ?? '…',
                  style: TextStyle(
                      fontSize: _fontSize - 1,
                      height: 1.7,
                      color: text,
                      fontFamily: 'NanumMyeongjo',
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text('— ${s.memLabel()} (개역한글)', style: TextStyle(fontSize: 12.5, color: sub)),
            ]),
          ),
          box(
            '이야기 나눠요',
            Icons.forum_rounded,
            _sky,
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final q in s.think)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('💬 ', style: TextStyle(fontSize: _fontSize - 3)),
                    Expanded(
                      child: Text(q,
                          style: TextStyle(fontSize: _fontSize - 3, height: 1.6, color: text)),
                    ),
                  ]),
                ),
            ]),
          ),
          box(
            '함께 기도해요',
            Icons.volunteer_activism_rounded,
            _kidsGold,
            Text(s.prayer, style: TextStyle(fontSize: _fontSize - 3, height: 1.7, color: text)),
          ),
          const SizedBox(height: 22),
          Center(
            child: _read
                ? Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.star_rounded, color: _kidsGold, size: 26),
                    const SizedBox(width: 6),
                    Text('보물을 찾았어요', style: TextStyle(color: sub, fontWeight: FontWeight.w700)),
                  ])
                : FilledButton.icon(
                    onPressed: _markRead,
                    icon: const Icon(Icons.star_rounded),
                    label: const Text('다 읽었어요'),
                    style: FilledButton.styleFrom(
                      backgroundColor: tint,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                    ),
                  ),
          ),
          const SizedBox(height: 18),
          Row(children: [
            if (_index > 0)
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _go(_index - 1),
                  child: Text('← ${widget.stories[_index - 1].title}',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              )
            else
              const Spacer(),
            const SizedBox(width: 10),
            if (_index < widget.stories.length - 1)
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _go(_index + 1),
                  child: Text('${widget.stories[_index + 1].title} →',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              )
            else
              const Spacer(),
          ]),
        ],
      ),
    );
  }
}
