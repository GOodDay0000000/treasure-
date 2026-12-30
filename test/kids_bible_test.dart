import 'dart:convert';
import 'dart:io';

import 'package:bible_app/services/reading_plan_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final data = jsonDecode(File('assets/data/kids_bible.json').readAsStringSync());
  final stories = (data['stories'] as List).cast<Map<String, dynamic>>();

  // 처음 48편의 id — 'kids_read'(다 읽은 이야기)가 id로 저장되므로 바뀌면 안 된다
  const first48 = [
    'creation', 'garden', 'noah', 'babel', 'abraham', 'isaac', 'jacob_dream', 'joseph_coat',
    'joseph_forgives', 'baby_moses', 'burning_bush', 'plagues_passover', 'red_sea', 'manna',
    'ten_commandments', 'jericho', 'gideon', 'ruth', 'samuel', 'david_goliath', 'david_jonathan',
    'solomon', 'elijah', 'fiery_furnace', 'daniel_lions', 'jonah', 'jesus_born', 'wise_men',
    'boy_jesus', 'baptism', 'fishers', 'cana', 'four_friends', 'storm', 'five_loaves',
    'walk_on_water', 'good_samaritan', 'lost_sheep', 'prodigal_son', 'children_blessed',
    'zacchaeus', 'lazarus', 'palm_sunday', 'last_supper', 'cross', 'risen', 'pentecost', 'paul',
  ];
  // 2026-12-31 더한 16편: id → 바로 앞에 오는 이야기 (성경 차례)
  const added = {
    'cain_abel': 'garden', 'jacob_esau': 'isaac', 'david_anointed': 'samuel', 'naaman': 'elijah',
    'josiah': 'naaman', 'nehemiah': 'josiah', 'esther': 'nehemiah', 'job': 'esther',
    'temptation': 'baptism', 'jairus': 'storm', 'ten_lepers': 'prodigal_son',
    'bartimaeus': 'children_blessed', 'gethsemane': 'last_supper', 'emmaus': 'risen',
    'ethiopian': 'pentecost', 'philippi_jail': 'paul',
  };

  test('이야기 64편, 번호·id 겹침 없음, 처음 48편의 id와 차례 그대로', () {
    expect(stories.length, 64);
    final ids = [for (final s in stories) s['id'] as String];
    expect(ids.toSet().length, 64);
    expect([for (final s in stories) s['order']], List.generate(64, (i) => i + 1));
    expect(ids.where(first48.contains).toList(), first48);
    expect(ids.toSet(), {...first48, ...added.keys});
    for (final e in added.entries) {
      expect(ids[ids.indexOf(e.key) - 1], e.value, reason: '${e.key} 자리');
    }
    for (final s in stories) {
      expect(s.keys.toSet(), {
        'id', 'order', 'testament', 'title', 'emoji', 'ref', 'story', 'memory', 'think',
        'prayer', 'verses'
      }, reason: s['id']);
      // 구약·신약 표시가 책과 맞다
      final book = s['ref']['book'];
      expect(s['testament'], PlanBooks.nt.contains(book) ? 'nt' : 'ot', reason: s['id']);
      expect((PlanBooks.nt.contains(book) ? PlanBooks.nt : PlanBooks.ot).contains(book), isTrue,
          reason: s['id']);
    }
    // 구약 이야기가 모두 신약 이야기보다 앞
    final firstNt = stories.indexWhere((s) => s['testament'] == 'nt');
    expect(stories.skip(firstNt).every((s) => s['testament'] == 'nt'), isTrue);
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

  // 핵심 구절은 이야기 파일에 글이 아니라 자리(책·장·절)로 들어 있고, 화면이 개역한글에서 읽어 온다.
  // 그래서 (1) 검토용 원본 tools/kids_bible/key_verses.json과 자리가 같고
  // (2) 그 자리의 개역한글 본문이 화면이 읽는 방식 그대로 읽히는지 64편 모두 본다.
  String? korv(String book, int ch, int v) {
    final f = File('assets/bible/korv/$book/$ch.json');
    if (!f.existsSync()) return null;
    final list = (jsonDecode(f.readAsStringSync()) as List).map((e) => e.toString()).toList();
    return v >= 1 && v <= list.length ? list[v - 1].trim() : null;
  }

  test('핵심 구절: 원본 목록과 같고, 개역한글 본문이 그대로 읽힌다', () {
    final src = jsonDecode(File('tools/kids_bible/key_verses.json').readAsStringSync())
        as Map<String, dynamic>;
    expect(src.keys.where((k) => !k.startsWith('_')).toSet(),
        stories.map((s) => s['id']).toSet());
    for (final s in stories) {
      final keys = [
        for (final k in (s['verses'] as List)) '${k['book']} ${k['chapter']}:${k['verse']}'
      ];
      expect(keys, (src[s['id']] as List).cast<String>(), reason: s['id']);
      expect(keys.toSet().length, keys.length, reason: '${s['id']} 같은 절이 두 번');
      final m = s['memory'];
      expect(keys, isNot(contains('${m['book']} ${m['chapter']}:${m['verse']}')),
          reason: '${s['id']} 외울 말씀과 핵심 구절이 같음');
      for (final k in (s['verses'] as List)) {
        final text = korv(k['book'], k['chapter'], k['verse']);
        expect(text, isNotNull, reason: '${s['id']} $k');
        // 합쳐진 절(빈 글)·한 글자 표시는 말씀으로 보여 줄 수 없다
        expect(text!.length, greaterThan(5), reason: '${s['id']} $k');
        expect(text, isNot(contains('절과 같음')), reason: '${s['id']} $k');
      }
      expect(korv(m['book'], m['chapter'], m['verse'])!.length, greaterThan(5), reason: s['id']);
    }
  });

  // 읽을 범위(ref): 처음이 끝보다 앞이고, 그 사이의 장이 모두 개역한글에 있다.
  // 핵심 구절은 읽을 범위 안에 있다 — 범위 밖에서 온 것은 여기 적어 두고, 이야기 글이 출처를 밝힌다.
  test('읽을 범위가 개역한글에 있고, 핵심 구절은 그 범위 안에 있다', () {
    const outside = {
      'plagues_passover': ['exodus 12:51'],
      'last_supper': ['luke 22:19'],
      'job': ['job 42:5', 'job 42:10'],
    };
    for (final s in stories) {
      final r = s['ref'];
      final String book = r['book'];
      final int c1 = r['chapter'], v1 = r['verse'], c2 = r['chapterEnd'], v2 = r['verseEnd'];
      expect(c1 < c2 || (c1 == c2 && v1 <= v2), isTrue, reason: '${s['id']} 범위가 거꾸로');
      for (var c = c1; c <= c2; c++) {
        expect(File('assets/bible/korv/$book/$c.json').existsSync(), isTrue,
            reason: '${s['id']} $book $c');
      }
      // 범위 안에 글이 있는 절이 적어도 셋 (합쳐진 절만으로 된 범위가 아님)
      var filled = 0;
      for (var c = c1; c <= c2; c++) {
        final list = jsonDecode(File('assets/bible/korv/$book/$c.json').readAsStringSync()) as List;
        for (var v = 1; v <= list.length; v++) {
          final inside = (c > c1 || v >= v1) && (c < c2 || v <= v2);
          if (inside && list[v - 1].toString().trim().isNotEmpty) filled++;
        }
      }
      expect(filled, greaterThanOrEqualTo(3), reason: s['id']);
      final out = <String>[];
      for (final k in (s['verses'] as List)) {
        final int c = k['chapter'], v = k['verse'];
        final inside = k['book'] == book &&
            (c > c1 || (c == c1 && v >= v1)) &&
            (c < c2 || (c == c2 && v <= v2));
        if (!inside) out.add('${k['book']} $c:$v');
      }
      expect(out, outside[s['id']] ?? <String>[], reason: '${s['id']} 범위 밖 핵심 구절');
    }
  });

  // 이야기 글이 "우리 성경에는 '○○'이라고 적혀 있어요" 하고 알리는 낱말은
  // 그 이야기의 읽을 범위·핵심 구절(개역한글)에 실제로 있어야 한다.
  test("'우리 성경에는 …' 안내의 낱말이 개역한글 본문에 있다", () {
    final found = <String, String>{};
    for (final s in stories) {
      final r = s['ref'];
      final buf = StringBuffer();
      for (var c = r['chapter'] as int; c <= (r['chapterEnd'] as int); c++) {
        buf.writeAll(jsonDecode(File('assets/bible/korv/${r['book']}/$c.json').readAsStringSync())
            as List);
      }
      for (final k in (s['verses'] as List)) {
        buf.write(korv(k['book'], k['chapter'], k['verse']));
      }
      final text = (s['story'] as List).join('\n');
      for (final m in RegExp("우리 성경에는 [‘']([^’']+)[’']").allMatches(text)) {
        expect(buf.toString(), contains(m.group(1)!), reason: '${s['id']} ${m.group(1)}');
        found[s['id']] = m.group(1)!;
      }
    }
    expect(found, {
      'baptism': '침례',
      'naaman': '문둥병',
      'job': '사단',
      'temptation': '사단',
      'ten_lepers': '문둥병',
    });
    // 개역한글 그대로 옮긴 말
    expect(korv('acts', 16, 31), contains('주 예수를 믿으라'));
    expect((stories.firstWhere((s) => s['id'] == 'philippi_jail')['story'] as List).last,
        contains("'주 예수를 믿으라.'"));
    expect(korv('mark', 5, 41), contains('달리다굼'));
  });

  test('이야기 글: 빈 문단·겹친 빈칸 없음, 묻는 말은 물음표로 끝남', () {
    for (final s in stories) {
      for (final p in [...(s['story'] as List), ...(s['think'] as List), s['prayer'], s['title']]) {
        final t = p as String;
        expect(t.trim(), t, reason: s['id']);
        expect(t, isNotEmpty, reason: s['id']);
        expect(t.contains('  '), isFalse, reason: '${s['id']} $t');
      }
      for (final q in (s['think'] as List)) {
        expect(q, endsWith('?'), reason: '${s['id']} $q');
      }
    }
  });

  // 2026-12-31 본문 대조 검토에서 고친 것이 되돌아가지 않게
  test('본문 대조에서 고친 것', () {
    String all(String id) =>
        (stories.firstWhere((s) => s['id'] == id)['story'] as List).join('\n');
    int at(String id, String word) {
      final i = all(id).indexOf(word);
      expect(i, greaterThanOrEqualTo(0), reason: '$id 에 "$word" 없음');
      return i;
    }

    // 십계명: 우상·간음 계명이 빠져 있었다 (출 20:4, 14)
    expect(all('ten_commandments'), contains('우상'));
    expect(all('ten_commandments'), contains('남편과 아내'));
    // 아브람은 아직 아브라함·사라가 아니다 (창 12–15장), 믿음을 의로 여기심 (창 15:6)
    expect(all('abraham'), isNot(contains('사라')));
    expect(all('abraham'), contains('의롭다고'));
    // 모세: 지팡이 표적(출 4:1–9)이 '말을 못해요'(4:10)보다 먼저
    expect(at('burning_bush', '지팡이'), lessThan(at('burning_bush', '말을 잘 못해요')));
    // 홍해: 구름 기둥이 옮겨 선 것(출 14:19–20)이 바다가 갈라진 것(14:21)보다 먼저
    expect(at('red_sea', '구름 기둥이 뒤로'), lessThan(at('red_sea', '갈라져서')));
    // 에덴: 가죽옷(창 3:21)이 동산에서 나간 것(3:23)보다 먼저
    expect(at('garden', '가죽옷'), lessThan(at('garden', '나가야 했어요')));
    // 십자가: 시몬(눅 23:26)이 우는 여인들(23:27)보다 먼저, 우리 죄를 대신 지심
    expect(at('cross', '시몬'), lessThan(at('cross', '여인들')));
    expect(all('cross'), contains('우리 죄를 대신'));
    // 본문에 없던 말: 요나의 기도(욘 2장), 제자들의 말(막 10:13), 예수님이 하셨다는 말
    expect(all('jonah'), isNot(contains('잘못했어요. 저를 구해 주세요')));
    expect(all('children_blessed'), isNot(contains('바쁘세요')));
    expect(all('children_blessed'), isNot(contains('내게 오렴')));
    // 베드로의 고백은 '죄인' (눅 5:8), 요한의 말은 '신을 들기도' (마 3:11)
    expect(all('fishers'), contains('죄인'));
    expect(all('baptism'), isNot(contains('신발 끈')));
    // 부활 이야기(눅 24장)에 섞인 요 20장 장면은 출처를 밝힌다
    expect(all('risen'), contains('요한복음'));
    // 세례·침례: 교회마다 부르는 말이 다르다는 것을 한 번 알린다 (CONTENT_POLICY B)
    expect(all('baptism'), contains('침례'));
    // 성경은 완성된 말씀 — 오늘도 따로 음성을 듣는다고 가르치지 않는다
    expect(all('samuel'), contains('성경 말씀으로'));
    // 지어낸 말·감정이 돌아오지 않게
    expect(all('babel'), isNot(contains('뭐라고')));
    expect(all('red_sea'), isNot(contains('어떻게 해요')));
    expect(all('wise_men'), isNot(contains('그날 밤')));
    expect(all('good_samaritan'), contains('영원한 생명'));
    expect(all('five_loaves'), isNot(contains('내놓은 아이의 마음')));
  });

  // 2026-12-31 두 번째 대조(검토자 지적)에서 고친 것
  test('두 번째 본문 대조에서 고친 것', () {
    Map<String, dynamic> story(String id) => stories.firstWhere((s) => s['id'] == id);
    String all(String id) => (story(id)['story'] as List).join('\n');
    String whole(String id) =>
        [...(story(id)['story'] as List), ...(story(id)['think'] as List), story(id)['prayer']]
            .join('\n');

    // 니느웨 백성은 '하나님을 믿고' (욘 3:5) — '깜짝 놀랐다'는 본문에 없다
    expect(all('jonah'), contains('하나님을 믿었어요'));
    expect(all('jonah'), isNot(contains('깜짝 놀랐')));
    // 오병이어(요 6:1–14)에 '나누라'는 교훈은 없다
    expect(whole('five_loaves'), isNot(contains('나누고 싶은')));
    expect(whole('five_loaves'), isNot(contains('기쁘게 나눌')));
    // 죄의 결과인 죽음 (창 2:17, 3:19), '밟아'는 창 3:15의 말이 아니다
    expect(all('garden'), contains('흙으로 돌아가'));
    expect(all('garden'), isNot(contains('밟아')));
    expect(korv('genesis', 3, 15), contains('상하게'));
    // 백성이 여호와를 '경외하며 … 믿었더라' (출 14:31) — '섬기고'는 없다
    expect(all('red_sea'), isNot(contains('섬기고')));
    // '반은 이에게 주고 반은 저에게 주라' (왕상 3:25)
    expect(all('solomon'), contains('반씩'));
    expect(all('solomon'), isNot(contains('한 명씩')));
    // 메추라기는 진을 덮고, 진 둘레에 있던 것은 이슬 (출 16:13)
    expect(all('manna'), isNot(contains('진 둘레')));
    // 야곱은 '두려워하여' 말했다 (창 28:17)
    expect(all('jacob_dream'), contains('두려워하며'));
    expect(all('jacob_dream'), isNot(contains('느꼈어요')));
    // 본문에 없는 작은 덧붙임
    expect(all('baptism'), isNot(contains('깜짝 놀라')));
    expect(all('baby_moses'), isNot(contains('달려와서')));
    expect(all('lazarus'), isNot(contains('달려 나와')));
    expect(all('storm'), isNot(contains('흔들어')));
    expect(all('storm'), contains('잠잠해라! 고요해라!'));
    // '믿으면 꼭 지켜 주신다'는 보장처럼 읽히는 맺음말 (단 3:18과 어긋남)
    expect(all('jericho'), isNot(contains('길을 열어 주세요')));
    expect(all('daniel_lions'), isNot(contains('믿는 사람을 지켜 주세요')));
    expect(all('red_sea'), isNot(contains('꼭 지켜 주세요')));
    // 한 편 안에서 예수님 말투가 섞이지 않게 (같은 사람에게 높임말과 반말)
    expect(all('good_samaritan'), isNot(contains('그대로 하세요')));
    expect(all('four_friends'), isNot(contains('가세요')));
    expect(all('walk_on_water'), isNot(contains('안심하세요')));
    // 마 21:11 '선지자 예수', 인용 따옴표는 한 가지로
    expect(all('palm_sunday'), isNot(contains('예언자')));
    expect(all('palm_sunday'), isNot(contains('"')));
    // 행 2:38은 '세례', 2:41은 '침례' — 베드로의 말 안에는 괄호를 넣지 않는다
    expect(korv('acts', 2, 38), contains('세례를 받고'));
    expect(korv('acts', 2, 41), contains('침례를 받으매'));
    expect(all('pentecost'), contains('이름으로 세례를 받고'));
    expect(all('pentecost'), contains('사람들이 세례(침례)를 받았고'));
    // 어색한 말
    expect(all('babel'), contains('이 이야기는'));
    expect(all('baptism'), isNot(contains('사람이 사람이')));
    expect(all('daniel_lions'), isNot(contains('왕님')));
    expect(all('abraham'), isNot(contains('그곳에 하나님께')));
  });

  // 새 16편: 검토자가 본문과 다르다고 짚은 곳
  test('새 16편: 본문 대조', () {
    Map<String, dynamic> story(String id) => stories.firstWhere((s) => s['id'] == id);
    String all(String id) => (story(id)['story'] as List).join('\n');
    int at(String id, String word) {
      final i = all(id).indexOf(word);
      expect(i, greaterThanOrEqualTo(0), reason: '$id 에 "$word" 없음');
      return i;
    }

    // 세례·침례: 개역한글 본문은 '침례' (행 8:38, 16:33) — 기존 이야기처럼 함께 적는다
    expect(korv('acts', 8, 38), contains('침례'));
    expect(korv('acts', 16, 33), contains('침례'));
    for (final id in ['temptation', 'ethiopian', 'philippi_jail']) {
      expect('세례(침례)'.allMatches(all(id)).length, 1, reason: id);
    }
    // 본문 낱말 '문둥병'은 한 번만 알리고 이야기에서는 '피부병'
    for (final id in ['naaman', 'ten_lepers']) {
      expect('문둥병'.allMatches(all(id)).length, 1, reason: id);
      expect(all(id), contains('심한 피부병'));
    }
    // 율법책을 찾은 사람은 대제사장 힐기야 (왕하 22:8)
    expect(story('josiah')['title'], isNot(contains('요시야 왕이 찾은')));
    expect(all('josiah'), contains('힐기야'));
    // 사울은 아직 왕이다 (삼상 16:2, 17장)
    expect(all('david_anointed'), contains('아직 왕 자리에'));
    // 창 4:7의 조건('선을 행하면 … 행치 아니하면')을 빼지 않는다
    expect(all('cain_abel'), contains('바르게 하지 않으면'));
    // '여우가 올라가도'는 도비야의 말 (느 4:3), 4:14의 말이 4:17(한 손에 무기)보다 먼저,
    // '우리 하나님이 우리를 위하여 싸우시리라'(4:20)는 따로 한 말
    expect(all('nehemiah'), contains('곁에 있던 도비야가 말했어요'));
    expect(at('nehemiah', '주님을 기억하세요'), lessThan(at('nehemiah', '한 손에는 무기')));
    expect(at('nehemiah', '한 손에는 무기'), lessThan(at('nehemiah', '싸우실 거예요')));
    // '수산에 있는 유다인' (에 4:16)
    expect(all('esther'), contains('수산에 있는 유다 사람'));
    // 리브가가 꾸민 일 (창 27:8)
    expect(all('jacob_esau'), contains('리브가와 야곱이 이삭을 속인'));
    // 읽을 범위(욥 1–2장) 밖의 장면은 어느 장인지 밝힌다
    expect(all('job'), contains('욥기 38장'));
    expect(all('job'), contains('42장'));
    // 마귀를 여러 이름으로 부르지 않는다, 기존 이야기처럼 '빵'
    expect(all('temptation'), isNot(contains('시험하는 자')));
    expect(all('emmaus'), isNot(contains('떡을')));
    // 어려운 옛말
    for (final w in ['차꼬', '금홀', '병거', '의원', '대적', '파수꾼', '거룩한 성', '세베대']) {
      for (final id in added.keys) {
        expect(all(id), isNot(contains(w)), reason: '$id $w');
      }
    }
    // 새 이야기의 길이는 기존과 비슷하게 (문단 8~9개)
    for (final id in added.keys) {
      expect((story(id)['story'] as List).length, inInclusiveRange(8, 9), reason: id);
    }
  });
}
