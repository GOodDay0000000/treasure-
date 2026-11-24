// lib/pages/lab_page.dart
//
// 사전 탭 — 단어·정보를 찾아보는 곳 (옛 연구소)
// 상단 통합 검색: 66권 · 원어 사전 · 주제 · 배경 백과 · 연대기 · 통계를 한 번에 검색
// 검색어가 없을 때 섹션 순서: 66권 → 원어 사전 → 타임라인 → 통계 → 주제별 탐구 → 배경 백과
//
// 각 섹션: [제목 · 더 알아보기 →] / 미리보기 카드·칩 2~3개
//         '더 알아보기'는 전체 목록 시트로 확장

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
import 'memo_list_page.dart';
import '../models/verse_ref.dart';

class LabPage extends StatefulWidget {
  const LabPage({super.key});

  @override
  State<LabPage> createState() => _LabPageState();
}

class _LabPageState extends State<LabPage> {
  String _version = kDefaultVersion;

  final _searchCtrl = TextEditingController();
  String _query = '';
  Future<List<_SearchGroup>>? _searchFuture;

  @override
  void initState() {
    super.initState();
    _loadLast();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLast() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _version = prefs.getString('last_version') ?? kDefaultVersion;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : const Color(0xFFF7F9FC);
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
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
          IconButton(
            tooltip: '노트',
            icon: Icon(Icons.edit_note_rounded, color: primary, size: 24),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => MemoListPage())),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(children: [
        _searchField(isDark, primary),
        Expanded(child: _query.trim().isNotEmpty
            ? _searchResults(isDark, primary)
            : RefreshIndicator(
        onRefresh: _loadLast,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            _section(
              icon: Icons.auto_stories_rounded,
              title: '성경 66권',
              subtitle: '구약 39 · 신약 27',
              onMore: null,
              child: _LabCard(
                icon: Icons.menu_book_rounded,
                title: '모든 책 탐색',
                subtitle: '저자·연대·핵심 구절·요약',
                isDark: isDark,
                accent: primary,
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const BookInfoPage())),
              ),
            ),

            _section(
              icon: Icons.translate_rounded,
              title: '원어 사전',
              subtitle: '히브리어·헬라어·알파벳',
              onMore: null,
              child: _LabCard(
                icon: Icons.language_rounded,
                title: '사전 + 알파벳 학습',
                subtitle: 'Strong\'s 번호 검색',
                isDark: isDark,
                accent: primary,
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const DictionaryPage())),
              ),
            ),

