// 세 번째 검토: 사전 인물·지명 기사의 '나오는 곳' 구절 칩이 다른 사람·다른 곳을 가리키지 않는지,
// 낱말 통계 검색 결과가 '여러 낱말을 함께 셌다'는 안내를 함께 보여 주는지
import 'dart:convert';
import 'dart:io';

import 'package:bible_app/pages/dictionary_catalog.dart';
import 'package:bible_app/services/topic_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _chapters = <String, List>{};
String korv(String ref) {
  final p = ref.split(':');
  final verses = _chapters['${p[0]}/${p[1]}'] ??=
      jsonDecode(File('assets/bible/korv/${p[0]}/${p[1]}.json').readAsStringSync()) as List;
  final v = verses[int.parse(p[2]) - 1];
  return v is String ? v : '';
}

const _books = [
  'genesis', 'exodus', 'leviticus', 'numbers', 'deuteronomy', 'joshua', 'judges', 'ruth',
  '1samuel', '2samuel', '1kings', '2kings', '1chronicles', '2chronicles', 'ezra', 'nehemiah',
  'esther', 'job', 'psalms', 'proverbs', 'ecclesiastes', 'songofsolomon', 'isaiah', 'jeremiah',
  'lamentations', 'ezekiel', 'daniel', 'hosea', 'joel', 'amos', 'obadiah', 'jonah', 'micah',
  'nahum', 'habakkuk', 'zephaniah', 'haggai', 'zechariah', 'malachi', 'matthew', 'mark', 'luke',
  'john', 'acts', 'romans', '1corinthians', '2corinthians', 'galatians', 'ephesians',
  'philippians', 'colossians', '1thessalonians', '2thessalonians', '1timothy', '2timothy',
  'titus', 'philemon', 'hebrews', 'james', '1peter', '2peter', '1john', '2john', '3john', 'jude',
  'revelation',
];
int _order(String ref) {
  final p = ref.split(':');
  return _books.indexOf(p[0]) * 1000000 + int.parse(p[1]) * 1000 + int.parse(p[2]);
}

