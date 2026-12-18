// lib/services/helper_service.dart
//
// 보물 도우미 1단계 (2026-12-18, 사용자 결정): 묻는 말을 알아듣고 **앱에 든 자료에서만** 찾아 대화처럼 답한다.
// AI 모델이 아니다 — 글을 지어내지 않고, 답마다 어디서 왔는지(사전·책 소개·본문)를 밝힌다. 폰 안에서만 돌고 인터넷이 필요 없다.
// 알아듣는 것: ① 구절('요 3:16 보여줘') ② 책('로마서는 어떤 책이야', '시편은 몇 장') ③ 뜻·사람·곳('은혜가 뭐야', '다윗은 누구')
//             ④ 마음·형편('두려울 때 읽을 말씀') ⑤ 그 밖의 낱말 → 사전과 본문에서 찾기. 못 찾으면 못 찾았다고 말한다.
// 형편별 말씀은 풀이 없이 본문 그대로 보여 준다 (test/helper_test.dart가 장·절을 검사).

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../l10n/app_strings.dart';
import '../pages/book_select_page.dart';
import '../pages/dictionary_catalog.dart' show SearchHit;
import 'book_info_service.dart';
import 'verse_search_service.dart';

class HelperVerse {
  final String book;
  final int chapter, v1, v2;
  final String text;
  const HelperVerse(this.book, this.chapter, this.v1, this.v2, this.text);
  String get label =>
      '${BibleBookNames.get(book, AppLocale.current)} $chapter:${v1 == v2 ? '$v1' : '$v1–$v2'}';
}

class HelperAnswer {
  final String kind; // ref | book | word | mood | verses | hello | none
  final String text; // 도우미의 말
  final String? source; // 어디서 찾았는지
  final String? title, body; // 찾은 글 (사전 항목·책 소개)
  final void Function()? onOpen; // 그 글 자세히
  final List<HelperVerse> verses;
  final String? versesNote; // 말씀 묶음 위의 한 줄
  final List<SearchHit> related;
  final String? searchQuery; // '검색 결과 모두 보기'에 쓸 말
  final List<String> followUps; // 이어서 물어볼 만한 말
  const HelperAnswer({
    required this.kind, required this.text, this.source, this.title, this.body, this.onOpen,
    this.verses = const [], this.versesNote, this.related = const [], this.searchQuery,
    this.followUps = const [],
  });
}

class HelperMood {
  final String title; // '두려울 때'
  final List<String> cues;
  final List<String> refs; // 'isaiah 41:10', 'philippians 4:6-7'
  const HelperMood(this.title, this.cues, this.refs);
}

