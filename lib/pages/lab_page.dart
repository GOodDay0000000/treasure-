// lib/pages/lab_page.dart
//
// 사전 탭 — 단어·정보를 찾아보는 곳 (옛 연구소)
// 대화형 검색: 하단 입력창에 물으면 내 질문 말풍선 + 대표 결과 카드 + 관련 결과가 쌓인다.
//   검색 대상: 66권 · 성경 사전(이스턴 1897 요약 번역) · 주제 · 배경 백과 · 원어 사전(H/G 번호 포함) · 연대기 · 통계
// 첫 화면: 안내 + 추천 검색어 + 둘러보기(분류별 전체 목록)
// 대화 기록: 질문만 기기에 저장(최근 30개) → 다시 열면 같은 질문을 재검색해 복원

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/bible_timeline.dart';
import '../l10n/app_strings.dart';
import '../services/book_info_service.dart';
import 'bible_read_page.dart';
import 'book_info_page.dart';
import 'book_select_page.dart';
import 'dictionary_page.dart';
import 'verse_memo_page.dart';
import '../models/verse_ref.dart';
import '../utils/hangul.dart';

class LabPage extends StatefulWidget {
  const LabPage({super.key});

  @override
  State<LabPage> createState() => _LabPageState();
}

class _LabPageState extends State<LabPage> {
  String _version = kDefaultVersion;

  final _inputCtrl  = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<_Turn> _turns = [];

  static const _historyKey = 'dictionary_chat_history';
  static const _historyLimit = 30;

