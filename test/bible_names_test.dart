import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// 사전 탭 인물·지명(STEPBible TIPNR) 데이터가 앱에서 쓰는 모양 그대로인지
void main() {
  final doc = jsonDecode(File('assets/data/bible_names_ko.json').readAsStringSync())
      as Map<String, dynamic>;
  final entries = (doc['entries'] as List).cast<Map<String, dynamic>>();

  test('출처와 라이선스가 적혀 있다', () {
    expect(doc['source'], contains('TIPNR'));
    expect(doc['license'], contains('CC BY'));
  });

  test('모든 항목에 한글 이름·설명·구절이 있다', () {
    expect(entries.length, greaterThan(200));
    for (final e in entries) {
      expect(e['title'], isNotEmpty, reason: e['key']);
      expect(e['summary'], isNotEmpty, reason: e['key']);
      expect(['person', 'place'], contains(e['category']));
      expect(e['refs'], isNotEmpty, reason: e['key']);
    }
  });

  test('구절은 실제 있는 개역한글 장·절을 가리킨다', () {
    for (final e in entries) {
      for (final r in (e['refs'] as List).cast<String>()) {
        final p = r.split(':');
        final f = File('assets/bible/korv/${p[0]}/${p[1]}.json');
        expect(f.existsSync(), isTrue, reason: r);
        final verses = jsonDecode(f.readAsStringSync()) as List;
        expect(int.parse(p[2]), inInclusiveRange(1, verses.length), reason: r);
      }
    }
  });

  test('이스턴 사전과 겹치는 대표 인물은 넣지 않았다', () {
    final easton = jsonDecode(File('assets/data/bible_dictionary_ko.json').readAsStringSync())
        as Map<String, dynamic>;
    final eastonTitles = {for (final e in easton['entries'] as List) e['title']};
    expect(eastonTitles, contains('모세'));
    expect(entries.where((e) => e['title'] == '모세'), isEmpty);
  });
}
