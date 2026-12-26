// lib/services/helper_service.dart
//
// 보물 도우미 1단계 (2026-12-18, 사용자 결정): 묻는 말을 알아듣고 **앱에 든 자료에서만** 찾아 대화처럼 답한다.
// AI 모델이 아니다 — 글을 지어내지 않고, 답마다 어디서 왔는지(사전·책 소개·본문)를 밝힌다. 폰 안에서만 돌고 인터넷이 필요 없다.
// 알아듣는 것: ① 구절('요 3:16 보여줘') ② 책('로마서는 어떤 책이야', '시편은 몇 장') ③ 뜻·사람·곳('은혜가 뭐야', '다윗은 누구')
//             ④ 마음·형편('두려울 때 읽을 말씀') ⑤ 그 밖의 낱말 → 사전과 본문에서 찾기. 못 찾으면 못 찾았다고 말한다.
// 형편별 말씀은 풀이 없이 본문 그대로 보여 준다 (test/helper_test.dart가 장·절을 검사).
// 더 똑똑하게 (2026-12-20): ⑥ 주석('요 3:16 주석')·찬송('시편 23편 찬송')·어린이 이야기·내 메모도 찾아 답에 곁들인다
//   ⑦ 이어 묻기 — 바로 앞 답을 기억해 '다음 절'·'17절은?'·'주석 보여 줘'·'찬송 있어요?'·'이 책은?'·'더 보여 줘'를 알아듣는다 (HelperContext).
//   주석은 공개 도메인 글의 한글 요약을 그대로 끊어 보여 줄 뿐 새로 풀어 쓰지 않는다. 편집 주가 있으면 함께 보여 준다.

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../l10n/app_strings.dart';
import '../pages/book_select_page.dart';
import '../pages/dictionary_catalog.dart' show SearchHit;
import '../pages/kids_bible_page.dart' show KidsStory;
import 'book_info_service.dart';
import 'commentary_service.dart';
import 'hymn_service.dart';
import 'map_service.dart';
import 'verse_search_service.dart';

class HelperVerse {
  final String book;
  final int chapter, v1, v2;
  final String text;
  const HelperVerse(this.book, this.chapter, this.v1, this.v2, this.text);
  String get label =>
      '${BibleBookNames.get(book, AppLocale.current)} $chapter:${v1 == v2 ? '$v1' : '$v1–$v2'}';
}

/// 답에 곁들이는 다른 자료 한 칸 (주석·찬송·어린이 이야기·내 메모). 누르면 화면이 그 자료를 연다.
class HelperExtra {
  final String type; // commentary | hymn | story | memo | map (title = 지도의 곳 이름)
  final String label, title, body;
  final String book; // commentary · hymn
  final int chapter, verse;
  final int index; // story: KidsStory.loadAll()의 자리
  final String id; // memo
  const HelperExtra({
    required this.type, required this.label, required this.title, this.body = '',
    this.book = '', this.chapter = 0, this.verse = 0, this.index = 0, this.id = '',
  });
}

/// 바로 앞 답이 무엇에 관한 것이었는지 — 이어 묻는 말('다음 절', '주석은?')을 알아듣는 데 쓴다.
class HelperContext {
  final String? book;
  final int chapter, v1, v2;
  final String? word; // 낱말로 본문을 찾았을 때
  final int shown; // 그 낱말로 이미 보여 준 절 수
  const HelperContext({this.book, this.chapter = 0, this.v1 = 0, this.v2 = 0, this.word, this.shown = 0});
  bool get hasRef => book != null && chapter > 0;
}

/// 내 메모 한 건 (화면이 MemoService에서 찾아 넘겨 준다)
typedef HelperMemo = ({String id, String title, String body, String verses});

class HelperAnswer {
  final String kind; // ref | book | word | mood | care | verses | commentary | hymn | story | memo | hello | none
  final String text; // 도우미의 말
  final String? source; // 어디서 찾았는지
  final String? title, body; // 찾은 글 (사전 항목·책 소개)
  final void Function()? onOpen; // 그 글 자세히
  final List<HelperVerse> verses;
  final String? versesNote; // 말씀 묶음 위의 한 줄
  final List<SearchHit> related;
  final String? searchQuery; // '검색 결과 모두 보기'에 쓸 말
  final List<String> followUps; // 이어서 물어볼 만한 말
  final List<HelperExtra> extras;
  final String? extrasNote; // 곁들인 자료 위의 한 줄
  final HelperContext? context;
  const HelperAnswer({
    required this.kind, required this.text, this.source, this.title, this.body, this.onOpen,
    this.verses = const [], this.versesNote, this.related = const [], this.searchQuery,
    this.followUps = const [], this.extras = const [], this.extrasNote, this.context,
  });
}

class HelperMood {
  final String title; // '두려울 때'
  final List<String> cues;
  final List<String> refs; // 'isaiah 41:10', 'philippians 4:6-7'
  const HelperMood(this.title, this.cues, this.refs);
}

