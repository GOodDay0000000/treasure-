// lib/pages/search_page.dart
//
// 통합 검색 — 홈·본문·사전 어디서 눌러도 이 화면 하나가 열린다.
// 찾는 곳: 성경 본문 · 사전(66권·성경 사전·주제·배경·연대기·통계) · 원어 · 찬송·어린이 이야기 · 내 말씀메모
// '요 3:16'처럼 적으면 맨 위에 그 구절이 나온다.

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/verse_ref.dart';
import '../services/bookmark_service.dart';
import '../services/highlight_service.dart';
import '../services/hymn_service.dart';
import '../services/memo_service.dart';
import '../services/verse_search_service.dart';
import '../utils/hangul.dart';
import 'book_select_page.dart';
import 'dictionary_catalog.dart';
import 'kids_bible_page.dart';
import 'memo_detail_page.dart';
import 'sheets/hymn_panel.dart';
import 'sheets/leather_index.dart';
import 'sheets/study_style.dart';
import 'sheets/treasure_icons.dart';

const kSearchSuggestions = ['사랑', '요 3:16', '다윗', '안식일', '두려워 말라', '에베소서'];

/// 최근 찾은 말 (예전 사전 기록을 그대로 이어 쓴다)
class SearchHistory {
  static const _key = 'dictionary_chat_history';
  static Future<List<String>> load() async =>
      ((await SharedPreferences.getInstance()).getStringList(_key) ?? const <String>[])
          .reversed.toList();
  static Future<void> add(String q) async {
    final p = await SharedPreferences.getInstance();
    final l = [...?p.getStringList(_key)]..remove(q)..add(q);
    await p.setStringList(_key, l.length > 30 ? l.sublist(l.length - 30) : l);
  }
  static Future<void> clear() async =>
      (await SharedPreferences.getInstance()).remove(_key);
}

Future<void> openSearch(BuildContext context, [String query = '']) => Navigator.push(
    context, MaterialPageRoute(builder: (_) => SearchPage(initialQuery: query)));

enum _Tab { all, verse, dict, original, more, mine }

class SearchPage extends StatefulWidget {
  final String initialQuery;
  const SearchPage({super.key, this.initialQuery = ''});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late final _ctrl = TextEditingController(text: widget.initialQuery);
  final _focus = FocusNode();
  Timer? _debounce;
  int _token = 0;

  String _query = '';
  String _version = kDefaultVersion;
  // 바로 가기 카드는 '펴기'로 열리는 번역본(읽던 번역본)으로 확인하고 보여 준다 — '말씀' 칸에서 고른 번역본과 다를 수 있다
  String _readVersion = kDefaultVersion;
  int _scope = 0;
  _Tab _tab = _Tab.all;
  List<String> _recent = const [];

  SpokenRef? _ref;
  // 바로 가기 카드에 보일 절 (절 번호, 본문 그대로)
  List<(int, String)> _refText = const [];
  List<VerseHit>? _verses; // null = 찾는 중
  List<SearchHit>? _dict;
  List<SearchHit> _original = const [], _more = const [], _mine = const [];

  // (이름, 시작 권, 끝 권) — 권 목록 순서
  static final List<(String, int, int)> _scopes = () {
    final out = <(String, int, int)>[('전체 성경', 0, 66), ('구약', 0, 39), ('신약', 39, 66)];
    var i = 0;
    for (final (name, _, n) in kOtGroups) {
      out.add((name, i, i += n));
    }
    for (final (name, _, n) in kNtGroups) {
      out.add((name == '역사서' ? '사도행전' : name == '예언서' ? '요한계시록' : name, i, i += n));
    }
    return out;
  }();

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final p = await SharedPreferences.getInstance();
    final recent = await SearchHistory.load();
    if (!mounted) return;
    setState(() {
      _version = resolveVersion(p.getString('last_version'));
      _readVersion = _version;
      _recent = recent;
    });
    if (widget.initialQuery.isNotEmpty) {
      _submit(widget.initialQuery);
    } else {
      _focus.requestFocus();
      VerseSearch.load(_version); // 적는 동안 미리 읽어 둔다
      DictionaryCatalog.warmUp();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _typed(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _run(v));
    setState(() {});
  }

  void _submit(String v) {
    _debounce?.cancel();
    final q = v.trim();
    if (q.isEmpty) return;
    if (_ctrl.text != q) _ctrl.text = q;
    _focus.unfocus();
    _remember(q);
    _run(q);
  }

