// tools/names/build_names.dart
//
// TIPNR 후보(parse_tipnr.dart 출력)로 사전 탭의 인물·지명 데이터를 만든다.
//
// 1) 번역 묶음 만들기
//   dart run tools/names/build_names.dart prep <cand.json> <batchDir> [batches]
//   - 이미 성경 사전(이스턴)에 있는 이름은 뺀다
//   - 각 항목에 개역한글(korv) 본문 첫 구절 몇 개를 붙여, 번역할 때 본문 표기를 그대로 고르게 한다
//
// 2) 합치기
//   dart run tools/names/build_names.dart merge <cand.json> <batchDir> <out.json> [--write]
//   - 한글 이름이 그 사람/장소가 나오는 개역한글 구절에 실제로 있는지 확인 (없으면 문제로 보고)
//   - 가족 관계는 같은 목록 안의 인물만 한글 이름으로 잇는다
//
// 3) 구절 칩 거르기 (merge --write 뒤에 반드시)
//   python -I tools/names/fix_refs.py
//   - merge 는 TIPNR 구절을 앞에서 다섯 개 그대로 옮기므로, 같은 이름의 다른 사람·다른 곳 구절과
//     이름 없이 칭호만 나오는 구절('가이사', '바로')이 섞인다. fix_refs.py 가 본문에 이름이 있는 절만
//     남기고, 빼기 표(DROP)의 절을 빼고, 성경 순서로 늘어놓는다.
//
// 번역 묶음 out_N.json 형식: [{key, title_ko, aliases_ko:[], summary_ko}]

import 'dart:convert';
import 'dart:io';

const _dict = 'assets/data/bible_dictionary_ko.json';

Map<String, dynamic> _verseCache = {};
String? korv(String ref) {
  final p = ref.split(':');
  final f = 'assets/bible/korv/${p[0]}/${p[1]}.json';
  final list = (_verseCache[f] ??= File(f).existsSync()
      ? jsonDecode(File(f).readAsStringSync())
      : const []) as List;
  final v = int.parse(p[2]);
  return v >= 1 && v <= list.length ? list[v - 1] as String : null;
}

Set<String> eastonNames() {
  final d = jsonDecode(File(_dict).readAsStringSync()) as Map<String, dynamic>;
  final s = <String>{};
  for (final e in d['entries'] as List) {
    final t = (e['term'] as String).toLowerCase();
    s.add(t.split(RegExp(r'[,(]')).first.trim());
    s.add((e['title'] as String).trim());
  }
  return s;
}

void prep(List<String> a) {
  final cand = (jsonDecode(File(a[0]).readAsStringSync()) as List).cast<Map<String, dynamic>>();
  final dir = Directory(a[1])..createSync(recursive: true);
  final n = a.length > 2 ? int.parse(a[2]) : 4;
  final easton = eastonNames();
  final names = {for (final c in cand) c['key']: c['name']};
  final keep = <Map<String, dynamic>>[];
  var skipped = 0;
  for (final c in cand) {
    // 같은 이름의 다른 사람(예: 여러 명의 '사가랴')은 이스턴 항목과 겹치지 않으니 남긴다:
    // 이스턴에 있는 이름이면 언급이 가장 많은 한 사람만 이스턴 몫으로 보고 뺀다.
    final nm = (c['name'] as String).toLowerCase();
    if (easton.contains(nm) &&
        !keep.any((k) => (k['name'] as String).toLowerCase() == nm) &&
        cand.firstWhere((x) => (x['name'] as String).toLowerCase() == nm) == c) {
      skipped++;
      continue;
    }
    final refs = (c['refs'] as List).cast<String>();
    final fam = c['family'] as Map<String, dynamic>?;
    String famLine(String k) =>
        ((fam?[k] as List?) ?? const []).map((x) => names[x] ?? x.toString().split('@').first).join(', ');
    keep.add({
      'key': c['key'],
      'name': c['name'],
      'category': c['category'],
      if (c['gender'] != null) 'gender': c['gender'],
      'refCount': c['refCount'],
      'brief': c['brief'],
      'short': c['short'],
      if (fam != null) 'family_en': {
        'parents': famLine('parents'),
        'siblings': famLine('siblings'),
        'partners': famLine('partners'),
        'children': famLine('children'),
        'tribe': c['tribe'],
      },
      'korv': [
        for (final r in refs.take(3))
          if (korv(r) != null) '$r ${korv(r)}',
      ],
    });
  }
  final size = (keep.length / n).ceil();
  for (var i = 0; i < n; i++) {
    final part = keep.skip(i * size).take(size).toList();
    File('${dir.path}/in_${i + 1}.json')
        .writeAsStringSync(const JsonEncoder.withIndent(' ').convert(part));
  }
  stdout.writeln('kept ${keep.length}, skipped (already in Easton) $skipped, batches $n x $size');
}