// 차례가 뜻이 있다: 묻는 말에서 가장 앞에 나오는 말(cue)의 형편이 이기고, 같은 자리에서 시작하면 이 목록에서 먼저 나오는 것이 이긴다.
// 그래서 더 긴 말로 좁혀 잡는 형편(떠나보냄·응답 없는 기도·가족과 다툼)을 맨 앞에 둔다.
// cue는 글자 그대로 어디서든 찾으므로 다른 낱말 속에 든 조각이 되지 않게 고른다
// ('이사'는 이사야, '회사'는 교회사, '자만'은 혼자만, '전도'는 전도서, '성적'은 성적 유혹에 걸린다).
const kHelperMoods = <HelperMood>[
  // 살아 있는 사람과 떨어진 일(유학·군대·결혼·이별)은 여기서 잡지 않는다: '그리워'·'떠나보'·'먼저 떠'만으로는 안 됨.
  // '상을 당'도 안 됨 (부상을 당했어요·화상을 당했어요)
  HelperMood('사랑하는 사람을 떠나보냈을 때', [
    '사별', '여의고', '여읜', '유족', '부모상', '부친상', '모친상', '하늘로 떠나보', '먼저 떠나보',
    '하늘나라로 갔', '하늘나라에 갔', '하늘나라로 떠', '천국에 갔', '천국으로 갔',
    '사랑하는 사람을 잃', '사랑하는 사람을 떠나보', '사랑하는 사람이 죽', '사랑하는 사람이 세상',
    '사랑하는 이를 잃', '사랑하는 이를 떠나보', '사랑하는 가족을 잃', '사랑하는 가족을 떠나보',
    '부모님이 돌아가', '부모님을 잃', '부모님을 떠나보', '부모를 잃', '가족이 돌아가', '가족을 잃', '가족을 떠나보', '가족이 세상을',
    '어머니를 떠나보', '아버지를 떠나보', '엄마를 떠나보', '아빠를 떠나보', '남편을 떠나보', '아내를 떠나보',
    '할머니를 떠나보', '할아버지를 떠나보',
    // '○○를 잃었'은 닫힌 꼴만 ('잃었다가 찾았어요'). '친구를 잃었어요'는 사이가 끊어졌다는 뜻이 더 흔해 뺌
    '자녀를 잃었어요', '자녀를 잃었습니다', '자녀를 잃었을 때', '자녀를 잃고', '자식를 잃었어요', '자식를 잃었습니다', '자식를 잃었을 때', '자식를 잃고', '아이를 잃었어요', '아이를 잃었습니다', '아이를 잃었을 때', '아이를 잃고',
    '아들를 잃었어요', '아들를 잃었습니다', '아들를 잃었을 때', '아들를 잃고',
    '딸을 잃었어요', '딸을 잃었습니다', '딸을 잃었을 때', '딸을 잃고', '아이가 세상을',
    '아이가 죽었', '자식이 죽었', '자녀가 죽었', '아들이 죽었', '딸이 죽었', '아이가 하늘나라', '자식을 먼저 보', '자녀를 먼저 보', '아이를 먼저 보',
    '친구가 세상을', '친구를 먼저 떠나보',
    '엄마를 잃', '아빠를 잃', '어머니를 잃', '아버지를 잃', '남편을 잃', '아내를 잃',
    '남편과 사별', '아내와 사별',
    '돌아가신 아버지', '돌아가신 어머니', '돌아가신 아빠', '돌아가신 엄마', '돌아가신 부모', '돌아가신 남편', '돌아가신 아내', '돌아가신 할',
  ], ['psalms 34:18', 'matthew 5:4', 'john 11:25-26', '1thessalonians 4:13-14', '2corinthians 1:3-4', 'revelation 21:4']),
  // '기도해도 되나요'(해도 되는지 묻는 말), '기도가 힘이 돼요', '중간기 침묵', '재림을 기다림'은 여기가 아니다
  HelperMood('기도가 안 되고 응답이 없는 것 같을 때', [
    '기도가 안', '기도가 잘 안', '기도가 막', '기도가 나오지', '기도가 어렵', '기도가 어려', '기도가 힘들', '기도가 힘겨',
    '기도하기 힘', '기도하기 싫', '기도하기 어', '기도할 힘', '기도할 수 없',
    '기도해도 응답', '기도해도 안', '기도해도 소용', '기도해도 달라', '기도해도 변',
    '기도 응답이 없', '기도 응답이 안', '기도 응답이 늦', '응답이 없', '응답이 안', '응답이 늦', '응답 안',
    '응답하지 않으시는 것', '응답하지 않으세', '침묵하시', '기다리기 힘', '기다리기 지',
  ], ['romans 8:26', 'psalms 40:1', 'psalms 27:14', 'lamentations 3:25-26', 'psalms 62:8', 'hebrews 4:16']),
  // 성경 속 다툼·싸움·화해(야곱과 에서, 바울과 바나바, 블레셋과 싸우고)와 '하나님과 화목하게 됨'은 여기가 아니다:
  // '화해'·'다툼'·'싸웠'·'싸우고'·'화목하'만으로는 잡지 않는다. '가족과 다'도 안 됨 (가족과 다 함께)
  HelperMood('다투고 사이가 멀어졌을 때', [
    '화해하고 싶', '화해가 안', '화해할 수', '화해할 용기', '화해하려',
    '다퉜어', '다투었어', '다투고 나', '다투고 말', '다툼이 있', '다툼이 생', '다툼 때문',
    '친구랑 싸웠', '엄마랑 싸웠', '아빠랑 싸웠', '동생이랑 싸웠', '언니랑 싸웠', '오빠랑 싸웠', '형이랑 싸웠', '누나랑 싸웠',
    '친구하고 싸웠', '엄마하고 싸웠', '아빠하고 싸웠', '싸우고 말았', '싸우고 나니', '싸우고 왔',
    '갈등이 있', '갈등이 생', '갈등이 심', '갈등 때문', '불화가', '불화를', '불화로', '가정 불화', '인간관계', '화목하게 지내', '화목하고 싶', '화목하지',
    '관계가 깨', '관계가 어', '관계가 틀', '관계가 힘',
    '사이가 나', '사이가 틀', '사이가 멀', '사이가 안', '오해가', '오해를 풀', '오해로',
    '친구와 싸', '친구와 다투', '친구와 다퉜', '친구와 사이',
    '가족과 갈등', '가족과 다투', '가족과 다퉜', '가족과 싸', '가족과 사이',
    '부모님과 갈등', '부모님과 다투', '부모님과 다퉜', '부모님과 싸', '부모님과 사이',
    '자녀와 갈등', '자녀와 다투', '자녀와 다퉜', '자녀와 싸', '자녀와 사이',
  ], ['matthew 5:23-24', 'romans 12:17-18', 'matthew 5:9', 'james 1:19', 'proverbs 17:9', 'ephesians 4:2-3']),
  HelperMood('두렵고 불안할 때', ['두려', '두렵', '무서', '무섭', '겁이', '겁나', '불안', '걱정', '염려'],
      ['isaiah 41:10', 'psalms 56:3', 'joshua 1:9', '2timothy 1:7', 'philippians 4:6-7', 'psalms 23:4']),
  HelperMood('슬프고 위로가 필요할 때', ['슬프', '슬플', '슬픔', '슬퍼', '위로', '눈물', '울고', '우울', '상처', '마음이 아'],
      ['psalms 34:18', 'matthew 5:4', '2corinthians 1:3-4', 'psalms 30:5', 'revelation 21:4']),
  // '불합격'은 '합격'(공부하고 시험을 치를 때)보다 앞에서 걸려 여기로 온다
  HelperMood('지치고 힘들 때', [
    '힘들', '힘든', '힘이 없', '지쳤', '지칠', '지친', '피곤', '쉬고', '무거', '포기', '낙심', '번아웃',
    '불합격', '낙방', '시험에 떨어',
  ], ['matthew 11:28', 'isaiah 40:31', 'galatians 6:9', '2corinthians 4:16', 'psalms 55:22']),
  HelperMood('외로울 때', ['외로', '외롭', '혼자', '버림'],
      ['deuteronomy 31:6', 'psalms 27:10', 'isaiah 49:15', 'matthew 28:20', 'hebrews 13:5']),
  HelperMood('감사할 때', ['감사', '고마'],
      ['1thessalonians 5:16-18', 'psalms 107:1', 'psalms 100:4', 'colossians 3:17', 'psalms 103:1-2']),
  HelperMood('기쁠 때', ['기쁠', '기쁨', '기뻐', '기쁜', '즐거'],
      ['philippians 4:4', 'psalms 118:24', 'john 15:11', 'romans 15:13', 'habakkuk 3:17-18']),
  HelperMood('화가 나거나 용서가 어려울 때', ['화가', '화날', '화나', '분노', '미워', '미움', '밉', '용서'],
      ['ephesians 4:26', 'proverbs 15:1', 'ephesians 4:32', 'colossians 3:13', 'matthew 6:14']),
  HelperMood('잘못해서 마음이 무거울 때', ['죄책', '죄를 지', '죄 지', '회개', '잘못'],
      ['1john 1:9', 'psalms 51:10', 'psalms 32:5', 'proverbs 28:13', 'romans 8:1', 'isaiah 1:18']),
  HelperMood('결정을 앞두고 길을 구할 때', ['결정', '선택', '진로', '인도', '어떻게 해야', '갈 길', '지혜가 필요', '지혜를 구'],
      ['proverbs 3:5-6', 'james 1:5', 'psalms 119:105', 'proverbs 16:9', 'psalms 37:5']),
  // '병이'·'병들'만으로는 잡지 않는다 (오병이어, 십자가 군병들아). '직장암'은 일터가 아니라 여기
  HelperMood('몸이 아플 때', [
    '아플', '아파', '아픈', '병들었', '병들어', '병든', '병이 나', '병이 났', '병이 낫', '병이 들', '병이 있', '병이 깊', '병에 걸',
    '투병', '수술', '입원했', '입원하', '입원해', '입원 중', '치유', '낫게', '건강', '직장암', '암 진단', '암에 걸', '항암',
  ],
      ['jeremiah 17:14', 'psalms 103:2-3', 'psalms 6:2', 'james 5:15', 'isaiah 53:5', '2corinthians 12:9']),
  HelperMood('잠이 안 오고 평안이 필요할 때', ['잠이', '잠 못', '불면', '평안', '평화', '평강'],
      ['psalms 4:8', 'psalms 3:5', 'psalms 121:3-4', 'john 14:27', 'isaiah 26:3', 'philippians 4:7']),
  // '돈이'만으로는 잡지 않는다 ('돈이라는 낱말이 나오는 절'은 낱말을 찾는 말이다)
  HelperMood('돈과 쓸 것이 걱정될 때', [
    '돈이 없', '돈이 부족', '돈이 모자', '돈이 필요', '돈이 걱정', '돈이 급', '돈 때문', '돈 걱정',
    '가난', '재정', '물질', '빚', '생활비', '월세', '대출', '파산', '경제적', '형편이 어',
  ], ['matthew 6:31-32', 'matthew 6:33', 'philippians 4:19', 'hebrews 13:5', '1timothy 6:6-8', '1timothy 6:10']),
  // '시험'만으로는 잡지 않는다 (뜻이 둘이다): 유혹의 시험은 여기, 학교 시험은 아래 '공부하고 시험을 치를 때'.
  // '끊고 싶'만으로는 잡지 않는다 ('목숨을 끊고 싶어요'는 유혹이 아니다 — 형편별 말씀으로 답하지 않는다)
  HelperMood('유혹과 시험을 만날 때', [
    '유혹', '시험에 들', '시험에 빠', '시험을 이', '시험을 만',
    '술 중독', '알코올 중독', '알콜 중독', '게임 중독', '도박 중독', '음란물 중독', '스마트폰 중독', '중독을 끊',
    '술을 끊고', '술을 끊으', '술을 끊어야', '술을 끊지',
    '담배를 끊고', '담배를 끊으', '담배를 끊어야', '담배를 끊지',
    '도박을 끊고', '도박을 끊으', '도박을 끊어야', '도박을 끊지',
    '게임을 끊고', '게임을 끊으', '게임을 끊어야', '게임을 끊지',
  ], ['1corinthians 10:13', 'james 1:12', 'matthew 26:41', 'hebrews 4:15-16', 'james 4:7']),
  HelperMood('믿음이 흔들릴 때', [
    '의심', '믿음이 약', '믿음이 없', '믿음이 흔들', '믿음이 식', '믿음이 떨어', '믿음이 부족', '믿음이 작',
    '믿어지지', '신앙이 흔들', '확신이 없',
  ], ['mark 9:24', 'luke 17:5', 'hebrews 11:1', 'romans 10:17', 'john 20:29', 'hebrews 12:2']),
  HelperMood('기도하고 싶을 때', ['기도하고', '기도할', '기도가', '기도 응답', '응답'],
      ['matthew 7:7', 'jeremiah 33:3', 'philippians 4:6', '1john 5:14', 'psalms 145:18']),
  // '돌아가'만으로는 잡지 않는다 ('예수님이 돌아가신 내용'은 본문을 찾는 말이다)
  HelperMood('죽음 앞에서 소망이 필요할 때', ['죽음', '죽으면', '돌아가셨', '돌아가시', '장례', '천국', '소망', '세상을 떠'],
      ['john 11:25-26', 'john 14:1-3', '1thessalonians 4:13-14', 'romans 14:8', '2corinthians 5:1', 'revelation 21:4']),
  HelperMood('가정과 자녀를 위해', ['자녀', '자식을 위', '자식 걱정', '자식 교육', '자식 문제', '자식 때문', '아이를', '아이가', '부모', '가정', '가족', '육아', '양육', '사춘기', '손주'],
      ['proverbs 22:6', 'psalms 127:3', 'deuteronomy 6:6-7', 'ephesians 6:4', 'exodus 20:12', 'joshua 24:15']),
  // '이사'만으로는 잡지 않는다 (이사야). '새 집'도 마찬가지 (새 집사님)
  HelperMood('새로 시작할 때', [
    '새해', '시작', '새로운', '새 출발', '입학', '첫 출근', '졸업', '새 학기', '전학', '새 직장', '입사', '개업',
    '이사를', '이사 가', '이사했', '이사하', '새집', '새 집으로', '새 집에',
  ], ['isaiah 43:19', '2corinthians 5:17', 'lamentations 3:22-23', 'proverbs 16:3', 'philippians 3:13-14', 'joshua 1:9']),
  HelperMood('사랑에 대하여', ['사랑'],
      ['1corinthians 13:4-5', '1john 4:8', 'john 3:16', 'romans 5:8', 'john 13:34']),
  // '부부'·'결혼식'·'결혼했'만으로는 잡지 않는다 (아나니아와 삽비라 부부, 가나의 결혼식, 이삭이 결혼했을 때).
  // '남편 때문'·'아내 때문'도 안 됨 — 뒤에 오는 마음 말(무서워요·힘들어요)이 형편을 정한다
  HelperMood('부부 사이와 결혼 생활을 생각할 때', [
    '부부 싸움', '부부싸움', '부부 사이', '부부 관계', '부부 생활', '부부를 위', '부부가 함께', '우리 부부',
    '배우자', '신혼', '결혼 생활', '결혼생활', '결혼을 앞', '결혼 준비', '결혼식을 앞', '결혼합니다',
    '결혼기념', '결혼 축하', '결혼을 축하',
    '남편과 싸', '남편과 다투', '남편과 다퉜', '남편과 사이', '남편이랑 싸', '남편을 위',
    '아내와 싸', '아내와 다투', '아내와 다퉜', '아내와 사이', '아내랑 싸', '아내를 위',
  ], ['genesis 2:24', '1corinthians 13:4-5', 'ephesians 4:2-3', 'ecclesiastes 4:9-10', 'colossians 3:14']),
  // '직장'·'회사에서'만으로는 잡지 않는다 (직장암, 교회사에서)
  HelperMood('일과 직장, 취업이 고민될 때', [
    '직장 생활', '직장생활', '직장 때문', '직장 문제', '직장 일', '직장을', '직장이', '직장에 다', '직장 상사', '직장 동료',
    '취업', '취직', '구직', '일자리', '면접', '실직', '해고', '퇴사', '퇴직', '이직', '일터', '출근', '야근', '업무',
    '회사 생활', '회사 일이', '회사 일로', '회사 일 때문', '회사를 그만', '회사에 다니', '회사 다니', '사업이', '사업을', '사업 때문',
  ], ['colossians 3:23-24', 'proverbs 16:3', 'psalms 90:17', '1corinthians 10:31', 'matthew 6:34', 'psalms 37:5']),
  // '시험 보'·'시험을 보'만으로는 잡지 않는다 ('예수님이 받으신 시험 보여 줘'). '시험을 잘'도 안 됨 (시험을 잘 이기고 싶어요).
  // '성적이'는 이성적이, '공부할 때'는 성경 공부할 때에 걸린다
  HelperMood('공부하고 시험을 치를 때', [
    '시험 기간', '시험을 앞두', '시험 앞두', '시험을 보는', '시험을 보러', '시험을 봅', '시험을 봐요', '시험을 봤', '시험을 볼',
    '시험 보는', '시험 보러', '시험 봅', '시험 봐요', '시험을 치', '시험을 쳐', '시험 치', '시험이 다가', '내일 시험이', '내일 시험을 보', '내일 시험 봐', '오늘 시험이', '오늘 시험을 보', '오늘 시험 봐',
    '시험공부', '시험 공부', '시험 준비', '시험을 준비', '시험을 잘 보', '시험을 잘 치', '시험 잘 보', '시험 잘 치',
    '중간고사', '기말고사', '수능', '입시', '수험생', '합격', '학업',
    '공부가 안', '공부가 힘', '공부하기 싫', '공부하기 힘', '공부 때문', '공부에 지', '공부 스트레스',
    '성적이 떨어', '성적이 안 나', '성적이 안 올', '성적이 나빠', '성적이 걱정', '성적 때문',
  ], ['james 1:5', 'proverbs 2:6', 'proverbs 9:10', 'philippians 4:6-7', 'isaiah 41:10', 'psalms 121:1-2']),
  // 지금 당하고 있는 괴롭힘·따돌림은 여기서 잡지 않는다 (참으라는 말씀만 가면 안 된다 — 사람 감수 뒤에)
  HelperMood('억울하고 부당한 일을 당했을 때', [
    '억울', '부당', '누명을 썼', '누명을 쓰고', '누명을 벗', '모함을 당했', '모함을 받', '모함당', '험담', '뒷담', '오해받', '오해를 받',
  ], ['romans 12:19', 'psalms 37:5-6', 'romans 12:21', 'psalms 103:6', 'psalms 9:9']),
  // '고통'·'어려움'·'어려울'·'고난 중'만으로는 잡지 않는다 (예수님의 고통, 성경이 어려울 때, 책 속 제목 '고난 중의 소망')
  HelperMood('고난과 어려움 가운데 있을 때', [
    '고난 중에 있', '고난 중에 읽', '고난 중인', '고난 가운데', '고난 속', '고난을 겪고 있', '고난을 당하고 있', '고난을 당했어', '고난이 닥', '고난이 올', '고난이 왔', '고난이 계속',
    '환난 중에 있', '환난 중에 읽', '환난 가운데', '환난을 당', '시련', '역경', '어려울 때 읽', '어려울 때 힘',
    '어려움이 있', '어려움이 많', '어려움이 닥', '어려움을 겪', '어려움 가운데', '어려움 속',
    '고통스', '고통 중', '고통 가운데', '고통 속', '괴로워', '괴로울', '괴롭다', '괴롭습니다', '괴롭고', '괴로운 일', '괴로운 마음', '막막', '절망', '앞이 캄캄', '앞이 안 보',
  ], ['psalms 46:1', 'nahum 1:7', 'john 16:33', 'romans 5:3-4', '1peter 5:10']),
  HelperMood('교만을 버리고 겸손하고 싶을 때', [
    '교만', '겸손', '거만하', '거만한', '거만해', '우쭐', '잘난 척', '잘난 체', '자만심', '자만하', '낮아지고 싶', '낮아지기',
  ], ['philippians 2:3-4', 'james 4:6', 'proverbs 16:18', 'micah 6:8', 'luke 14:11']),
  // '전도'만으로는 잡지 않는다 (전도서). '선교'·'복음을 전'도 마찬가지 (바울의 선교 여행, 바울이 복음을 전한 도시).
  // '믿지 않는 남편'도 안 됨 — 전하겠다는 말이 있을 때만
  HelperMood('복음을 전할 용기가 필요할 때', [
    '전도하고 싶', '전도하기', '전도하려', '전도해야', '전도할 용기', '전도할 때 읽', '전도할 사람', '전도 대상', '전도 용기',
    '전도가 어렵', '전도가 어려', '전도가 힘', '전도가 안', '전도가 두', '전도를 하고', '전도를 못', '전도를 잘', '전도를 해야',
    '복음을 전하고 싶', '복음을 전할 용기', '복음을 전하기', '복음을 전해야', '복음 전하기', '복음 전하고 싶',
    '선교를 떠', '선교를 가', '선교 가', '선교사로', '단기 선교', '단기선교',
  ], ['romans 1:16', 'acts 1:8', 'matthew 28:19-20', '1peter 3:15', 'romans 10:14-15']),
  // '섬김'·'섬길 때'·'사역을'·'헌신'만으로는 잡지 않는다 (우상 섬김, 바알을 섬길 때, 예수님의 공생애 사역을)
  HelperMood('섬기고 봉사할 때', [
    '섬김의 자리', '섬김이 힘', '섬기고 싶', '섬기는 자리', '교회를 섬기', '교회를 섬길', '이웃을 섬기', '이웃을 섬길',
    '봉사할', '봉사하', '봉사 활동', '봉사가', '헌신하고 싶', '헌신하려', '헌신할 때', '직분을 받', '직분을 맡', '직분을 감당', '직분자',
    '사역이 힘', '사역을 감당', '사역을 맡', '사역하면서', '사역하다',
  ], ['mark 10:45', 'galatians 5:13', '1peter 4:10', 'matthew 25:40', 'hebrews 6:10', '1corinthians 15:58']),
  // '아침에'·'새벽에'·'눈을 뜨'만으로는 잡지 않는다 (부활의 아침에, 새벽에 닭이 울기 전, 소경의 눈을 뜨게 하신)
  HelperMood('아침에 하루를 시작할 때', [
    '아침에 읽', '아침에 일어', '아침에 드리', '아침에 묵상', '아침에 기도', '아침마다 읽', '아침마다 묵상', '아침마다 기도',
    '아침 묵상', '아침 기도', '아침 말씀', '하루를 시작', '하루 시작', '하루의 시작',
    '새벽에 일어', '새벽에 읽', '새벽에 기도', '새벽기도', '새벽 기도',
  ], ['psalms 5:3', 'psalms 143:8', 'lamentations 3:22-23', 'psalms 90:14', 'psalms 118:24', 'mark 1:35']),
  // '늙어'·'나이 들'만으로는 잡지 않는다 (아브라함이 늙어 낳은 아들)
  HelperMood('나이 들어 갈 때', [
    '늙어 가', '늙어가', '늙는 게', '늙는 것이', '늙으면', '노년', '노후', '은퇴', '황혼', '백발',
    '나이가 들어 가', '나이가 들어 갈', '나이가 들어가', '나이 들어 가', '나이 들어 갈', '나이 들어가',
    '나이가 들수록', '나이 들수록', '나이가 드니', '나이를 먹으니', '나이를 먹어 가',
  ], ['isaiah 46:4', 'psalms 71:9', 'psalms 71:18', 'proverbs 16:31', '2corinthians 4:16', 'psalms 90:12']),
  // 아기를 갖지 못해 아픈 마음(난임·유산)은 여기서 잡지 않는다 — 이 말씀들이 오히려 아플 수 있다.
  // 그래서 이미 이루어진 꼴만 잡는다: '아기를 기다'·'아기가 생'·'아기를 주'·'아기를 낳'·'임신 중'·'임신한'은 안 됨
  // (아기가 생기지 않아요, 아기를 주시지 않아요, 임신 중에 유산했어요)
  HelperMood('아기를 가졌거나 맞이했을 때', [
    '임신했어요', '임신했습니다', '임신 소식', '출산을 앞', '출산 예정', '출산 준비', '출산했어요', '출산했습니다', '출산을 축하', '태교에', '태교할', '태교를', '태교로', '태교 말씀', '순산',
    // 줄기만 잡지 않는다 ('아기가 생겼으면 좋겠어요')
    '아기를 낳았어요', '아기를 낳았습니다', '아기를 가졌어요', '아기를 가졌습니다', '아기를 주셨어요', '아기를 주셨습니다',
    '아기가 태어났어요', '아기가 태어났습니다', '아기가 생겼어요', '아기가 생겼습니다',
  ], ['psalms 127:3', 'psalms 139:13-14', 'psalms 71:6', '1samuel 1:27', 'mark 10:16', 'numbers 6:24-26']),
];

