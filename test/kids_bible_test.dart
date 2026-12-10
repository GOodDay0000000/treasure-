import 'dart:convert';
import 'dart:io';

import 'package:bible_app/services/reading_plan_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final data = jsonDecode(File('assets/data/kids_bible.json').readAsStringSync());
  final stories = (data['stories'] as List).cast<Map<String, dynamic>>();

  test('이야기 48편, 번호·id 겹침 없음', () {
    expect(stories.length, 48);
    expect(stories.map((s) => s['id']).toSet().length, 48);
    expect([for (final s in stories) s['order']], List.generate(48, (i) => i + 1));
  });

  test('본문 위치와 외울 말씀이 실제 개역한글 본문에 있다', () {
    for (final s in stories) {
      final r = s['ref'], m = s['memory'];
      for (final (book, ch, v) in [
        (r['book'], r['chapter'], r['verse']),
        (r['book'], r['chapterEnd'], r['verseEnd']),
        (m['book'], m['chapter'], m['verse']),
        for (final k in (s['verses'] as List)) (k['book'], k['chapter'], k['verse']),
      ]) {
        expect(PlanBooks.chapters.containsKey(book), isTrue, reason: '${s['id']} $book');
        final f = File('assets/bible/korv/$book/$ch.json');
        expect(f.existsSync(), isTrue, reason: '${s['id']} $book $ch');
        final verses = jsonDecode(f.readAsStringSync()) as List;
        expect(v, inInclusiveRange(1, verses.length), reason: '${s['id']} $book $ch:$v');
        expect(verses[v - 1].toString().trim(), isNotEmpty, reason: '${s['id']} $book $ch:$v');
      }
      expect((s['story'] as List).length, greaterThanOrEqualTo(6), reason: s['id']);
      expect((s['think'] as List).length, 2, reason: s['id']);
      expect((s['verses'] as List).length, inInclusiveRange(2, 3), reason: s['id']);
      expect(s['prayer'], endsWith('아멘.'), reason: s['id']);
    }
  });
}