const kHelperMoods = <HelperMood>[
  HelperMood('두렵고 불안할 때', ['두려', '두렵', '무서', '무섭', '겁이', '겁나', '불안', '걱정', '염려'],
      ['isaiah 41:10', 'psalms 56:3', 'joshua 1:9', '2timothy 1:7', 'philippians 4:6-7', 'psalms 23:4']),
  HelperMood('슬프고 위로가 필요할 때', ['슬프', '슬플', '슬픔', '슬퍼', '위로', '눈물', '울고', '우울', '상처', '마음이 아'],
      ['psalms 34:18', 'matthew 5:4', '2corinthians 1:3-4', 'psalms 30:5', 'revelation 21:4']),
  HelperMood('지치고 힘들 때', ['힘들', '힘든', '힘이 없', '지쳤', '지칠', '지친', '피곤', '쉬고', '무거', '포기', '낙심', '번아웃'],
      ['matthew 11:28', 'isaiah 40:31', 'galatians 6:9', '2corinthians 4:16', 'psalms 55:22']),
  HelperMood('외로울 때', ['외로', '외롭', '혼자', '버림'],
      ['deuteronomy 31:6', 'psalms 27:10', 'isaiah 49:15', 'matthew 28:20', 'hebrews 13:5']),
  HelperMood('감사할 때', ['감사', '고마'],
      ['1thessalonians 5:16-18', 'psalms 107:1', 'psalms 100:4', 'colossians 3:17', 'psalms 103:1-2']),
  HelperMood('기쁠 때', ['기쁠', '기쁨', '기뻐', '기쁜', '즐거'],
      ['philippians 4:4', 'psalms 118:24', 'habakkuk 3:17-18']),
  HelperMood('화가 나거나 용서가 어려울 때', ['화가', '화날', '화나', '분노', '미워', '미움', '밉', '용서'],
      ['ephesians 4:26', 'proverbs 15:1', 'ephesians 4:32', 'colossians 3:13', 'matthew 6:14']),
  HelperMood('잘못해서 마음이 무거울 때', ['죄책', '죄를 지', '죄 지', '회개', '잘못'],
      ['1john 1:9', 'psalms 51:10', 'romans 8:1', 'isaiah 1:18']),
  HelperMood('결정을 앞두고 길을 구할 때', ['결정', '선택', '진로', '인도', '어떻게 해야', '갈 길', '지혜가 필요', '지혜를 구'],
      ['proverbs 3:5-6', 'james 1:5', 'psalms 119:105', 'proverbs 16:9', 'psalms 37:5']),
  HelperMood('몸이 아플 때', ['아플', '아파', '아픈', '병들', '병이', '치유', '낫게', '건강'],
      ['jeremiah 17:14', 'psalms 103:2-3', 'james 5:15', 'isaiah 53:5']),
  HelperMood('잠이 안 오고 평안이 필요할 때', ['잠이', '잠 못', '불면', '평안', '평화', '평강'],
      ['psalms 4:8', 'john 14:27', 'isaiah 26:3', 'philippians 4:7']),
  HelperMood('돈과 쓸 것이 걱정될 때', ['돈이', '돈 때문', '돈 걱정', '가난', '재정', '물질', '빚'],
      ['philippians 4:19', 'matthew 6:33', 'hebrews 13:5', '1timothy 6:10']),
  HelperMood('유혹과 시험을 만날 때', ['유혹', '시험에 들', '시험을 이', '시험을 만'],
      ['1corinthians 10:13', 'james 1:12', 'matthew 26:41']),
  HelperMood('믿음이 흔들릴 때', ['의심', '믿음이 약', '믿음이 없', '믿음이 흔들', '믿어지지'],
      ['mark 9:24', 'hebrews 11:1', 'romans 10:17', 'john 20:29']),
  HelperMood('기도하고 싶을 때', ['기도하고', '기도할', '기도가', '기도 응답', '응답'],
      ['matthew 7:7', 'jeremiah 33:3', 'philippians 4:6', '1john 5:14', 'psalms 145:18']),
  HelperMood('죽음 앞에서 소망이 필요할 때', ['죽음', '죽으면', '돌아가', '장례', '천국', '소망', '세상을 떠'],
      ['john 11:25-26', 'john 14:1-3', '1thessalonians 4:13-14', 'revelation 21:4']),
  HelperMood('가정과 자녀를 위해', ['자녀', '아이를', '아이가', '부모', '가정', '가족'],
      ['proverbs 22:6', 'psalms 127:3', 'exodus 20:12', 'joshua 24:15']),
  HelperMood('새로 시작할 때', ['새해', '시작', '새로운', '새 출발', '입학', '첫 출근'],
      ['isaiah 43:19', '2corinthians 5:17', 'lamentations 3:22-23', 'proverbs 16:3']),
  HelperMood('사랑에 대하여', ['사랑'],
      ['1corinthians 13:4-5', '1john 4:8', 'john 3:16', 'romans 5:8', 'john 13:34']),
];

const kHelperStarters = ['은혜가 뭐예요?', '두려울 때 읽을 말씀', '다윗은 누구예요?', '요 3:16 보여 줘', '로마서는 어떤 책이에요?'];

class HelperService {
  /// 사전·주제·배경·원어·통계에서 찾기 (DictionaryCatalog.searchAll)
  final Future<List<SearchHit>> Function(String) searchAll;
  final String version;
  const HelperService({required this.searchAll, required this.version});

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

