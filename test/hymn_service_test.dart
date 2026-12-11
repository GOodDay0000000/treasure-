import 'package:flutter_test/flutter_test.dart';
import 'package:bible_app/services/hymn_service.dart';

void main() {
  const raw = '''[
    {"n": 570, "ko": "주는 나를 기르시는 목자", "refs": [{"book": "psalms", "ch": 23, "v1": 1, "v2": 6}]},
    {"n": 338, "ko": "내 주를 가까이 하게 함은", "en": "Nearer, My God, to Thee",
     "refs": [{"book": "genesis", "ch": 28, "v1": 10, "v2": 22}]},
    {"n": 8, "ko": "거룩 거룩 거룩 전능하신 주님",
     "refs": [{"book": "isaiah", "ch": 6, "v1": 3}, {"book": "revelation", "ch": 4, "v1": 8}]}
  ]''';

  test('chapter index, verse marks and ranges', () async {
    final s = HymnService()..load(raw);
    final ps23 = await s.forChapter('psalms', 23);
    expect(ps23.single.hymn.number, 570);
    expect(ps23.single.ref.covers(4), isTrue);
    expect(HymnService.markVerses(ps23), {1});

    final isa6 = await s.forChapter('isaiah', 6);
    expect(isa6.single.ref.v2, 3); // v2 없으면 v1과 같음
    expect(await s.forChapter('genesis', 1), isEmpty);
    expect(await s.chaptersOf('genesis'), [28]);
  });

  test('listen link searches the hymn on YouTube', () {
    final s = HymnService()..load(raw);
    return s.all().then((all) {
      final u = all.firstWhere((h) => h.number == 338).listenUri;
      expect(u.host, 'www.youtube.com');
      expect(u.queryParameters['search_query'], '새찬송가 338장 내 주를 가까이 하게 함은');
    });
  });

  test('in-app video ids by hymn number, empty ones skipped', () async {
    final s = HymnService()..loadVideos('{"570": "abcdefghijk", "338": ""}');
    expect(await s.videoFor(570), 'abcdefghijk');
    expect(await s.videoFor(338), isNull);
    expect(await s.videoFor(8), isNull);
  });
}
