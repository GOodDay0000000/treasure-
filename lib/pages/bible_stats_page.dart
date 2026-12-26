// 성경 통계 — 앱에 든 개역한글 본문에서 직접 센 숫자만 보여 준다 (tools/stats/build_stats.py)
import 'package:flutter/material.dart';

import '../services/topic_service.dart';
import 'sheets/study_style.dart';

enum _Size { verses, chapters, minutes }

class BibleStatsPage extends StatefulWidget {
  final String? initialWord;
  const BibleStatsPage({super.key, this.initialWord});
  @override
  State<BibleStatsPage> createState() => _BibleStatsPageState();
}

class _BibleStatsPageState extends State<BibleStatsPage> {
  late String _word = widget.initialWord ?? '사랑';
  _Size _size = _Size.verses;
  bool _allBooks = false, _short = false;
  final _wordKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.initialWord != null) {
      BibleStats.load().then((_) => WidgetsBinding.instance.addPostFrameCallback((_) {
            final ctx = _wordKey.currentContext;
            if (ctx != null) Scrollable.ensureVisible(ctx);
          }));
    }
  }

  int _value(BookSize b) => switch (_size) {
        _Size.verses => b.verses,
        _Size.chapters => b.chapters,
        _Size.minutes => b.minutes,
      };

  String _unit(int n) => switch (_size) {
        _Size.verses => '${comma(n)}절',
        _Size.chapters => '$n장',
        _Size.minutes => n < 60 ? '$n분' : '${n ~/ 60}시간 ${n % 60}분',
      };

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    return StudyScaffold(
      title: '성경 통계',
      child: FutureBuilder<BibleStats>(
        future: BibleStats.load(),
        builder: (context, snap) {
          final s = snap.data;
          if (s == null) return const SizedBox();
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _overview(c, s),
              ..._bookSizes(c, s),
              ..._wordCounts(c, s),
              ..._extremes(c, s),
              ..._links(c, s),
              const StudyHeading('이렇게 세었어요'),
              for (final line in const [
                '장과 절, 낱말 수는 이 앱에 들어 있는 개역한글 본문에서 직접 세었어요.',
                '앞뒤 절에 합쳐진 절과 본문에 없는 절은 빼고 세어서, 흔히 말하는 31,102절과 조금 달라요.',
                '낱말은 그 낱말이 들어 있는 절의 수예요. 한 절에 두 번 나와도 한 번으로 세고, 그 낱말로 시작하는 말만 세었어요.',
                '번역본이 다르면 낱말 수도 달라져요.',
                '듣는 시간은 이 앱의 AI 낭독을 보통 빠르기로 들었을 때예요.',
                '이어진 말씀은 OpenBible.info의 교차 참조(CC BY 4.0)를 세었어요.',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(line, style: c.small.copyWith(fontSize: 14.5)),
                ),
            ]),
          );
        },
      ),
    );
  }

  // ── 한눈에 ─────────────────────────────────────────────
  Widget _overview(StudyColors c, BibleStats s) {
    final otV = s.books.take(39).fold(0, (a, b) => a + b.verses);
    final ratio = otV / s.verses;
    Widget num(String v, String label, int flex) => Expanded(
          flex: flex,
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(
                  fit: BoxFit.scaleDown, child: Text(v, style: c.serif(27, height: 1.2))),
              const SizedBox(height: 2),
              Text(label, style: c.small),
            ]),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('숫자로 펼쳐 보는 성경', style: c.serif(28, height: 1.3)),
      const SizedBox(height: 24),
      Row(children: [
        num('66', '권', 3),
        num(comma(s.chapters), '장', 4),
        num(comma(s.verses), '절', 5),
        num('${(s.minutes / 60).round()}', '시간 듣기', 4),
      ]),
      const SizedBox(height: 26),
      Row(children: [
        Expanded(
          flex: (ratio * 1000).round(),
          child: Container(height: 14, color: c.primary),
        ),
        const SizedBox(width: 2),
        Expanded(
          flex: 1000 - (ratio * 1000).round(),
          child: Container(height: 14, color: c.sub.withValues(alpha: 0.6)),
        ),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: Text('구약 39권 · ${comma(otV)}절', style: c.small)),
        Text('신약 27권 · ${comma(s.verses - otV)}절', style: c.small),
      ]),
      const SizedBox(height: 18),
      Text(
          '하루에 ${(s.chapters / 365).ceil()}장씩 읽으면 한 해 안에 다 읽고, '
          '하루에 ${(s.minutes / 365).ceil()}분씩 들으면 한 해 안에 다 들어요. '
          '성경 한가운데 장은 ${refLabel(s.middle, chapterOnly: true)}이에요.',
          style: c.body),
    ]);
  }

  // ── 책의 크기 ───────────────────────────────────────────
  List<Widget> _bookSizes(StudyColors c, BibleStats s) {
    final sorted = [...s.books]..sort((a, b) => _value(b) - _value(a));
    final shown = _allBooks ? s.books : sorted.take(10).toList();
    final max = _value(sorted.first);
    return [
      StudyHeading('책의 크기', note: _allBooks ? '성경 차례대로' : '큰 책 열 권'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (v, l) in const [
          (_Size.verses, '절 수'), (_Size.chapters, '장 수'), (_Size.minutes, '듣는 시간'),
        ])
          StudyTag(l, selected: _size == v, onTap: () => setState(() => _size = v)),
      ]),
      const SizedBox(height: 14),
      for (final b in shown)
        StudyBar(
          label: bookNameOf(b.key),
          value: _size == _Size.minutes && _value(b) >= 60
              ? _unit(_value(b)).replaceAll('시간 ', ':').replaceAll('분', '')
                  .replaceFirstMapped(RegExp(r':(\d)$'), (m) => ':0${m[1]}')
              : _unit(_value(b)),
          fraction: _value(b) / max,
          onTap: () => openRef(context, '${b.key}:1'),
        ),
      TextButton(
        style: TextButton.styleFrom(padding: EdgeInsets.zero),
        onPressed: () => setState(() => _allBooks = !_allBooks),
        child: Text(_allBooks ? '큰 책 열 권만 보기' : '66권 모두 보기',
            style: const TextStyle(fontSize: 15)),
      ),
    ];
  }

  // ── 낱말 ───────────────────────────────────────────────
  List<Widget> _wordCounts(StudyColors c, BibleStats s) {
    final w = s.word(_word) ?? s.words.first;
    final top = w.top(8);
    return [
      StudyHeading('낱말이 나오는 곳', key: _wordKey, note: '낱말을 고르면 어느 책에 많은지 보여 줘요'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final x in s.words)
          StudyTag(x.word,
              selected: x.word == w.word, onTap: () => setState(() => _word = x.word)),
      ]),
      const SizedBox(height: 22),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(comma(w.total),
            key: const ValueKey('word-total'), style: c.serif(36, height: 1.1)),
        Text(' 절', style: c.serif(18)),
        const SizedBox(width: 14),
        Expanded(
            child: Text('구약 ${comma(w.ot)}절 · 신약 ${comma(w.total - w.ot)}절',
                style: c.small)),
      ]),
      const SizedBox(height: 10),
      for (final (b, n) in top)
        StudyBar(
            label: bookNameOf(s.books[b].key), value: '$n절', fraction: n / top.first.$2),
      if (w.note.isNotEmpty)
        Padding(
            padding: const EdgeInsets.only(top: 10), child: Text(w.note, style: c.small)),
    ];
  }

  // ── 가장 긴 · 짧은 ──────────────────────────────────────
  List<Widget> _extremes(StudyColors c, BibleStats s) {
    final ch = _short ? s.shortChapters : s.longChapters;
    final max = ch.map((x) => x.n).reduce((a, b) => a > b ? a : b);
    return [
      const StudyHeading('긴 말씀, 짧은 말씀'),
      Wrap(spacing: 8, children: [
        StudyTag('긴 것부터', selected: !_short, onTap: () => setState(() => _short = false)),
        StudyTag('짧은 것부터', selected: _short, onTap: () => setState(() => _short = true)),
      ]),
      const SizedBox(height: 20),
      Text('장', style: c.serif(17)),
      const SizedBox(height: 4),
      for (final r in ch)
        StudyBar(
          label: refLabel(r.ref, chapterOnly: true),
          value: '${r.n}절',
          fraction: r.n / max,
          onTap: () => openRef(context, r.ref),
        ),
      const SizedBox(height: 20),
      Text('절', style: c.serif(17)),
      for (final r in (_short ? s.shortVerses : s.longVerses).take(3))
        // 글자 수는 개역한글에서 센 것 → 읽는 번역본이 달라도 개역한글 글을 보여 준다
        VerseQuote(r.ref, trailing: '${r.n}자', version: 'korv'),
    ];
  }

  // ── 서로 이어진 말씀 ────────────────────────────────────
  List<Widget> _links(StudyColors c, BibleStats s) {
    final max = s.linkGrid.expand((r) => r).reduce((a, b) => a > b ? a : b);
    Widget row(String label, int n) =>
        StudyBar(label: label, value: comma(n), fraction: n / max);
    return [
      StudyHeading('서로 이어진 말씀',
          note: '한 절에서 다른 절로 이어지는 교차 참조 ${comma(s.links)}개'),
      row('구약 → 구약', s.linkGrid[0][0]),
      row('구약 → 신약', s.linkGrid[0][1]),
      row('신약 → 구약', s.linkGrid[1][0]),
      row('신약 → 신약', s.linkGrid[1][1]),
      const SizedBox(height: 22),
      Text('가장 많이 이어진 절', style: c.serif(17)),
      for (final r in s.linked.take(5))
        VerseQuote(r.ref, trailing: '${r.n}곳', version: 'korv'),
    ];
  }
}
