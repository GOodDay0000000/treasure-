// tools/paragraphs/build_paragraphs.dart
//
// 본문을 종이 성경처럼 문단으로 이어 쓰기 위한 문단 시작 절 목록을 만든다.
// 우리 성경 데이터(개역한글·KJV·和合本)에는 문단 표시가 없어서,
// 공개 도메인 World English Bible(eBible.org eng-web USFM)의 문단·시 줄 표시를 빌려 쓴다.
//
//   dart run tools/paragraphs/build_paragraphs.dart <usfm 폴더> assets/data/paragraphs.json
//
// 규칙: 절 n 앞(앞 절 본문이 끝난 뒤)에 문단 표시(\p \m \pi \q \li …)가 있으면 n은 새 문단 시작.
//       \nb(이어 쓰기)는 표시를 지운다. 1절은 늘 시작이라 적지 않는다.
// 출력: {"genesis": {"1": [3,6,9,...]}, ...}  (1절 제외)

import 'dart:convert';
import 'dart:io';

const _books = {
  'GEN': 'genesis', 'EXO': 'exodus', 'LEV': 'leviticus', 'NUM': 'numbers',
  'DEU': 'deuteronomy', 'JOS': 'joshua', 'JDG': 'judges', 'RUT': 'ruth',
  '1SA': '1samuel', '2SA': '2samuel', '1KI': '1kings', '2KI': '2kings',
  '1CH': '1chronicles', '2CH': '2chronicles', 'EZR': 'ezra', 'NEH': 'nehemiah',
  'EST': 'esther', 'JOB': 'job', 'PSA': 'psalms', 'PRO': 'proverbs',
  'ECC': 'ecclesiastes', 'SNG': 'songofsolomon', 'ISA': 'isaiah',
  'JER': 'jeremiah', 'LAM': 'lamentations', 'EZK': 'ezekiel', 'DAN': 'daniel',
  'HOS': 'hosea', 'JOL': 'joel', 'AMO': 'amos', 'OBA': 'obadiah', 'JON': 'jonah',
  'MIC': 'micah', 'NAM': 'nahum', 'HAB': 'habakkuk', 'ZEP': 'zephaniah',
  'HAG': 'haggai', 'ZEC': 'zechariah', 'MAL': 'malachi', 'MAT': 'matthew',
  'MRK': 'mark', 'LUK': 'luke', 'JHN': 'john', 'ACT': 'acts', 'ROM': 'romans',
  '1CO': '1corinthians', '2CO': '2corinthians', 'GAL': 'galatians',
  'EPH': 'ephesians', 'PHP': 'philippians', 'COL': 'colossians',
  '1TH': '1thessalonians', '2TH': '2thessalonians', '1TI': '1timothy',
  '2TI': '2timothy', 'TIT': 'titus', 'PHM': 'philemon', 'HEB': 'hebrews',
  'JAS': 'james', '1PE': '1peter', '2PE': '2peter', '1JN': '1john',
  '2JN': '2john', '3JN': '3john', 'JUD': 'jude', 'REV': 'revelation',
};

final _marker = RegExp(r'\\(id|c|v|p|m|pi\d?|mi|q\d?|qm\d?|qc|qr|li\d?|pc|pmo|nb|b)(?=[\s\\]|$)\s*(\d+)?');

void main(List<String> args) {
  final out = <String, Map<String, List<int>>>{};
  var total = 0;
  for (final f in Directory(args[0]).listSync().whereType<File>()) {
    if (!f.path.endsWith('.usfm')) continue;
    final text = f.readAsStringSync();
    final id = RegExp(r'\\id\s+(\w+)').firstMatch(text)?.group(1);
    final book = _books[id];
    if (book == null) continue;
    final chapters = out[book] = {};
    var ch = 0;
    var pending = false;
    for (final m in _marker.allMatches(text)) {
      final tag = m.group(1)!;
      final n = int.tryParse(m.group(2) ?? '');
      switch (tag) {
        case 'id':
          break;
        case 'c':
          ch = n ?? ch;
          pending = false;
        case 'v':
          if (n != null && n > 1 && pending) {
            (chapters['$ch'] ??= []).add(n);
            total++;
          }
          pending = false;
        case 'nb':
          pending = false;
        case 'b':
          break;
        default:
          pending = true;
      }
    }
  }
  File(args[1]).writeAsStringSync(jsonEncode(out));
  stdout.writeln('books ${out.length}, paragraph starts $total, '
      '${File(args[1]).lengthSync()} bytes');
}
