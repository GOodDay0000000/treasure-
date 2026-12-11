import 'package:flutter_test/flutter_test.dart';
import 'package:bible_app/services/ccm_service.dart';

void main() {
  const raw = '''{"updated":"2026-12-11T00:00Z","items":[
    {"id":"aaaaaaaaaaa","title":"새 힘 얻으리","team":"어노인팅","published":"2026-12-04","refs":[{"book":"isaiah","ch":40,"v1":31}]},
    {"id":"bbbbbbbbbbb","title":"시편 139편","team":"어노인팅","published":"2026-11-30","refs":[{"book":"psalms","ch":139}]},
    {"id":"ccccccccccc","title":"그 이름","team":"마커스워십","published":"2026-10-01","refs":[]}
  ],"rejected":["zzz"]}''';

  test('songs linked to a chapter and latest list', () async {
    final s = CcmService()..parse(raw);
    final isa = await s.forChapter('isaiah', 40);
    expect(isa.single.title, '새 힘 얻으리');
    expect(isa.single.refs.single.label, '40:31');
    expect((await s.forChapter('psalms', 139)).single.refs.single.label, '139장');
    expect(await s.forChapter('genesis', 1), isEmpty);
    expect((await s.latest(2)).map((e) => e.id), ['aaaaaaaaaaa', 'bbbbbbbbbbb']);
  });

  test('relative dates', () {
    final s = CcmService()..parse(raw);
    return s.songs().then((all) {
      final now = DateTime(2026, 12, 11);
      expect(all[0].agoFrom(now), '1주 전');
      expect(all[2].agoFrom(now), '2026.10.01');
      expect(all[0].agoFrom(DateTime(2026, 12, 4)), '오늘');
    });
  });
}