  @override
  void initState() {
    super.initState();
    _loadLast();
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLast() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final history = prefs.getStringList(_historyKey) ?? const <String>[];
    final restore = _turns.isEmpty && history.isNotEmpty;
    setState(() {
      _version = prefs.getString('last_version') ?? kDefaultVersion;
      if (restore) {
        _turns.addAll(history.map((q) => _Turn(q, _searchAll(q))));
      }
    });
    if (restore) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
    }
  }

  Future<void> _saveHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        _historyKey, _turns.map((t) => t.query).toList());
  }

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('대화를 지울까요?'),
        content: const Text('지금까지 찾아본 기록이 모두 사라져요.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('취소')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('지우기')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(_turns.clear);
    _saveHistory();
  }

  @override
  Widget build(BuildContext context) {
    final isDark  = Theme.of(context).brightness == Brightness.dark;
    final bg      = isDark ? const Color(0xFF0D1B2A) : const Color(0xFFF7F9FC);
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: true,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_library_rounded, size: 20, color: primary),
            const SizedBox(width: 8),
            // 한글 타이틀은 시스템 한글 폰트 사용
            // (DancingScript는 라틴 글리프만 있어 한글에 부적합)
            Text('사전',
                style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: primary)),
          ],
        ),
        actions: [
          if (_turns.isNotEmpty)
            IconButton(
              tooltip: '대화 지우기',
              icon: Icon(Icons.delete_sweep_rounded, color: primary, size: 24),
              onPressed: _confirmClear,
            ),
          IconButton(
            tooltip: '말씀메모',
            icon: Icon(Icons.edit_note_rounded, color: primary, size: 24),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const VerseMemoPage())),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: _turns.isEmpty
              ? _welcome(isDark, primary)
              : _conversation(isDark, primary),
        ),
        _inputBar(isDark, primary),
      ]),
    );
  }

  // ── 첫 화면: 안내 + 추천 검색어 + 둘러보기 ─────────────────
  static const _suggestions = ['사랑', '안식일', '다윗', '출애굽', 'ㅁㅅ', 'G2316'];

  Widget _welcome(bool isDark, Color primary) {
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    const sub  = Color(0xFF8E8E93);
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.local_library_rounded, size: 32, color: primary),
          ),
        ),
        const SizedBox(height: 18),
        Text('무엇이든 찾아보세요',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: text)),
        const SizedBox(height: 8),
        const Text('단어, 인물, 주제, 성경 책, 원어 번호까지\n초성만으로도 찾아드려요',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: sub, height: 1.5)),
        const SizedBox(height: 24),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: _suggestions
              .map((s) => _suggestionChip(s, isDark, primary))
              .toList(),
        ),
        const SizedBox(height: 36),
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 12),
          child: Text('둘러보기',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: sub)),
        ),
        _articleBanner(isDark, primary),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.05,
          children: [
            _browseTile(Icons.auto_stories_rounded, '성경 66권', isDark, primary,
                () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const BookInfoPage()))),
            _browseTile(Icons.translate_rounded, '원어 사전', isDark, primary,
                () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const DictionaryPage()))),
            _browseTile(Icons.auto_awesome_rounded, '주제', isDark, primary, _openAllTopics),
            _browseTile(Icons.account_balance_rounded, '배경 백과', isDark, primary, _openAllBackground),
            _browseTile(Icons.timeline_rounded, '연대기', isDark, primary, _openAllTimeline),
            _browseTile(Icons.bar_chart_rounded, '통계', isDark, primary, _openAllStats),
          ],
        ),
      ],
    );
  }

  Widget _suggestionChip(String label, bool isDark, Color primary) {
    final cardBg = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final border = isDark ? const Color(0xFF2C3E50) : const Color(0xFFE5E5EA);
    final text   = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    return Material(
      color: cardBg,
      shape: StadiumBorder(side: BorderSide(color: border)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => _ask(label),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(label, style: TextStyle(fontSize: 15, color: text)),
        ),
      ),
    );
  }

  Widget _browseTile(IconData icon, String label, bool isDark, Color primary,
      VoidCallback onTap) {
    final cardBg = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final text   = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 22, color: primary),
            ),
            const SizedBox(height: 10),
            Text(label,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: text)),
          ],
        ),
      ),
    );
  }

  // ── 입력창 (채팅 방식) ──────────────────────────────────
  Widget _inputBar(bool isDark, Color primary) {
    final cardBg = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final border = isDark ? const Color(0xFF2C3E50) : const Color(0xFFE5E5EA);
    final text   = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final onPrimary = isDark ? const Color(0xFF0D1B2A) : Colors.white;
    const sub    = Color(0xFF8E8E93);
    OutlineInputBorder outline(Color c) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide(color: c),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Row(children: [
        Expanded(
          child: TextField(
            controller: _inputCtrl,
            textInputAction: TextInputAction.search,
            onSubmitted: _ask,
            style: TextStyle(fontSize: 16, color: text),
            decoration: InputDecoration(
              hintText: '무엇을 찾아볼까요?',
              hintStyle: const TextStyle(fontSize: 16, color: sub),
              filled: true,
              fillColor: cardBg,
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              border: outline(border),
              enabledBorder: outline(border),
              focusedBorder: outline(primary),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Material(
          color: primary,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => _ask(_inputCtrl.text),
            child: SizedBox(
              width: 48,
              height: 48,
              child: Icon(Icons.arrow_upward_rounded, color: onPrimary),
            ),
          ),
        ),
      ]),
    );
  }

  void _ask(String raw) {
    final q = raw.trim();
    if (q.isEmpty) return;
    _inputCtrl.clear();
    FocusScope.of(context).unfocus();
    final answer = _searchAll(q);
    setState(() {
      _turns.add(_Turn(q, answer));
      if (_turns.length > _historyLimit) {
        _turns.removeRange(0, _turns.length - _historyLimit);
      }
    });
    _saveHistory();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
    answer.then((_) {
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
      }
    });
  }

  void _scrollToEnd() {
    if (!_scrollCtrl.hasClients) return;
    _scrollCtrl.animateTo(
      _scrollCtrl.position.maxScrollExtent,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  // ── 대화 ───────────────────────────────────────────────
  Widget _conversation(bool isDark, Color primary) {
    return ListView.builder(
      controller: _scrollCtrl,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      itemCount: _turns.length,
      itemBuilder: (_, i) {
        final t = _turns[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _userBubble(t.query, isDark, primary),
              const SizedBox(height: 14),
              FutureBuilder<List<_SearchHit>>(
                future: t.answer,
                builder: (_, snap) => snap.hasData
                    ? _answer(t.query, snap.data!, isDark, primary)
                    : _botLine('찾고 있어요…', isDark, primary, loading: true),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _userBubble(String query, bool isDark, Color primary) {
    final onPrimary = isDark ? const Color(0xFF0D1B2A) : Colors.white;
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.75),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            color: primary,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(6),
            ),
          ),
          child: Text(query, style: TextStyle(fontSize: 16, color: onPrimary)),
        ),
      ),
    );
  }

  Widget _botLine(String message, bool isDark, Color primary,
      {bool loading = false}) {
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    return Row(children: [
      Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: primary.withValues(alpha: 0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.local_library_rounded, size: 16, color: primary),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(message,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: text)),
      ),
      if (loading)
        const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
    ]);
  }

  Widget _answer(String q, List<_SearchHit> hits, bool isDark, Color primary) {
    const sub = Color(0xFF8E8E93);
    if (hits.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _botLine("'$q'에 대한 내용을 찾지 못했어요", isDark, primary),
          const SizedBox(height: 14),
          const Padding(
            padding: EdgeInsets.only(left: 38, bottom: 8),
            child: Text('이렇게 찾아보세요', style: TextStyle(fontSize: 13, color: sub)),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 38),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _suggestions
                  .map((s) => _suggestionChip(s, isDark, primary))
                  .toList(),
            ),
          ),
        ],
      );
    }
    final rest = hits.skip(1).take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _botLine(hits.length == 1 ? '이걸 찾았어요' : '${hits.length}개를 찾았어요',
            isDark, primary),
        const SizedBox(height: 12),
        _bestCard(hits.first, isDark, primary),
        if (rest.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 16, 0, 8),
            child: Text('관련 결과',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: sub)),
          ),
          ...rest.map((h) => _resultRow(h, isDark, primary)),
        ],
      ],
    );
  }

  Widget _kindBadge(String kind, Color primary) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(kind,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: primary)),
      );

  Widget _bestCard(_SearchHit h, bool isDark, Color primary) {
    final cardBg = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final text   = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: h.onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _kindBadge(h.kind, primary),
              const SizedBox(height: 12),
              if (h.lead != null && h.lead!.isNotEmpty) ...[
                Text(h.lead!, style: TextStyle(fontSize: 34, color: primary)),
                const SizedBox(height: 4),
              ],
              Text(h.title,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: text)),
              if (h.detail.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(h.detail,
                    maxLines: 6,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 15,
                        height: 1.6,
                        color: text.withValues(alpha: 0.85))),
              ],
              if (h.onTap != null) ...[
                const SizedBox(height: 14),
                Row(children: [
                  Text('자세히 보기',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: primary)),
                  Icon(Icons.chevron_right_rounded, size: 20, color: primary),
                ]),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _resultRow(_SearchHit h, bool isDark, Color primary) {
    final cardBg = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final text   = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    const sub    = Color(0xFF8E8E93);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: h.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(h.kind, style: const TextStyle(fontSize: 12, color: sub)),
                    const SizedBox(height: 2),
                    Text(h.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: text)),
                    if (h.subtitle.isNotEmpty)
                      Text(h.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, color: sub)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: sub),
            ]),
          ),
        ),
      ),
    );
  }

  // ── 검색 ───────────────────────────────────────────────
  /// 사전 탭의 모든 데이터를 검색해 관련도 순으로 돌려준다.
  /// 이름이 정확히 같으면 3점, 이름에 포함되면 2점, 본문에만 있으면 1점.
  /// 초성만 입력하면(예: ㅁㅅ) 이름의 초성으로 찾는다.
  Future<List<_SearchHit>> _searchAll(String q) async {
    final lower = q.toLowerCase();
    final chosung = isChosungQuery(q);
    bool has(String? s) =>
        !chosung && s != null && s.toLowerCase().contains(lower);
    int score(String title, bool inBody) {
      if (chosung) {
        final c = toChosung(title.replaceAll(' ', ''));
        if (c == q) return 3;
        return c.startsWith(q) ? 2 : 0;
      }
      final t = title.toLowerCase();
      if (t == lower) return 3;
      if (t.contains(lower)) return 2;
      return inBody ? 1 : 0;
    }

    // Strong's 번호 (예: H2316, G2316)
    final strong = RegExp(r'^([hg])\s*(\d+)$', caseSensitive: false).firstMatch(q);
    final strongLang = strong?.group(1)!.toLowerCase();

    final books      = await BookInfoService().loadAll();
    final topics     = await _loadTopics();
    final background = await _loadBackground();
    final stats      = await _loadStats();
    final articles   = await _loadArticles();
    final hebrew = chosung
        ? <DictionaryEntry>[]
        : strong == null
        ? await searchDictionary('hebrew', q)
        : strongLang == 'h' ? await searchDictionary('hebrew', strong.group(2)!) : <DictionaryEntry>[];
    final greek = chosung
        ? <DictionaryEntry>[]
        : strong == null
        ? await searchDictionary('greek', q)
        : strongLang == 'g' ? await searchDictionary('greek', strong.group(2)!) : <DictionaryEntry>[];

    final hits = <_SearchHit>[];

    for (final b in [...BookSelectPage.oldTestament, ...BookSelectPage.newTestament]) {
      final key    = b['key'] as String;
      final info   = books[key];
      final name   = BibleBookNames.get(key, AppLocale.current);
      final korean = b['name'] as String;
      final inBody = has(info?.theme) || has(info?.author) ||
          (info?.tags.any(has) ?? false);
      final s = [score(name, inBody), score(korean, inBody)].reduce((a, c) => a > c ? a : c);
      if (s == 0) continue;
      hits.add(_SearchHit(
        kind: '성경 66권',
        title: name,
        subtitle: info?.theme ?? '',
        detail: info == null ? '' : '${info.theme}\n${info.summary}',
        score: s,
        onTap: info == null ? null : () => _openBookInfo(info),
      ));
    }

    for (final a in articles) {
      final s = [a.title, ...a.aliases]
          .map((t) => score(t, has(a.summary)))
          .reduce((x, y) => x > y ? x : y);
      if (s == 0) continue;
      hits.add(_SearchHit(
        kind: '성경 사전 · ${a.categoryLabel}',
        title: a.title,
        // 같은 이름이 여럿인 인물(사가랴 등)은 영문 이름이 같아 설명으로 구별
        subtitle: a.fromNames ? a.summary : a.term,
        detail: a.summary,
        score: s,
        onTap: () => _openArticle(a),
      ));
    }

    for (final t in topics) {
      final s = score(t.title, has(t.description) || has(t.hebrewRoman) ||
          has(t.greekRoman) || has(t.hebrew) || has(t.greek));
      if (s == 0) continue;
      hits.add(_SearchHit(
        kind: '주제',
        title: '${t.emoji} ${t.title}',
        subtitle: t.description,
        detail: t.deepDescription.isEmpty
            ? t.description
            : '${t.description}\n${t.deepDescription}',
        score: s,
        onTap: () => _openTopic(t),
      ));
    }

    for (final b in background) {
      final s = score(b.title, has(b.summary) || has(b.categoryTitle) || has(b.content));
      if (s == 0) continue;
      hits.add(_SearchHit(
        kind: '배경 백과 · ${b.categoryTitle}',
        title: '${b.emoji} ${b.title}',
        subtitle: b.summary,
        detail: '${b.summary}\n${b.content}',
        score: s,
        onTap: () => _openBackground(b),
      ));
    }

    for (final e in [...hebrew.take(8), ...greek.take(8)]) {
      final exact = strong != null ||
          int.tryParse(q) != null ||
          e.pronunciation == q ||
          e.meaning.split(RegExp(r',\s*')).contains(q);
      final s = exact ? 3 : (e.pronunciation.contains(q) || e.meaning.contains(q)) ? 2 : 1;
      final code = '${e.isHebrew ? 'H' : 'G'}${e.id}';
      hits.add(_SearchHit(
        kind: e.isHebrew ? '히브리어 · $code' : '헬라어 · $code',
        title: e.pronunciation,
        subtitle: e.meaning,
        detail: [e.meaning, if ((e.strongsDef ?? '').isNotEmpty) e.strongsDef!].join('\n'),
        lead: e.hebrew ?? e.greek,
        score: s,
        onTap: () => _openDictionary(e.isHebrew ? 'hebrew' : 'greek', '${e.id}'),
      ));
    }

    for (final e in bibleTimeline) {
      final s = score(e.event, has(e.desc));
      if (s == 0) continue;
      hits.add(_SearchHit(
        kind: '연대기',
        title: e.event,
        subtitle: e.displayYear,
        detail: '${e.displayYear}\n${e.desc}',
        score: s,
        onTap: _openAllTimeline,
      ));
    }

    for (final st in stats) {
      final s = score(st.title, has(st.value) || has(st.detail));
      if (s == 0) continue;
      hits.add(_SearchHit(
        kind: '통계',
        title: '${st.emoji} ${st.title}',
        subtitle: st.value,
        detail: '${st.value}\n${st.detail}',
        score: s,
        onTap: _openAllStats,
      ));
    }

    // 점수 높은 순, 같은 점수는 위 분류 순서 유지
    final order = {for (var i = 0; i < hits.length; i++) hits[i]: i};
    hits.sort((a, b) => a.score != b.score
        ? b.score.compareTo(a.score)
        : order[a]!.compareTo(order[b]!));
    return hits;
  }

  // ── 성경 사전 (이스턴 1897 요약 번역) ─────────────────────
  void _openArticle(_DictArticle a) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) => _ArticleSheet(
        article: a,
        onOpenRef: (ref) {
          Navigator.pop(sheetCtx);
          _navigateToRefStr(ref);
        },
      ),
    );
  }

  void _openAllArticles() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _AllArticlesSheet(onTap: (a) {
        Navigator.pop(context);
        _openArticle(a);
      }),
    );
  }

  Widget _articleBanner(bool isDark, Color primary) {
    final cardBg = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final text   = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    const sub    = Color(0xFF8E8E93);
    return FutureBuilder<List<_DictArticle>>(
      future: _loadArticles(),
      builder: (_, snap) {
        final count = snap.data?.length ?? 0;
        if (count == 0) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: _openAllArticles,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.menu_book_rounded, size: 22, color: primary),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('성경 사전',
                            style: TextStyle(fontSize: 16,
                                fontWeight: FontWeight.w700, color: text)),
                        const SizedBox(height: 2),
                        Text('인물·지명·용어 $count개',
                            style: const TextStyle(fontSize: 13, color: sub)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: sub),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }

  void _openBookInfo(BookInfo info) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => BookInfoSheet(info: info),
    );
  }

  void _openDictionary(String lang, String query) {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => DictionaryPage(initialLang: lang, initialQuery: query),
    ));
  }

  void _navigateToRefStr(String refStr) {
    final m = RegExp(r'^([a-z0-9]+):(\d+):(\d+)').firstMatch(refStr);
    if (m == null) return;
    final book = m.group(1)!;
    final ch = int.parse(m.group(2)!);
    final v = int.parse(m.group(3)!);
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => BibleReadPage(
        version: _version,
        bookKey: book,
        bookName: BibleBookNames.get(book, AppLocale.current),
        chapter: ch,
        totalChapters: BookSelectPage.getChapterCount(book),
        highlightVerse: v,
      ),
    )).then((_) => _loadLast());
  }

  void _openTopic(_Topic t) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _TopicSheet(
        topic: t,
        version: _version,
        onTapVerse: (ref) {
          Navigator.pop(context);
          _navigateToRefStr(ref);
        },
      ),
    );
  }

  void _openBackground(_BackgroundItem b) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _BackgroundSheet(
        item: b,
        onTapVerse: (ref) {
          Navigator.pop(context);
          _navigateToRefStr(ref);
        },
      ),
    );
  }

  void _openAllTimeline() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const _AllTimelineSheet(),
    );
  }

  void _openAllStats() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _AllStatsSheet(onTapRef: _navigateToRefStr),
    );
  }

  void _openAllTopics() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _AllTopicsSheet(onTapTopic: (t) {
        Navigator.pop(context);
        _openTopic(t);
      }),
    );
  }

  void _openAllBackground() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _AllBackgroundSheet(onTapItem: (it) {
        Navigator.pop(context);
        _openBackground(it);
      }),
    );
  }
}