  void _remember(String q) => SearchHistory.add(q).then((_) async {
        final r = await SearchHistory.load();
        if (mounted) setState(() => _recent = r);
      });

  Future<void> _run(String raw) async {
    final q = raw.trim();
    if (q == _query && _verses != null && _dict != null) return;
    final t = ++_token;
    if (q.isEmpty) {
      setState(() { _query = ''; _verses = _dict = null; });
      return;
    }
    setState(() {
      if (q != _query) _tab = _Tab.all;
      _query = q;
      _ref = null;
      _refText = const [];
      _verses = _dict = null;
      _original = _more = const [];
      _mine = _searchMine(q);
    });
    // 구절 이름이면 그 장을 읽어 정말 있는 절일 때만 바로 가기 카드를 보인다 ('요 3:99'는 없는 절)
    VerseSearch.resolve(_readVersion, q).then((ref) async {
      if (ref == null || !mounted || t != _token) return;
      final ch = await VerseSearch.chapterText(_readVersion, ref.bookKey, ref.chapter);
      if (!mounted || t != _token) return;
      final from = ref.verse ?? 1;
      setState(() {
        _ref = ref;
        _refText = [
          for (var v = from; v <= (ref.endVerse ?? from) && v <= ch.length; v++)
            if (ch[v - 1].trim().isNotEmpty) (v, ch[v - 1].trim()),
        ];
      });
    });
    final catalog = DictionaryCatalog(context);
    Future.wait([catalog.searchAll(q), _searchMore(q)]).then((r) {
      if (!mounted || t != _token) return;
      bool original(SearchHit h) => h.kind.startsWith('히브리어') || h.kind.startsWith('헬라어');
      setState(() {
        // 이름이 똑같은 주제 글이 있으면 맨 앞에
        bool lead(SearchHit h) => h.score == 3 && h.kind == '주제별 탐구';
        final words = r[0].where((h) => !original(h));
        _dict = [...words.where(lead), ...words.where((h) => !lead(h))];
        _original = r[0].where(original).toList();
        _more = r[1];
      });
    });
    await _runVerses(q, t);
  }

  Future<void> _runVerses(String q, int t) async {
    final found = isChosungQuery(q) ? const <VerseHit>[] : await VerseSearch.search(_version, q);
    if (mounted && t == _token) setState(() => _verses = found);
  }