  static HelperMood? moodOf(String question) {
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

  Future<HelperVerse?> _verse(String book, int ch, int v1, int v2) async {
    final vs = await _chapter(book, ch);
    final text = [
      for (var v = v1; v <= v2 && v <= vs.length; v++) vs[v - 1].trim()
    ].where((t) => t.isNotEmpty).join(' ');
    return text.isEmpty ? null : HelperVerse(book, ch, v1, v2, text);
  }

  static String _clip(String s, [int max = 300]) {
    s = s.trim();
    if (s.length <= max) return s;
    final cut = s.substring(0, max);
    // 문장이 끝나는 마침표에서 끊는다 ('유다 '처럼 낱말 가운데의 '다'에서 끊지 않게)
    final end = cut.lastIndexOf(RegExp(r'[.!?]\)?\s'));
    return end > max * 0.5 ? cut.substring(0, end + 1) : '${cut.trimRight()}…';
  }

  Future<HelperAnswer> answer(String question) async {
    final q = question.trim();
    if (q.isEmpty) return const HelperAnswer(kind: 'none', text: '무엇이 궁금한지 적어 주세요.');

    // ── 인사·도움말 ──
    if (RegExp(r'^(안녕|하이|hello|hi|반가)').hasMatch(q.toLowerCase()) ||
        RegExp(r'(뭘|무엇을|뭐) ?(할 수|도와|물어)|도움말|사용법|어떻게 써').hasMatch(q)) {
      return const HelperAnswer(
        kind: 'hello',
        text: '안녕하세요, 보물 도우미예요. 이 앱에 든 성경 본문·사전·책 소개·주석에서 찾아 답해 드려요.\n'
            '이렇게 물어보세요.',
        followUps: kHelperStarters,
      );
    }

    final hasDefCue = _defCue.hasMatch(q);

    // ── 책 ('로마서는 어떤 책', '시편은 몇 장', '창세기 누가 썼어') ──
    final bookCue = RegExp(r'어떤 책|무슨 책|몇 ?장|몇 ?편|누가 썼|저자|쓴 사람|언제 쓰|기록 연대|소개|줄거리|내용|주제');
    if (bookCue.hasMatch(q)) {
      for (final b in BookSelectPage.allBooks) {
        final key = b['key'] as String;
        final name = BibleBookNames.get(key, AppLocale.current);
        final ko = b['name'] as String;
        if (!q.contains(name) && !q.contains(ko)) continue;
        final info = (await BookInfoService().loadAll())[key];
        final chapters = b['chapters'] as int;
        final unit = key == 'psalms' ? '편' : '장';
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
    }

    // ── 구절 ('요 3:16 보여 줘', '시편 23편') ──
    var refText = q.replaceAll(RegExp(r'[?!.~]'), ' ');
    for (final f in ['보여 주세요', '보여주세요', '보여 줘', '보여줘', '읽어 줘', '읽어줘', '찾아 줘', '찾아줘', '알려 줘', '알려줘', '말씀', '구절', '좀']) {
      refText = refText.replaceAll(f, ' ');
    }
    final ref = VerseSearch.parse(refText.replaceAll(RegExp(r'\s+'), ' ').trim());
    if (ref != null && (RegExp(r'\d').hasMatch(q) || !hasDefCue)) {
      final name = BibleBookNames.get(ref.bookKey, AppLocale.current);
      if (ref.verse != null) {
        final v = await _verse(ref.bookKey, ref.chapter, ref.verse!, ref.verse!);
        if (v != null) {
          return HelperAnswer(
            kind: 'ref', text: '${v.label} 말씀이에요.', source: '성경 본문', verses: [v],
            followUps: ['$name ${ref.chapter}장 보여 줘'],
          );
        }
        return HelperAnswer(kind: 'none', text: '$name ${ref.chapter}장에는 ${ref.verse}절이 없어요. 장과 절을 다시 확인해 주세요.');
      }
      final first = <HelperVerse>[];
      for (var v = 1; v <= 3; v++) {
        final x = await _verse(ref.bookKey, ref.chapter, v, v);
        if (x != null) first.add(x);
      }
      if (first.isNotEmpty) {
        return HelperAnswer(
          kind: 'ref',
          text: '$name ${ref.chapter}${ref.bookKey == 'psalms' ? '편' : '장'}의 첫머리예요. 누르면 본문이 펴져요.',
          source: '성경 본문', verses: first,
          followUps: ['$name은 어떤 책이에요?'],
        );
      }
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

    if (mood != null && !hasDefCue) return moodAnswer(mood);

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

    if (best != null) {
      return HelperAnswer(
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
    if (top.isNotEmpty) {
      return HelperAnswer(
        kind: 'verses',
        text: '사전에는 ‘$word’ 항목이 없지만, 본문에서는 찾았어요.',
        source: '성경 본문', verses: top, versesNote: note, searchQuery: word,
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
}