class _AllTimelineSheet extends StatelessWidget {
  const _AllTimelineSheet();
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : Colors.white;
    final primary = Theme.of(context).colorScheme.primary;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, ctrl) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(children: [
          const SizedBox(height: 10),
          Container(
            width: 40, height: 4,
            decoration: BoxDecoration(
              color: sub.withOpacity(0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(children: [
              Icon(Icons.timeline_rounded, color: primary, size: 20),
              const SizedBox(width: 8),
              Text('성경 타임라인 — ${bibleTimeline.length}개 이벤트',
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.bold, color: text)),
            ]),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.separated(
              controller: ctrl,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              itemCount: bibleTimeline.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final e = bibleTimeline[i];
                final gold = const Color(0xFFC9A84C);
                final cardBg = isDark ? const Color(0xFF16213E) : Colors.white;
                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: gold,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(e.displayYear,
                              style: const TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF0D1B2A),
                                  fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Text(e.event,
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: text),
                            maxLines: 1, overflow: TextOverflow.ellipsis)),
                      ]),
                      const SizedBox(height: 6),
                      Text(e.desc,
                          style: TextStyle(fontSize: 12, color: sub, height: 1.5)),
                    ],
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

// ── 통계 ────────────────────────────────────────────────────
class _Stat {
  final String emoji;
  final String title;
  final String value;
  final String detail;
  final String? ref;
  final String? note;
  const _Stat({
    required this.emoji, required this.title, required this.value,
    required this.detail, this.ref, this.note,
  });
  factory _Stat.fromJson(Map<String, dynamic> m) => _Stat(
        emoji: m['emoji'] as String,
        title: m['title'] as String,
        value: m['value'] as String,
        detail: m['detail'] as String? ?? '',
        ref: m['ref'] as String?,
        note: m['note'] as String?,
      );
}

