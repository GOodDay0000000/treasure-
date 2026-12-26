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
  final String kind; // ref | book | word | mood | verses | commentary | hymn | story | memo | hello | none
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