void main() {
  final entries = ((jsonDecode(File('assets/data/bible_names_ko.json').readAsStringSync())
          as Map<String, dynamic>)['entries'] as List)
      .cast<Map<String, dynamic>>();
  Map<String, dynamic> of(String key) => entries.firstWhere((e) => e['key'] == key);
  List<String> refs(String key) => (of(key)['refs'] as List).cast<String>();

  // 이름이 글자 그대로는 없지만 같은 이름이라 남긴 절 (tools/names/fix_refs.py KEEP 과 같아야 함)
  const spelledDifferently = {
    'Great_Sea@Exo.23.31-Ezk|joshua:9:1', // '대 해변'
    'Beth-horon_Lower@Jos.10.10-2Ch|1chronicles:7:24', // '아래 윗 벧호론'
    'Ahimaaz@2Sa.15.27-1Ch|2samuel:17:20', // 본문 표기 '아히마하스'
    'Media@2Ki.17.6-Act|isaiah:21:2', // 본문 표기 '매대'
  };

  test('구절 칩은 본문에 그 이름이 실제로 있는 절만 가리킨다', () {
    final hangul = RegExp('[가-힣]');
    for (final e in entries) {
      final names = [
        e['title'] as String,
        ...(e['aliases'] as List).cast<String>().where(hangul.hasMatch),
      ];
      for (final r in (e['refs'] as List).cast<String>()) {
        if (spelledDifferently.contains('${e['key']}|$r')) continue;
        expect(names.any(korv(r).contains), isTrue, reason: '${e['title']} ${e['key']} $r');
      }
    }
  });

  test('칭호만 나오는 절은 황제·왕 기사에 달지 않는다', () {
    // 베스도 때의 '가이사'는 글라우디오가 아니다
    expect(refs('Claudius@Act.11.28-'), ['acts:11:28', 'acts:18:2']);
    expect(refs('Tiberius@Mat.22.17-Jhn'), ['luke:3:1']);
    // '바로'뿐인 절은 어느 바로인지 알 수 없다 — 이름이 나오는 절만
    expect(refs('Hophra@Jer.37.5-Ezk'), ['jeremiah:44:30']);
    expect(korv('jeremiah:44:30'), contains('바로 호브라'));
  });

  test('같은 이름의 다른 곳·다른 사람 구절을 달지 않는다', () {
    // 유다의 이스르엘 기사에 길보아 싸움 때의 북쪽 이스르엘 절이 없다
    expect(refs('Jezreel@Jos.15.56-2Sa'), ['joshua:15:56', '1samuel:25:43']);
    // 사울의 기브아 기사에 에브라임 산지의 '비느하스가 받은 산'이 없다
    expect(refs('Gibeah@Jos.18.28-Hos'), isNot(contains('joshua:24:33')));
    // 베냐민의 라마 기사에 시므온의 '남방 라마'가 없다
    expect(refs('Ramah@Jos.18.25-Mat'), isNot(contains('joshua:19:8')));
    // 단 지파의 아얄론 기사에 '스불론 땅 아얄론'이 없다
    expect(refs('Aijalon@Jos.10.12-2Ch'), isNot(contains('judges:12:12')));
    // 갑돌 기사에 본문이 '그레데'라고 적은 절이 없다
    expect(refs('Caphtor@Deu.2.23-Tit').where((r) => r.startsWith('acts:')), isEmpty);
    // 마가단(곳) 기사에 '막달라 마리아'(사람) 절이 없다
    expect(refs('Magadan@Mat.15.39-Jhn'), ['matthew:15:39', 'mark:8:10']);
    // 아사 때의 벤하닷 기사에 아합 때(왕상 20장) 절이 없다
    expect(refs('Ben-hadad@1Ki.15.18-Jer').where((r) => r.startsWith('1kings:20:')), isEmpty);
    expect(refs('Anah@Gen.36.2-1Ch'), isNot(contains('genesis:36:20')));
  });

  test('절을 뺀 기사는 믿을 수 없게 된 "모두 n절"을 말하지 않는다', () {
    // refCount -1 = 모름 → 화면은 수 없이 '처음 나오는 곳'만 적는다 (칩이 전부인 것처럼 '나오는 곳'이라 하지 않는다)
    for (final key in [
      'Claudius@Act.11.28-', 'Gibeah@Jos.18.28-Hos', 'Caphtor@Deu.2.23-Tit',
      'Jezreel@Jos.15.56-2Sa', 'Ramah@Jos.18.25-Mat', 'Aijalon@Jos.10.12-2Ch',
      'Magadan@Mat.15.39-Jhn', 'Hophra@Jer.37.5-Ezk', 'Ben-hadad@1Ki.15.18-Jer',
      'Anah@Gen.36.2-1Ch',
    ]) {
      expect(of(key)['refCount'], -1, reason: key);
    }
  });

  test('구절 칩은 성경 순서이고 겹치지 않는다 ("처음 나오는 곳")', () {
    for (final e in entries) {
      final r = (e['refs'] as List).cast<String>();
      expect(r.toSet().length, r.length, reason: e['key'] as String);
      expect(r, [...r]..sort((a, b) => _order(a) - _order(b)), reason: e['key'] as String);
      final n = e['refCount'] as int; // -1 = 모두 몇 절인지 모름
      expect(n == -1 || n >= r.length, isTrue, reason: e['key'] as String);
    }
  });

  test('성경 본문은 그대로다: 삼하 17:20의 이름 표기는 확인되기 전까지 고치지 않는다', () {
    // 위키문헌 개역한글판도 같은 표기라 인쇄본 대조 전에는 오타라고 단정할 수 없다 (사람 감수)
    expect(korv('2samuel:17:20'), contains('아히마하스와 요나단이 어디 있느냐'));
    expect(korv('2samuel:17:17'), contains('아히마아스'));
  });

  testWidgets('낱말 통계 검색 결과는 함께 센 낱말 안내를 같이 보여 준다', (t) async {
    late BuildContext context;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      context = c;
      return const SizedBox();
    })));
    await t.runAsync(() async {
      await DictionaryCatalog.warmUp();
      final stats = await BibleStats.load();
      final noted = stats.words.where((w) => w.note.isNotEmpty).toList();
      final plain = stats.words.where((w) => w.note.isEmpty).toList();
      expect(noted, isNotEmpty);
      expect(noted.map((w) => w.word), contains('믿음'));
      final catalog = DictionaryCatalog(context);
      for (final w in [...noted, ...plain.take(3)]) {
        final hits = await catalog.searchAll(w.word);
        final hit = hits.firstWhere(
            (h) => h.kind == '통계' && h.title.startsWith('‘${w.word}’'));
        expect(hit.subtitle, startsWith('개역한글에서 '));
        expect(hit.subtitle, contains(' 순으로 많아요.'));
        expect(hit.detail, hit.subtitle);
        if (w.note.isNotEmpty) {
          expect(hit.subtitle, contains(w.note), reason: w.word);
        } else {
          expect(hit.subtitle, matches(RegExp(r'^개역한글에서 [\d,]+절에 나와요\. \S+ \d+절')),
              reason: w.word);
        }
      }
    });
  });
}