// 메모리 캐시 — 한 번 로드하면 앱이 살아있는 동안 재사용
Future<List<_Stat>>? _statsCache;
Future<List<_Stat>> _loadStats() {
  return _statsCache ??= () async {
    final raw = await rootBundle.loadString('assets/data/bible_stats.json');
    final list = jsonDecode(raw) as List;
    return list.map((e) => _Stat.fromJson(e as Map<String, dynamic>)).toList();
  }();
}

class _AllStatsSheet extends StatelessWidget {
  final void Function(String) onTapRef;
  const _AllStatsSheet({required this.onTapRef});
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : Colors.white;
    final primary = Theme.of(context).colorScheme.primary;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, ctrl) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: FutureBuilder<List<_Stat>>(
          future: _loadStats(),
          builder: (_, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return Column(children: [
              const SizedBox(height: 10),
              Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: sub.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(children: [
                  Icon(Icons.bar_chart_rounded, color: primary, size: 20),
                  const SizedBox(width: 8),
                  Text('성경 통계 — ${snap.data!.length}가지',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: text)),
                ]),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  controller: ctrl,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: snap.data!.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final s = snap.data![i];
                    return _StatDetailCard(
                      stat: s,
                      isDark: isDark,
                      primary: primary,
                      onTap: s.ref == null
                          ? null
                          : () {
                              Navigator.pop(context);
                              onTapRef(s.ref!);
                            },
                    );
                  },
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _StatDetailCard extends StatelessWidget {
  final _Stat stat;
  final bool isDark;
  final Color primary;
  final VoidCallback? onTap;
  const _StatDetailCard({
    required this.stat, required this.isDark,
    required this.primary, this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? const Color(0xFF16213E) : Colors.white;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Text(stat.emoji, style: const TextStyle(fontSize: 24)),
                const SizedBox(width: 10),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(stat.title,
                        style: TextStyle(fontSize: 12, color: sub)),
                    const SizedBox(height: 2),
                    Text(stat.value,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: text)),
                  ],
                )),
                if (onTap != null)
                  Icon(Icons.arrow_forward_rounded,
                      color: primary, size: 16),
              ]),
              if (stat.detail.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(stat.detail,
                    style: TextStyle(fontSize: 12, color: sub, height: 1.5)),
              ],
              if ((stat.note ?? '').isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: primary.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(stat.note!,
                      style: TextStyle(
                          fontSize: 11, color: text, height: 1.6)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── 주제 ────────────────────────────────────────────────────
class _VerseRef {
  final String ref;
  final String preview;
  const _VerseRef({required this.ref, required this.preview});
}

class _Topic {
  final String id, title, emoji;
  final String? hebrew, hebrewRoman, greek, greekRoman;
  final String description, deepDescription;
  final List<_VerseRef> verses;
  final List<String> relatedTopics, relatedWords;
  const _Topic({
    required this.id, required this.title, required this.emoji,
    this.hebrew, this.hebrewRoman, this.greek, this.greekRoman,
    required this.description, required this.deepDescription,
    required this.verses,
    this.relatedTopics = const [],
    this.relatedWords = const [],
  });
  factory _Topic.fromJson(String key, Map<String, dynamic> m) => _Topic(
        id: m['id'] as String? ?? key,
        title: m['title'] as String,
        emoji: m['emoji'] as String,
        hebrew: m['hebrew'] as String?,
        hebrewRoman: m['hebrewRoman'] as String?,
        greek: m['greek'] as String?,
        greekRoman: m['greekRoman'] as String?,
        description: m['description'] as String,
        deepDescription: m['deepDescription'] as String? ?? '',
        verses: (m['verses'] as List).map((v) {
          if (v is String) return _VerseRef(ref: v, preview: '');
          final vm = v as Map<String, dynamic>;
          return _VerseRef(
              ref: vm['ref'] as String,
              preview: vm['preview'] as String? ?? '');
        }).toList(),
        relatedTopics: (m['relatedTopics'] as List?)?.cast<String>() ?? const [],
        relatedWords: (m['relatedWords'] as List?)?.cast<String>() ?? const [],
      );
}

Future<List<_Topic>>? _topicsCache;
Future<List<_Topic>> _loadTopics() {
  return _topicsCache ??= () async {
    final raw = await rootBundle.loadString('assets/data/topics.json');
    final obj = jsonDecode(raw) as Map<String, dynamic>;
    return obj.entries
        .map((e) => _Topic.fromJson(e.key, e.value as Map<String, dynamic>))
        .toList();
  }();
}

class _TopicChip extends StatelessWidget {
  final _Topic topic;
  final bool isDark;
  final Color primary;
  final VoidCallback onTap;
  const _TopicChip({
    required this.topic, required this.isDark,
    required this.primary, required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? const Color(0xFF16213E) : Colors.white;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(topic.emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 8),
            Text(topic.title,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: text)),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: primary, size: 16),
          ]),
        ),
      ),
    );
  }
}

