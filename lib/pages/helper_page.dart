// lib/pages/helper_page.dart
//
// 보물 도우미 대화 화면 (2026-12-18). 찾기 탭의 검색창이 여기를 연다.
// 답은 services/helper_service.dart가 앱에 든 자료에서만 찾아 짓는다 — 화면 아래에 늘 그 사실을 적어 둔다.

import 'bible_map_page.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_strings.dart';
import '../models/verse_ref.dart';
import '../services/helper_service.dart';
import '../services/hymn_service.dart';
import '../services/memo_service.dart';
import '../services/verse_card_service.dart';
import '../services/verse_search_service.dart';
import 'bible_read_page.dart';
import 'book_select_page.dart';
import 'dictionary_catalog.dart';
import 'kids_bible_page.dart';
import 'memo_detail_page.dart';
import 'search_page.dart';
import 'sheets/commentary_sheet.dart';
import 'sheets/hymn_panel.dart';
import 'sheets/treasure_icons.dart';
import 'verse_card_page.dart';

Future<void> openHelper(BuildContext context, [String question = '']) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => HelperPage(initialQuestion: question)));

class _Turn {
  final String question;
  HelperAnswer? answer; // 아직 찾는 중이면 null
  final key = GlobalKey();
  _Turn(this.question);
}

class HelperPage extends StatefulWidget {
  final String initialQuestion;
  const HelperPage({super.key, this.initialQuestion = ''});

  @override
  State<HelperPage> createState() => _HelperPageState();
}

class _HelperPageState extends State<HelperPage> {
  final _field = TextEditingController();
  final _scroll = ScrollController();
  final _turns = <_Turn>[];
  String _version = kDefaultVersion;
  HelperContext? _context; // 바로 앞 답이 무엇에 관한 것이었는지 (이어 묻기)
  Future<void> _queue = Future.value(); // 물음은 한 번에 하나씩 — 앞 답의 자리가 정해진 뒤에 다음 물음을 푼다

  static List<HelperMemo> _findMemos(String q) => [
        for (final m in MemoService.search(q))
          (id: m.id, title: m.previewTitle, body: m.previewContent, verses: m.versesLabel),
      ];

