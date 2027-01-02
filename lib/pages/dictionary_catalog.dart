// lib/pages/dictionary_catalog.dart
//
// 사전 자료 한곳: 66권 · 성경 사전 · 주제 · 배경 백과 · 원어 · 연대기 · 통계.
// 통합 검색(search_page.dart)과 사전 탭 책장(lab_page.dart)이 함께 쓴다.

import 'sheets/treasure_icons.dart';
import '../services/map_service.dart';
import 'bible_map_page.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/bible_timeline.dart';
import '../l10n/app_strings.dart';
import '../services/book_info_service.dart';
import '../services/topic_service.dart';
import 'bible_stats_page.dart';
import 'book_info_page.dart';
import 'book_select_page.dart';
import 'dictionary_page.dart';
import 'sheets/study_style.dart';
import 'topic_page.dart';
import '../utils/hangul.dart';

class DictionaryCatalog {
  final BuildContext context;
  const DictionaryCatalog(this.context);

  /// 검색 화면을 열 때 미리 읽어 두면 첫 찾기가 빠르다
  static Future<void> warmUp() => Future.wait([
        BookInfoService().loadAll(), Topic.loadAll(), _loadBackground(),
        BibleStats.load(), _loadArticles(),
        searchDictionary('hebrew', 'H1'), searchDictionary('greek', 'G1'),
      ]);