class _TopicSheet extends StatelessWidget {
  final _Topic topic;
  final String version;
  final void Function(String ref) onTapVerse;
  const _TopicSheet({
    required this.topic, required this.version, required this.onTapVerse,
  });
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : Colors.white;
    final primary = Theme.of(context).colorScheme.primary;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, ctrl) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: ListView(
          controller: ctrl,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Center(child: Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                color: sub.withOpacity(0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            )),
            const SizedBox(height: 16),
            Center(child: Text(topic.emoji, style: const TextStyle(fontSize: 42))),
            const SizedBox(height: 8),
            Center(child: Text(topic.title,
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: text))),
            const SizedBox(height: 6),
            if (topic.hebrew != null || topic.greek != null)
              Center(
                child: Wrap(
                  spacing: 16,
                  children: [
                    if (topic.hebrew != null)
                      _langChip(topic.hebrew!, topic.hebrewRoman, true, primary),
                    if (topic.greek != null)
                      _langChip(topic.greek!, topic.greekRoman, false, primary),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            Text(topic.description,
                style: TextStyle(fontSize: 14, color: text, height: 1.65)),
            if (topic.deepDescription.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(topic.deepDescription,
                    style: TextStyle(fontSize: 13, color: text, height: 1.75)),
              ),
            ],
            const SizedBox(height: 18),
            Text('핵심 구절 ${topic.verses.length}',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: primary)),
            const SizedBox(height: 8),
            ...topic.verses.map((v) => _VerseRefTile(
                  verseRef: v,
                  isDark: isDark,
                  primary: primary,
                  onTap: () => onTapVerse(v.ref),
                )),
          ],
        ),
      ),
    );
  }

  Widget _langChip(String letter, String? translit, bool isHebrew, Color primary) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(letter,
            textDirection: isHebrew ? TextDirection.rtl : TextDirection.ltr,
            style: TextStyle(
                fontSize: 22,
                color: primary,
                fontWeight: FontWeight.w500)),
        if (translit != null)
          Text(translit,
              style: TextStyle(
                  fontSize: 11,
                  color: primary,
                  fontStyle: FontStyle.italic)),
      ],
    );
  }
}

