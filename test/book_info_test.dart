// 66권 머리말 데이터 검사: 모든 권에 소개·그리스도와 이 책·내용 구분이 있고,
// 내용 구분이 1장부터 끝 장까지 빈틈·겹침 없이 이어지는지.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:bible_app/services/book_info_service.dart';

void main() {
  final raw = jsonDecode(File('assets/data/book_info.json').readAsStringSync())
      as Map<String, dynamic>;
  final books = {
    for (final e in raw.entries)
      e.key: BookInfo.fromJson(e.key, e.value as Map<String, dynamic>),
  };

  test('66권 모두 머리말이 있다', () {
    expect(books.length, 66);
    for (final b in books.values) {
      expect(b.intro, isNotEmpty, reason: b.key);
      expect(b.christ, isNotEmpty, reason: b.key);
      expect(b.outline, isNotEmpty, reason: b.key);
    }
  });

  test('내용 구분은 1장부터 끝 장까지 이어진다', () {
    for (final b in books.values) {
      var next = 1;
      for (final s in b.outline) {
        expect(s.from, next, reason: '${b.key} ${s.title}');
        expect(s.to >= s.from, isTrue, reason: '${b.key} ${s.title}');
        next = s.to + 1;
      }
      expect(next - 1, b.chapters, reason: b.key);
    }
  });

  test('장이 들어 있는 구분을 찾는다', () {
    final gen = books['genesis']!;
    expect(gen.sectionOf(1)!.from, 1);
    expect(gen.sectionOf(50)!.to, 50);
    expect(gen.outline.first.range, contains('장'));
    final jude = books['jude']!;
    expect(jude.outline.single.range, '1장');
  });
}
