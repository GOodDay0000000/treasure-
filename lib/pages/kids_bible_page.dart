// lib/pages/kids_bible_page.dart
//
// 어린이 성경 — 창조부터 바울까지 64편의 이야기.
// 이야기 글은 성경 본문을 바탕으로 이 앱을 위해 새로 쓴 것 (assets/data/kids_bible.json,
// tools/kids_bible/). 다른 어린이 성경을 옮기지 않아 저작권 걱정이 없다.
// 외울 말씀은 개역한글(공개 도메인) 본문에서 그대로 불러온다.
// 들려주기는 음성 성경(AudioBible, 기기 음성)을 그대로 쓴다.
// 그림은 앱이 직접 그린다 (sheets/kids_art.dart KidsScene) — 이모지·그림 파일 없음.
// 아이콘은 보물 아이콘(TIcon). 화살표만 Material.
// SharedPreferences 'kids_read' = 다 읽은 이야기 id 목록

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_strings.dart';
import '../models/verse_ref.dart';
import '../services/audio_bible_service.dart';
import 'bible_read_page.dart';
import 'book_select_page.dart';
import 'sheets/kids_art.dart';
import 'sheets/treasure_icons.dart';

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
const _navy = Color(0xFF0D1B2A);
const _rose = Color(0xFFE57373);

// 두 화면이 함께 쓰는 색 (밝은 화면·어두운 화면)
class _Pal {
  final bool dark;
  const _Pal(this.dark);
  Color get text => dark ? const Color(0xFFE8E3D8) : const Color(0xFF3A2E1F);
  Color get sub => dark ? const Color(0xFF9AAEC0) : const Color(0xFF7A6A52);
  Color get card => dark ? const Color(0xFF1B2D3F) : Colors.white;
  Color get line => dark ? const Color(0xFF2B4058) : const Color(0xFFEFE6D2);

  /// 밝은 종이 위에서도 읽히는 글자색 (금색·하늘색은 그대로 쓰면 흐리다)
  Color deep(Color c) => dark ? c : Color.lerp(c, const Color(0xFF3A2E1F), 0.42)!;

  /// 옅게 물든 바탕
  Color wash(Color c) => c.withValues(alpha: dark ? 0.14 : 0.11);
}

Color _tintOf(KidsStory s) => s.newTestament ? _sky : _kidsGold;

/// 제목이 낱말 가운데에서 끊기지 않게 ('만 / 드셨어요') 낱말 안 글자 사이에
/// 보이지 않는 이음 표(U+2060)를 넣는다 → 줄은 띄어 쓴 자리에서만 바뀐다.
/// 화면 읽어 주기에는 원래 글을 넘긴다 (semanticsLabel).
String kidsKeepWords(String s) {
  final out = StringBuffer();
  int? prev;
  for (final r in s.runes) {
    final space = r == 0x20 || r == 0x0A;
    if (prev != null && !space && prev != 0x20 && prev != 0x0A) out.writeCharCode(0x2060);
    out.writeCharCode(r);
    prev = r;
  }
  return out.toString();
}

/// 그림(4:3)이 화면 높이의 0.45를 넘지 않는 폭 — 낮고 넓은 창에서 그림만 보이지 않게
double _sceneMaxWidth(BuildContext context) =>
    math.min(520.0, MediaQuery.sizeOf(context).height * 0.45 * 4 / 3);

// ── 이야기 목록 ─────────────────────────────────────────────
class KidsBiblePage extends StatefulWidget {
  const KidsBiblePage({super.key});
  @override
  State<KidsBiblePage> createState() => _KidsBiblePageState();
}

class _KidsBiblePageState extends State<KidsBiblePage> {
  List<KidsStory> _stories = [];
  Set<String> _read = {};
  bool _failed = false;

  /// 보고 있는 쪽 (구약·신약). 저장하지 않고, 처음엔 이어 읽을 이야기가 있는 쪽.
  bool? _nt;