class _VerseRefTile extends StatelessWidget {
  final _VerseRef verseRef;
  final bool isDark;
  final Color primary;
  final VoidCallback onTap;
  const _VerseRefTile({
    required this.verseRef, required this.isDark,
    required this.primary, required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final m = RegExp(r'^([a-z0-9]+):(\d+):(\d+(?:-\d+)?)').firstMatch(verseRef.ref);
    if (m == null) return const SizedBox.shrink();
    final name = BibleBookNames.get(m.group(1)!, AppLocale.current);
    final label = '$name ${m.group(2)}:${m.group(3)}';
    final cardBg = isDark ? const Color(0xFF16213E) : const Color(0xFFF7F9FC);
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: cardBg,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.arrow_forward_rounded, size: 13, color: primary),
                const SizedBox(width: 8),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: primary)),
                    if (verseRef.preview.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(verseRef.preview,
                          style: TextStyle(
                              fontSize: 12, color: text, height: 1.5),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis),
                    ],
                  ],
                )),
                Icon(Icons.chevron_right_rounded, size: 16, color: sub),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AllTopicsSheet extends StatelessWidget {
  final void Function(_Topic) onTapTopic;
  const _AllTopicsSheet({required this.onTapTopic});
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : Colors.white;
    final primary = Theme.of(context).colorScheme.primary;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, ctrl) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: FutureBuilder<List<_Topic>>(
          future: _loadTopics(),
          builder: (_, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return Column(children: [
              const SizedBox(height: 10),
              Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: sub.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(children: [
                  Icon(Icons.auto_awesome_rounded, color: primary, size: 20),
                  const SizedBox(width: 8),
                  Text('주제별 탐구 — ${snap.data!.length}가지',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: text)),
                ]),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: GridView.builder(
                  controller: ctrl,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 2.5,
                  ),
                  itemCount: snap.data!.length,
                  itemBuilder: (_, i) {
                    final t = snap.data![i];
                    return _TopicChip(
                      topic: t,
                      isDark: isDark,
                      primary: primary,
                      onTap: () => onTapTopic(t),
                    );
                  },
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

// ── 배경 백과 ────────────────────────────────────────────────
class _BackgroundItem {
  final String id, title, category, categoryTitle, emoji;
  final String summary, content, significance, funFact;
  final List<String> relatedVerses;
  final String? relatedRegion;
  const _BackgroundItem({
    required this.id, required this.title, required this.category,
    required this.categoryTitle, required this.emoji,
    required this.summary, required this.content,
    required this.significance, required this.funFact,
    required this.relatedVerses, this.relatedRegion,
  });
  factory _BackgroundItem.fromJson(Map<String, dynamic> m) => _BackgroundItem(
        id: m['id'] as String,
        title: m['title'] as String,
        category: m['category'] as String,
        categoryTitle: m['categoryTitle'] as String,
        emoji: m['emoji'] as String,
        summary: m['summary'] as String? ?? '',
        content: m['content'] as String,
        significance: m['significance'] as String? ?? '',
        funFact: m['funFact'] as String? ?? '',
        relatedVerses:
            (m['relatedVerses'] as List?)?.cast<String>() ?? const [],
        relatedRegion: m['relatedRegion'] as String?,
      );
}

Future<List<_BackgroundItem>>? _backgroundCache;
Future<List<_BackgroundItem>> _loadBackground() {
  return _backgroundCache ??= () async {
    final raw = await rootBundle.loadString('assets/data/background.json');
    final list = jsonDecode(raw) as List;
    return list
        .map((e) => _BackgroundItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }();
}

class _BackgroundCard extends StatelessWidget {
  final _BackgroundItem item;
  final bool isDark;
  final VoidCallback onTap;
  const _BackgroundCard({
    required this.item, required this.isDark, required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? const Color(0xFF16213E) : Colors.white;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Text(item.emoji, style: const TextStyle(fontSize: 26)),
            const SizedBox(width: 12),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: text)),
                const SizedBox(height: 3),
                Text(item.summary.isNotEmpty ? item.summary : item.content,
                    style: TextStyle(fontSize: 11, color: sub, height: 1.45),
                    maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            )),
            Icon(Icons.chevron_right_rounded, color: sub, size: 18),
          ]),
        ),
      ),
    );
  }
}

class _AllBackgroundSheet extends StatelessWidget {
  final void Function(_BackgroundItem) onTapItem;
  const _AllBackgroundSheet({required this.onTapItem});
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : Colors.white;
    final primary = Theme.of(context).colorScheme.primary;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, ctrl) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: FutureBuilder<List<_BackgroundItem>>(
          future: _loadBackground(),
          builder: (_, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final items = snap.data!;
            final groups = <String, List<_BackgroundItem>>{};
            for (final it in items) {
              groups.putIfAbsent(it.category, () => []).add(it);
            }
            return Column(children: [
              const SizedBox(height: 10),
              Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: sub.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(children: [
                  Icon(Icons.account_balance_rounded, color: primary, size: 20),
                  const SizedBox(width: 8),
                  Text('성경 배경 백과 — ${items.length}항목',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: text)),
                ]),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  controller: ctrl,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: groups.entries.expand((e) => [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
                          child: Text(e.value.first.categoryTitle,
                              style: TextStyle(
                                  fontSize: 12,
                                  color: primary,
                                  fontWeight: FontWeight.w700)),
                        ),
                        ...e.value.map((it) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _BackgroundCard(
                                item: it,
                                isDark: isDark,
                                onTap: () => onTapItem(it),
                              ),
                            )),
                      ]).toList(),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _BackgroundSheet extends StatelessWidget {
  final _BackgroundItem item;
  final void Function(String ref) onTapVerse;
  const _BackgroundSheet({required this.item, required this.onTapVerse});
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : Colors.white;
    final primary = Theme.of(context).colorScheme.primary;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    return DraggableScrollableSheet(
      initialChildSize: 0.8,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, ctrl) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: ListView(
          controller: ctrl,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Center(child: Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                color: sub.withOpacity(0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            )),
            const SizedBox(height: 16),
            Row(children: [
              Text(item.emoji, style: const TextStyle(fontSize: 36)),
              const SizedBox(width: 12),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title,
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: text)),
                  Text(item.categoryTitle,
                      style: TextStyle(
                          fontSize: 12,
                          color: primary,
                          fontWeight: FontWeight.w600)),
                ],
              )),
            ]),
            if (item.summary.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(item.summary,
                  style: TextStyle(
                      fontSize: 14,
                      fontStyle: FontStyle.italic,
                      color: primary,
                      height: 1.55)),
            ],
            const SizedBox(height: 14),
            Text(item.content,
                style: TextStyle(fontSize: 14, color: text, height: 1.75)),
            if (item.significance.isNotEmpty) ...[
              const SizedBox(height: 18),
              _highlightBlock('성경적 의미', item.significance, primary, text, isDark),
            ],
            if (item.funFact.isNotEmpty) ...[
              const SizedBox(height: 10),
              _highlightBlock('흥미로운 사실', item.funFact, primary, text, isDark),
            ],
            if (item.relatedVerses.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text('관련 구절 ${item.relatedVerses.length}',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: primary)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8, runSpacing: 8,
                children: item.relatedVerses.map((ref) {
                  final m = RegExp(r'^([a-z0-9]+):(\d+):(\d+(?:-\d+)?)').firstMatch(ref);
                  if (m == null) return const SizedBox.shrink();
                  final name = BibleBookNames.get(m.group(1)!, AppLocale.current);
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => onTapVerse(ref),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: primary.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text('$name ${m.group(2)}:${m.group(3)}',
                          style: TextStyle(
                              fontSize: 12,
                              color: primary,
                              fontWeight: FontWeight.w600)),
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _highlightBlock(
      String label, String body, Color primary, Color text, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 11,
                  color: primary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4)),
          const SizedBox(height: 5),
          Text(body,
              style: TextStyle(fontSize: 13, color: text, height: 1.7)),
        ],
      ),
    );
  }
}