const kHelperStarters = ['은혜가 뭐예요?', '두려울 때 읽을 말씀', '다윗은 누구예요?', '요 3:16 보여 줘', '로마서는 어떤 책이에요?'];

class HelperService {
  /// 사전·주제·배경·원어·통계에서 찾기 (DictionaryCatalog.searchAll)
  final Future<List<SearchHit>> Function(String) searchAll;
  final String version;

  /// 내 메모에서 찾기 (없으면 메모는 찾지 않는다)
  final List<HelperMemo> Function(String)? memos;
  const HelperService({required this.searchAll, required this.version, this.memos});

  // 묻는 말에서 알맹이가 아닌 낱말 (띄어 쓴 낱말 단위로만 걷어 낸다 — '요한'의 '요', 사람 이름 '에서'를 지우지 않도록)
  static final _stopWord = RegExp(
      r'^(뭐|뭔|무엇|무슨|누구|어디|어떤|어느|알려|설명|가르쳐|찾아|보여|읽어|읽을|궁금|말해|대해|대하여|관해|관한).*$');
  static const _stopWords = {
    '뜻', '뜻이', '뜻은', '뜻을', '의미', '의미가', '의미는', '줘', '주세요', '좀', '성경', '성경에', '성경에서', '성경의',
    '사람', '사람이야', '사람이에요', '사람인가요', '인물', '곳', '곳이야', '곳이에요', '있어', '있어요', '있나요',
    '나오는', '나와', '나와요', '말씀', '구절', '이야', '이에요', '예요', '인가요', '건가요', '거야', '때', '할',
  };
  static final _defCue = RegExp(r'뭐|무엇|뭔|무슨|뜻|누구|어디|설명|이란|란 |대해|대하여|관해|의미');
  static final _josa = RegExp(r'(이라는|라는|이란|이는|에게|에서|으로|은|는|이|가|을|를|의|에|란|도|로|와|과)$');