  Future<void> _openExtra(HelperExtra e) async {
    switch (e.type) {
      case 'commentary':
        await showCommentaryPanel(context, bookKey: e.book, chapter: e.chapter, version: _version, highlightVerse: e.verse);
      case 'hymn':
        await showHymnPanel(context, bookKey: e.book, chapter: e.chapter, highlightVerse: e.verse);
      case 'story':
        final stories = await KidsStory.loadAll();
        if (!mounted) return;
        await Navigator.push(
            context, MaterialPageRoute(builder: (_) => KidsStoryPage(stories: stories, index: e.index)));
      case 'map':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => BibleMapPage(focus: e.title)));
      case 'memo':
        final memo = MemoService.getById(e.id);
        if (memo == null) return;
        await Navigator.push(context, MaterialPageRoute(builder: (_) => MemoDetailPage(existingMemo: memo)));
    }
  }

  @override
  void initState() {
    super.initState();
    DictionaryCatalog.warmUp();
    SharedPreferences.getInstance().then((p) {
      _version = p.getString('last_version') ?? kDefaultVersion;
      // 곁들이는 자료(찬송·어린이 이야기)는 작으니 먼저 읽어 둔다
      HymnService().all();
      KidsStory.loadAll();
      if (widget.initialQuestion.trim().isNotEmpty) {
        // 성경 전체 읽기(낱말 찾기용)는 첫 답이 나온 뒤에 — 먼저 시작하면 첫 답이 그 뒤에 줄을 선다
        _ask(widget.initialQuestion).whenComplete(() => VerseSearch.load(_version));
      } else {
        VerseSearch.load(_version); // 적는 동안 미리 읽어 둔다
      }
    });
  }

  @override
  void dispose() {
    _field.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _ask(String question) async {
    final q = question.trim();
    if (q.isEmpty || !mounted) return;
    _field.clear();
    final turn = _Turn(q);
    setState(() => _turns.add(turn));
    _show(turn);
    SearchHistory.add(q);
    // 찾는 중에 또 물으면('다음 절'을 연달아 누르기 등) 줄을 세운다. 겹쳐 돌면 둘 다 같은 앞 답에 기대고,
    // 늦게 온 답이 자리를 덮어쓴다.
    final run = _queue.then((_) => _answer(turn));
    _queue = run.catchError((_) {});
    await run;
  }

  Future<void> _answer(_Turn turn) async {
    if (!mounted) return;
    HelperAnswer a;
    var failed = false;
    try {
      a = await HelperService(
        searchAll: DictionaryCatalog(context).searchAll,
        version: _version,
        memos: _findMemos,
      ).answer(turn.question, prev: _context);
    } catch (_) {
      failed = true;
      a = const HelperAnswer(kind: 'none', text: '찾는 중에 문제가 생겼어요. 다시 물어봐 주세요.');
    }
    if (!mounted) return;
    if (!failed) _context = a.context; // 문제가 생긴 물음 때문에 읽던 자리를 잃지 않는다
    setState(() => turn.answer = a);
    _show(turn);
  }

  // 방금 물은 말을 화면 맨 위에 둔다. 답은 그 아래로 자란다 (목록 끝에 화면 높이만큼 여백이 있어 늘 올릴 수 있다)
  void _show(_Turn turn) => WidgetsBinding.instance.addPostFrameCallback((_) {
    final c = turn.key.currentContext;
    if (c == null) return;
    Scrollable.ensureVisible(c, alignment: 0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  });

  void _openBible(HelperVerse v) {
    final b = BookSelectPage.allBooks.where((e) => e['key'] == v.book).firstOrNull;
    if (b == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BibleReadPage(
          version: _version,
          bookKey: v.book,
          bookName: BibleBookNames.get(v.book, AppLocale.current),
          chapter: v.chapter,
          totalChapters: b['chapters'] as int,
          highlightVerse: v.v1,
        ),
      ),
    );
  }

  Widget _turn(
    _Turn t,
    int i,
    Widget Function(HelperAnswer, int) answer,
    Color primary,
    Color onPrimary,
    Color gold,
    Color sub,
  ) {
    return Column(
      key: t.key,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            margin: const EdgeInsets.only(left: 50, top: 10, bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
            decoration: BoxDecoration(
              color: primary,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(4),
              ),
            ),
            child: Text(t.question, style: TextStyle(fontSize: 16, height: 1.45, color: onPrimary)),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2, right: 8),
              child: Icon(Icons.anchor_rounded, size: 20, color: gold),
            ),
            Expanded(
              child: t.answer == null
                  ? Text('찾고 있어요…', style: TextStyle(fontSize: 15.5, color: sub))
                  : KeyedSubtree(key: ValueKey('helper-answer-$i'), child: answer(t.answer!, i)),
            ),
          ],
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    final bg = isDark ? const Color(0xFF0D1B2A) : const Color(0xFFF7F9FC);
    final card = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final ink = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? const Color(0xFF9DACBA) : const Color(0xFF666660);
    final line = isDark ? const Color(0xFF2C3E50) : const Color(0xFFE0DCD2);
    final gold = isDark ? const Color(0xFFD9B95E) : const Color(0xFF8A6A1C);

    Widget chip(String t, VoidCallback f, {Key? key}) => InkWell(
      key: key,
      onTap: f,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          border: Border.all(color: line),
          borderRadius: BorderRadius.circular(99),
          color: card,
        ),
        child: Text(t, style: TextStyle(fontSize: 14.5, color: ink)),
      ),
    );

    Widget answer(HelperAnswer a, int index) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(a.text, style: TextStyle(fontSize: 16, height: 1.6, color: ink)),
        if (a.title != null) ...[
          const SizedBox(height: 10),
          Material(
            color: card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: line),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: ValueKey('helper-article-$index'),
              onTap: a.onOpen,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (a.source != null)
                      Text(
                        a.source!,
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: gold),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      a.title!,
                      style: TextStyle(
                        fontFamily: 'NanumMyeongjo',
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                    if ((a.body ?? '').isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(a.body!, style: TextStyle(fontSize: 15, height: 1.65, color: ink.withValues(alpha: 0.88))),
                    ],
                    if (a.onOpen != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        '자세히 보기',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: primary),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
        if (a.versesNote != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(a.versesNote!, style: TextStyle(fontSize: 14.5, color: sub)),
          ),
        for (final v in a.verses)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Material(
              color: card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: line),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _openBible(v),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 6, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              v.label,
                              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: gold),
                            ),
                          ),
                          if (v.text.length <= 260)
                            IconButton(
                              tooltip: '말씀 카드 만들기',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => openVerseCardMaker(
                                context,
                                start: VerseCardSpec(
                                  book: v.book,
                                  chapter: v.chapter,
                                  v1: v.v1,
                                  v2: v.v2,
                                  text: v.text,
                                ),
                              ),
                              icon: TIcon(TG.card, size: 21, color: sub),
                            ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: Text(
                          v.text,
                          style: TextStyle(fontFamily: 'NanumMyeongjo', fontSize: 16.5, height: 1.7, color: ink),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (a.extrasNote != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(a.extrasNote!, style: TextStyle(fontSize: 14.5, color: sub)),
          ),
        for (final (n, e) in a.extras.indexed)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Material(
              color: card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: line),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ValueKey('helper-extra-$index-$n'),
                onTap: () => _openExtra(e),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1, right: 10),
                        child: TIcon(
                          switch (e.type) {
                            'commentary' => TG.commentary,
                            'hymn' => TG.hymn,
                            'memo' => TG.memo,
                            'map' => TG.compass,
                            _ => TG.kids,
                          },
                          size: 21,
                          color: sub,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: gold)),
                            const SizedBox(height: 3),
                            Text(e.title, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: ink)),
                            if (e.body.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                e.body,
                                style: TextStyle(fontSize: 14.5, height: 1.6, color: ink.withValues(alpha: 0.86)),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(Icons.chevron_right_rounded, size: 20, color: sub),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (a.related.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('함께 볼 것', style: TextStyle(fontSize: 13.5, color: sub)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final h in a.related) chip('${h.title} · ${h.kind.split(' · ').first}', h.onTap ?? () {})],
          ),
        ],
        if (a.searchQuery != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: TextButton.icon(
              onPressed: () => openSearch(context, a.searchQuery!),
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
              icon: TIcon(TG.find, size: 19, color: primary),
              label: Text(
                '‘${a.searchQuery}’ 찾은 것 모두 보기',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: primary),
              ),
            ),
          ),
        if (a.followUps.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final f in a.followUps) chip(f, () => _ask(f))]),
        ],
        if (a.source != null && a.title == null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('찾은 곳: ${a.source}', style: TextStyle(fontSize: 12.5, color: sub)),
          ),
      ],
    );

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          '보물 도우미',
          style: TextStyle(fontFamily: 'NanumMyeongjo', fontSize: 19, fontWeight: FontWeight.w700, color: ink),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _turns.isEmpty
                ? ListView(
                    padding: const EdgeInsets.fromLTRB(20, 30, 20, 20),
                    children: [
                      Text(
                        '무엇이 궁금하세요?',
                        style: TextStyle(
                          fontFamily: 'NanumMyeongjo',
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '낱말의 뜻, 사람과 곳, 책 소개, 지금 마음에 맞는 말씀을 물어보세요.\n구절을 본 뒤에는 ‘다음 절’, ‘주석 보여 줘’, ‘찬송 있어요?’처럼 이어서 물을 수 있어요.',
                        style: TextStyle(fontSize: 15, height: 1.6, color: sub),
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 8,
                        runSpacing: 10,
                        children: [
                          for (final s in kHelperStarters) chip(s, () => _ask(s), key: ValueKey('helper-start-$s')),
                        ],
                      ),
                    ],
                  )
                : LayoutBuilder(
                    builder: (_, box) => SingleChildScrollView(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      child: Column(
                        children: [
                          for (final (i, t) in _turns.indexed) _turn(t, i, answer, primary, onPrimary, gold, sub),
                          SizedBox(height: box.maxHeight - 70),
                        ],
                      ),
                    ),
                  ),
          ),
          Container(
            decoration: BoxDecoration(
              color: bg,
              border: Border(top: BorderSide(color: line)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 10, 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const ValueKey('helper-field'),
                            controller: _field,
                            autofocus: widget.initialQuestion.trim().isEmpty,
                            textInputAction: TextInputAction.send,
                            onSubmitted: _ask,
                            minLines: 1,
                            maxLines: 3,
                            style: TextStyle(fontSize: 16.5, color: ink),
                            decoration: InputDecoration(
                              hintText: '예: 은혜가 뭐예요?',
                              hintStyle: TextStyle(color: sub),
                              filled: true,
                              fillColor: card,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(color: line),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(color: line),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(color: primary, width: 1.5),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton.filled(
                          key: const ValueKey('helper-send'),
                          tooltip: '물어보기',
                          onPressed: () => _ask(_field.text),
                          style: IconButton.styleFrom(backgroundColor: primary, foregroundColor: onPrimary),
                          icon: const Icon(Icons.arrow_upward_rounded),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('앱에 든 자료에서만 찾아 답해요 · 지어낸 글이 아니에요', style: TextStyle(fontSize: 12, color: sub)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