// ── 대화형 검색 ────────────────────────────────────────────
class _SearchHit {
  final String kind;      // 분류 배지 (예: '주제', '히브리어 · H2316')
  final String title;
  final String subtitle;  // 관련 결과 목록용 한 줄
  final String detail;    // 대표 결과 카드용 설명
  final String? lead;     // 원어처럼 크게 보여줄 글자
  final int score;
  final VoidCallback? onTap;
  const _SearchHit({
    required this.kind, required this.title, required this.subtitle,
    required this.detail, required this.score, this.lead, this.onTap,
  });
}

class _Turn {
  final String query;
  final Future<List<_SearchHit>> answer;
  const _Turn(this.query, this.answer);
}

// ── 성경 사전 (이스턴 1897 요약 번역) ───────────────────────
class _DictArticle {
  final int id;
  final String term;      // 영문 표제어
  final String category;  // person | place | term
  final String title;
  final List<String> aliases;
  final String summary;
  final bool dated;       // 1897년 기준의 연대·지명 견해가 남아 있음
  final String note;      // 편집 주: 교파별 견해 차이, 오늘날의 일반적 이해
  // ── 인물·지명 자료(STEPBible TIPNR)에만 있는 것 ──
  final bool fromNames;
  final int refCount;                    // 본문에 나오는 구절 수
  final List<String> refs;               // 처음 나오는 구절 몇 개 'book:ch:v'
  final Map<String, List<String>> family; // parents/siblings/partners/children → 한글 이름
  const _DictArticle({
    required this.id, required this.term, required this.category,
    required this.title, required this.aliases, required this.summary,
    required this.dated, required this.note,
    this.fromNames = false, this.refCount = 0,
    this.refs = const [], this.family = const {},
  });

  String get categoryLabel => switch (category) {
        'person' => '인물',
        'place'  => '지명',
        _        => '용어',
      };

  factory _DictArticle.fromJson(Map<String, dynamic> m) => _DictArticle(
        id: m['id'] as int,
        term: m['term'] as String,
        category: m['category'] as String,
        title: m['title'] as String,
        aliases: (m['aliases'] as List?)?.cast<String>() ?? const [],
        summary: m['summary'] as String,
        dated: m['dated'] as bool? ?? false,
        note: m['note'] as String? ?? '',
      );

  factory _DictArticle.fromNamesJson(Map<String, dynamic> m) => _DictArticle(
        id: 0,
        term: m['term'] as String,
        category: m['category'] as String,
        title: m['title'] as String,
        aliases: (m['aliases'] as List?)?.cast<String>() ?? const [],
        summary: m['summary'] as String,
        dated: false,
        note: '',
        fromNames: true,
        refCount: m['refCount'] as int? ?? 0,
        refs: (m['refs'] as List?)?.cast<String>() ?? const [],
        family: {
          for (final e in ((m['family'] as Map?) ?? const {}).entries)
            e.key as String: (e.value as List).cast<String>(),
        },
      );
}

const _articleSource =
    'M.G. Easton, Illustrated Bible Dictionary (1897) · 공개 도메인 · 보물 앱 요약 번역';
const _namesSource =
    'STEPBible.org TIPNR (Tyndale House Cambridge) · CC BY 4.0 · 이름은 개역한글 표기, 설명은 보물 앱 요약 번역';

Future<List<_DictArticle>>? _articlesCache;
Future<List<_DictArticle>> _loadArticles() {
  return _articlesCache ??= () async {
    final out = <_DictArticle>[];
    try {
      final raw = await rootBundle.loadString('assets/data/bible_dictionary_ko.json');
      final obj = jsonDecode(raw) as Map<String, dynamic>;
      out.addAll((obj['entries'] as List)
          .map((e) => _DictArticle.fromJson(e as Map<String, dynamic>)));
    } catch (_) {}
    try {
      // 이스턴 사전에 없는 인물·지명 (본문에 10번 이상 나오는 이름)
      final raw = await rootBundle.loadString('assets/data/bible_names_ko.json');
      final obj = jsonDecode(raw) as Map<String, dynamic>;
      out.addAll((obj['entries'] as List)
          .map((e) => _DictArticle.fromNamesJson(e as Map<String, dynamic>)));
    } catch (_) {}
    return out;
  }();
}