  /// 묻는 말에서 알맹이 낱말 후보를 뽑는다. 앞의 것일수록 그럴듯한 것.
  static List<String> keywords(String question) {
    final q = question.replaceAll(RegExp(r'''[?!.,~"'“”‘’]'''), ' ');
    final words = [
      for (final w in q.split(RegExp(r'\s+')))
        if (w.isNotEmpty && !_stopWords.contains(w) && !_stopWord.hasMatch(w)) w
    ];
    if (words.isEmpty) return const [];
    // '다윗은' → '다윗'. 두 글자는 남긴다 ('은혜'·'이삭'·사람 이름 '에서'를 깎지 않도록)
    String bare(String w) {
      final m = _josa.firstMatch(w);
      return m != null && w.length - m[0]!.length >= 2 ? w.substring(0, m.start) : w;
    }

    final out = <String>[];
    void add(String s) {
      s = s.trim();
      if (s.isNotEmpty && !out.contains(s)) out.add(s);
    }

    if (words.length > 1) add([...words.take(words.length - 1), bare(words.last)].join(' ')); // '선한 사마리아인'
    final single = words.map(bare).toList()..sort((a, b) => b.length.compareTo(a.length));
    for (final w in single) {
      if (w.length >= 2) add(w);
    }
    for (final w in words) {
      if (w.length >= 2) add(w); // 조사를 떼지 않은 꼴도 ('베드로'의 '로'는 조사가 아니다)
    }
    return out;
  }

  // 이런 말이 든 물음에는 형편별 말씀으로 답하지 않는다: 맞고 있는 사람에게 '오래 참고'가, 아기를 잃은 사람에게
  // '자식은 여호와의 주신 기업'이 가면 안 된다. 사람이 곁에서 도와야 하는 일이다 (사람 감수 뒤에 따로 답을 만든다)
  static const _notForMoods = [
    '때려', '때리', '때렸', '맞았', '맞고', '폭력', '폭행', '학대', '유산', '사산', '낙태', '난임', '불임',
    '죽고 싶', '목숨을 끊', '자살', '자해', '성폭', '성추행',
  ];

  static final _whoHits = RegExp(
      r'(남편|아내|아빠|엄마|아버지|어머니|부모|남자친구|여자친구|남친|여친|애인|선생|선배|상사|저를|나를|제가|내가|우리 집)[^.?!]{0,14}(때려|때리|때렸|맞아요|맞았|맞고)');
  static final _violence = RegExp(r'가정 ?폭력|데이트 ?폭력|폭력을 당|폭행을 당|폭행당|학대를 당|학대당|학대받|성폭력|성폭행|성추행|맞고 살');
  static final _selfHarm = RegExp(r'죽고 싶|죽고만 싶|목숨을 끊|자살|자해|살고 싶지 않|살기 싫');
  static final _babyLoss = RegExp(r'유산했|유산을 했|유산하고|유산한 |유산됐|유산되|사산|난임|불임|아기가 생기지|아기가 안 생|아이가 생기지|아이가 안 생|임신이 안');

  /// 맞고 있다 · 죽고 싶다 · 아기를 잃었다는 말이면 도우미가 드리는 말. 아니면 null.
  /// 말씀을 골라 풀어 주는 일이 아니라, 도와줄 사람에게 이어 주는 말이다 (전화번호는 나라가 운영하는 곳).
  static String? careOf(String q) {
    if (_selfHarm.hasMatch(q)) {
      return '많이 힘드셨겠어요. 지금 마음을 혼자 두지 마세요.\n'
          '자살예방 상담전화 109는 밤낮없이 받아요. 급하면 112나 119에 전화하세요.\n'
          '가까운 가족이나 목회자, 믿을 만한 분께도 꼭 알려 주세요.';
    }
    if (_violence.hasMatch(q) || _whoHits.hasMatch(q)) {
      return '맞거나 다치는 일은 참아야 하는 일이 아니에요. 먼저 몸을 지키세요.\n'
          '급하면 112, 가정폭력·성폭력 상담은 여성긴급전화 1366(밤낮없이), 아이와 청소년은 1388에 전화할 수 있어요.\n'
          '가까운 목회자나 믿을 만한 분께도 꼭 알려 주세요.';
    }
    if (_babyLoss.hasMatch(q)) {
      return '마음이 많이 아프시겠어요. 이 일에는 도우미가 말씀을 골라 드리기가 조심스러워요.\n'
          '가까운 목회자나 믿을 만한 분과 꼭 나누어 보세요. 한 절만 함께 드려요.';
    }
    return null;
  }

  static HelperMood? moodOf(String question) {
    if (_notForMoods.any(question.contains)) return null;
    HelperMood? best;
    var bestAt = 1 << 30;
    for (final m in kHelperMoods) {
      for (final c in m.cues) {
        final at = question.indexOf(c);
        if (at >= 0 && at < bestAt) {
          best = m;
          bestAt = at;
        }
      }
    }
    return best;
  }

  static ({String book, int ch, int v1, int v2}) splitRef(String ref) {
    final sp = ref.lastIndexOf(' ');
    final cv = ref.substring(sp + 1).split(':');
    final vs = cv[1].split('-');
    return (book: ref.substring(0, sp), ch: int.parse(cv[0]), v1: int.parse(vs.first), v2: int.parse(vs.last));
  }

  // 구절 하나를 보여 줄 때는 그 장만 읽는다 (성경 전체를 읽으면 첫 답이 늦다)
  static final _chapters = <String, Future<List<String>>>{};
  Future<List<String>> _chapter(String book, int ch) =>
      _chapters['$version/$book/$ch'] ??= rootBundle
          .loadString('assets/bible/$version/$book/$ch.json')
          .then((raw) => [for (final v in jsonDecode(raw) as List) v.toString()])
          .catchError((_) => const <String>[]);

