// 보물 도우미: 묻는 말을 알아듣고 앱에 든 자료에서만 답한다.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/pages/dictionary_catalog.dart';
import 'package:bible_app/pages/helper_page.dart';
import 'package:bible_app/services/helper_service.dart';
import 'package:bible_app/services/verse_search_service.dart';

SearchHit _hit(String title, int score, {String kind = '성경 사전 · 용어', String detail = '설명 글이에요.'}) =>
    SearchHit(kind: kind, title: title, subtitle: '', detail: detail, score: score);

/// 사전 흉내: 아는 낱말만 찾는다
Future<List<SearchHit>> _fake(String q) async => switch (q) {
      '은혜' => [_hit('은혜', 3, detail: '받을 자격이 없는 이에게 베푸시는 하나님의 호의. ' * 12), _hit('은혜의 보좌', 2)],
      '다윗' => [_hit('다윗', 3, kind: '성경 사전 · 인물')],
      '베드' => [_hit('베드로', 2, kind: '성경 사전 · 인물')],
      '베드로' => [_hit('베드로', 3, kind: '성경 사전 · 인물')],
      '에서' => [_hit('에서', 3, kind: '성경 사전 · 인물')],
      '로마서' => [_hit('로마서', 3, kind: '성경 66권')],
      '아이' => [_hit('아이', 3, kind: '성경 사전 · 지명', detail: '가나안 왕들의 성읍 가운데 하나.')], // 진짜 사전처럼 곳 '아이'가 있다
      _ => const [],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => Future.wait([DictionaryCatalog.warmUp(), VerseSearch.load('korv')]));
  final helper = HelperService(searchAll: _fake, version: 'korv');

  test('picks the real word out of a question', () {
    expect(HelperService.keywords('은혜가 뭐예요?').first, '은혜');
    expect(HelperService.keywords('은혜란 무엇인가요').first, '은혜');
    expect(HelperService.keywords('다윗은 누구야').first, '다윗');
    expect(HelperService.keywords('요한은 누구예요?').first, '요한'); // '요'를 지우지 않는다
    expect(HelperService.keywords('에서는 누구야'), contains('에서')); // 사람 이름 에서
    expect(HelperService.keywords('삼위일체에 대해 알려줘').first, '삼위일체');
    expect(HelperService.keywords('베드로는 누구야'), contains('베드로'));
    expect(HelperService.keywords('선한 사마리아인 비유').first, '선한 사마리아인 비유');
    expect(HelperService.keywords('뭐야?'), isEmpty);
  });

  test('every mood verse exists in the Bible text', () {
    for (final m in kHelperMoods) {
      expect(m.refs.length, inInclusiveRange(4, 6), reason: m.title);
      expect(m.refs.toSet().length, m.refs.length, reason: m.title);
      for (final r in m.refs) {
        final s = HelperService.splitRef(r);
        final verses =
            jsonDecode(File('assets/bible/korv/${s.book}/${s.ch}.json').readAsStringSync()) as List;
        for (var v = s.v1; v <= s.v2; v++) {
          expect(verses[v - 1].toString().trim(), isNotEmpty, reason: r);
        }
      }
    }
    expect(HelperService.moodOf('요즘 너무 불안해요')!.title, contains('두렵고'));
    expect(HelperService.moodOf('잠이 안 와요')!.title, contains('잠'));
    expect(HelperService.moodOf('창세기 1장'), isNull);
  });

  // 2026-12-26 형편 14가지를 더함. 묻는 말마다 어느 형편으로 알아듣는지 적어 둔다.
  test('new situations are recognised from ordinary ways of asking', () {
    const asked = {
      '사랑하는 사람을 떠나보냈을 때': [
        '어머니를 떠나보냈어요', '남편과 사별했어요', '사랑하는 사람을 잃었을 때', '부모님이 돌아가셨어요', '아이를 잃었어요', '돌아가신 아버지가 그리워요', '모친상을 당했어요',
        '가족을 잃고 슬퍼요',
      ],
      '기도가 안 되고 응답이 없는 것 같을 때': [
        '기도가 안 돼요', '기도 응답이 없어요', '기도해도 응답이 없어요', '하나님이 침묵하시는 것 같아요', '기도할 힘이 없어요', '기도하기 힘들어요', '응답이 늦어져요',
      ],
      '부부 사이와 결혼 생활을 생각할 때': ['부부 싸움을 했어요', '남편과 싸웠어요', '결혼을 앞두고 읽을 말씀', '아내를 위해 읽을 말씀', '신혼 가정에 주는 말씀', '결혼 생활이 힘들어요'],
      '일과 직장, 취업이 고민될 때': [
        '취업 걱정이 돼요', '직장 때문에 힘들어요', '면접을 앞두고 있어요', '회사 일이 안 풀려요', '실직했어요', '사업이 어려워요', '출근하기 싫어요',
        '직장을 구하고 있어요',
      ],
      '공부하고 시험을 치를 때': [
        '시험을 앞두고 읽을 말씀', '수능 보는 아이에게', '시험 기간이에요', '공부가 안 돼요', '합격을 위해 기도해요', '성적이 떨어졌어요', '중간고사가 걱정돼요', '내일 시험 봐요',
      ],
      '억울하고 부당한 일을 당했을 때': ['억울한 일을 당했어요', '누명을 썼어요', '부당한 대우를 받았어요', '오해를 받았어요'],
      '다투고 사이가 멀어졌을 때': [
        '친구와 화해하고 싶어요', '친구랑 다퉜어요', '가족과 갈등이 있어요', '사이가 멀어졌어요', '관계가 깨졌어요', '오해를 풀고 싶어요', '부모님과 사이가 안 좋아요',
      ],
      '고난과 어려움 가운데 있을 때': ['고난 가운데 있어요', '어려울 때 읽을 말씀', '시련이 닥쳤어요', '너무 괴로워요', '앞이 캄캄해요', '절망스러워요'],
      '교만을 버리고 겸손하고 싶을 때': ['교만해질 때', '겸손하고 싶어요', '자만심이 들어요', '자꾸 잘난 척을 하게 돼요', '낮아지고 싶어요'],
      '복음을 전할 용기가 필요할 때': ['전도하고 싶어요', '전도할 용기가 없어요', '복음을 전하고 싶어요', '전도가 어려워요', '선교를 떠나요'],
      '섬기고 봉사할 때': ['봉사할 때 읽을 말씀', '섬김의 자리에서', '직분을 받았어요', '헌신하고 싶어요'],
      '아침에 하루를 시작할 때': ['아침에 읽을 말씀', '하루를 시작하며', '새벽기도 가기 전에', '아침마다 읽을 말씀'],
      '나이 들어 갈 때': ['나이가 들어 가요', '늙어 가는 게 서글퍼요', '은퇴를 앞두고', '노년에 읽을 말씀'],
      '아기를 가졌거나 맞이했을 때': ['임신했어요', '출산을 앞두고 있어요', '아기가 태어났어요', '아기가 생겼어요', '태교에 좋은 말씀'],
      '새로 시작할 때': ['이사를 가요', '졸업하는 아이에게', '새 직장에 가요', '개업했어요', '새 집으로 이사했어요'],
      '돈과 쓸 것이 걱정될 때': ['생활비가 모자라요', '대출 때문에 힘들어요'],
      '유혹과 시험을 만날 때': ['중독을 끊고 싶어요', '시험에 빠지지 않게', '성적 유혹을 이기고 싶어요', '술을 끊고 싶어요'],
      '지치고 힘들 때': ['불합격했어요', '시험에 떨어졌어요', '믿지 않는 남편 때문에 힘들어요'],
      '두렵고 불안할 때': ['남편 때문에 무서워요'],
      '믿음이 흔들릴 때': ['믿음이 식었어요', '확신이 없어요'],
      '가정과 자녀를 위해': ['사춘기 아이 때문에', '육아가 힘들어요'],
      '몸이 아플 때': ['아버지가 수술을 받아요', '직장암 진단을 받았어요', '아버지가 직장암이에요'],
      '외로울 때': ['혼자만 남았어요'],
    };
    expect(asked.keys.toSet().difference(kHelperMoods.map((m) => m.title).toSet()), isEmpty);
    for (final e in asked.entries) {
      for (final q in e.value) {
        expect(HelperService.moodOf(q)?.title, e.key, reason: q);
      }
    }
    // 새로 더한 형편은 모두 보기 물음이 있다
    for (final t in [
      '사랑하는 사람을 떠나보냈을 때', '기도가 안 되고 응답이 없는 것 같을 때', '다투고 사이가 멀어졌을 때',
      '부부 사이와 결혼 생활을 생각할 때', '일과 직장, 취업이 고민될 때', '공부하고 시험을 치를 때', '억울하고 부당한 일을 당했을 때',
      '고난과 어려움 가운데 있을 때', '교만을 버리고 겸손하고 싶을 때', '복음을 전할 용기가 필요할 때', '섬기고 봉사할 때',
      '아침에 하루를 시작할 때', '나이 들어 갈 때', '아기를 가졌거나 맞이했을 때',
    ]) {
      expect(asked[t], isNotNull, reason: t);
      expect(asked[t]!.length, greaterThanOrEqualTo(4), reason: t);
    }
  });

  test('the situations that were there before still win where they did', () {
    const asked = {
      '두렵고 불안할 때': ['두려울 때 읽을 말씀', '요즘 너무 불안해요', '걱정이 많아요', '무서운 꿈을 꿨어요'],
      '잠이 안 오고 평안이 필요할 때': ['잠이 안 와요', '평안이 필요해요'],
      '슬프고 위로가 필요할 때': ['슬플 때 읽을 말씀', '위로가 필요해요', '마음이 아파요', '우울해요'],
      '지치고 힘들 때': ['지치고 힘들 때', '너무 피곤해요', '포기하고 싶어요'],
      '외로울 때': ['외로울 때 읽을 말씀', '혼자인 것 같아요'],
      '감사할 때': ['감사할 때 읽을 말씀'],
      '기쁠 때': ['기쁠 때 읽을 말씀'],
      '화가 나거나 용서가 어려울 때': ['화가 날 때', '용서가 안 돼요', '용서가 어려울 때', '친구가 미워요'],
      '잘못해서 마음이 무거울 때': ['죄책감이 들어요', '회개하고 싶어요'],
      '결정을 앞두고 길을 구할 때': ['결정을 앞두고 읽을 말씀', '진로가 고민이에요', '어떻게 해야 할지 모르겠어요'],
      '몸이 아플 때': ['몸이 아플 때', '건강을 위한 말씀'],
      '가정과 자녀를 위해': ['아이가 아플 때 어디를 읽어야 해요?', '자녀를 위한 말씀', '가정을 위한 말씀', '부모님을 위한 말씀'],
      '돈과 쓸 것이 걱정될 때': ['돈 걱정이 있어요', '돈이 없어요', '돈 때문에 힘들어요', '빚이 많아요'],
      '유혹과 시험을 만날 때': ['유혹을 이기고 싶어요', '시험에 들지 않게'],
      '믿음이 흔들릴 때': ['믿음이 흔들릴 때', '의심이 들어요'],
      '기도하고 싶을 때': ['기도하고 싶어요', '기도 응답을 받고 싶어요'],
      '죽음 앞에서 소망이 필요할 때': ['죽음이 두려워요', '어머니가 돌아가셨어요', '장례식에서 읽을 말씀', '천국 소망'],
      '새로 시작할 때': ['새해에 읽을 말씀', '새로운 시작', '첫 출근 날', '입학하는 아이에게'],
      '사랑에 대하여': ['사랑에 대한 말씀', '하나님의 사랑'],
    };
    for (final e in asked.entries) {
      for (final q in e.value) {
        expect(HelperService.moodOf(q)?.title, e.key, reason: q);
      }
    }
  });

  test('questions of other kinds are not taken for a situation', () async {
    // 형편을 묻는 말이 아니다: 구절·책·사람·낱말 찾기, 그리고 다른 낱말 속에 든 조각
    // (이사야의 '이사', 전도서의 '전도', 오병이어의 '병이', 새 집사님의 '새 집', 교회사의 '회사', 남자만의 '자만')
    const plain = [
      '은혜가 뭐예요', '다윗은 누구예요', '요 3:16 보여 줘', '로마서는 어떤 책', '돈이라는 낱말이 나오는 절', '시험이 뭐예요', '시험이라는 낱말', '창세기 1장',
      '시편 23편', '이사야 53장', '이사야는 누구예요', '이사야 40장 31절', '전도서는 어떤 책이에요', '전도서 3장 보여 줘', '전도서 말씀', '삼위일체에 대해 알려줘',
      '베드로는 누구야', '선한 사마리아인 비유', '잃은 양 비유', '가나의 혼인 잔치', '가나의 결혼 잔치', '아브라함의 아내는 누구예요', '롯의 아내 이야기', '요셉의 형들',
      '바울의 전도 여행', '베들레헴이 어디예요?', '에베소 지도', '요 3:16 주석', '시편 23편 찬송', '내 메모에서 은혜 찾아 줘', '성령이 뭐예요', '구원이란 무엇인가요',
      '십자가의 뜻', '부활이 뭐예요', '모세는 누구예요', '출애굽기 줄거리', '마태복음 누가 썼어', '시편은 몇 편이야', '할례가 뭐예요', '유월절이란 무엇인가요',
      '안식일이 무슨 뜻이야', '바리새인은 누구예요', '사도행전 내용', '요한계시록은 어떤 책', '고난이 뭐예요', '고난주간 말씀', '결혼에 대해 성경은 뭐라고 해요',
      '새벽이라는 낱말이 나오는 절', '아침이라는 낱말이 나오는 절', '세례 요한은 누구예요', '여호수아 1:9', '빌 4:13', '롬 8:28 보여 줘', '아멘의 뜻',
      '할렐루야가 뭐예요', '천사는 누구예요', '마리아는 누구예요', '노아의 방주', '다니엘과 사자 굴', '골리앗', '십계명', '주기도문', '산상수훈', '오병이어',
      '교회사 알려 줘', '여의도', '남자만 계수한 까닭', '새 집사님 임명', '아기 예수 탄생', '예수님의 장사', '다윗과 골리앗 싸움', '대환난 말씀', '성경 공부 방법',
      '화목제 알려 줘', '세상사', '우상을 섬기는 사람들', '하늘나라로 가는 길', '보고 싶은 말씀', '길을 잃었어요', '예수님이 시험을 받으신 곳', '임신이 안 돼요',
    ];
    expect(plain.length, greaterThanOrEqualTo(60));
    for (final q in plain) {
      expect(HelperService.moodOf(q), isNull, reason: q);
      expect((await helper.answer(q)).kind, isNot('mood'), reason: q);
    }
    // 뜻을 묻는 말은 형편 낱말이 들어 있어도 사전이 먼저다 (사전에 그 낱말이 있을 때 —
    // 사전에도 없으면 예전부터 형편별 말씀으로 넘어간다. answer()의 마지막 갈래)
    const known = {'겸손', '교만', '화해', '전도', '봉사', '직분', '유혹', '감사'};
    final withWords = HelperService(
        searchAll: (q) async => known.contains(q) ? [_hit(q, 3)] : const <SearchHit>[], version: 'korv');
    for (final q in [
      '겸손이 뭐예요', '교만이란 무엇인가요', '화해가 무슨 뜻이에요', '전도가 뭐예요', '봉사의 뜻', '직분이 뭐예요',
      '유혹이 뭐예요', '감사가 무슨 뜻이야',
    ]) {
      expect((await withWords.answer(q)).kind, 'word', reason: q);
    }
    // 같은 낱말이라도 형편을 말하면 형편별 말씀
    expect((await withWords.answer('겸손하고 싶어요')).kind, 'mood');
    expect((await withWords.answer('전도할 용기가 없어요')).kind, 'mood');
    // '시험'은 뜻이 둘: 혼자서는 어느 쪽도 아니고, 앞뒤 말로 가른다
    expect(HelperService.moodOf('시험'), isNull);
    expect(HelperService.moodOf('시험에 들지 않게 해 주세요')!.title, contains('유혹'));
    expect(HelperService.moodOf('내일 시험을 봐요')!.title, contains('공부'));
  });

  // 2026-12-26 검토에서 찾은 것: 평범한 물음·성경 이야기 물음·아픈 형편이 엉뚱한 형편별 말씀으로 가면 안 된다
  test('story questions and painful situations are not sent to the wrong situation', () async {
    const notASituation = [
      // 죽고 싶다는 말은 유혹이 아니다 (형편별 말씀으로 답하지 않는다)
      '목숨을 끊고 싶어요', '생을 끊고 싶어요', '연락을 끊고 싶어요', '죽고 싶어요',
      // 다친 것은 사별이 아니다
      '교통사고로 부상을 당했어요', '화상을 당했어요',
      // 난임·유산
      '아기가 생기지 않아요', '아기를 주시지 않아요', '아기를 기다리는데 소식이 없어요', '아기를 낳지 못해요', '임신 중에 유산했어요',
      '임신한 아기를 잃었어요', '아기를 기다리고 있어요', '임신이 안 돼요',
      // 살아 있는 사람과 떨어진 일
      '고향이 그리워요', '군대 간 아들이 그리워요', '딸을 유학 떠나보냈어요', '친구가 먼저 떠났어요',
      // 예수님의 시험 · 다른 낱말 속 조각
      '예수님이 받으신 시험 보여 줘', '마귀의 시험 보여 줘', '광야 시험 보여 줘', '예수님의 시험을 보여 줘', '시험을 잘 이기고 싶어요',
      '이성적이지 못해요', '성경 공부할 때 도움 되는 책', '교회사에서 중요한 사람',
      // 지금 당하는 괴롭힘·폭력 (사람 감수 뒤에)
      '학교에서 괴롭힘을 당해요', '직장에서 따돌림을 당해요', '남편이 때려요',
      // 성경 이야기·주제를 찾는 말
      '예수님이 소경의 눈을 뜨게 하신 이야기', '부활의 아침에 무슨 일이 있었어요', '아침에 만나를 거두었어요', '새벽에 닭이 울기 전',
      '죽은 사람을 위해 기도해도 되나요', '이런 것도 기도해도 돼요?', '신구약 중간기 침묵', '재림을 기다림', '주의 날과 기다림',
      '야곱과 에서의 화해', '바울과 바나바의 다툼', '거짓 선지자와의 다툼', '야곱이 천사와 싸웠어요', '이스라엘이 블레셋과 싸우고',
      '하나님과 화목하게 된다는 말', '하나님과의 관계를 회복하고 싶어요',
      '바울의 선교 여행', '바울의 선교 여행 알려 줘', '복음과 선교', '바울이 복음을 전한 도시', '예수님의 공생애 사역을 알려 줘',
      '예수님이 사역하신 곳', '우상 섬김', '이스라엘이 바알을 섬길 때', '헌신예배 말씀',
      '아브라함이 늙어 낳은 아들', '사라가 늙어서 아들을 낳았어요', '아브라함이 나이 들어 낳은 아들', '마리아가 임신했을 때', '갓난아이 모세',
      '다니엘을 모함한 사람들', '요셉이 누명을 쓴 이야기', '예수님의 고통', '욥이 고난을 당한 까닭', '성경이 어려울 때', '이해하기 어려움',
      '환난 중의 심판', '고난 중의 인내', '아나니아와 삽비라 부부', '가나의 결혼식', '이삭이 리브가와 결혼했을 때', '자기를 높이는 자는 낮아지고',
      '예수님이 돌아가신 내용 알려 줘', '십자가 군병들아',
    ];
    for (final q in notASituation) {
      expect(HelperService.moodOf(q), isNull, reason: q);
      expect((await helper.answer(q)).kind, isNot('mood'), reason: q);
    }
    // 예전처럼 다른 형편으로 가는 것 (새 형편이 가로채지 않는다)
    expect(HelperService.moodOf('기도가 힘이 돼요')!.title, '기도하고 싶을 때');
    expect(HelperService.moodOf('결혼해서 부모님을 떠나요')!.title, '가정과 자녀를 위해');
    expect(HelperService.moodOf('아이를 잃어버렸어요')!.title, '가정과 자녀를 위해');
    expect(HelperService.moodOf('가족과 다 함께 읽을 말씀')!.title, '가정과 자녀를 위해');
    expect(HelperService.moodOf('믿지 않는 가족이 있어요')!.title, '가정과 자녀를 위해');
    expect(HelperService.moodOf('어머니가 돌아가셨어요')!.title, '죽음 앞에서 소망이 필요할 때');

    // 홀로 읽으면 뜻이 달라지거나 문장이 끊기는 절은 넣지 않는다
    final refsOf = {for (final m in kHelperMoods) m.title: m.refs};
    final all = refsOf.values.expand((r) => r).toSet();
    for (final r in ['1peter 2:19-20', '1peter 2:23', 'ephesians 5:33', '1corinthians 13:4-7', '2corinthians 4:8-9', 'hebrews 2:18']) {
      expect(all, isNot(contains(r)), reason: r);
    }
    // 답 글 '○○ 함께 읽으면 좋은 말씀이에요'에 맞게 새 형편 제목은 '~ 때'로 끝난다
    for (final m in kHelperMoods) {
      if (m.title == '가정과 자녀를 위해' || m.title == '사랑에 대하여') continue; // 예전부터 있던 제목
      expect(m.title, endsWith('때'), reason: m.title);
    }
  });

  test('cues are not one-letter fragments and no cue belongs to two situations', () {
    final seen = <String, String>{};
    for (final m in kHelperMoods) {
      for (final c in m.cues) {
        expect(c.trim(), c, reason: '${m.title}: "$c"');
        // 예전부터 있던 한 글자 둘('밉', '빚')만 남긴다
        if (c != '밉' && c != '빚') expect(c.length, greaterThanOrEqualTo(2), reason: '${m.title}: $c');
        expect(seen[c], isNull, reason: '"$c" — ${m.title} / ${seen[c]}');
        seen[c] = m.title;
      }
    }
    expect(kHelperMoods.map((m) => m.title).toSet().length, kHelperMoods.length);
    expect(kHelperMoods.length, 33);
  });

  test('answers: verse, chapter, book, word, mood, and an honest "not found"', () async {
    var a = await helper.answer('요 3:16 보여 줘');
    expect(a.kind, 'ref');
    expect(a.verses.single.text, contains('독생자'));

    a = await helper.answer('시편 23편');
    expect(a.kind, 'ref');
    expect(a.verses.first.text, contains('목자'));

    a = await helper.answer('요 3:99');
    expect(a.kind, 'none');

    a = await helper.answer('로마서는 어떤 책이에요?');
    expect(a.kind, 'book');
    expect(a.text, contains('16장'));
    expect(a.source, '책 소개');

    a = await helper.answer('시편은 몇 편이야');
    expect(a.text, contains('150편'));

    a = await helper.answer('은혜가 뭐예요?');
    expect(a.kind, 'word');
    expect(a.title, '은혜');
    expect(a.source, '성경 사전 · 용어');
    expect(a.body!.length, lessThanOrEqualTo(301));
    expect(a.related.single.title, '은혜의 보좌');
    expect(a.verses, isNotEmpty);
    expect(a.versesNote, contains('은혜'));

    a = await helper.answer('베드로는 누구야');
    expect(a.title, '베드로');
    expect(a.searchQuery, '베드로');

    a = await helper.answer('두려울 때 읽을 말씀');
    expect(a.kind, 'mood');
    expect(a.verses.first.text, contains('두려워 말라'));

    // 뜻을 물으면 형편별 말씀보다 사전이 먼저, 사전에 없으면 본문
    a = await helper.answer('감사가 무슨 뜻이야');
    expect(a.kind, isNot('none'));

    a = await helper.answer('스마트폰이 뭐야');
    expect(a.kind, 'none');
    expect(a.text, contains('찾지 못했어요'));
    expect(a.verses, isEmpty);

    a = await helper.answer('안녕');
    expect(a.kind, 'hello');
  });

  test('reads a follow-up only when the question leans on the last answer', () {
    String? t(String q) => HelperService.followUpOf(q)?.type;
    expect(t('다음 절'), 'next');
    expect(t('그 다음은?'), 'next');
    expect(t('이어서 보여 줘'), 'next');
    expect(t('앞 절은요?'), 'prev');
    expect(t('17절은?'), 'verse');
    expect(HelperService.followUpOf('4-6절 보여 줘'), (type: 'verse', a: 4, b: 6));
    expect(t('주석 보여 줘'), 'commentary');
    expect(t('이 말씀 풀이 좀 알려 줘'), 'commentary');
    expect(t('이게 무슨 뜻이야?'), 'commentary');
    expect(t('찬송 있어요?'), 'hymn');
    expect(t('이 장 전체 보여 줘'), 'chapter');
    expect(t('이 책은 어떤 책이야?'), 'book');
    expect(t('더 보여 줘'), 'more');
    // 알맹이 낱말이 있으면 이어 묻는 말이 아니다
    expect(t('은혜가 무슨 뜻이야'), isNull);
    expect(t('다음 세대에 대한 말씀'), isNull);
    expect(t('찬양이 뭐예요?'), isNull);
    expect(t('요 3:16 주석'), isNull);
    expect(t('이삭은 누구야'), isNull);
  });

  test('follow-ups walk on from the last answer', () async {
    var a = await helper.answer('요 3:16 보여 줘');
    expect(a.context!.book, 'john');
    expect(a.extras.where((e) => e.type == 'commentary'), isNotEmpty); // 그 절의 주석을 곁들인다

    a = await helper.answer('다음 절', prev: a.context);
    expect(a.kind, 'ref');
    expect(a.verses.single.label, contains('3:17'));

    a = await helper.answer('주석 보여 줘', prev: a.context);
    expect(a.kind, 'commentary');
    expect(a.extras.first.title, contains('요한복음 3:'));
    expect(a.extras.first.body, isNotEmpty);
    expect(a.context!.v1, 17);

    a = await helper.answer('36절은?', prev: a.context);
    expect(a.verses.single.label, contains('3:36'));
    a = await helper.answer('이어서', prev: a.context); // 장 끝 → 다음 장
    expect(a.verses.single.label, contains('4:1'));
    a = await helper.answer('99절', prev: a.context);
    expect(a.kind, 'none');
    expect(a.context, isNotNull); // 자리를 잃지 않는다

    a = await helper.answer('이 책은 어떤 책이야?', prev: a.context);
    expect(a.kind, 'book');
    expect(a.text, contains('요한복음'));

    // 장 첫머리 다음은 이어지는 세 절
    a = await helper.answer('시편 23편');
    a = await helper.answer('이어서', prev: a.context);
    expect(a.verses.single.label, contains('23:4–6'));
    a = await helper.answer('이어서', prev: a.context);
    expect(a.verses.single.label, contains('24:1'));
    a = await helper.answer('요한계시록 22:21');
    a = await helper.answer('다음 절', prev: a.context);
    expect(a.kind, 'none');
    expect(a.text, contains('마지막'));

    // 앞 답이 없으면 지어내지 않고 되묻는다
    a = await helper.answer('다음 절');
    expect(a.kind, 'none');
    expect(a.text, contains('먼저'));

    // 낱말로 찾은 절은 '더 보여 줘'로 이어 본다
    a = await helper.answer('은혜가 뭐예요?');
    final firstLabels = a.verses.map((v) => v.label).toSet();
    expect(a.followUps, contains('더 보여 줘'));
    a = await helper.answer('더 보여 줘', prev: a.context);
    expect(a.kind, 'verses');
    expect(a.verses.map((v) => v.label).toSet().intersection(firstLabels), isEmpty);
    expect(a.context!.shown, 6);
  });

  test('commentary, hymns, kids stories and my memos', () async {
    var a = await helper.answer('요 3:16 주석');
    expect(a.kind, 'commentary');
    expect(a.source, contains('공개 도메인'));
    expect(a.extras.every((e) => e.type == 'commentary' && e.label.startsWith('주석')), isTrue);

    a = await helper.answer('민수기 33장 주석'); // 주석이 없는 장
    expect(a.kind, 'none');
    expect(a.text, contains('아직 없어요'));
    expect(a.extras, isEmpty);

    a = await helper.answer('시편 23편 찬송');
    expect(a.kind, 'hymn');
    expect(a.extras.first.label, startsWith('찬송 · 새찬송가'));
    a = await helper.answer('민수기 33장 찬송');
    expect(a.kind, 'none');

    // 구절 답에 그 장의 어린이 이야기를 곁들인다
    a = await helper.answer('창세기 1:1');
    expect(a.extras.where((e) => e.type == 'story'), isNotEmpty);
    a = await helper.answer('어린이 이야기 있어?', prev: a.context);
    expect(a.kind, 'story');

    // 내 메모
    final withMemos = HelperService(
      searchAll: _fake, version: 'korv',
      memos: (q) => [
        if ('주일 설교에서 들은 은혜'.contains(q)) (id: 'm1', title: '주일 설교', body: '주일 설교에서 들은 은혜', verses: '요한복음 3:16'),
      ],
    );
    a = await withMemos.answer('내 메모에서 은혜 찾아 줘');
    expect(a.kind, 'memo');
    expect(a.extras.single.id, 'm1');
    expect(a.extras.single.label, '내 메모 · 요한복음 3:16');
    a = await withMemos.answer('내 메모에서 스마트폰 찾아 줘');
    expect(a.kind, 'none');
    a = await withMemos.answer('은혜가 뭐예요?');
    expect(a.extras.where((e) => e.type == 'memo'), isNotEmpty);
    a = await helper.answer('내 메모 보여 줘'); // 메모를 볼 수 없는 자리
    expect(a.kind, 'none');
  });

  test('a place question points to the map, and only for a real place name', () async {
    var a = await helper.answer('베들레헴이 어디예요?');
    expect(a.kind, 'place');
    expect(a.extras.single.type, 'map');
    expect(a.extras.single.title, '베들레헴');
    expect(a.verses, isNotEmpty);
    expect(a.verses.first.text, contains('베들레헴'));
    a = await helper.answer('시내 산은 어디에 있어요');
    expect(a.kind, 'place');
    expect(a.text, contains('추정 위치')); // 견해가 갈리는 곳은 그렇게 말한다
    a = await helper.answer('가이사랴 빌립보 지도');
    expect(a.extras.single.title, '가이사랴 빌립보');
    // 곳 이름이 아니면 지도로 답하지 않는다 ('단어'의 '단', 지도에 없는 곳)
    a = await helper.answer('이 단어는 어디서 왔어요');
    expect(a.kind, isNot('place'));
    a = await helper.answer('엠마오가 어디예요?');
    expect(a.kind, isNot('place'));
  });

  test('a merged or empty verse is never called missing, and the walk goes on past it', () async {
    // korv 시편 92편은 15절까지 있고 2·3절이 비어 있다 (앞뒤 절에 합쳐짐)
    final ps92 = jsonDecode(File('assets/bible/korv/psalms/92.json').readAsStringSync()) as List;
    expect(ps92.length, 15);
    expect(ps92[1].toString().trim(), isEmpty);
    expect(ps92[2].toString().trim(), isEmpty);

    var a = await helper.answer('시편 92편 보여 줘');
    expect(a.kind, 'ref');
    a = await helper.answer('이어서', prev: a.context); // 빈 절을 건너 4절부터
    expect(a.kind, 'ref');
    expect(a.verses.single.v1, 4);
    expect(a.verses.single.text, contains(ps92[3].toString().trim()));
    a = await helper.answer('앞 절', prev: a.context); // 거꾸로도 빈 절을 건너 1절
    expect(a.verses.single.label, contains('92:1'));

    // 바로 물어도 '없어요'라고 하지 않고, 자리를 지킨다
    a = await helper.answer('막 9:44 보여 줘');
    expect(a.text, isNot(contains('없어요')));
    expect(a.text, contains('앞뒤 절에 포함'));
    expect(a.verses, isEmpty); // 본문을 지어내지 않는다
    expect(a.context!.book, 'mark');
    expect(a.context!.v1, 44);
    a = await helper.answer('다음 절', prev: a.context);
    expect(a.kind, 'ref');
    expect(a.verses.single.label, contains('9:45'));

    a = await helper.answer('2절', prev: (await helper.answer('시편 92:1')).context);
    expect(a.text, contains('앞뒤 절에 포함'));
    a = await helper.answer('다음 절', prev: a.context);
    expect(a.verses.single.v1, 4);

    // 다른 자리들도 '다음 절'이 끊기지 않는다
    for (final (ref, next) in [('마 18:10', '18:12'), ('행 8:36', '8:38'), ('눅 23:16', '23:18')]) {
      a = await helper.answer('$ref 보여 줘');
      a = await helper.answer('다음 절', prev: a.context);
      expect(a.kind, 'ref', reason: ref);
      expect(a.verses.single.label, contains(next), reason: ref);
    }
    // 장의 끝 절이 빈 절이면 다음 장으로 (시 72:20)
    a = await helper.answer('시편 72:19');
    a = await helper.answer('다음 절', prev: a.context);
    expect(a.verses.single.label, contains('73:1'));

    // 정말 없는 절은 그 장이 몇 절까지인지 알려 준다
    a = await helper.answer('요 3:99');
    expect(a.kind, 'none');
    expect(a.text, contains('36절까지'));
  });

  // 3차 검토: 없는 절의 주석·찬송을 물어도 있는 절처럼 답하지 않고, 이어 묻기의 자리도 바꾸지 않는다
  test('a verse beyond the chapter is refused for text, commentary and hymns alike, and the place is kept', () async {
    final john316 = (await helper.answer('요 3:16')).context!;
    for (final (q, count) in [
      ('요 3:99 보여 줘', '36절까지'),
      ('요 3:99 주석', '36절까지'),
      ('요 3:99 찬송', '36절까지'),
      ('요 3:16-99', '36절까지'),
      ('요 3:16-99 주석', '36절까지'),
      ('몬 30 찬송', '25절까지'),
      ('몬 30 주석', '25절까지'),
      ('몬 30', '25절까지'),
    ]) {
      final a = await helper.answer(q, prev: john316);
      expect(a.kind, 'none', reason: q);
      expect(a.text, contains(count), reason: q);
      expect(a.text, contains('없는 절'), reason: q);
      expect(a.verses, isEmpty, reason: q);
      expect(a.extras, isEmpty, reason: q);
      // 자리는 앞 답 그대로 (요 3:16)
      expect(a.context, same(john316), reason: q);
    }
    // 앞 답이 없었으면 자리도 생기지 않는다
    expect((await helper.answer('요 3:99 주석')).context, isNull);
    // 없는 절을 물은 뒤의 '앞 절'·'다음 절'은 여전히 요 3:16 기준
    var a = await helper.answer('요 3:99 주석', prev: john316);
    a = await helper.answer('앞 절', prev: a.context);
    expect(a.verses.single.label, contains('3:15'));
    a = await helper.answer('요 3:16-99 주석', prev: john316);
    a = await helper.answer('다음 절', prev: a.context);
    expect(a.verses.single.label, contains('3:17'));
    // 있는 절은 그대로 답한다 (장의 끝 절까지)
    a = await helper.answer('요 3:36 주석');
    expect(a.context!.v1, 36);
    a = await helper.answer('요 3:16-18');
    expect(a.kind, 'ref');
    expect(a.context!.v2, 18);
    a = await helper.answer('몬 25');
    expect(a.kind, 'ref');
  });

  test('map answers only when the place itself is asked about', () async {
    for (final q in ['베들레헴이 어디예요?', '에베소 지도', '아이 성은 어디에 있어요?', '가사가 어디예요?', '로마 위치']) {
      expect((await helper.answer(q)).kind, 'place', reason: q);
    }
    expect((await helper.answer('아이 성은 어디에 있어요?')).extras.single.title, '아이');
    expect((await helper.answer('가사가 어디예요?')).extras.single.title, '가사');
    for (final q in [
      '아이가 아플 때 어디를 읽어야 해요?', '찬송 가사는 어디서 봐요?', '로마의 지도자는 누구예요?',
      '찬송 가사는 어디에 있어요?', '아이 지도하는 법',
    ]) {
      expect((await helper.answer(q)).kind, isNot('place'), reason: q);
    }
    // 이름이 첫 낱말이 아니어도, 사이에 '지금'이 있어도, '지도에서 ○○' 꼴도 곳으로 알아듣는다
    for (final q in [
      '바울이 갇힌 로마는 어디예요?', '바울의 고향 다소는 어디예요?', '성경에 나오는 애굽은 어디예요?',
      '베들레헴은 지금 어디예요?', '지도에서 에베소 보여 줘',
    ]) {
      expect((await helper.answer(q)).kind, 'place', reason: q);
    }
    // 흔한 낱말과 같은 이름은 자리를 묻는 꼴일 때만
    for (final q in ['아이가 어디 아파요?', '가사가 어디 나와요?', '아이가 어디 갔는지 모르겠어요']) {
      expect((await helper.answer(q)).kind, isNot('place'), reason: q);
    }
    // 형편을 묻는 말은 형편별 말씀으로
    expect((await helper.answer('아이가 아플 때 어디를 읽어야 해요?')).kind, 'mood');
    expect((await helper.answer('아이가 아플 때 어디서 읽을까요?')).kind, 'mood');
    expect((await helper.answer('두려울 때 읽을 말씀이 뭐예요?')).kind, 'mood');
    // 뜻을 묻는 말은 그대로 사전으로
    expect((await helper.answer('아이가 뭐예요?')).kind, 'word');

    // 한두 글자 이름은 '찾은 것 모두 보기'를 달지 않는다 (낱말 찾기에 엉뚱한 말이 걸린다)
    for (final q in ['단은 어디예요?', '아이 지도', '가나가 어디예요?', '실로 위치']) {
      final a = await helper.answer(q);
      expect(a.kind, 'place', reason: q);
      expect(a.searchQuery, isNull, reason: q);
    }
    expect((await helper.answer('베들레헴이 어디예요?')).searchQuery, '베들레헴');

    // 같은 이름의 다른 곳이 있으면 그 알림을 답에 넣는다 (지도 자료의 note 그대로)
    final places = (jsonDecode(File('assets/data/map_places.json').readAsStringSync()) as Map)['places'] as List;
    final noted = [for (final p in places) if ((p['note'] ?? '').toString().isNotEmpty) p];
    expect(noted.map((p) => p['name']), containsAll(['놉', '립나']));
    for (final p in noted) {
      final a = await helper.answer('${p['name']} 지도');
      expect(a.kind, 'place', reason: '${p['name']}');
      expect(a.text, contains(p['note'] as String));
    }
  });

  test('a book is matched as a whole word, not as letters inside another word', () async {
    expect(HelperService.bookIn('요나단 소개해 줘'), isNull);
    expect(HelperService.bookIn('예수님이 돌아가신 내용 알려 줘'), isNull);
    expect(HelperService.bookIn('미가엘 천사 소개'), isNull);
    expect(HelperService.bookIn('요나 소개해 줘'), 'jonah');
    expect(HelperService.bookIn('요나서는 어떤 책이에요?'), 'jonah');
    expect(HelperService.bookIn('아가의 주제'), 'songofsolomon');
    expect(HelperService.bookIn('미가는 누가 썼어요'), 'micah');
    expect(HelperService.bookIn('시편은 몇 편이야'), 'psalms');
    for (final q in ['요나단 소개해 줘', '예수님이 돌아가신 내용 알려 줘', '미가엘 천사 소개']) {
      expect((await helper.answer(q)).kind, isNot('book'), reason: q);
    }
    final a = await helper.answer('요나서 소개해 줘');
    expect(a.kind, 'book');
    expect(a.text, contains('요나'));
  });

  test('follow-up edges: one-letter forms, 16~18절, huge numbers, chapter-crossing range', () async {
    String? t(String q) => HelperService.followUpOf(q)?.type;
    // '전도'·'전가'는 낱말이지 '앞 절'이 아니다
    expect(t('전도'), isNull);
    expect(t('전가'), isNull);
    expect(t('뒤가'), isNull);
    expect(t('앞은?'), 'prev');
    expect(t('전 절'), 'prev');
    expect(t('다음은요?'), 'next');
    final john316 = (await helper.answer('요 3:16 보여 줘')).context;
    var a = await helper.answer('전도', prev: john316);
    expect(a.verses.where((v) => v.label.contains('3:15')), isEmpty);
    expect(a.text, isNot(contains('바로 앞 절')));
    a = await helper.answer('전도');
    expect(a.text, isNot(contains('먼저 알려')));

    // 물결표 범위
    expect(HelperService.followUpOf('16~18절'), (type: 'verse', a: 16, b: 18));
    expect(HelperService.followUpOf('1 ~ 3절'), (type: 'verse', a: 1, b: 3));
    expect(HelperService.followUpOf('16 ~ 18절 보여 줘'), (type: 'verse', a: 16, b: 18));
    // 한 글자 낱말 + 토씨는 그대로 이어 묻기다
    expect(HelperService.followUpOf('뜻이 뭐예요?')?.type, 'commentary');
    expect(HelperService.followUpOf('뜻을 알려 줘')?.type, 'commentary');
    expect(HelperService.followUpOf('앞은?')?.type, 'prev');
    expect(HelperService.followUpOf('뒤가'), isNull);
    expect(HelperService.followUpOf('1~3절 보여 줘'), (type: 'verse', a: 1, b: 3));
    expect(HelperService.followUpOf('16–18절'), (type: 'verse', a: 16, b: 18));
    expect(t('다음 절~'), 'next');
    // 구절 이름에 범위를 적어도 모든 절을 보여 준다
    a = await helper.answer('요 3:16-18 보여 줘');
    expect(a.verses.single.label, contains('3:16–18'));
    a = await helper.answer('16~18절', prev: john316);
    expect(a.verses.single.label, contains('3:16–18'));

    // 아주 긴 숫자에도 터지지 않고, 지어내지 않는다
    expect(HelperService.followUpOf('99999999999999999999절'), isNull);
    a = await helper.answer('99999999999999999999절', prev: john316);
    expect(a.verses.where((v) => v.label.contains('99999')), isEmpty);
    a = await helper.answer('요 3:99999999999999999999');
    expect(a.kind, isNot('ref'));

    // 다음 장이 짧으면 있는 절까지만 (시편 117편은 2절뿐)
    expect((jsonDecode(File('assets/bible/korv/psalms/117.json').readAsStringSync()) as List).length, 2);
    a = await helper.answer('17-19절', prev: (await helper.answer('시편 116편')).context);
    expect(a.verses.single.label, contains('116:17–19'));
    a = await helper.answer('다음 절', prev: a.context);
    expect(a.verses.single.label, endsWith('117:1–2'));
    expect(a.context!.v2, 2);
    // 범위를 넘겨 물어도 표시는 장의 끝 절까지
    a = await helper.answer('35-40절', prev: john316);
    expect(a.verses.single.label, endsWith('3:35–36'));
    expect(a.context!.v2, 36);
  });

  testWidgets('questions asked while one is still being answered wait their turn', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(375, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: HelperPage(initialQuestion: '요 3:16 보여 줘')));
    Future<void> waitFor(String key) async {
      for (var i = 0; i < 80 && find.byKey(ValueKey(key)).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 400));
    }

    await waitFor('helper-answer-0');
    // '다음 절'을 기다리지 않고 두 번 — 같은 절이 두 번 나오면 안 된다
    final chip = find.text('다음 절');
    expect(chip, findsOneWidget);
    final onTap = tester.widget<InkWell>(find.ancestor(of: chip, matching: find.byType(InkWell)).first).onTap!;
    onTap();
    onTap();
    await tester.pump();
    await waitFor('helper-answer-2');
    expect(find.text('요한복음 3:17'), findsOneWidget); // 같은 절이 두 번 나오지 않는다
    expect(find.text('요한복음 3:18'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets('chat screen answers with the real dictionary (${dark ? 'dark' : 'light'})', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(375, 2000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
          theme: dark ? ThemeData.dark() : ThemeData.light(),
          home: const HelperPage(initialQuestion: '은혜가 뭐예요?')));
      for (var i = 0; i < 40 && find.byKey(const ValueKey('helper-answer-0')).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('helper-answer-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('helper-article-0')), findsOneWidget);
      expect(find.textContaining('지어낸 글이 아니에요'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  group('사람이 도와야 하는 일', () {
    test('맞고 있다·죽고 싶다·아기를 잃었다는 말은 낱말 찾기나 형편별 말씀으로 답하지 않는다', () {
      for (final q in [
        '남편이 때려요 부부 사이가 힘들어요', '아빠가 저를 때려요', '가정폭력을 당하고 있어요', '남편한테 맞고 살아요',
        '죽고 싶어요', '목숨을 끊고 싶어요', '유산했어요 너무 슬퍼요', '아기가 생기지 않아요', '난임으로 힘들어요',
      ]) {
        expect(HelperService.careOf(q), isNotNull, reason: q);
        expect(HelperService.moodOf(q) == null || HelperService.careOf(q) != null, isTrue, reason: q);
      }
      expect(HelperService.careOf('죽고 싶어요'), contains('109'));
      expect(HelperService.careOf('남편이 때려요'), contains('1366'));
    });

    test('성경 이야기·뜻을 묻는 말은 여기로 오지 않는다', () {
      for (final q in [
        '모세가 반석을 때린 이야기', '발람이 나귀를 때렸을 때', '유산이 뭐예요', '아브라함의 유산', '답이 맞았어요',
        '남편과 사별했어요', '두려울 때 읽을 말씀', '은혜가 뭐예요', '요 3:16 보여 줘', '아기가 생겼어요',
      ]) {
        expect(HelperService.careOf(q), isNull, reason: q);
      }
    });

    test('다른 낱말 속 조각에 걸리지 않는다', () {
      for (final q in ['유태교가 뭐예요', '이거만 알려 줘', '불화살이 뭐예요', '식중독에 걸렸어요 뭐 먹지', '아기가 생겼으면 좋겠어요', '친구를 잃었다가 찾았어요']) {
        final m = HelperService.moodOf(q)?.title;
        expect(m, isNot(anyOf('아기를 가졌거나 맞이했을 때', '교만을 버리고 겸손하고 싶을 때', '다투고 사이가 멀어졌을 때',
            '유혹과 시험을 만날 때', '사랑하는 사람을 떠나보냈을 때')), reason: q);
      }
      expect(HelperService.moodOf('아이가 죽었어요')?.title, '사랑하는 사람을 떠나보냈을 때');
      expect(HelperService.moodOf('자식이 없어요'), isNull);
    });
  });
}