  @override
  void initState() {
    super.initState();
    _load();
  }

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
      if (_nt == null) {
        final next = s.indexWhere((e) => !_read.contains(e.id));
        _nt = next >= 0 && s[next].newTestament;
      }
    });
  }

  void _open(int index) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => KidsStoryPage(stories: _stories, index: index)),
    ).then((_) => _load());
  }

  void _info() => showDialog(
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
      );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pal = _Pal(isDark);
    final bg = isDark ? const Color(0xFF0D1B2A) : const Color(0xFFFFFBF2);
    final nt = _nt ?? false;
    final list = _stories.where((s) => s.newTestament == nt).toList();
    final nextIdx = _stories.indexWhere((s) => !_read.contains(s.id));
    final ts = MediaQuery.textScalerOf(context);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        title: Text('어린이 성경', style: TextStyle(fontWeight: FontWeight.w900, color: pal.text)),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: '이 이야기들은',
            icon: TIcon(TG.help, color: pal.sub),
            onPressed: _info,
          ),
        ],
      ),
      body: _stories.isEmpty
          ? Center(
              child: _failed
                  ? Text('이야기를 불러오지 못했어요', style: TextStyle(color: pal.sub))
                  : const CircularProgressIndicator())
          : CustomScrollView(slivers: [
              SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if (nextIdx >= 0)
                          _ContinueCard(
                              story: _stories[nextIdx], pal: pal, onTap: () => _open(nextIdx))
                        else
                          _AllFoundCard(pal: pal),
                        const SizedBox(height: 14),
                        _Progress(read: _read.length, total: _stories.length, pal: pal),
                        const SizedBox(height: 18),
                        _TestamentSwitch(
                          nt: nt,
                          pal: pal,
                          onChanged: (v) => setState(() => _nt = v),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          nt ? '${list.length}편 · 예수님과 교회' : '${list.length}편 · 창조부터 요나까지',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12.5, color: pal.sub),
                        ),
                        const SizedBox(height: 12),
                      ]),
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                sliver: SliverLayoutBuilder(builder: (context, c) {
                  // 폰은 두 칸, 넓은 화면은 칸을 늘린다
                  final w = c.crossAxisExtent;
                  final cols = w < 640 ? 2 : (w / 250).floor();
                  final cw = (w - 12 * (cols - 1)) / cols;
                  // 그림(4:3) + 제목 세 줄 + 구절 한 줄 — 글자 크기 설정만큼 높이를 늘린다
                  final extent = 6 + (cw - 12) * 0.75 + 8 +
                      ts.scale(15) * 1.3 * 3 + 4 + ts.scale(11.5) * 1.3 + 14;
                  return SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      mainAxisExtent: extent,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (_, i) {
                        final s = list[i];
                        return _StoryCard(
                          key: ValueKey('kids-card-${s.id}'),
                          story: s,
                          read: _read.contains(s.id),
                          pal: pal,
                          onTap: () => _open(_stories.indexOf(s)),
                        );
                      },
                      childCount: list.length,
                    ),
                  );
                }),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 36)),
            ]),
    );
  }
}

// 맨 위 큰 카드: 아직 안 읽은 다음 이야기
class _ContinueCard extends StatelessWidget {
  final KidsStory story;
  final _Pal pal;
  final VoidCallback onTap;
  const _ContinueCard({required this.story, required this.pal, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tint = _tintOf(story);
    return Material(
      key: const ValueKey('kids-continue'),
      color: pal.card,
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: tint.withValues(alpha: 0.45), width: 1.4),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: _sceneMaxWidth(context)),
                child: KidsScene(id: story.id, radius: 18),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 4, 4),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('이어서 읽기',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w800, color: pal.deep(tint))),
                    const SizedBox(height: 2),
                    Text('${story.order}. ${kidsKeepWords(story.title)}',
                        semanticsLabel: '${story.order}. ${story.title}',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: pal.text,
                            height: 1.3)),
                  ]),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 58,
                  height: 58,
                  decoration: const BoxDecoration(color: _kidsGold, shape: BoxShape.circle),
                  child: const TIcon(TG.play, size: 30, color: _navy, accent: _navy),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _AllFoundCard extends StatelessWidget {
  final _Pal pal;
  const _AllFoundCard({required this.pal});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: pal.card,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: _kidsGold.withValues(alpha: 0.5), width: 1.4),
        ),
        child: Row(children: [
          const TIcon(TG.starOn, size: 40, color: _kidsGold, accent: _kidsGold),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('이야기를 모두 찾았어요',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: pal.text)),
              const SizedBox(height: 4),
              Text('다시 읽고 싶은 이야기를 골라 보세요',
                  style: TextStyle(fontSize: 13, color: pal.sub)),
            ]),
          ),
        ]),
      );
}