  // ── 검색 ───────────────────────────────────────────────
  /// 사전의 모든 데이터를 검색해 관련도 순으로 돌려준다.
  /// 이름이 정확히 같으면 3점, 이름에 포함되면 2점, 본문에만 있으면 1점.
  /// 초성만 입력하면(예: ㅁㅅ) 이름의 초성으로 찾는다.
  Future<List<SearchHit>> searchAll(String q) async {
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
    final topics     = await Topic.loadAll();
    final background = await _loadBackground();
    final stats      = await BibleStats.load();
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

    final hits = <SearchHit>[];

    for (final b in [...BookSelectPage.oldTestament, ...BookSelectPage.newTestament]) {
      final key    = b['key'] as String;
      final info   = books[key];
      final name   = BibleBookNames.get(key, AppLocale.current);
      final korean = b['name'] as String;
      final inBody = has(info?.theme) || has(info?.author) ||
          (info?.tags.any(has) ?? false);
      final s = [score(name, inBody), score(korean, inBody)].reduce((a, c) => a > c ? a : c);
      if (s == 0) continue;
      hits.add(SearchHit(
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
      hits.add(SearchHit(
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
      final s = score(t.title,
          has(t.define) || t.words.any((w) => has(w.korean) || has(w.lemma)));
      if (s == 0) continue;
      hits.add(SearchHit(
        kind: '주제별 탐구',
        title: t.title,
        subtitle: t.define,
        detail: '${t.define}\n${t.intro}',
        score: s,
        onTap: () => openTopic(context, t),
      ));
    }

    for (final b in background) {
      final s = score(b.title, has(b.summary) || has(b.categoryTitle) || has(b.content));
      if (s == 0) continue;
      hits.add(SearchHit(
        kind: '배경 백과 · ${b.categoryTitle}',
        title: b.title,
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
      final code = '${e.isHebrew ? 'H' : 'G'}${e.displayId}';
      hits.add(SearchHit(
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
      hits.add(SearchHit(
        kind: '연대기',
        title: e.event,
        subtitle: e.displayYear,
        detail: '${e.displayYear}\n${e.desc}',
        score: s,
        onTap: openAllTimeline,
      ));
    }

    for (final w in stats.words) {
      final s = score(w.word, false);
      if (s == 0) continue;
      final top = w.top(3);
      // 여러 낱말을 함께 센 수이면 그 안내를 같이 보여 준다 (통계 쪽과 같은 글)
      final text = '개역한글에서 ${comma(w.total)}절에 나와요. '
          '${w.note.isEmpty ? '' : '${w.note} '}'
          '${top.map((x) => '${bookNameOf(stats.books[x.$1].key)} ${x.$2}절').join(', ')} 순으로 많아요.';
      hits.add(SearchHit(
        kind: '통계',
        title: '‘${w.word}’${iGa(w.word)} 나오는 곳',
        subtitle: text,
        detail: text,
        score: s == 3 ? 2 : s, // 뜻풀이가 먼저, 숫자는 그다음
        onTap: () => openAllStats(w.word),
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

  void openAllArticles() {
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

  void _navigateToRefStr(String ref) => openRef(context, ref);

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

  void openAllTimeline() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const _AllTimelineSheet(),
    );
  }

  void openAllStats([String? word]) => Navigator.push(context,
      MaterialPageRoute(builder: (_) => BibleStatsPage(initialWord: word)));

  void openAllTopics() => Navigator.push(
      context, MaterialPageRoute(builder: (_) => const TopicListPage()));

  void openAllBackground() {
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

// ── 배경 백과 ────────────────────────────────────────────────
class _BackgroundItem {
  final String id, title, category, categoryTitle;
  final String summary, content, significance, funFact;
  final List<String> relatedVerses;
  final String? relatedRegion;
  const _BackgroundItem({
    required this.id, required this.title, required this.category,
    required this.categoryTitle,
    required this.summary, required this.content,
    required this.significance, required this.funFact,
    required this.relatedVerses, this.relatedRegion,
  });
  factory _BackgroundItem.fromJson(Map<String, dynamic> m) => _BackgroundItem(
        id: m['id'] as String,
        title: m['title'] as String,
        category: m['category'] as String,
        categoryTitle: m['categoryTitle'] as String,
        summary: m['summary'] as String? ?? '',
        content: m['content'] as String,
        significance: m['significance'] as String? ?? '',
        funFact: m['funFact'] as String? ?? '',
        relatedVerses:
            (m['relatedVerses'] as List?)?.cast<String>() ?? const [],
        relatedRegion: m['relatedRegion'] as String?,
      );

  /// 항목 옆에 그리는 보물 아이콘. 자료(background.json)의 emoji 값은 화면에 쓰지 않는다
  /// (기기마다 모양이 다르고 웹에서는 잠깐 빈 네모로 보임).
  TG get glyph => _backgroundGlyphById[id] ?? _backgroundGlyphByCategory[category] ?? TG.books;
}

// 갈래마다 하나
const _backgroundGlyphByCategory = <String, TG>{
  'hebrew_culture': TG.menorah,
  'greco_roman': TG.column,
  'geography': TG.mountain,
  'history': TG.scroll,
  'temple': TG.temple,
};

// 갈래 그림보다 더 잘 맞는 그림이 있는 항목만
const _backgroundGlyphById = <String, TG>{
  'synagogue': TG.scroll,
  'sacrifices': TG.flame,
  'five_sacrifices': TG.flame,
  'maccabean': TG.flame,
  'temple_destruction_70': TG.flame,
  'jubilee': TG.calendar,
  'exodus_dating': TG.calendar,
  'rabbi': TG.bible,
  'roman_citizenship': TG.scroll,
  'sailing': TG.sail,
  'emperor_cult': TG.crown,
  'persia': TG.crown,
  'jordan_river': TG.wave,
  'dead_sea': TG.wave,
  'mediterranean': TG.wave,
  'galilee_sea': TG.wave,
  'nile_delta': TG.wave,
  'levites': TG.hymn,
  'babylon': TG.column,
  'greece': TG.column,
  'rome_empire': TG.column,
};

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
            TIcon(item.glyph, size: 26, color: text),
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
              TIcon(item.glyph, size: 36, color: text),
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

// ── 검색 결과 한 줄 ────────────────────────────────────────
class SearchHit {
  final String kind;      // 분류 배지 (예: '주제', '히브리어 · H2316')
  final String title;
  final String subtitle;  // 관련 결과 목록용 한 줄
  final String detail;    // 대표 결과 카드용 설명
  final String? lead;     // 원어처럼 크게 보여줄 글자
  final int score;
  final VoidCallback? onTap;
  const SearchHit({
    required this.kind, required this.title, required this.subtitle,
    required this.detail, required this.score, this.lead, this.onTap,
  });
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
  final String key;                      // 인물·지명 자료의 고유 이름 (같은 이름의 다른 곳을 가려냄)
  final int refCount;                    // 본문에 나오는 구절 수
  final List<String> refs;               // 처음 나오는 구절 몇 개 'book:ch:v'
  final Map<String, List<String>> family; // parents/siblings/partners/children → 한글 이름
  const _DictArticle({
    required this.id, required this.term, required this.category,
    required this.title, required this.aliases, required this.summary,
    required this.dated, required this.note,
    this.fromNames = false, this.key = '', this.refCount = 0,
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
        key: m['key'] as String? ?? '',
        refCount: m['refCount'] as int? ?? 0,
        refs: (m['refs'] as List?)?.cast<String>() ?? const [],
        family: {
          for (final e in ((m['family'] as Map?) ?? const {}).entries)
            e.key as String: (e.value as List).cast<String>(),
        },
      );
}

/// 지도에 있는 곳과 이름(한글·영어)은 같지만 다른 곳인 지명 기사 — '지도에서 보기'를 달지 않는다.
/// 유다 산지의 이스르엘(수 15:56, 삼상 25:43 아히노암의 고향)은 지도의 잇사갈 땅 이스르엘(수 19:18)이 아니다.
const kArticlesNotOnMap = {'Jezreel@Jos.15.56-2Sa'};

/// 사전 지명 기사에 '지도에서 보기'로 이을 지도의 곳. 한글 이름과 영어 이름이 모두 맞고,
/// 같은 이름의 다른 곳으로 적어 둔 기사([kArticlesNotOnMap])가 아닐 때만. 없으면 null.
MapPlace? mapPlaceForArticle(Iterable<MapPlace> places,
    {required String title, required String term, String key = ''}) {
  if (kArticlesNotOnMap.contains(key)) return null;
  Set<String> words(String x) => x
      .toLowerCase()
      .split(RegExp(r'[^a-z]+'))
      .where((w) => w.length > 2 && !const {'mount', 'sea', 'the'}.contains(w))
      .toSet();
  final t = words(term);
  return places.where((p) =>
      p.name.replaceAll(' ', '') == title.replaceAll(' ', '') &&
      words(p.en).intersection(t).isNotEmpty).firstOrNull;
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
            if (article.category == 'place')
              // 성경 지도에 같은 곳이 있으면 (한글 이름과 영어 이름이 모두 맞고, 같은 이름의 다른 곳이 아닐 때만) 지도로
              FutureBuilder<MapData>(
                future: MapData.load(),
                builder: (context, snap) {
                  final data = snap.data;
                  final p = data == null
                      ? null
                      : mapPlaceForArticle(data.places,
                          title: article.title, term: article.term, key: article.key);
                  if (p == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        key: const ValueKey('article-map'),
                        onPressed: () => Navigator.push(context,
                            MaterialPageRoute(builder: (_) => BibleMapPage(focus: p.name))),
                        icon: TIcon(TG.compass, size: 20, color: primary),
                        label: Text(p.guess ? '지도에서 보기 (추정 위치)' : '지도에서 보기'),
                      ),
                    ),
                  );
                },
              ),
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
                  // refCount < 0 = 모두 몇 절인지 믿을 수 없는 기사 (다른 사람·곳의 절을 뺀 기사) → 수를 말하지 않는다
                  article.refCount < 0
                      ? '처음 나오는 곳'
                      : article.refCount > article.refs.length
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