  Future<List<SearchHit>> _searchMore(String q) async {
    final cho = isChosungQuery(q);
    bool has(String? s) => s != null && (cho
        ? toChosung(s.replaceAll(' ', '')).contains(q)
        : s.toLowerCase().contains(q.toLowerCase()));
    final number = RegExp(r'^(?:찬송가?|새찬송가)?\s*(\d+)\s*장?$').firstMatch(q)?[1];
    final hymns = await HymnService().all();
    final stories = await KidsStory.loadAll();
    return [
      for (final h in hymns)
        if (has(h.title) || (!cho && has(h.enTitle)) || number == '${h.number}')
          SearchHit(
            kind: '찬송 · 새찬송가 ${h.number}장',
            title: h.title,
            subtitle: h.refs.isEmpty ? '' : '근거 말씀 ${refLabel('${h.refs.first.book}:${h.refs.first.chapter}:${h.refs.first.v1}')}',
            detail: '',
            score: 2,
            onTap: h.refs.isEmpty ? null : () => showHymnPanel(context,
                bookKey: h.refs.first.book,
                chapter: h.refs.first.chapter,
                highlightVerse: h.refs.first.v1),
          ),
      for (final (i, s) in stories.indexed)
        if (has(s.title) || (!cho && s.story.any(has)))
          SearchHit(
            kind: '어린이 성경',
            title: s.title,
            subtitle: s.refLabel(),
            detail: '',
            score: 1,
            onTap: () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => KidsStoryPage(stories: stories, index: i))),
          ),
    ];
  }

  List<SearchHit> _searchMine(String q) {
    if (isChosungQuery(q)) return const [];
    final low = q.toLowerCase();
    try {
      return [
        for (final m in MemoService.getAll())
          if (m.searchText.contains(low))
            SearchHit(
              kind: '글 메모', title: m.previewTitle, subtitle: m.previewContent, detail: '', score: 2,
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => MemoDetailPage(existingMemo: m))),
            ),
        for (final r in [
          ...HighlightService.getAll().map((h) => h.verseRef),
          ...BookmarkService.getAll().map((b) => b.verseRef),
        ])
          if ('${r.label} ${r.verseText}'.toLowerCase().contains(low))
            SearchHit(
              kind: '표시한 말씀', title: r.label, subtitle: r.verseText, detail: '', score: 1,
              onTap: () => openRef(context, '${r.bookKey}:${r.chapter}:${r.verse}'),
            ),
      ];
    } catch (_) {
      return const []; // 저장소가 아직 안 열린 때
    }
  }

  // ── 화면 ───────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    final bg = c.isDark ? const Color(0xFF0D1B2A) : const Color(0xFFF7F9FC);
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        toolbarHeight: 68,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: TextField(
            key: const ValueKey('search-field'),
            controller: _ctrl,
            focusNode: _focus,
            textInputAction: TextInputAction.search,
            onChanged: _typed,
            onSubmitted: _submit,
            style: TextStyle(fontSize: 17, color: c.ink),
            decoration: InputDecoration(
              hintText: '말씀, 낱말, 요 3:16',
              hintStyle: TextStyle(fontSize: 16, color: c.sub),
              isDense: true,
              filled: true,
              fillColor: c.isDark ? const Color(0xFF1B2D3F) : Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              prefixIcon: Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 10, 0),
                child: TIcon(TG.find, size: 22, color: c.sub),
              ),
              prefixIconConstraints: const BoxConstraints(minHeight: 48),
              suffixIcon: _ctrl.text.isEmpty ? null : IconButton(
                tooltip: '지우기',
                icon: Icon(Icons.close_rounded, size: 20, color: c.sub),
                onPressed: () {
                  _debounce?.cancel(); // 지운 말을 조금 뒤에 다시 찾던 것
                  _ctrl.clear();
                  _run('');
                  _focus.requestFocus();
                },
              ),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: c.line)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: c.primary, width: 1.6)),
            ),
          ),
        ),
      ),
      body: SafeArea(top: false, child: _query.isEmpty ? _before(c) : _results(c)),
    );
  }

  Widget _before(StudyColors c) {
    final words = _recent.isEmpty ? kSearchSuggestions : _recent.take(12).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: [
      Row(children: [
        Expanded(child: Text(_recent.isEmpty ? '이렇게 찾아보세요' : '최근 찾은 말', style: c.small)),
        if (_recent.isNotEmpty)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: c.sub),
            onPressed: () async {
              await SearchHistory.clear();
              if (mounted) setState(() => _recent = const []);
            },
            child: const Text('지우기'),
          ),
      ]),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final w in words) StudyTag(w, onTap: () => _submit(w)),
      ]),
    ]);
  }

  List<VerseHit>? get _scoped {
    final all = _verses;
    if (all == null || _scope == 0) return all;
    final (_, a, b) = _scopes[_scope];
    final keys = {for (final x in BookSelectPage.allBooks.sublist(a, b)) x['key']};
    return all.where((v) => keys.contains(v.bookKey)).toList();
  }

  Widget _results(StudyColors c) {
    final tabs = <(_Tab, String, int?)>[
      (_Tab.all, '전체', null),
      (_Tab.verse, '말씀', _verses?.length),
      (_Tab.dict, '사전', _dict?.length),
      (_Tab.original, '원어', _original.length),
      (_Tab.more, '찬송·이야기', _more.length),
      (_Tab.mine, '내 메모', _mine.length),
    ];
    return Column(children: [
      SizedBox(
        height: 48,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            for (final (t, name, n) in tabs)
              if (t == _Tab.all || t == _tab || n == null || n > 0)
                _chip(c, n == null || t == _Tab.all ? name : '$name ${_count(n)}',
                    t == _tab, () => setState(() => _tab = t), key: ValueKey('search-tab-${t.name}')),
          ],
        ),
      ),
      Expanded(child: switch (_tab) {
        _Tab.all => _all(c),
        _Tab.verse => _verseList(c),
        _Tab.dict => _hitList(c, _dict),
        _Tab.original => _hitList(c, _original),
        _Tab.more => _hitList(c, _more),
        _Tab.mine => _hitList(c, _mine),
      }),
    ]);
  }

  String _count(int n) => '$n'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');

  Widget _chip(StudyColors c, String label, bool on, VoidCallback onTap, {Key? key}) => Padding(
        padding: const EdgeInsets.only(right: 4),
        child: Semantics(
          button: true,
          selected: on,
          child: InkWell(
            key: key,
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Container(
              alignment: Alignment.center,
              margin: const EdgeInsets.symmetric(vertical: 5),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: on ? c.primary.withValues(alpha: c.isDark ? 0.2 : 0.1) : null,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(label,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                      color: on ? c.primary : c.sub)),
            ),
          ),
        ),
      );

  Widget _all(StudyColors c) {
    final verses = _verses, dict = _dict;
    if (_ref == null && verses == null && dict == null) return _loading(c);
    final rows = <Widget>[
      if (_ref != null) _refCard(c, _ref!),
      if (dict != null && dict.isNotEmpty && dict.first.score == 3) _best(c, dict.first),
    ];
    void section(String title, _Tab tab, int total, List<Widget> items) {
      if (total == 0) return;
      rows.add(Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 2),
        child: Row(children: [
          Expanded(child: Text('$title ${_count(total)}', style: c.serif(18))),
          if (total > items.length)
            TextButton(
              onPressed: () => setState(() => _tab = tab),
              child: const Text('모두 보기'),
            ),
        ]),
      ));
      rows.addAll(items);
    }

    if (_mine.isNotEmpty) {
      section('내 메모', _Tab.mine, _mine.length, [for (final h in _mine.take(2)) _row(c, h)]);
    }
    if (verses == null) {
      rows.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Text('성경 본문에서 찾고 있어요…', style: c.small),
      ));
    } else {
      section('말씀', _Tab.verse, verses.length, [for (final v in verses.take(4)) _verse(c, v)]);
    }
    if (dict != null) {
      final rest = dict.isNotEmpty && dict.first.score == 3 ? dict.skip(1) : dict;
      section('사전', _Tab.dict, dict.length, [for (final h in rest.take(4)) _row(c, h)]);
    }
    section('원어', _Tab.original, _original.length, [for (final h in _original.take(3)) _row(c, h)]);
    section('찬송·이야기', _Tab.more, _more.length, [for (final h in _more.take(3)) _row(c, h)]);
    if (rows.isEmpty) return _empty(c);
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: rows,
    );
  }

  Widget _loading(StudyColors c) => Center(child: Text('찾고 있어요…', style: c.small));

  Widget _empty(StudyColors c) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text('‘$_query’을(를) 찾지 못했어요.\n낱말을 짧게 바꿔 보세요.',
              textAlign: TextAlign.center, style: c.body),
        ),
      );

  void _open(VoidCallback? f) {
    if (f == null) return;
    _remember(_query);
    _focus.unfocus();
    f();
  }

  /// '요 3:16'으로 바로 가기
  Widget _refCard(StudyColors c, SpokenRef r) => _card(c, () => openRef(context, r.ref), [
        Row(children: [
          Expanded(child: Text(
              r.endVerse == null ? refLabel(r.ref) : '${refLabel(r.ref)}–${r.endVerse}',
              style: c.serif(20, color: c.gold))),
          Text('펴기', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.primary)),
          Icon(Icons.chevron_right_rounded, color: c.primary),
        ]),
        if (_refText.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text.rich(
              TextSpan(children: [
                for (final (v, text) in _refText) ...[
                  // 여러 절이면 절 번호를 작게 붙인다 (본문은 그대로)
                  if (_refText.length > 1)
                    TextSpan(text: '$v ', style: TextStyle(fontSize: 12, color: c.gold)),
                  TextSpan(text: '$text '),
                ],
              ]),
              maxLines: _refText.length > 1 ? 6 : 3,
              overflow: TextOverflow.ellipsis,
              style: c.serif(16, height: 1.7).copyWith(fontWeight: FontWeight.w400)),
        ],
      ], key: const ValueKey('search-ref'));

  Widget _best(StudyColors c, SearchHit h) => _card(c, h.onTap, [
        Text(h.kind, style: c.small),
        const SizedBox(height: 6),
        Text(h.title, style: c.serif(21)),
        if (h.detail.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(h.detail, maxLines: 4, overflow: TextOverflow.ellipsis,
              style: c.body.copyWith(height: 1.6)),
        ],
      ], key: const ValueKey('search-best'));

  Widget _card(StudyColors c, VoidCallback? onTap, List<Widget> children, {Key? key}) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Material(
          key: key,
          color: c.isDark ? const Color(0xFF1B2D3F) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _open(onTap),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
            ),
          ),
        ),
      );

  Widget _line(StudyColors c, VoidCallback? onTap, List<Widget> children) => InkWell(
        onTap: () => _open(onTap),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line, width: 0.7))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
        ),
      );

  Widget _verse(StudyColors c, VerseHit v) => _line(c, () => openRef(context, v.ref), [
        Text(refLabel(v.ref),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.gold)),
        const SizedBox(height: 4),
        Text.rich(TextSpan(children: _mark(v.text, c)),
            style: c.serif(16, height: 1.7).copyWith(fontWeight: FontWeight.w400)),
      ]);

  /// 찾은 말에 옅은 형광
  List<TextSpan> _mark(String text, StudyColors c) {
    final low = text.toLowerCase(), q = _query.toLowerCase();
    final words = low.contains(q) ? [q] : q.split(RegExp(r'\s+'));
    final re = RegExp(words.map(RegExp.escape).join('|'));
    final out = <TextSpan>[];
    var at = 0;
    for (final m in re.allMatches(low)) {
      if (m.end > text.length) break;
      if (m.start > at) out.add(TextSpan(text: text.substring(at, m.start)));
      out.add(TextSpan(
          text: text.substring(m.start, m.end),
          style: TextStyle(
              fontWeight: FontWeight.w700,
              backgroundColor: const Color(0xFFC9A84C).withValues(alpha: 0.28))));
      at = m.end;
    }
    out.add(TextSpan(text: text.substring(at)));
    return out;
  }

  Widget _row(StudyColors c, SearchHit h) => _line(c, h.onTap, [
        Text(h.kind, style: c.small),
        const SizedBox(height: 2),
        Text.rich(TextSpan(children: [
          if (h.lead != null && h.lead!.isNotEmpty)
            TextSpan(text: '${h.lead}  ', style: TextStyle(fontSize: 22, color: c.gold)),
          TextSpan(text: h.title),
        ]), style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: c.ink)),
        if (h.subtitle.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(h.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: c.small),
        ],
      ]);

  Widget _hitList(StudyColors c, List<SearchHit>? hits) {
    if (hits == null) return _loading(c);
    if (hits.isEmpty) return _empty(c);
    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      itemCount: hits.length,
      itemBuilder: (_, i) => _row(c, hits[i]),
    );
  }

  Widget _verseList(StudyColors c) {
    final list = _scoped;
    final version = BookSelectPage.versions.firstWhere((v) => v.key == _version,
        orElse: () => BookSelectPage.versions.first);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          _pick(c, 'search-version', version.name, [
            for (final v in BookSelectPage.versions) if (v.available) v.name,
          ], (i) {
            final v = BookSelectPage.versions.where((v) => v.available).elementAt(i).key;
            if (v == _version) return;
            setState(() { _version = v; _verses = null; });
            _runVerses(_query, _token);
          }),
          _pick(c, 'search-scope', _scopes[_scope].$1, [for (final s in _scopes) s.$1],
              (i) => setState(() => _scope = i)),
          const Spacer(),
          if (list != null) Text('${_count(list.length)}절', style: c.small),
          const SizedBox(width: 8),
        ]),
      ),
      Expanded(
        child: list == null
            ? _loading(c)
            : list.isEmpty
                ? _empty(c)
                : ListView.builder(
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                    itemCount: list.length,
                    itemBuilder: (_, i) => _verse(c, list[i]),
                  ),
      ),
    ]);
  }

  Widget _pick(StudyColors c, String key, String now, List<String> names, ValueChanged<int> onPick) =>
      PopupMenuButton<int>(
        key: ValueKey(key),
        tooltip: '',
        onSelected: onPick,
        itemBuilder: (_) => [
          for (final (i, n) in names.indexed)
            PopupMenuItem(
              value: i,
              child: Text(n, style: TextStyle(
                  fontWeight: n == now ? FontWeight.w700 : FontWeight.w400,
                  color: n == now ? c.primary : null)),
            ),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(now, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.ink)),
            Icon(Icons.expand_more_rounded, size: 19, color: c.sub),
          ]),
        ),
      );
}