// 별 n / 64 + 얇은 금색 줄
class _Progress extends StatelessWidget {
  final int read, total;
  final _Pal pal;
  const _Progress({required this.read, required this.total, required this.pal});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(children: [
          const TIcon(TG.starOn, size: 20, color: _kidsGold, accent: _kidsGold),
          const SizedBox(width: 6),
          Text('별 $read / $total',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: pal.text)),
          const SizedBox(width: 12),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : read / total,
                minHeight: 5,
                backgroundColor: pal.line,
                valueColor: const AlwaysStoppedAnimation(_kidsGold),
              ),
            ),
          ),
        ]),
      );
}

// 구약 | 신약
class _TestamentSwitch extends StatelessWidget {
  final bool nt;
  final _Pal pal;
  final ValueChanged<bool> onChanged;
  const _TestamentSwitch({required this.nt, required this.pal, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    Widget seg(String label, bool value, Color tint) {
      final on = nt == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: Material(
            color: on ? tint : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onChanged(value),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 46),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(label,
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: on ? _navy : pal.sub)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: pal.line),
      ),
      child: Row(children: [seg('구약', false, _kidsGold), seg('신약', true, _sky)]),
    );
  }
}

// 그림 카드 한 장
class _StoryCard extends StatelessWidget {
  final KidsStory story;
  final bool read;
  final _Pal pal;
  final VoidCallback onTap;
  const _StoryCard({
    super.key,
    required this.story,
    required this.read,
    required this.pal,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tint = _tintOf(story);
    return Material(
      color: pal.card,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: read ? _kidsGold : pal.line, width: read ? 1.6 : 1),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Stack(children: [
              KidsScene(id: story.id, radius: 14),
              Positioned(
                left: 6,
                top: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: pal.card.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text('${story.order}',
                      style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w900, color: pal.deep(tint))),
                ),
              ),
              if (read)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Semantics(
                    label: '다 읽었어요',
                    child: Container(
                      key: ValueKey('kids-star-${story.id}'),
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                          color: _navy.withValues(alpha: 0.78), shape: BoxShape.circle),
                      child: const TIcon(TG.starOn, size: 18, color: _kidsGold, accent: _kidsGold),
                    ),
                  ),
                ),
            ]),
            // 높이는 격자가 글자 크기에 맞춰 정해 준다 — 넘치면 잘라 낸다
            Expanded(
              child: ClipRect(
                child: OverflowBox(
                  minHeight: 0,
                  alignment: Alignment.topLeft,
                  maxHeight: double.infinity,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(kidsKeepWords(story.title),
                              semanticsLabel: story.title,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              strutStyle: const StrutStyle(
                                  fontSize: 15, height: 1.3, forceStrutHeight: true),
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: pal.text,
                                  height: 1.3)),
                          const SizedBox(height: 4),
                          Text(story.refLabel(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              strutStyle: const StrutStyle(
                                  fontSize: 11.5, height: 1.3, forceStrutHeight: true),
                              style: TextStyle(fontSize: 11.5, color: pal.sub, height: 1.3)),
                        ]),
                  ),
                ),
              ),
            ),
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
      content: Row(children: [
        const TIcon(TG.starOn, size: 20, color: _kidsGold, accent: _kidsGold),
        const SizedBox(width: 8),
        Expanded(child: Text('「${s.title}」 보물을 찾았어요!')),
      ]),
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
    final pal = _Pal(isDark);
    final bg = isDark ? const Color(0xFF1A2535) : const Color(0xFFFFFBF2);
    final text = pal.text, sub = pal.sub;
    final s = _s;
    final tint = _tintOf(s);
    final speaking = _speaking;
    final last = widget.stories.length - 1;

    // 옅게 물든 상자: 동그란 아이콘 + 제목 + 내용
    Widget box(String title, TG glyph, Color color, Widget child) => Container(
          margin: const EdgeInsets.only(top: 16),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          decoration: BoxDecoration(
            color: pal.wash(color),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: pal.card, shape: BoxShape.circle),
                child: TIcon(glyph, size: 20, color: pal.deep(color), accent: _kidsGold),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(title,
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w900, color: pal.deep(color))),
              ),
            ]),
            const SizedBox(height: 12),
            child,
          ]),
        );

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        title: Text('${_index + 1} / ${widget.stories.length}',
            style: TextStyle(fontSize: 15, color: sub, fontWeight: FontWeight.w700)),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: '글자 작게',
            icon: TIcon(TG.textDown, color: sub),
            onPressed: () => _setFont(-2),
          ),
          IconButton(
            tooltip: '글자 크게',
            icon: TIcon(TG.textUp, color: sub),
            onPressed: () => _setFont(2),
          ),
        ],
      ),
      // 아래 막대 하나: 앞 이야기 · 들려주기 · 다음 이야기
      bottomNavigationBar: Material(
        color: isDark ? const Color(0xFF15202E) : Colors.white,
        child: Container(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: pal.line))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
              child: Row(children: [
                Expanded(
                  child: _NavButton(
                    key: const ValueKey('kids-nav-prev'),
                    label: '앞 이야기',
                    hint: _index > 0 ? widget.stories[_index - 1].title : null,
                    back: true,
                    color: text,
                    onTap: _index > 0 ? () => _go(_index - 1) : null,
                  ),
                ),
                _ListenButton(
                  label: speaking > 0 ? (_audio.playing ? '멈추기' : '이어 듣기') : '들려주기',
                  glyph: speaking > 0 ? (_audio.playing ? TG.pause : TG.play) : TG.listen,
                  color: text,
                  onTap: _listen,
                ),
                Expanded(
                  child: _NavButton(
                    key: const ValueKey('kids-nav-next'),
                    label: '다음 이야기',
                    hint: _index < last ? widget.stories[_index + 1].title : null,
                    back: false,
                    color: text,
                    onTap: _index < last ? () => _go(_index + 1) : null,
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: _sceneMaxWidth(context)),
              child: KidsScene(id: s.id, radius: 24),
            ),
          ),
          const SizedBox(height: 16),
          Text(kidsKeepWords(s.title),
              semanticsLabel: s.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: _fontSize + 6, fontWeight: FontWeight.w900, color: text, height: 1.3)),
          const SizedBox(height: 10),
          Center(
            child: Material(
              color: pal.wash(tint),
              borderRadius: BorderRadius.circular(22),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _openBible,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    TIcon(TG.bible, size: 18, color: pal.deep(tint), accent: _kidsGold),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text('성경에서 읽기 · ${s.refLabel()}',
                          style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: pal.deep(tint))),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < s.story.length; i++)
            AnimatedContainer(
              key: _paraKeys.putIfAbsent(i + 1, () => GlobalKey()),
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: speaking == i + 1 ? _kidsGold.withValues(alpha: isDark ? 0.18 : 0.16) : null,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(s.story[i],
                  style: TextStyle(fontSize: _fontSize, height: 1.8, color: text)),
            ),
          if (s.keyVerses.isNotEmpty)
            box(
              '성경은 이렇게 말해요',
              TG.bible,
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
                    style: TextStyle(fontSize: 11, color: sub.withValues(alpha: 0.85))),
              ]),
            ),
          box(
            '외울 말씀',
            TG.heart,
            _rose,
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
            TG.talk,
            _sky,
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final q in s.think)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: EdgeInsets.only(top: (_fontSize - 3) * 0.3, right: 8),
                      child: TIcon(TG.talk,
                          size: _fontSize - 3, color: pal.deep(_sky), accent: _kidsGold),
                    ),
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
            TG.pray,
            _kidsGold,
            Text(s.prayer, style: TextStyle(fontSize: _fontSize - 3, height: 1.7, color: text)),
          ),
          const SizedBox(height: 24),
          Center(
            child: _read
                ? Container(
                    key: const ValueKey('kids-found'),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    decoration: BoxDecoration(
                      color: pal.wash(_kidsGold),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const TIcon(TG.starOn, size: 28, color: _kidsGold, accent: _kidsGold),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text('보물을 찾았어요',
                            style: TextStyle(
                                fontSize: 16,
                                color: pal.deep(_kidsGold),
                                fontWeight: FontWeight.w900)),
                      ),
                    ]),
                  )
                : Material(
                    color: _kidsGold,
                    borderRadius: BorderRadius.circular(32),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: _markRead,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 60, minWidth: 200),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
                          child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const TIcon(TG.star, size: 28, color: _navy, accent: _navy),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Text('다 읽었어요',
                                      style: TextStyle(
                                          fontSize: 18,
                                          color: _navy,
                                          fontWeight: FontWeight.w900)),
                                ),
                              ]),
                        ),
                      ),
                    ),
                  ),
          ),
          // 다음에 무엇이 나오는지: 작은 그림 + 제목 (마지막 이야기에는 없음)
          if (_index < last) ...[
            const SizedBox(height: 22),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: _NextCard(
                  story: widget.stories[_index + 1],
                  pal: pal,
                  onTap: () => _go(_index + 1),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// 이야기 끝의 '다음 이야기' 카드 — 아래 막대의 다음 이야기와 같은 일을 한다
class _NextCard extends StatelessWidget {
  final KidsStory story;
  final _Pal pal;
  final VoidCallback onTap;
  const _NextCard({required this.story, required this.pal, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tint = _tintOf(story);
    return Material(
      key: const ValueKey('kids-next-card'),
      color: pal.card,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: pal.line),
          ),
          child: Row(children: [
            SizedBox(width: 104, child: KidsScene(id: story.id, radius: 15)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('다음 이야기는',
                        style: TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w800, color: pal.deep(tint))),
                    const SizedBox(height: 3),
                    Text(kidsKeepWords(story.title),
                        semanticsLabel: story.title,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w900,
                            color: pal.text,
                            height: 1.3)),
                  ]),
            ),
            const SizedBox(width: 6),
            Icon(Icons.arrow_forward_rounded, size: 22, color: pal.sub),
            const SizedBox(width: 4),
          ]),
        ),
      ),
    );
  }
}

