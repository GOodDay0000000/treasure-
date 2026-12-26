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
      expect(m.refs.length, greaterThanOrEqualTo(3), reason: m.title);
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
}