  /// 물음이 묻는 곳 — 곳 이름(토씨까지) **바로 뒤에** '어디예요·위치·지도'가 올 때만 곳으로 본다.
  /// 곳 이름이 흔한 낱말과 같은 것이 많다(아이·가사·단·바보·나인·로마): '아이가 아플 때 어디를 읽어야 해요',
  /// '찬송 가사는 어디서 봐요', '로마의 지도자는 누구예요'는 곳을 묻는 말이 아니다.
  /// 흔한 낱말과 같은 이름(_commonWordPlaces)은 물음의 첫 낱말이고 자리를 묻는 꼴('어디예요·어디에 있어요')일 때만
  /// ('찬송 가사는 어디에 있어요', '아이가 어디 아파요'를 잡지 않게). '지도에서 에베소 보여 줘' 꼴도 알아듣는다.
  static MapPlace? placeIn(String q, List<MapPlace> places) {
    var s = q.replaceAll(RegExp(r'''[?!.,~"'“”‘’]'''), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    s = s.replaceFirst(RegExp(r'^((그럼|그러면|그리고|혹시|성경에서|성경에|성경의|성경) )+'), '');
    const josa = '(?:이라는|라는|이란|란|은요|는요|은|는|이|가|의|도)?';
    const sort = '(?: ?(?:곳|성읍|성|마을|동네|도시|땅|지방|섬)$josa)?'; // '아이 성은 어디에 있어요'
    // '어디서 봐요'·'어디를 읽어요'는 자리를 묻는 말이 아니고, '지도자'·'지도하다'는 지도가 아니다
    const ask = '(?:어디(?!서|를|로|선|든|나|가|까지|부터|에서)|어느 ?쪽|위치|지도(?!자|하|해|할|한|받|력|교))';
    // 흔한 낱말과 같은 이름은 자리를 묻는 꼴만 ('아이가 어디 아파요'·'가사가 어디 나와요'는 아니다)
    const strictAsk = '(?:어디(?:예요|에요|야|인가요|인지|니|일까요?|쯤|에 ?있|\$)|어느 ?쪽|위치|지도(?!자|하|해|할|한|받|력|교))';
    const adverb = '(?:(?:지금|지금의|대체|정확히) )?'; // '베들레헴은 지금 어디예요'
    final sorted = [...places]..sort((a, b) => b.name.length - a.name.length);
    for (final p in sorted) {
      final name = RegExp.escape(p.name);
      if (_commonWordPlaces.contains(p.name)) {
        if (RegExp('^$name$josa$sort ?$strictAsk').hasMatch(s)) return p;
        continue;
      }
      if (RegExp('(?:^|\\s)$name$josa$sort ?$adverb$ask').hasMatch(s)) return p;
      // '지도에서 에베소 보여 줘'
      if (RegExp('지도(?:에서|에|로) ?$name$josa$sort ?(?:\$|보|찾|알|어디)').hasMatch(s)) return p;
    }
    return null;
  }

  /// 흔한 낱말과 글자가 같은 곳 이름 — 곳을 묻는 말인지 더 까다롭게 본다
  static const _commonWordPlaces = {
    '아이', '가사', '단', '바보', '나인', '소라', '수가', '가나', '실로', '버가', '사데', '본도', '무라', '미항',
  };

  Future<HelperAnswer?> _placeAnswer(String q) async {
    List<MapPlace> places;
    try {
      places = (await MapData.load()).places;
    } catch (_) {
      return null;
    }
    final p = placeIn(q, places);
    if (p == null) return null;
    final verses = <HelperVerse>[];
    for (final r in p.refs.take(2)) {
      final x = r.split(':');
      final v = await _verse(x[0], int.parse(x[1]), int.parse(x[2]), int.parse(x[2]));
      if (v != null) verses.add(v);
    }
    return HelperAnswer(
      kind: 'place',
      text: '‘${p.name}’${_eunNeun(p.name)} 성경 지도에 있어요. 아래 ‘지도에서 보기’를 누르면 그 자리가 보여요.'
          '${p.guess ? '\n다만 정확한 자리는 학자들 사이에 견해가 갈려서, 가장 많이 꼽히는 곳을 ‘추정 위치’로 찍어 두었어요.' : ''}'
          // 같은 이름의 다른 곳이 성경에 있으면 헷갈리지 않게 알린다 (놉·립나)
          '${(p.note ?? '').trim().isEmpty ? '' : '\n${p.note!.trim()}'}',
      source: '성경 지도 · 자리 OpenBible.info (CC BY 4.0)',
      verses: verses,
      versesNote: '‘${p.name}’${_iGa(p.name)} 나오는 말씀 (성경에 ${p.count}절)',
      extras: [
        HelperExtra(type: 'map', label: '성경 지도', title: p.name, body: '지도에서 보기 · ${p.kindLabel}${p.guess ? ' · 추정 위치' : ''}'),
      ],
      // 한두 글자 이름은 낱말 찾기에 엉뚱한 말이 걸린다 (단·아이·가나·실로) → '찾은 것 모두 보기'를 달지 않는다 (지도의 '더 찾아보기'와 같은 기준)
      searchQuery: p.name.replaceAll(' ', '').length <= 2 ? null : p.name,
    );
  }

  /// v1~v2절. 장에 없는 절은 표시에 넣지 않는다 (v2는 장의 끝 절까지만).
  Future<HelperVerse?> _verse(String book, int ch, int v1, int v2) async {
    final vs = await _chapter(book, ch);
    if (v1 < 1 || v1 > vs.length) return null;
    final end = v2.clamp(v1, vs.length);
    final text = [
      for (var v = v1; v <= end; v++) vs[v - 1].trim()
    ].where((t) => t.isNotEmpty).join(' ');
    return text.isEmpty ? null : HelperVerse(book, ch, v1, end, text);
  }

  static String _clip(String s, [int max = 300]) {
    s = s.trim();
    if (s.length <= max) return s;
    final cut = s.substring(0, max);
    // 문장이 끝나는 마침표에서 끊는다 ('유다 '처럼 낱말 가운데의 '다'에서 끊지 않게)
    final end = cut.lastIndexOf(RegExp(r'[.!?]\)?\s'));
    return end > max * 0.5 ? cut.substring(0, end + 1) : '${cut.trimRight()}…';
  }

  static String _name(String book) => BibleBookNames.get(book, AppLocale.current);
  static String _unit(String book) => book == 'psalms' ? '편' : '장';
  static int _chapterCount(String book) =>
      (BookSelectPage.allBooks.where((b) => b['key'] == book).firstOrNull?['chapters'] as int?) ?? 0;

  static const _authors = {
    'John Chrysostom': '요한 크리소스토무스', 'Augustine of Hippo': '아우구스티누스', 'Gregory the Dialogist': '대 그레고리우스',
    'Bede': '비드', 'Cyril of Alexandria': '알렉산드리아의 키릴로스', 'Tertullian': '테르툴리아누스',
    'Ambrose of Milan': '암브로시우스', 'Jerome': '히에로니무스', 'Theophylact of Ohrid': '테오필락트',
    'Origen of Alexandria': '오리게네스', 'Irenaeus': '이레나이우스', 'Theodoret of Cyrus': '테오도레투스',
    'Matthew Henry': '매튜 헨리',
  };

  /// 그 장(또는 그 절)의 주석. 한글 요약을 그대로 끊어 보여 주고, 편집 주가 있으면 붙인다.
  Future<List<HelperExtra>> _commentary(String book, int ch, {int? verse, int max = 1, int clip = 420}) async {
    final c = await CommentaryService().getChapter(book, ch, version: version);
    if (c == null) return const [];
    var entries = c.sortedEntries();
    if (verse != null) entries = entries.where((e) => ChapterCommentary.keyCovers(e.key, verse)).toList();
    return [
      for (final e in entries.take(max))
        () {
          final who = c.attributions[e.key]?.split('|').first ??
              (c.source.startsWith('Matthew Henry') ? 'Matthew Henry' : '');
          final note = c.notes[e.key];
          return HelperExtra(
            type: 'commentary',
            label: who.isEmpty ? '주석' : '주석 · ${_authors[who] ?? who}',
            title: '${_name(book)} $ch:${e.key.replaceAll('-', '–')}',
            body: '${_clip(e.value, clip)}${note == null ? '' : '\n편집 주: $note'}',
            book: book, chapter: ch, verse: int.tryParse(e.key.split('-').first) ?? 1,
          );
        }(),
    ];
  }

  /// 그 장(그 절) 말씀에 바탕을 둔 찬송
  Future<List<HelperExtra>> _hymns(String book, int ch, {int? verse, int max = 3}) async {
    var list = await HymnService().forChapter(book, ch);
    if (verse != null) list = list.where((h) => h.ref.covers(verse)).toList();
    return [
      for (final h in list.take(max))
        HelperExtra(
          type: 'hymn',
          label: '찬송 · 새찬송가 ${h.hymn.number}장',
          title: h.hymn.title,
          body: '근거 말씀 ${_name(book)} $ch:${h.ref.v1 == h.ref.v2 ? '${h.ref.v1}' : '${h.ref.v1}–${h.ref.v2}'}',
          book: book, chapter: ch, verse: h.ref.v1,
        ),
    ];
  }

  static HelperExtra _storyExtra(KidsStory s, int i) => HelperExtra(
      type: 'story', label: '어린이 성경', title: s.title, body: s.refLabel(), index: i);

  /// 그 장을 다루는 어린이 이야기
  Future<List<HelperExtra>> _stories(String book, int ch, {int max = 1}) async {
    final all = await KidsStory.loadAll();
    return [
      for (final (i, s) in all.indexed)
        if (s.book == book && ch >= s.chapter && ch <= s.chapterEnd) _storyExtra(s, i),
    ].take(max).toList();
  }

  List<HelperExtra> _memos(String word, {int max = 2}) {
    if (memos == null || word.trim().length < 2) return const [];
    try {
      return [
        for (final m in memos!(word).take(max))
          HelperExtra(
            type: 'memo', label: m.verses.isEmpty ? '내 메모' : '내 메모 · ${m.verses}',
            title: m.title, body: _clip(m.body, 120), id: m.id,
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<HelperAnswer> _bookAnswer(String key) async {
    final name = _name(key);
    final chapters = _chapterCount(key);
    final unit = _unit(key);
    final info = (await BookInfoService().loadAll())[key];
    if (info == null) {
      return HelperAnswer(kind: 'book', text: '$name은(는) 모두 $chapters$unit이에요.', searchQuery: name);
    }
    final hits = await searchAll(name);
    final hit = hits.where((h) => h.kind == '성경 66권' && h.score == 3).firstOrNull;
    final facts = [
      '모두 $chapters$unit',
      if (info.author.isNotEmpty) '전통적으로 알려진 저자는 ${info.author}',
      if (info.writtenAt.isNotEmpty) '기록 시기는 ${info.writtenAt}',
    ].join(', ');
    return HelperAnswer(
      kind: 'book',
      text: '$name — $facts이에요.'
          '${info.authorNote.isNotEmpty ? '\n${info.authorNote}' : ''}',
      source: '책 소개',
      title: info.theme.isEmpty ? name : '$name · ${info.theme}',
      body: _clip(info.intro.isNotEmpty ? info.intro : info.summary, 320),
      onOpen: hit?.onTap,
      searchQuery: name,
      followUps: ['$name 1$unit 보여 줘'],
    );
  }

  /// 구절 한 토막 (v1~v2). 주석·찬송·어린이 이야기를 곁들인다.
  Future<HelperAnswer> _refAnswer(String book, int ch, int v1, int v2, {String? lead}) async {
    final name = _name(book);
    final v = await _verse(book, ch, v1, v2);
    if (v == null) {
      final count = (await _chapter(book, ch)).length;
      if (v1 >= 1 && v1 <= count) {
        // 있는 절인데 글이 비어 있다 = 이 번역본에서 앞뒤 절에 합쳐졌거나 본문이 없는 절 (본문 화면의 안내와 같은 말).
        // '없는 절'이라고 하지 않고, 자리를 지켜 '다음 절'이 이어지게 한다.
        final end = v2.clamp(v1, count);
        return HelperAnswer(
          kind: 'none',
          text: '$name $ch:${v1 == end ? '$v1' : '$v1–$end'}절은 이 번역본에는 본문이 없거나 앞뒤 절에 포함되어 있어요.',
          context: HelperContext(book: book, chapter: ch, v1: v1, v2: end),
          followUps: ['다음 절', '$name $ch${_unit(book)} 보여 줘'],
        );
      }
      return HelperAnswer(
        kind: 'none',
        text: count == 0
            ? '$name $ch${_unit(book)}을 찾지 못했어요. 장과 절을 다시 확인해 주세요.'
            : '$name $ch${_unit(book)}은 $count절까지 있어요. 장과 절을 다시 확인해 주세요.',
      );
    }
    // 곁들이는 자료 때문에 말씀이 늦어지지 않게 오래 기다리지 않는다
    Future<List<HelperExtra>> soon(Future<List<HelperExtra>> f) =>
        f.timeout(const Duration(seconds: 3), onTimeout: () => const []).catchError((_) => const <HelperExtra>[]);
    final got = await Future.wait([
      soon(_commentary(book, ch, verse: v1, clip: 200)),
      soon(_hymns(book, ch, verse: v1, max: 1)),
      soon(_stories(book, ch)),
    ]);
    final extras = [for (final g in got) ...g];
    return HelperAnswer(
      kind: 'ref', text: lead ?? '${v.label} 말씀이에요.', source: '성경 본문', verses: [v],
      extras: extras, extrasNote: extras.isEmpty ? null : '이 말씀과 함께 볼 것',
      context: HelperContext(book: book, chapter: ch, v1: v.v1, v2: v.v2),
      followUps: ['다음 절', '$name $ch${_unit(book)} 보여 줘'],
    );
  }

  /// 장의 첫머리 세 절
  Future<HelperAnswer?> _chapterAnswer(String book, int ch) async {
    final name = _name(book);
    final first = <HelperVerse>[];
    for (var v = 1; v <= 3; v++) {
      final x = await _verse(book, ch, v, v);
      if (x != null) first.add(x);
    }
    if (first.isEmpty) return null;
    final extras = [...await _hymns(book, ch, max: 2), ...await _stories(book, ch)];
    final hasCommentary = (await _commentary(book, ch)).isNotEmpty;
    return HelperAnswer(
      kind: 'ref',
      text: '$name $ch${_unit(book)}의 첫머리예요. 누르면 본문이 펴져요.',
      source: '성경 본문', verses: first,
      extras: extras, extrasNote: extras.isEmpty ? null : '이 장과 함께 볼 것',
      context: HelperContext(book: book, chapter: ch, v1: 1, v2: first.last.v1),
      followUps: ['이어서', if (hasCommentary) '주석 보여 줘', '$name은 어떤 책이에요?'],
    );
  }

  Future<HelperAnswer> _commentaryAnswer(String book, int ch, int? v1, int? v2) async {
    final name = _name(book);
    final where = v1 == null ? '$name $ch${_unit(book)}' : '$name $ch:$v1';
    final ctx = HelperContext(book: book, chapter: ch, v1: v1 ?? 1, v2: v2 ?? v1 ?? 1);
    final ex = await _commentary(book, ch, verse: v1, max: 2, clip: 520);
    if (ex.isEmpty) {
      final any = v1 == null ? const <HelperExtra>[] : await _commentary(book, ch, max: 2, clip: 320);
      return HelperAnswer(
        kind: any.isEmpty ? 'none' : 'commentary',
        text: any.isEmpty
            ? '$name $ch${_unit(book)}에는 앱에 든 주석이 아직 없어요.'
            : '$where에 딸린 주석은 없어요. 같은 장의 다른 주석을 보여 드릴게요.',
        source: any.isEmpty ? null : '주석 (공개 도메인 글의 한글 요약)',
        extras: any, context: ctx,
      );
    }
    return HelperAnswer(
      kind: 'commentary',
      text: '$where 주석이에요. 공개 도메인 주석을 간추린 글이고, 누르면 이 장의 주석이 모두 열려요.',
      source: '주석 (공개 도메인 글의 한글 요약)',
      extras: ex, context: ctx,
      followUps: const ['다음 절', '찬송 있어요?'],
    );
  }

  Future<HelperAnswer> _hymnAnswer(String book, int ch, {int? v1, int? v2}) async {
    final name = _name(book);
    final ctx = HelperContext(book: book, chapter: ch, v1: v1 ?? 1, v2: v2 ?? v1 ?? 1);
    final ex = await _hymns(book, ch, max: 5);
    if (ex.isEmpty) {
      return HelperAnswer(
          kind: 'none', text: '$name $ch${_unit(book)} 말씀으로 지은 찬송은 앱에 든 목록(새찬송가 181곡)에 없어요.', context: ctx);
    }
    return HelperAnswer(
      kind: 'hymn',
      text: '$name $ch${_unit(book)} 말씀에 바탕을 둔 찬송이에요. 누르면 근거 말씀과 함께 열려요.',
      source: '찬송 목록 (새찬송가)', extras: ex, context: ctx,
    );
  }

  /// 이어 묻는 말인지. 앞 답에 기대는 짧은 말만 알아듣는다 ('은혜가 무슨 뜻이야'처럼 알맹이가 있으면 아니다).
  static ({String type, int a, int b})? followUpOf(String question) {
    // '~'는 숫자 사이('16~18절')에 있을 때만 남긴다
    // 띄어 쓴 '1 ~ 3절'도 읽도록 빈칸을 먼저 지운 뒤 '~'를 본다
    var c = question.replaceAll(RegExp(r'\s'), '').replaceAll(RegExp(r'''[?!.,"'“”‘’]|(?<!\d)~|~(?!\d)'''), '');
    c = c.replaceFirst(RegExp(r'^(그럼|그러면|그리고|혹시)'), '');
    c = c.replaceFirst(
        RegExp(r'(좀)?(보여줘요?|보여주세요|읽어줘요?|읽어주세요|알려줘요?|알려주세요|찾아줘요?|해줘요?|해주세요|있어요?|있나요|있을까요?|뭐야|뭐예요|뭔가요|인가요|이에요|예요|이야|요)$'),
        '');
    // 끝의 토씨를 뗀 꼴도 본다. 다만 '전·뒤·앞' 한 글자만 남을 때는 '은/는'만 뗀다 —
    // '전도'·'전가'를 '전'(앞 절)으로, '뒤가'를 '뒤'로 읽지 않게.
    final bare = c.replaceFirst(RegExp(r'(은|는|도|이|가|을|를)$'), '');
    final oneLetterMove = bare.length == 1 && '전뒤앞'.contains(bare) && !RegExp(r'(은|는)$').hasMatch(c);
    final forms = {c, if (!oneLetterMove) bare}; // '뜻이'·'장을'·'책이'는 그대로 알아듣는다
    bool has(String pattern) => forms.any(RegExp(pattern).hasMatch);
    const obj = r'^(이|그|이거|그거|이게|그게|이건|그건|방금|위)?(말씀|절|구절|장|본문)?(의|에대한|에관한|은|는|이)?';

    for (final f in forms) {
      // 절 번호는 세 자리까지 (긴 숫자는 int.parse가 터진다)
      final m = RegExp(r'^(\d{1,3})(?:[-~–](\d{1,3}))?절$').firstMatch(f);
      if (m != null) {
        final a = int.parse(m[1]!);
        return (type: 'verse', a: a, b: m[2] == null ? a : int.parse(m[2]!));
      }
    }
    String? type;
    if (has(r'^(그|이)?(다음|이어서|계속|뒤|뒷)(절|구절|말씀)?$')) {
      type = 'next';
    } else if (has(r'^(그|이)?(앞|이전|전)(절|구절|말씀)?$')) {
      type = 'prev';
    } else if (has(r'^(더|더많이|(다른|또다른|더)(말씀|절|구절)(더)?)$')) {
      type = 'more';
    } else if (has('$obj(주석|풀이|해설|설명|무슨뜻|무슨말|무슨의미|뜻|의미)\$')) {
      type = 'commentary';
    } else if (has('$obj(찬송가|찬송|찬양|노래)\$')) {
      type = 'hymn';
    } else if (has('$obj(어린이이야기|어린이성경|이야기)\$')) {
      type = 'story';
    } else if (has(r'^(이|그)?장(전체|전부|처음|첫머리)?$')) {
      type = 'chapter';
    } else if (has(r'^(이|그)?책(은|이)?(어떤책|무슨책|소개|누가썼어|저자)?$')) {
      type = 'book';
    }
    // '찬양이 뭐예요?'는 낱말의 뜻을 묻는 말이다
    if ((type == 'hymn' || type == 'story') && RegExp(r'뭐|무엇|뭔').hasMatch(question)) return null;
    return type == null ? null : (type: type, a: 0, b: 0);
  }

  Future<HelperAnswer?> _followUp(({String type, int a, int b}) f, HelperContext? prev) async {
    if (f.type == 'more') {
      final word = prev?.word;
      if (word == null) return null;
      final found = await VerseSearch.search(version, word);
      final next = found.skip(prev!.shown).take(3).toList();
      if (next.isEmpty) {
        return HelperAnswer(kind: 'none', text: '‘$word’${_iGa(word)} 든 절은 모두 보여 드렸어요.', searchQuery: word);
      }
      final shown = prev.shown + next.length;
      return HelperAnswer(
        kind: 'verses',
        text: '‘$word’${_iGa(word)} 든 절을 더 찾았어요. (${found.length}개 가운데 $shown개째)',
        source: '성경 본문',
        verses: [for (final h in next) HelperVerse(h.bookKey, h.chapter, h.verse, h.verse, h.text.trim())],
        searchQuery: word,
        context: HelperContext(word: word, shown: shown),
        followUps: shown < found.length ? const ['더 보여 줘'] : const [],
      );
    }
    if (prev == null || !prev.hasRef) {
      return const HelperAnswer(
        kind: 'none',
        text: '어느 말씀인지 먼저 알려 주세요. 구절을 보여 드린 뒤에는 ‘다음 절’, ‘주석 보여 줘’처럼 이어서 물을 수 있어요.',
        followUps: ['요 3:16 보여 줘', '시편 23편 보여 줘'],
      );
    }
    final book = prev.book!, ch = prev.chapter;
    final name = _name(book);
    final vs = await _chapter(book, ch);
    final count = vs.length;
    // [from]절부터 글이 있는 첫 절 ~ 거기서 n절 (합쳐져 비어 있는 절은 건너뛴다). 없으면 null.
    (int, int)? span(List<String> list, int from, int n) {
      var a = from;
      while (a <= list.length && list[a - 1].trim().isEmpty) {
        a++;
      }
      if (a > list.length) return null;
      var b = (a + n - 1).clamp(a, list.length);
      while (b > a && list[b - 1].trim().isEmpty) {
        b--;
      }
      return (a, b);
    }

    switch (f.type) {
      case 'next':
        final n = (prev.v2 - prev.v1 + 1).clamp(1, 3);
        final here = span(vs, prev.v2 + 1, n);
        if (here != null) return _refAnswer(book, ch, here.$1, here.$2, lead: '이어지는 말씀이에요.');
        if (ch < _chapterCount(book)) {
          final there = span(await _chapter(book, ch + 1), 1, n); // 다음 장의 절 수를 넘지 않게
          if (there != null) {
            return _refAnswer(book, ch + 1, there.$1, there.$2,
                lead: '$name $ch${_unit(book)}은 거기까지예요. ${ch + 1}${_unit(book)}으로 이어져요.');
          }
        }
        return HelperAnswer(kind: 'none', text: '$name의 마지막 절이에요.', context: prev);
      case 'prev':
        var p = prev.v1 - 1;
        if (p > count) p = count;
        while (p >= 1 && vs[p - 1].trim().isEmpty) {
          p--;
        }
        if (p >= 1) return _refAnswer(book, ch, p, p, lead: '바로 앞 절이에요.');
        return HelperAnswer(kind: 'none', text: '$name $ch${_unit(book)}의 첫 절이에요.', context: prev);
      case 'verse':
        if (f.a < 1 || f.a > count) {
          return HelperAnswer(kind: 'none', text: '$name $ch${_unit(book)}은 $count절까지 있어요.', context: prev);
        }
        return _refAnswer(book, ch, f.a, f.b.clamp(f.a, count));
      case 'commentary':
        return _commentaryAnswer(book, ch, prev.v1, prev.v2);
      case 'hymn':
        return _hymnAnswer(book, ch, v1: prev.v1, v2: prev.v2);
      case 'story':
        final ex = await _stories(book, ch, max: 3);
        return HelperAnswer(
          kind: ex.isEmpty ? 'none' : 'story',
          text: ex.isEmpty ? '$name $ch${_unit(book)}을 다룬 어린이 이야기는 아직 없어요.' : '$name $ch${_unit(book)}을 다룬 어린이 이야기예요.',
          source: ex.isEmpty ? null : '어린이 성경 (보물이 쓴 이야기)', extras: ex, context: prev,
        );
      case 'chapter':
        return _chapterAnswer(book, ch);
      case 'book':
        return _bookAnswer(book);
    }
    return null;
  }

  /// 물음 속의 책 이름 — 띄어 쓴 낱말이 책 이름이거나 '책 이름(+서)+토씨'일 때만.
  /// 글자가 들어 있기만 하면 맞추던 때는 '요나단'이 요나, '돌아가신'이 아가, '미가엘'이 미가가 되었다.
  static String? bookIn(String q) {
    final s = q.replaceAll(RegExp(r'''[?!.,~"'“”‘’]'''), ' ');
    const tail = r'서?(?:이라는|라는|이란|란|에서|에는|은요|는요|은|는|이|가|의|을|를|도|에)?(?=\s|$)';
    for (final b in BookSelectPage.allBooks) {
      final key = b['key'] as String;
      for (final name in {BibleBookNames.get(key, AppLocale.current), b['name'] as String}) {
        if (name.isEmpty) continue;
        if (RegExp('(?:^|\\s)${RegExp.escape(name)}$tail', caseSensitive: false).hasMatch(s)) return key;
      }
    }
    return null;
  }

  /// [prev]는 바로 앞 답의 context — 이어 묻는 말을 알아듣는 데 쓴다.
  Future<HelperAnswer> answer(String question, {HelperContext? prev}) async {
    final q = question.trim();
    if (q.isEmpty) return const HelperAnswer(kind: 'none', text: '무엇이 궁금한지 적어 주세요.');

    // ── 인사·도움말 ──
    if (RegExp(r'^(안녕|하이|hello|hi|반가)').hasMatch(q.toLowerCase()) ||
        RegExp(r'(뭘|무엇을|뭐) ?(할 수|도와|물어)|도움말|사용법|어떻게 써').hasMatch(q)) {
      return const HelperAnswer(
        kind: 'hello',
        text: '안녕하세요, 보물 도우미예요. 이 앱에 든 성경 본문·사전·책 소개·주석·찬송·어린이 이야기와 내 메모에서 찾아 답해 드려요.\n'
            '구절을 본 뒤에는 ‘다음 절’, ‘주석 보여 줘’처럼 이어서 물을 수 있어요.',
        followUps: kHelperStarters,
      );
    }

    // ── 이어 묻기 ('다음 절', '주석 보여 줘', '17절은?') ──
    final follow = followUpOf(q);
    if (follow != null) {
      final a = await _followUp(follow, prev);
      if (a != null) return a;
    }

    // ── 내 메모 ('내 메모에서 은혜 찾아 줘') ──
    final memoCue = RegExp(r'((내|나의) ?(말씀)?메모|말씀메모)(에서|에는|에|를|을|은|는|중에)?|내가 ?(쓴|적은)');
    if (memoCue.hasMatch(q)) {
      final rest = q.replaceAll(memoCue, ' ').replaceAll(RegExp(r'(^|\s)(메모|글|것)(에서|에|를|을|은|는)?(?=\s|$)'), ' ');
      final word = keywords(rest).firstOrNull ?? '';
      if (memos == null) {
        return const HelperAnswer(kind: 'none', text: '지금은 메모를 찾아볼 수 없어요.');
      }
      List<HelperMemo> found;
      try {
        found = memos!(word);
      } catch (_) {
        found = const [];
      }
      if (found.isEmpty) {
        return HelperAnswer(
          kind: 'none',
          text: word.isEmpty ? '아직 쓴 말씀메모가 없어요. 본문에서 절을 누르고 ‘말씀메모’로 적어 보세요.' : '내 메모에서는 ‘$word’${_eulReul(word)} 찾지 못했어요.',
        );
      }
      return HelperAnswer(
        kind: 'memo',
        text: word.isEmpty ? '쓴 메모가 ${found.length}건 있어요.' : '내 메모에서 ‘$word’${_iGa(word)} 든 글을 ${found.length}건 찾았어요.',
        source: '내 말씀메모',
        extras: [
          for (final m in found.take(5))
            HelperExtra(
              type: 'memo', label: m.verses.isEmpty ? '내 메모' : '내 메모 · ${m.verses}',
              title: m.title, body: _clip(m.body, 120), id: m.id,
            ),
        ],
      );
    }

    // ── 곳 ('베들레헴이 어디예요?', '에베소 지도') — 성경 지도에 있는 곳만 ──
    if (RegExp(r'어디|어느 ?쪽|위치|지도(?!자)').hasMatch(q)) {
      final a = await _placeAnswer(q);
      if (a != null) return a;
    }

    final hasDefCue = _defCue.hasMatch(q);

    // ── 책 ('로마서는 어떤 책', '시편은 몇 장', '창세기 누가 썼어') ──
    final bookCue = RegExp(r'어떤 책|무슨 책|몇 ?장|몇 ?편|누가 썼|저자|쓴 사람|언제 쓰|기록 연대|소개|줄거리|내용|주제');
    if (bookCue.hasMatch(q)) {
      final key = bookIn(q);
      if (key != null) return _bookAnswer(key);
    }

    // ── 구절 ('요 3:16 보여 줘', '시편 23편', '요 3:16 주석', '시편 23편 찬송') ──
    final wantsCommentary = RegExp(r'주석|풀이|해설').hasMatch(q);
    final wantsHymn = RegExp(r'찬송|찬양').hasMatch(q);
    var refText = q.replaceAll(RegExp(r'[?!.~]'), ' ');
    for (final f in [
      '보여 주세요', '보여주세요', '보여 줘', '보여줘', '읽어 줘', '읽어줘', '찾아 줘', '찾아줘', '알려 줘', '알려줘', '말씀', '구절', '좀',
      '주석', '풀이', '해설', '찬송가', '찬송', '찬양', '있어요', '있나요', '있어',
    ]) {
      refText = refText.replaceAll(f, ' ');
    }
    final ref = VerseSearch.parse(refText.replaceAll(RegExp(r'\s+'), ' ').trim());
    if (ref != null && (RegExp(r'\d').hasMatch(q) || !hasDefCue)) {
      // 그 장에 없는 절(요 3:99, 몬 30, 요 3:16-99)은 본문이든 주석이든 찬송이든 먼저 없다고 말한다.
      // parse는 장만 보므로 여기서 장을 읽어 절 수를 본다. 이어 묻기의 자리(prev)는 그대로 둔다 —
      // 없는 절이 자리로 남으면 '앞 절'·'다음 절'이 엉뚱한 절을 '바로 앞 절'이라며 보여 준다.
      final v1 = ref.verse;
      if (v1 != null) {
        final count = (await _chapter(ref.bookKey, ref.chapter)).length;
        final last = ref.lastVerse ?? ref.endVerse ?? v1;
        if (count > 0 && (v1 > count || last > count)) {
          final name = _name(ref.bookKey);
          final unit = _unit(ref.bookKey);
          return HelperAnswer(
            kind: 'none',
            text: '$name ${ref.chapter}$unit은 $count절까지 있어요. '
                '${v1 > count ? '$v1절' : '$last절'}은 없는 절이에요. 장과 절을 다시 확인해 주세요.',
            context: prev,
            followUps: ['$name ${ref.chapter}$unit 보여 줘'],
          );
        }
      }
      if (wantsCommentary) return _commentaryAnswer(ref.bookKey, ref.chapter, ref.verse, ref.endVerse ?? ref.verse);
      if (wantsHymn) return _hymnAnswer(ref.bookKey, ref.chapter, v1: ref.verse);
      if (ref.verse != null) return _refAnswer(ref.bookKey, ref.chapter, ref.verse!, ref.endVerse ?? ref.verse!); // '요 3:16-18'은 세 절 모두
      final head = await _chapterAnswer(ref.bookKey, ref.chapter);
      if (head != null) return head;
    }

    // ── 사람이 곁에서 도와야 하는 일 (형편별 말씀·낱말 찾기로 답하지 않는다) ──
    final care = careOf(q);
    if (care != null) {
      final v = await _verse('psalms', 34, 18, 18);
      return HelperAnswer(
        kind: 'care',
        text: care,
        source: '보물이 드리는 말 · 성경 본문',
        verses: [if (v != null) v],
      );
    }

    // ── 마음·형편 (뜻을 묻는 말이 아니면 먼저) ──
    final mood = moodOf(q);
    Future<HelperAnswer> moodAnswer(HelperMood m) async {
      final verses = <HelperVerse>[];
      for (final r in m.refs) {
        final s = splitRef(r);
        final v = await _verse(s.book, s.ch, s.v1, s.v2);
        if (v != null) verses.add(v);
      }
      return HelperAnswer(
        kind: 'mood',
        text: '${m.title} 함께 읽으면 좋은 말씀이에요.',
        source: '성경 본문 · 보물이 고른 말씀',
        verses: verses,
        followUps: const ['슬플 때 읽을 말씀', '감사할 때 읽을 말씀', '결정을 앞두고 읽을 말씀']
            .where((f) => moodOf(f) != m).take(2).toList(),
      );
    }

    // '아이가 아플 때 어디를 읽어야 해요'의 '어디'는 뜻을 묻는 말이 아니라 읽을 말씀을 찾는 말이다
    final asksWhatToRead = RegExp(r'어디(를|서|에서|부터)? ?(읽|봐|보|찾|펴)|(읽|볼|찾을|펼|펴 볼) ?(말씀|구절|곳|데|성경)').hasMatch(q) &&
        !RegExp(r'뜻|의미|이란|란 |누구').hasMatch(q);
    if (mood != null && (!hasDefCue || asksWhatToRead)) return moodAnswer(mood);

    // ── 낱말·사람·곳 → 사전, 그리고 본문에 나오는 곳 ──
    final keys = keywords(q);
    SearchHit? best;
    String? bestKey;
    var related = <SearchHit>[];
    for (final k in keys.take(5)) {
      final hits = await searchAll(k);
      final strong = hits.where((h) => h.score >= 2 && h.detail.trim().isNotEmpty).toList();
      if (strong.isEmpty) continue;
      if (best == null || strong.first.score > best.score) {
        best = strong.first;
        bestKey = k;
        related = strong.skip(1).take(5).toList();
      }
      if (best.score == 3) break;
    }
    final word = bestKey ?? (keys.isEmpty ? q : keys.first);
    // 사전에서 찾았으면 본문 찾기를 오래 기다리지 않는다 (처음엔 성경 전체를 읽느라 늦을 수 있다)
    var found = const <VerseHit>[];
    if (word.length >= 2) {
      final all = VerseSearch.search(version, word);
      found = best == null
          ? await all
          : await all.timeout(const Duration(seconds: 4), onTimeout: () => const <VerseHit>[]);
    }
    final top = [for (final h in found.take(3)) HelperVerse(h.bookKey, h.chapter, h.verse, h.verse, h.text.trim())];
    final note = found.isEmpty ? null : '본문에는 ‘$word’${_iGa(word)} 든 절이 ${found.length}개 있어요.';

    // 같은 낱말이 든 찬송·어린이 이야기·내 메모도 곁들인다
    final extras = <HelperExtra>[];
    if (word.length >= 2) {
      extras.addAll([
        for (final h in await HymnService().all())
          if (h.title.contains(word) && h.refs.isNotEmpty)
            HelperExtra(
              type: 'hymn', label: '찬송 · 새찬송가 ${h.number}장', title: h.title,
              body: '근거 말씀 ${_name(h.refs.first.book)} ${h.refs.first.chapter}:${h.refs.first.v1}',
              book: h.refs.first.book, chapter: h.refs.first.chapter, verse: h.refs.first.v1,
            ),
      ].take(1));
      extras.addAll([
        for (final (i, s) in (await KidsStory.loadAll()).indexed)
          if (s.title.contains(word)) _storyExtra(s, i),
      ].take(1));
      extras.addAll(_memos(word));
    }
    final extrasNote = extras.isEmpty ? null : '‘$word’${_iGa(word)} 든 다른 자료';
    final ctx = found.isEmpty ? null : HelperContext(word: word, shown: top.length);
    final more = found.length > top.length ? const ['더 보여 줘'] : const <String>[];

    if (best != null) {
      return HelperAnswer(
        extras: extras, extrasNote: extrasNote, context: ctx, followUps: more,
        kind: 'word',
        text: '‘${best.title}’${_eulReul(best.title)} 찾았어요.',
        source: best.kind,
        title: best.title,
        body: _clip(best.detail),
        onOpen: best.onTap,
        verses: top,
        versesNote: note,
        related: related,
        searchQuery: word,
      );
    }
    if (mood != null) return moodAnswer(mood);
    if (top.isEmpty && extras.isNotEmpty) {
      return HelperAnswer(
        kind: 'word', text: '사전과 본문에는 없지만, 다른 자료에서 ‘$word’${_eulReul(word)} 찾았어요.',
        extras: extras, searchQuery: word,
      );
    }
    if (top.isNotEmpty) {
      return HelperAnswer(
        kind: 'verses',
        text: '사전에는 ‘$word’ 항목이 없지만, 본문에서는 찾았어요.',
        source: '성경 본문', verses: top, versesNote: note, searchQuery: word,
        extras: extras, extrasNote: extrasNote, context: ctx, followUps: more,
      );
    }
    return const HelperAnswer(
      kind: 'none',
      text: '이 앱에 든 자료에서는 찾지 못했어요. 지어내서 답하지는 않을게요.\n낱말을 바꾸거나 이렇게 물어봐 주세요.',
      followUps: kHelperStarters,
    );
  }

  static bool _hasBatchim(String s) {
    if (s.isEmpty) return false;
    final c = s.runes.last;
    return c >= 0xAC00 && c <= 0xD7A3 && (c - 0xAC00) % 28 != 0;
  }

  static String _iGa(String s) => _hasBatchim(s) ? '이' : '가';
  static String _eulReul(String s) => _hasBatchim(s) ? '을' : '를';
  static String _eunNeun(String s) => _hasBatchim(s) ? '은' : '는';
}