void merge(List<String> a) {
  final cand = {
    for (final c in (jsonDecode(File(a[0]).readAsStringSync()) as List).cast<Map<String, dynamic>>())
      c['key'] as String: c
  };
  final dir = a[1];
  final write = a.contains('--write');
  final tr = <String, Map<String, dynamic>>{};
  final problems = <String>[];
  for (var i = 1;; i++) {
    final inF = File('$dir/in_$i.json');
    if (!inF.existsSync()) break;
    final ins = (jsonDecode(inF.readAsStringSync()) as List).map((e) => e['key'] as String).toList();
    final outF = File('$dir/out_$i.json');
    if (!outF.existsSync()) {
      problems.add('batch $i: no output');
      continue;
    }
    final outs = (jsonDecode(outF.readAsStringSync()) as List).cast<Map<String, dynamic>>();
    final got = outs.map((e) => e['key']).toList();
    for (final k in ins) {
      if (!got.contains(k)) problems.add('batch $i: missing $k');
    }
    for (final o in outs) {
      tr[o['key'] as String] = o;
    }
  }

  // 한글 이름이 개역한글 본문(그 인물·장소의 구절)에 실제로 나오는지
  final notInText = <String>[];
  for (final e in tr.entries) {
    final c = cand[e.key];
    if (c == null) {
      problems.add('unknown key ${e.key}');
      continue;
    }
    final title = (e.value['title_ko'] as String).trim();
    final forms = [title, ...((e.value['aliases_ko'] as List?) ?? const []).cast<String>()];
    final refs = (c['refs'] as List).cast<String>();
    final hit = refs.any((r) {
      final t = korv(r) ?? '';
      return forms.any((f) => f.isNotEmpty && t.contains(f));
    });
    if (!hit) notInText.add('${e.key} → $title');
    if ((e.value['summary_ko'] as String? ?? '').trim().isEmpty) {
      problems.add('${e.key}: empty summary');
    }
  }

  String? ko(String key) => tr[key]?['title_ko'] as String?;
  final entries = <Map<String, dynamic>>[];
  for (final e in tr.entries) {
    final c = cand[e.key]!;
    final fam = c['family'] as Map<String, dynamic>?;
    List<String> link(String k) => [
          for (final x in ((fam?[k] as List?) ?? const []).cast<String>())
            if (ko(x) != null) ko(x)!,
        ];
    entries.add({
      'key': e.key,
      'category': c['category'],
      'term': c['name'],
      'title': (e.value['title_ko'] as String).trim(),
      'aliases': [
        c['name'],
        ...((e.value['aliases_ko'] as List?) ?? const []).cast<String>().map((s) => s.trim()).where((s) => s.isNotEmpty),
      ],
      'summary': (e.value['summary_ko'] as String).trim(),
      'refCount': c['refCount'],
      'refs': (c['refs'] as List).take(5).toList(),
      if (fam != null) 'family': {
        for (final k in ['parents', 'siblings', 'partners', 'children'])
          if (link(k).isNotEmpty) k: link(k),
      },
      if (c['coords'] != null) 'coords': c['coords'],
    });
  }
  entries.sort((x, y) => (y['refCount'] as int).compareTo(x['refCount'] as int));

  // 같은 한글 이름이 여럿이면 짧은 설명으로 구별되도록 알려 줌
  final counts = <String, int>{};
  for (final e in entries) {
    counts[e['title'] as String] = (counts[e['title'] as String] ?? 0) + 1;
  }
  final dups = counts.entries.where((e) => e.value > 1).map((e) => '${e.key}×${e.value}').toList();

  stdout.writeln('entries ${entries.length} '
      '(person ${entries.where((e) => e['category'] == 'person').length}, '
      'place ${entries.where((e) => e['category'] == 'place').length})');
  stdout.writeln('PROBLEMS ${problems.length}: ${problems.take(20).join(' | ')}');
  stdout.writeln('NOT IN KORV TEXT ${notInText.length}: ${notInText.join(' | ')}');
  stdout.writeln('SAME KOREAN TITLE: ${dups.join(', ')}');

  if (write && problems.isEmpty) {
    final doc = {
      'source': 'STEPBible.org TIPNR (Tyndale House Cambridge), CC BY 4.0',
      'license': 'CC BY 4.0. Korean names follow the 개역한글 text; '
          'Korean descriptions are abridged translations by the Treasure app.',
      'entries': entries,
    };
    File(a[2]).writeAsStringSync(jsonEncode(doc));
    stdout.writeln('WROTE ${a[2]} ${File(a[2]).lengthSync()} bytes');
  }
}

void main(List<String> args) {
  switch (args.first) {
    case 'prep':
      prep(args.sublist(1));
    case 'merge':
      merge(args.sublist(1));
  }
}
