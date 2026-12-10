// tools/names/parse_tipnr.dart
//
// STEPBible TIPNR(CC BY 4.0)에서 인물·지명 후보를 뽑는다.
//   dart run tools/names/parse_tipnr.dart <tipnr.txt> <out.json> [minRefs]
//
// 출력: 언급 횟수가 minRefs 이상인 인물(Male/Female)·지명(Place) 목록.
// 각 항목: key(TIPNR 고유 이름), name, category, refCount, refs(앱 bookKey 형식 앞 몇 개),
//          family(인물: 부모·형제·배우자·자녀 key), coords(지명: 구글 지도 좌표), brief/short(영문).
// 한글 제목·요약은 이 후보를 바탕으로 따로 만든다 (build_names.dart).

import 'dart:convert';
import 'dart:io';

const _books = {
  'Gen': 'genesis', 'Exo': 'exodus', 'Lev': 'leviticus', 'Num': 'numbers',
  'Deu': 'deuteronomy', 'Jos': 'joshua', 'Jdg': 'judges', 'Rut': 'ruth',
  '1Sa': '1samuel', '2Sa': '2samuel', '1Ki': '1kings', '2Ki': '2kings',
  '1Ch': '1chronicles', '2Ch': '2chronicles', 'Ezr': 'ezra', 'Neh': 'nehemiah',
  'Est': 'esther', 'Job': 'job', 'Psa': 'psalms', 'Pro': 'proverbs',
  'Ecc': 'ecclesiastes', 'Sng': 'songofsolomon', 'Isa': 'isaiah',
  'Jer': 'jeremiah', 'Lam': 'lamentations', 'Ezk': 'ezekiel', 'Dan': 'daniel',
  'Hos': 'hosea', 'Jol': 'joel', 'Amo': 'amos', 'Oba': 'obadiah', 'Jon': 'jonah',
  'Mic': 'micah', 'Nah': 'nahum', 'Hab': 'habakkuk', 'Zep': 'zephaniah',
  'Hag': 'haggai', 'Zec': 'zechariah', 'Mal': 'malachi', 'Mat': 'matthew',
  'Mrk': 'mark', 'Luk': 'luke', 'Jhn': 'john', 'Act': 'acts', 'Rom': 'romans',
  '1Co': '1corinthians', '2Co': '2corinthians', 'Gal': 'galatians',
  'Eph': 'ephesians', 'Php': 'philippians', 'Col': 'colossians',
  '1Th': '1thessalonians', '2Th': '2thessalonians', '1Ti': '1timothy',
  '2Ti': '2timothy', 'Tit': 'titus', 'Phm': 'philemon', 'Heb': 'hebrews',
  'Jas': 'james', '1Pe': '1peter', '2Pe': '2peter', '1Jn': '1john',
  '2Jn': '2john', '3Jn': '3john', 'Jud': 'jude', 'Rev': 'revelation',
};

/// "Exo.7.10a" → "exodus:7:10" (없는 책이면 null)
String? refKey(String r) {
  final m = RegExp(r'^(?:LXX\s*)?([1-3]?[A-Za-z]{2,3})\.(\d+)\.(\d+)').firstMatch(r.trim());
  if (m == null) return null;
  final b = _books[m.group(1)];
  return b == null ? null : '$b:${m.group(2)}:${m.group(3)}';
}

/// "Aaron@Exo.4.14-Heb=H0175" → "Aaron@Exo.4.14-Heb"
String keyOf(String s) => s.split('=').first.trim();

List<String> keys(String s) => s
    .split(RegExp(r'[,+]'))
    .map((e) => e.replaceAll(RegExp(r'\((\?|d|a|f)\)'), '').trim())
    .where((e) => e.contains('@'))
    .toList();

void main(List<String> args) {
  final lines = File(args[0]).readAsLinesSync();
  final minRefs = args.length > 2 ? int.parse(args[2]) : 1;
  final out = <Map<String, dynamic>>[];

  for (var i = 0; i < lines.length; i++) {
    final l = lines[i];
    if (!l.startsWith(r'$==========')) continue;
    final kind = l.split('\t').first.replaceAll(r'$==========', '').trim();
    if (kind != 'PERSON(s)' && kind != 'PLACE') continue;
    final head = lines[i + 1].split('\t');
    final type = head.length > 8 ? head[8].trim() : '';
    final isPlace = kind == 'PLACE';
    if (!isPlace && type != 'Male' && type != 'Female') continue;
    if (isPlace && type != 'Place') continue;

    final key = keyOf(head[0]);
    final name = key.split('@').first;
    final refs = <String>[];
    String brief = '', short = '';
    var j = i + 2;
    for (; j < lines.length && !lines[j].startsWith(r'$=========='); j++) {
      final s = lines[j];
      if (s.startsWith('– ') && !s.startsWith('– Total')) {
        final c = s.split('\t');
        // 'Mentioned'(이름 없이 언급)는 뺀다
        if (c.first.contains('Mentioned')) continue;
        // 구절 목록 칸은 4번이나 5번 (첫 구절 링크 칸이 비어 빠진 줄이 있음)
        for (final col in c.skip(4).take(2)) {
          for (final r in col.split(';')) {
            final k = refKey(r);
            if (k != null && !refs.contains(k)) refs.add(k);
          }
        }
      } else if (s.startsWith('@Brief=')) {
        brief = s.substring(7).split('\t').first.trim();
      } else if (s.startsWith('@Short=')) {
        short = s.substring(7).split('\t').first.trim();
      }
    }
    i = j - 1;
    if (refs.length < minRefs) continue;

    final e = <String, dynamic>{
      'key': key,
      'name': name,
      'category': isPlace ? 'place' : 'person',
      'gender': isPlace ? null : (type == 'Male' ? 'm' : 'f'),
      'refCount': refs.length,
      'refs': refs.take(12).toList(),
      'brief': brief,
      'short': short,
    };
    if (isPlace) {
      final m = RegExp(r'@(-?\d+\.\d+),(-?\d+\.\d+)').firstMatch(head.length > 4 ? head[4] : '');
      if (m != null) {
        e['coords'] = [
          double.parse(double.parse(m.group(1)!).toStringAsFixed(4)),
          double.parse(double.parse(m.group(2)!).toStringAsFixed(4)),
        ];
      }
    } else {
      final parents = keys(head[2]);
      e['family'] = {
        'parents': parents,
        'siblings': keys(head[3]),
        'partners': keys(head[4]),
        'children': keys(head[5]),
      };
      e['tribe'] = head[6].trim();
    }
    out.add(e);
  }

  out.sort((a, b) => (b['refCount'] as int).compareTo(a['refCount'] as int));
  File(args[1]).writeAsStringSync(const JsonEncoder.withIndent(' ').convert(out));
  final people = out.where((e) => e['category'] == 'person').length;
  stdout.writeln('people $people, places ${out.length - people} (minRefs $minRefs)');
}