            _section(
              icon: Icons.timeline_rounded,
              title: '성경 타임라인',
              subtitle: 'BC 2166 ~ AD 90',
              onMore: _openAllTimeline,
              child: SizedBox(
                height: 220,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  physics: const ClampingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  itemCount: 3,
                  itemBuilder: (_, i) => _TimelineCard(
                    event: bibleTimeline[i],
                    isDark: isDark,
                    primary: primary,
                  ),
                ),
              ),
            ),

            _section(
              icon: Icons.bar_chart_rounded,
              title: '성경 통계',
              subtitle: '재밌는 숫자들',
              onMore: _openAllStats,
              child: FutureBuilder<List<_Stat>>(
                future: _loadStats(),
                builder: (_, snap) {
                  if (!snap.hasData) {
                    return const SizedBox(
                      height: 120,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final stats = snap.data!.take(3).toList();
                  return Column(
                    children: stats
                        .map((s) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _StatCard(
                                stat: s,
                                isDark: isDark,
                                primary: primary,
                                onTap: s.ref == null
                                    ? null
                                    : () => _navigateToRefStr(s.ref!),
                              ),
                            ))
                        .toList(),
                  );
                },
              ),
            ),

            _section(
              icon: Icons.auto_awesome_rounded,
              title: '주제별 탐구',
              subtitle: '핵심 주제 20가지',
              onMore: _openAllTopics,
              child: FutureBuilder<List<_Topic>>(
                future: _loadTopics(),
                builder: (_, snap) {
                  if (!snap.hasData) {
                    return const SizedBox(
                      height: 60,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final preview = snap.data!.take(4).toList();
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: preview
                        .map((t) => _TopicChip(
                              topic: t,
                              isDark: isDark,
                              primary: primary,
                              onTap: () => _openTopic(t),
                            ))
                        .toList(),
                  );
                },
              ),
            ),

            _section(
              icon: Icons.account_balance_rounded,
              title: '성경 배경 백과',
              subtitle: '문화·지리·역사·성전',
              onMore: _openAllBackground,
              child: FutureBuilder<List<_BackgroundItem>>(
                future: _loadBackground(),
                builder: (_, snap) {
                  if (!snap.hasData) {
                    return const SizedBox(
                      height: 60,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final preview = snap.data!.take(3).toList();
                  return Column(
                    children: preview
                        .map((it) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _BackgroundCard(
                                item: it,
                                isDark: isDark,
                                onTap: () => _openBackground(it),
                              ),
                            ))
                        .toList(),
                  );
                },
              ),
            ),
          ],
        ),
      )),
      ]),
    );
  }

  // ── 통합 검색 ──────────────────────────────────────────
  Widget _searchField(bool isDark, Color primary) {
    final cardBg = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final border = isDark ? const Color(0xFF2C3E50) : const Color(0xFFE5E5EA);
    final text   = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    const sub    = Color(0xFF8E8E93);
    OutlineInputBorder outline(Color c) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: TextField(
        controller: _searchCtrl,
        onChanged: _onQuery,
        textInputAction: TextInputAction.search,
        style: TextStyle(fontSize: 16, color: text),
        decoration: InputDecoration(
          hintText: '단어·주제·책 이름 찾기',
          hintStyle: const TextStyle(fontSize: 16, color: sub),
          prefixIcon: const Icon(Icons.search_rounded, color: sub),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close_rounded, color: sub),
                  onPressed: () {
                    _searchCtrl.clear();
                    _onQuery('');
                  },
                ),
          filled: true,
          fillColor: cardBg,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: outline(border),
          enabledBorder: outline(border),
          focusedBorder: outline(primary),
        ),
      ),
    );
  }

  void _onQuery(String value) {
    final q = value.trim();
    setState(() {
      _query = value;
      _searchFuture = q.isEmpty ? null : _searchAll(q);
    });
  }

  /// 사전 탭의 모든 데이터를 한 번에 검색해 분류별로 묶는다.
  Future<List<_SearchGroup>> _searchAll(String q) async {
    final lower = q.toLowerCase();
    bool has(String? s) => s != null && s.toLowerCase().contains(lower);

    final books      = await BookInfoService().loadAll();
    final topics     = await _loadTopics();
    final background = await _loadBackground();
    final stats      = await _loadStats();
    final hebrew     = await searchDictionary('hebrew', q);
    final greek      = await searchDictionary('greek', q);

    final bookHits = <_SearchHit>[];
    for (final b in [...BookSelectPage.oldTestament, ...BookSelectPage.newTestament]) {
      final key  = b['key'] as String;
      final info = books[key];
      final name = BibleBookNames.get(key, AppLocale.current);
      if (has(name) || has(b['name'] as String) || has(info?.theme) ||
          has(info?.author) || (info?.tags.any(has) ?? false)) {
        bookHits.add(_SearchHit(
          title: name,
          subtitle: info?.theme ?? '',
          onTap: info == null ? null : () => _openBookInfo(info),
        ));
      }
    }

    _SearchHit wordHit(DictionaryEntry e) => _SearchHit(
          title: '${e.hebrew ?? e.greek ?? ''}  ${e.pronunciation}',
          subtitle: '${e.isHebrew ? 'H' : 'G'}${e.id} · ${e.meaning}',
          onTap: () => _openDictionary(e.isHebrew ? 'hebrew' : 'greek', '${e.id}'),
        );

    return [
      _SearchGroup(
        icon: Icons.auto_stories_rounded,
        title: '성경 66권',
        hits: bookHits,
      ),
      _SearchGroup(
        icon: Icons.translate_rounded,
        title: '원어 사전 · 히브리어',
        hits: hebrew.take(5).map(wordHit).toList(),
        total: hebrew.length,
        onMore: hebrew.length > 5 ? () => _openDictionary('hebrew', q) : null,
      ),
      _SearchGroup(
        icon: Icons.translate_rounded,
        title: '원어 사전 · 헬라어',
        hits: greek.take(5).map(wordHit).toList(),
        total: greek.length,
        onMore: greek.length > 5 ? () => _openDictionary('greek', q) : null,
      ),
      _SearchGroup(
        icon: Icons.auto_awesome_rounded,
        title: '주제',
        hits: topics
            .where((t) => has(t.title) || has(t.description) ||
                has(t.hebrewRoman) || has(t.greekRoman) ||
                has(t.hebrew) || has(t.greek))
            .map((t) => _SearchHit(
                  title: '${t.emoji} ${t.title}',
                  subtitle: t.description,
                  onTap: () => _openTopic(t),
                ))
            .toList(),
      ),
      _SearchGroup(
        icon: Icons.account_balance_rounded,
        title: '배경 백과',
        hits: background
            .where((b) => has(b.title) || has(b.summary) ||
                has(b.categoryTitle) || has(b.content))
            .map((b) => _SearchHit(
                  title: '${b.emoji} ${b.title}',
                  subtitle: b.summary,
                  onTap: () => _openBackground(b),
                ))
            .toList(),
      ),
      _SearchGroup(
        icon: Icons.timeline_rounded,
        title: '연대기',
        hits: bibleTimeline
            .where((e) => has(e.event) || has(e.desc))
            .map((e) => _SearchHit(
                  title: e.event,
                  subtitle: e.displayYear,
                  onTap: _openAllTimeline,
                ))
            .toList(),
      ),
      _SearchGroup(
        icon: Icons.bar_chart_rounded,
        title: '통계',
        hits: stats
            .where((s) => has(s.title) || has(s.value) || has(s.detail))
            .map((s) => _SearchHit(
                  title: '${s.emoji} ${s.title}',
                  subtitle: s.value,
                  onTap: _openAllStats,
                ))
            .toList(),
      ),
    ];
  }

  Widget _searchResults(bool isDark, Color primary) {
    const sub = Color(0xFF8E8E93);
    return FutureBuilder<List<_SearchGroup>>(
      future: _searchFuture,
      builder: (_, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final groups = snap.data!.where((g) => g.hits.isNotEmpty).toList();
        if (groups.isEmpty) {
          return Center(
            child: Text("'${_query.trim()}'에 대한 결과가 없어요",
                style: const TextStyle(fontSize: 16, color: sub)),
          );
        }
        return ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
          children: [
            for (final g in groups)
              _section(
                icon: g.icon,
                title: g.title,
                subtitle: '${g.total ?? g.hits.length}건',
                onMore: g.onMore,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: g.hits
                      .map((h) => _hitTile(h, isDark))
                      .toList(),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _hitTile(_SearchHit h, bool isDark) {
    final cardBg = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final text   = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    const sub    = Color(0xFF8E8E93);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: h.onTap == null
              ? null
              : () {
                  FocusScope.of(context).unfocus();
                  h.onTap!();
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(h.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16,
                        fontWeight: FontWeight.w600, color: text)),
                if (h.subtitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(h.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: sub, height: 1.4)),
                ],
              ],
            ),
          ),
        ),
      ),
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

  // ── 섹션 래퍼 (공통 UX) ──────────────────────────────────
  Widget _section({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback? onMore,
    required Widget child,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Builder(builder: (context) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final primary = Theme.of(context).colorScheme.primary;
            final text =
                isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
            final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade500;
            return Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 0, 10),
              child: Row(children: [
                Icon(icon, color: primary, size: 18),
                const SizedBox(width: 8),
                Text(title,
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: text)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(subtitle,
                      style: TextStyle(fontSize: 12, color: sub),
                      overflow: TextOverflow.ellipsis),
                ),
                if (onMore != null)
                  GestureDetector(
                    onTap: onMore,
                    behavior: HitTestBehavior.opaque,
                    child: Row(children: [
                      Text('더 알아보기',
                          style: TextStyle(
                              fontSize: 11,
                              color: primary,
                              fontWeight: FontWeight.w600)),
                      Icon(Icons.arrow_forward_rounded,
                          size: 14, color: primary),
                    ]),
                  ),
              ]),
            );
          }),
          child,
        ],
      ),
    );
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