class _ArticleSheet extends StatelessWidget {
  final _DictArticle article;
  final void Function(String ref)? onOpenRef;
  const _ArticleSheet({required this.article, this.onOpenRef});

  static const _familyLabels = {
    'parents': '부모', 'siblings': '형제', 'partners': '배우자', 'children': '자녀',
  };

  String _refLabel(String ref) {
    final p = ref.split(':');
    return '${BibleBookNames.get(p[0], AppLocale.current)} ${p[1]}:${p[2]}';
  }
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : Colors.white;
    final primary = Theme.of(context).colorScheme.primary;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    final noteBg = isDark ? const Color(0xFF1B2D3F) : const Color(0xFFF2F4F7);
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
        child: ListView(
          controller: ctrl,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Center(child: Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                color: sub.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            )),
            const SizedBox(height: 18),
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('성경 사전 · ${article.categoryLabel}',
                    style: TextStyle(fontSize: 12,
                        fontWeight: FontWeight.w600, color: primary)),
              ),
            ]),
            const SizedBox(height: 12),
            Text(article.title,
                style: TextStyle(fontSize: 26,
                    fontWeight: FontWeight.bold, color: text)),
            const SizedBox(height: 2),
            Text(article.term, style: TextStyle(fontSize: 14, color: sub)),
            const SizedBox(height: 18),
            Text(article.summary,
                style: TextStyle(fontSize: 16, color: text, height: 1.75)),
            if (article.family.isNotEmpty) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                decoration: BoxDecoration(
                  color: noteBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(children: [
                  for (final e in _familyLabels.entries)
                    if (article.family[e.key]?.isNotEmpty ?? false)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 52,
                              child: Text(e.value,
                                  style: TextStyle(fontSize: 13, color: sub, height: 1.5)),
                            ),
                            Expanded(
                              child: Text(article.family[e.key]!.join(', '),
                                  style: TextStyle(fontSize: 14, color: text, height: 1.5)),
                            ),
                          ],
                        ),
                      ),
                ]),
              ),
            ],
            if (article.refs.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                  article.refCount > article.refs.length
                      ? '처음 나오는 곳 · 모두 ${article.refCount}절'
                      : '나오는 곳',
                  style: TextStyle(fontSize: 13,
                      fontWeight: FontWeight.w600, color: sub)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final r in article.refs)
                  ActionChip(
                    label: Text(_refLabel(r)),
                    labelStyle: TextStyle(fontSize: 13, color: primary),
                    side: BorderSide(color: primary.withValues(alpha: 0.35)),
                    backgroundColor: Colors.transparent,
                    onPressed: onOpenRef == null ? null : () => onOpenRef!(r),
                  ),
              ]),
            ],
            if (article.note.isNotEmpty) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded, size: 18, color: primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('편집 주 · ${article.note}',
                          style: TextStyle(fontSize: 13, color: text, height: 1.55)),
                    ),
                  ],
                ),
              ),
            ],
            if (article.dated) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: noteBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.history_edu_rounded, size: 18, color: sub),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                          '1897년 자료라 연대·지명 비정·고고학 내용은 최근 연구와 다를 수 있어요.',
                          style: TextStyle(fontSize: 13, color: sub, height: 1.5)),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            Text('출처: ${article.fromNames ? _namesSource : _articleSource}',
                style: TextStyle(fontSize: 12, color: sub, height: 1.5)),
          ],
        ),
      ),
    );
  }
}

class _AllArticlesSheet extends StatefulWidget {
  final void Function(_DictArticle) onTap;
  const _AllArticlesSheet({required this.onTap});
  @override
  State<_AllArticlesSheet> createState() => _AllArticlesSheetState();
}

class _AllArticlesSheetState extends State<_AllArticlesSheet> {
  String _category = 'person';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : Colors.white;
    final primary = Theme.of(context).colorScheme.primary;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    final divider = isDark ? const Color(0xFF1B2D3F) : const Color(0xFFEEEEEE);
    const labels = {'person': '인물', 'place': '지명', 'term': '용어'};
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, ctrl) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: FutureBuilder<List<_DictArticle>>(
          future: _loadArticles(),
          builder: (_, snap) {
            final all = snap.data ?? const <_DictArticle>[];
            final list = all.where((a) => a.category == _category).toList()
              ..sort((a, b) => a.title.compareTo(b.title));
            return Column(children: [
              const SizedBox(height: 12),
              Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: sub.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Row(children: [
                  Text('성경 사전',
                      style: TextStyle(fontSize: 20,
                          fontWeight: FontWeight.bold, color: text)),
                  const Spacer(),
                  for (final e in labels.entries) ...[
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: Text(
                          '${e.value} ${all.where((a) => a.category == e.key).length}'),
                      selected: _category == e.key,
                      onSelected: (_) => setState(() => _category = e.key),
                      selectedColor: primary.withValues(alpha: 0.18),
                      labelStyle: TextStyle(
                          fontSize: 13,
                          color: _category == e.key ? primary : sub,
                          fontWeight: FontWeight.w600),
                      showCheckmark: false,
                    ),
                  ],
                ]),
              ),
              Expanded(
                child: ListView.separated(
                  controller: ctrl,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => Divider(height: 1, color: divider),
                  itemBuilder: (_, i) {
                    final a = list[i];
                    return InkWell(
                      onTap: () => widget.onTap(a),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Row(children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(a.title,
                                    style: TextStyle(fontSize: 16,
                                        fontWeight: FontWeight.w600, color: text)),
                                // 같은 이름의 다른 인물을 구별할 수 있게 한 줄 설명
                                if (a.fromNames)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(a.summary,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 12.5, color: sub)),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(a.term, style: TextStyle(fontSize: 13, color: sub)),
                          const SizedBox(width: 4),
                          Icon(Icons.chevron_right_rounded, color: sub, size: 20),
                        ]),
                      ),
                    );
                  },
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}
