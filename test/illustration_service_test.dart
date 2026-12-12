import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:bible_app/services/illustration_service.dart';

void main() {
  test('Doré pictures load and attach to chapters', () async {
    final s = IllustrationService()..parse(File('assets/data/illustrations.json').readAsStringSync());
    final all = await s.all();
    expect(all.length, 219);
    final gen8 = await s.forChapter('genesis', 8);
    expect(gen8.map((e) => e.title), ['홍수', '방주에서 내보낸 비둘기']);
    expect(gen8.first.ref, '8:3–4');
    expect(gen8.first.covers(4), isTrue);
    expect(all.every((i) => i.image.startsWith('https://upload.wikimedia.org/')), isTrue);
    expect(await s.forChapter('psalms', 23), isEmpty);
  });
}