// ── 공통 위젯 ──────────────────────────────────────────────────
class _LabCard extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final bool isDark;
  final Color accent;
  final VoidCallback onTap;
  const _LabCard({
    required this.icon, required this.title, required this.subtitle,
    required this.isDark, required this.accent, required this.onTap,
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
          child: Row(children: [
            Container(
              width: 44, height: 44,
              decoration: BoxDecoration(
                color: accent.withOpacity(0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: accent, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: text)),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: TextStyle(fontSize: 12, color: sub)),
              ],
            )),
            Icon(Icons.chevron_right_rounded, color: sub, size: 20),
          ]),
        ),
      ),
    );
  }
}

// ── 타임라인 ────────────────────────────────────────────────
class _TimelineCard extends StatelessWidget {
  final BibleEvent event;
  final bool isDark;
  final Color primary;
  const _TimelineCard({
    required this.event, required this.isDark, required this.primary,
  });
  @override
  Widget build(BuildContext context) {
    final gold = const Color(0xFFC9A84C);
    final cardBg = isDark ? const Color(0xFF16213E) : Colors.white;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    final lineColor = isDark ? const Color(0xFF2C3E50) : const Color(0xFFE0E6ED);
    return SizedBox(
      width: 220,
      child: Stack(children: [
        Positioned(
          top: 14, left: 0, right: 0,
          child: Container(height: 2, color: lineColor),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: gold, borderRadius: BorderRadius.circular(20),
                ),
                child: Text(event.displayYear,
                    style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF0D1B2A),
                        fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: lineColor, width: 0.5),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(event.event,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: text),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 6),
                      Expanded(child: Text(event.desc,
                          style: TextStyle(fontSize: 11, color: sub, height: 1.45),
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4, runSpacing: 4,
                        children: event.books.take(3).map((k) {
                          final bookName = BookSelectPage.allBooks
                              .firstWhere((b) => b['key'] == k,
                                  orElse: () => {'abbr': k})['abbr'] as String;
                          return Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: gold.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(bookName,
                                style: TextStyle(
                                    fontSize: 9,
                                    color: gold,
                                    fontWeight: FontWeight.w600)),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ]),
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

class _StatCard extends StatelessWidget {
  final _Stat stat;
  final bool isDark;
  final Color primary;
  final VoidCallback? onTap;
  const _StatCard({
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
          child: Row(children: [
            Text(stat.emoji, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 12),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(stat.title,
                    style: TextStyle(
                        fontSize: 11,
                        color: sub,
                        fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(stat.value,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: text)),
                if (stat.detail.isNotEmpty)
                  Text(stat.detail,
                      style: TextStyle(fontSize: 11, color: sub, height: 1.35)),
              ],
            )),
            if (onTap != null)
              Icon(Icons.chevron_right_rounded, color: sub, size: 18),
          ]),
        ),
      ),
    );
  }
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

// ── 통합 검색 결과 ────────────────────────────────────────
class _SearchHit {
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  const _SearchHit({required this.title, required this.subtitle, this.onTap});
}

class _SearchGroup {
  final IconData icon;
  final String title;
  final List<_SearchHit> hits;
  final int? total;          // 미리보기보다 결과가 많을 때 전체 개수
  final VoidCallback? onMore;
  const _SearchGroup({
    required this.icon, required this.title, required this.hits,
    this.total, this.onMore,
  });
}
