// 주제별 탐구 — 차례(TopicListPage)와 주제 한 편(TopicPage)
import 'package:flutter/material.dart';

import '../services/topic_service.dart';
import 'bible_stats_page.dart';
import 'dictionary_page.dart';
import 'sheets/study_style.dart';

const kTopicParts = [
  ('복음의 중심', ['love', 'grace', 'salvation', 'faith', 'forgiveness', 'hope', 'death_resurrection', 'holy_spirit',
      'cross', 'repentance', 'eternal_life', 'kingdom']),
  ('하나님과 걷는 삶', ['prayer', 'praise', 'wisdom', 'discipleship', 'suffering', 'power', 'spiritual_warfare',
      'word', 'obedience', 'thanksgiving', 'patience', 'peace']),
  ('이웃과 세상', ['family', 'church', 'service', 'justice', 'money', 'mission']),
];

class TopicListPage extends StatelessWidget {
  const TopicListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    return StudyScaffold(
      title: '주제별 탐구',
      child: FutureBuilder<List<Topic>>(
        future: Topic.loadAll(),
        builder: (context, snap) {
          if (!snap.hasData) return const SizedBox();
          final by = {for (final t in snap.data!) t.id: t};
          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 40),
            children: [
              for (final (name, ids) in kTopicParts) ...[
                StudyHeading(name),
                for (final id in ids)
                  InkWell(
                    key: ValueKey('topic-$id'),
                    onTap: () => openTopic(context, by[id]!),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                          border: Border(bottom: BorderSide(color: c.line, width: 0.7))),
                      child: Row(children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(by[id]!.title, style: c.serif(18)),
                              const SizedBox(height: 3),
                              Text(by[id]!.define,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: c.small),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text('${by[id]!.verseCount}절', style: c.small),
                        Icon(Icons.chevron_right_rounded, size: 18, color: c.sub),
                      ]),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

void openTopic(BuildContext context, Topic t) => Navigator.push(
    context, MaterialPageRoute(builder: (_) => TopicPage(topic: t)));

class TopicPage extends StatelessWidget {
  final Topic topic;
  const TopicPage({super.key, required this.topic});

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    final t = topic;
    return StudyScaffold(
      title: '주제별 탐구',
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.title, style: c.serif(32, height: 1.25)),
          const SizedBox(height: 12),
          Text(t.define, style: c.serif(17, color: c.gold, height: 1.7)),
          const SizedBox(height: 16),
          Text(t.intro, style: c.body),

          const StudyHeading('낱말 풀이', note: '구약은 거의 히브리어, 신약은 헬라어로 쓰였어요'),
          for (final w in t.words) _word(context, c, w),

          const StudyHeading('성경 속 흐름'),
          for (final (i, s) in t.flow.indexed)
            _flow(context, c, i, s, last: i == t.flow.length - 1),

          const StudyHeading('말씀 모음'),
          for (final g in t.groups) ...[
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 2),
              child: Text(g.title, style: c.serif(17)),
            ),
            for (final r in g.refs) VerseQuote(r),
            const SizedBox(height: 12),
          ],

          if (t.stat != null) _stat(t.stat!),

          if (t.views.isNotEmpty) ...[
            const StudyHeading('함께 알아 두기'),
            Text(t.views, style: c.body),
          ],

          const StudyHeading('통째로 읽어 보기'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final r in t.read) StudyTag(refLabel(r), onTap: () => openRef(context, r)),
          ]),

          const StudyHeading('이어지는 주제'),
          FutureBuilder<List<Topic>>(
            future: Topic.loadAll(),
            builder: (context, snap) => Wrap(spacing: 8, runSpacing: 8, children: [
              for (final id in t.related)
                for (final x in (snap.data ?? const <Topic>[]).where((x) => x.id == id))
                  StudyTag(x.title, onTap: () => openTopic(context, x)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _word(BuildContext context, StudyColors c, TopicWord w) => InkWell(
        onTap: !w.inDict
            ? null
            : () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => DictionaryPage(
                    initialLang: w.isHebrew ? 'hebrew' : 'greek',
                    initialQuery: w.code.substring(1)))),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration:
              BoxDecoration(border: Border(bottom: BorderSide(color: c.line, width: 0.7))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 104,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(w.lemma,
                      textDirection: w.isHebrew ? TextDirection.rtl : TextDirection.ltr,
                      style: TextStyle(fontSize: 23, height: 1.4, color: c.ink)),
                ),
                Text(w.korean,
                    style: TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w700, color: c.gold)),
                Text('${w.isHebrew ? '히브리어' : '헬라어'} ${w.code}',
                    style: c.small.copyWith(fontSize: 12)),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
                child: Text(w.desc, style: c.body.copyWith(fontSize: 15, height: 1.65))),
          ]),
        ),
      );

  Widget _flow(BuildContext context, StudyColors c, int i, TopicSection s,
          {required bool last}) =>
      Stack(children: [
        if (!last)
          Positioned(
              left: 13, top: 30, bottom: 0, child: Container(width: 1, color: c.line)),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 27,
            child: Text('${i + 1}',
                textAlign: TextAlign.center,
                style: c.serif(20, color: c.gold, height: 1.3)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 26),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.title, style: c.serif(18)),
                const SizedBox(height: 6),
                Text(s.text, style: c.body),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final r in s.refs)
                    StudyTag(refLabel(r), onTap: () => openRef(context, r)),
                ]),
              ]),
            ),
          ),
        ]),
      ]);

  Widget _stat(String word) => FutureBuilder<BibleStats>(
        future: BibleStats.load(),
        builder: (context, snap) {
          final w = snap.data?.word(word);
          if (w == null) return const SizedBox();
          final top = w.top(5);
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // 여러 낱말을 함께 센 숫자는 그렇게 셌다는 말(note)을 꼭 붙인다
            // ('섬김' 274절은 '섬기다'까지 센 것 — 이 낱말만 든 절 수처럼 보이지 않게)
            StudyHeading('‘$word’${iGa(word)} 많이 나오는 책',
                note: w.note.isEmpty
                    ? '개역한글에서 이 낱말이 들어 있는 절은 ${comma(w.total)}절이에요'
                    : '개역한글에서 ${comma(w.total)}절이에요. ${w.note}'),
            for (final (b, n) in top)
              StudyBar(
                  label: bookNameOf(snap.data!.books[b].key),
                  value: '$n절', fraction: n / top.first.$2),
            TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => BibleStatsPage(initialWord: word))),
              child: const Text('통계에서 더 보기', style: TextStyle(fontSize: 15)),
            ),
          ]);
        },
      );
}