// 아래 막대의 앞·다음 이야기 (없으면 흐리게)
class _NavButton extends StatelessWidget {
  final String label;
  final String? hint;
  final bool back;
  final Color color;
  final VoidCallback? onTap;
  const _NavButton({
    super.key,
    required this.label,
    required this.hint,
    required this.back,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = onTap == null ? color.withValues(alpha: 0.28) : color;
    final arrow = Icon(back ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
        size: 20, color: c);
    final button = InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (back) ...[arrow, const SizedBox(width: 4)],
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label,
                    maxLines: 1,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: c)),
              ),
            ),
            if (!back) ...[const SizedBox(width: 4), arrow],
          ]),
        ),
      ),
    );
    return hint == null ? button : Tooltip(message: hint!, child: button);
  }
}

// 가운데 큰 동그란 단추: 들려주기 · 멈추기 · 이어 듣기
class _ListenButton extends StatelessWidget {
  final String label;
  final TG glyph;
  final Color color;
  final VoidCallback onTap;
  const _ListenButton({
    required this.label,
    required this.glyph,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        key: const ValueKey('kids-listen'),
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 60,
              height: 60,
              decoration: const BoxDecoration(color: _kidsGold, shape: BoxShape.circle),
              child: TIcon(glyph, size: 30, color: _navy, accent: _navy),
            ),
            const SizedBox(height: 3),
            SizedBox(
              width: 84,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label,
                    maxLines: 1,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: color)),
              ),
            ),
          ]),
        ),
      );
}
