// lib/services/verse_numbering.dart
//
// 절 번호 맞추기.
// 교차 참조(OpenBible.info)와 주석(영어 원전)은 KJV 절 번호를 쓴다.
// 개역한글(korv)·和合本(chiun)은 몇 곳에서 번호가 다르거나, 두 절을 한 절에 합쳐 적거나,
// KJV에만 있는 절이 비어 있다. 그 자리를 그대로 이으면 엉뚱한 말씀에 참조·주석이 붙는다.
//
// 여기에는 두 본문을 나란히 놓고 읽어서 확인한 자리만 적는다 (2026-12-26, assets/bible/korv·kjv·chiun).
// 확인하지 못한 자리는 적지 않는다 — 그런 자리는 화면에서 보이지 않게 한다 (isBlankText).
// 찾는 법: 1,189장의 절 수와 빈 절을 세어 다른 장을 모두 보고,
// 흔히 알려진 사본 차이 절(마 17:21 · 막 7:16 · 행 24:7 · 요일 5:7 등)을 따로 읽어 봄.
// 절 수가 같고 빈 절도 없는 장의 낱말 단위 대조는 하지 않았다 (사람 감수로 남김).

/// 이 번역본에서의 절 범위 (lo == hi 면 한 절).
class VerseSpan {
  final int lo;
  final int hi;
  const VerseSpan(this.lo, [int? hi]) : hi = hi ?? lo;

  bool covers(int verse) => verse >= lo && verse <= hi;

  /// '13' 또는 '14–15'
  String get label => lo == hi ? '$lo' : '$lo–$hi';

  @override
  bool operator ==(Object other) =>
      other is VerseSpan && other.lo == lo && other.hi == hi;

  @override
  int get hashCode => Object.hash(lo, hi);

  @override
  String toString() => 'VerseSpan($label)';
}

/// 한 장의 표.
class _Ch {
  /// KJV 절 → 이 번역본의 절 범위. null = 이 번역본 본문에 그 말씀이 없음.
  /// 여기 없는 절은 번호가 같다.
  final Map<int, VerseSpan?> map;

  /// 이 번역본에서 글이 비어 있는 절 (앞 절에 합쳐졌거나 본문에 없음). 표시를 달지 않는다.
  final Set<int> blank;

  const _Ch(this.map, [this.blank = const {}]);
}

/// 요한삼서 1장: KJV는 14절까지, 개역한글·和合本은 15절까지.
/// KJV 14 'But I trust I shall shortly see thee … Peace be to thee. Our friends salute thee. Greet the friends by name.'
///   = 개역한글 14 '속히 보기를 바라노니 또한 우리가 면대하여 말하리라' + 15 '평강이 네게 있을지어다 여러 친구가 네게 문안하느니라 …'
///   = 和合本 14 '但盼望快快地見你，我們就當面談論。' + 15 '願你平安。眾位朋友都問你安。…'
const _thirdJohn = _Ch({14: VerseSpan(14, 15)});

/// 요한일서 5장: KJV 7절(하늘에서 증거하는 세 분)은 개역한글·和合本에 없고,
/// KJV 6절 뒷부분 'And it is the Spirit that beareth witness, because the Spirit is truth.'가
///   개역한글 7 '증거하는 이는 성령이시니 성령은 진리니라' / 和合本 7 '並且有聖靈作見證，因為聖靈就是真理。'
/// 8절은 같다.
const _firstJohn5 = _Ch({6: VerseSpan(6, 7), 7: null});

/// 개역한글 (korv)
const _korv = <String, _Ch>{
  // ── 번호가 하나씩 다른 곳 ──────────────────────────────────
  // 고후 13장: 개역한글 11 끝에 '거룩하게 입맞춤으로 서로 문안하라'(KJV 12 'Greet one another with an holy kiss'),
  //   12 '모든 성도가 너희에게 문안하느니라'(KJV 13 'All the saints salute you'),
  //   13 '주 예수 그리스도의 은혜와 하나님의 사랑과 성령의 교통하심이 …'(KJV 14 'The grace of the Lord Jesus Christ …'), 14 빈 절.
  '2corinthians:13': _Ch(
      {12: VerseSpan(11), 13: VerseSpan(12), 14: VerseSpan(13)}, {14}),
  '3john:1': _thirdJohn,
  '1john:5': _firstJohn5,
  // 막 7장: KJV 15 뒷부분 'but the things which come out of him, those are they that defile the man'
  //   = 개역한글 16 '사람 안에서 나오는 것이 사람을 더럽게 하는 것이니라 하시고'.
  //   KJV 16 'If any man have ears to hear, let him hear.'는 개역한글에 없음.
  'mark:7': _Ch({15: VerseSpan(15, 16), 16: null}),
  // 행 24장: KJV 7 'But the chief captain Lysias came upon us …'는 개역한글에 없고,
  //   KJV 8 뒷부분 'by examining of whom thyself mayest take knowledge of all these things'
  //   = 개역한글 7 '당신이 친히 그를 심문하시면' + 8 '우리의 송사하는 이 모든 일을 아실 수 있나이다 하니'.
  'acts:24': _Ch({7: null, 8: VerseSpan(7, 8)}),
  // 계 12장: 개역한글 17 끝 '바다 모래 위에 섰더라'는 KJV 13:1 첫머리, 18은 빈 절. KJV에는 12:18이 없다.
  'revelation:12': _Ch({}, {18}),

  // ── 두 절을 앞 절에 합쳐 적은 곳 (뒤 절은 빈 절) ──────────────
  // 대상 16:12 '그 종 이스라엘의 후손 곧 택하신 야곱의 자손 너희는 …' = KJV 12 + 13 'O ye seed of Israel his servant …'
  '1chronicles:16': _Ch({13: VerseSpan(12, 13)}, {13}),
  // 삼상 30:30 '… 헤브론에 있는 자에게와 다윗과 그의 사람들의 왕래하던 모든 곳에 …' = KJV 30 + 31
  '1samuel:30': _Ch({31: VerseSpan(30, 31)}, {31}),
  // 신 6:18 '… 네 대적을 몰수히 네 앞에서 쫓아내리라 … 여호와의 말씀과 같으리라' = KJV 18 + 19
  'deuteronomy:6': _Ch({19: VerseSpan(18, 19)}, {19}),
  // 신 15:4 '네가 만일 … 말씀만 듣고 … 그 명령을 다 지켜 행하면 … 가난한 자가 없으리라' = KJV 4 + 5
  'deuteronomy:15': _Ch({5: VerseSpan(4, 5)}, {5}),
  // 신 30:9 '네가 … 말씀을 순종하여 이 율법 책에 기록된 그 명령과 규례를 지키고 … 돌아오면 …' = KJV 9 + 10
  'deuteronomy:30': _Ch({10: VerseSpan(9, 10)}, {10}),
  // 겔 24:4 '… 양떼에서 고른 것을 가지고 … 가마 밑에 나무를 쌓아 넣고 잘 삶되 …' = KJV 4 + 5
  'ezekiel:24': _Ch({5: VerseSpan(4, 5)}, {5}),
  // 사 7:8 '… 에브라임의 머리는 사마리아요 … 만일 너희가 믿지 아니하면 정녕히 굳게 서지 못하리라 …' = KJV 8 + 9
  'isaiah:7': _Ch({9: VerseSpan(8, 9)}, {9}),
  // 사 30:1 '… 바로의 세력 안에서 스스로 강하려 하며 애굽의 그늘에 피하려 하여 애굽으로 내려갔으되 …' = KJV 1 + 2
  'isaiah:30': _Ch({2: VerseSpan(1, 2)}, {2}),
  // 사 48:1 '… 거룩한 성 백성이라 칭하며 그 이름이 만군의 여호와이신 이스라엘의 하나님을 의지하면서 …' = KJV 1 + 2
  'isaiah:48': _Ch({2: VerseSpan(1, 2)}, {2}),
  // 렘 21:1 '… 바벨론 왕 느부갓네살이 우리를 치니 청컨대 너는 우리를 위하여 여호와께 간구하라 …' = KJV 1 + 2
  'jeremiah:21': _Ch({2: VerseSpan(1, 2)}, {2}),
  // 욥 31:33 '내가 언제 큰 무리를 두려워하며 족속의 멸시를 무서워함으로 잠잠하고 문에 나가지 아니하여 …' = KJV 33 + 34
  'job:31': _Ch({34: VerseSpan(33, 34)}, {34}),
  // 욥 35:10 '… 우리를 교육하시기를 땅의 짐승에게 하심보다 더하게 하시며 … 공중의 새에게 주심보다 …' = KJV 10 + 11
  'job:35': _Ch({11: VerseSpan(10, 11)}, {11}),
  // 수 2:12 '… 나의 부모와 남녀 형제와 무릇 그들에게 있는 모든 자를 살려주어 우리 생명을 죽는데서 건져내기로 …' = KJV 12 + 13
  'joshua:2': _Ch({13: VerseSpan(12, 13)}, {13}),
  // 시 72:19 '… 아멘 아멘 이새의 아들 다윗의 기도가 필하다' = KJV 19 + 20
  'psalms:72': _Ch({20: VerseSpan(19, 20)}, {20}),
  // 시 92:1 '지존자여 십현금과 비파와 수금의 정숙한 소리로 … 아침에 주의 인자하심을 나타내며 밤마다 …' = KJV 1 + 2 + 3
  'psalms:92': _Ch({2: VerseSpan(1, 2), 3: VerseSpan(1, 3)}, {2, 3}),
  // 시 105:5 '그 종 아브라함의 후손 곧 택하신 야곱의 자손 너희는 …' = KJV 5 + 6
  'psalms:105': _Ch({6: VerseSpan(5, 6)}, {6}),
  // 롬 9:1 '… 내게 큰 근심이 있는 것과 마음에 그치지 않는 고통이 있는 것을 …' = KJV 1 + 2
  'romans:9': _Ch({2: VerseSpan(1, 2)}, {2}),
  // 행 15:25 '… 우리 주 예수 그리스도의 이름을 위하여 생명을 아끼지 아니하는 자인 …' = KJV 25 + 26.
  //   15:34 'Notwithstanding it pleased Silas to abide there still.'은 개역한글에 없음 (33·35절에도 없음).
  'acts:15': _Ch({26: VerseSpan(25, 26), 34: null}, {26, 34}),

  // ── KJV에는 있고 개역한글 본문에는 없는 절 (빈 절 또는 '(없음)', 앞뒤 절에도 그 말씀이 없음) ──
  'matthew:17': _Ch({21: null}, {21}), // '(없음)' — Howbeit this kind goeth not out but by prayer and fasting.
  'matthew:18': _Ch({11: null}, {11}), // For the Son of man is come to save that which was lost.
  'matthew:23': _Ch({14: null}, {14}), // '(없음)' — … ye devour widows' houses …
  'mark:9': _Ch({44: null, 46: null}, {44, 46}), // Where their worm dieth not … (48절에만 있음)
  'mark:11': _Ch({26: null}, {26}), // But if ye do not forgive …
  'mark:15': _Ch({28: null}, {28}), // And the scripture was fulfilled …
  'luke:17': _Ch({36: null}, {36}), // Two men shall be in the field …
  'luke:23': _Ch({17: null}, {17}), // (For of necessity he must release one …)
  'acts:8': _Ch({37: null}, {37}), // And Philip said, If thou believest …
  'acts:28': _Ch({29: null}, {29}), // And when he had said these words, the Jews departed …
  'romans:16': _Ch({24: null}, {24}), // The grace of our Lord Jesus Christ be with you all. Amen.
};

/// 和合本 (chiun)
/// 和合本은 여러 곳에서 두 절(시 8:6–8은 세 절)을 한 문장으로 이어 옮겼다. 이 자료는 그 문장을 앞 절에 싣고
/// 뒤 절은 빈 절로 둔다 (예전에는 'a' 한 글자, 두 곳은 '併入上節'이었음 — tools/bible_check/fix_chiun_placeholders.py가 빈 절로 바꿈).
/// 2026-12-26: 71곳 모두 앞뒤 절을 KJV·개역한글과 나란히 읽어, 뒤 절의 말씀이 앞 절에 들어 있음을 확인했다
/// (자리마다의 근거 구절은 그 스크립트의 표에 있고, 스크립트가 본문에서 다시 찾아 검사한다).
/// 뒤 절에 합쳐진 곳은 없었다. 아래 표는 그 스크립트의 표와 같은 자리다 (test/content_chiun_test.dart가 맞춰 봄).
const _chiun = <String, _Ch>{
  '3john:1': _thirdJohn,
  '1john:5': _firstJohn5,

  // ── 두 절을 앞 절에 합쳐 적은 곳 (뒤 절은 빈 절) — KJV 뒤 절 → 和合本 '앞 절–뒤 절' ──
  '1chronicles:4': _Ch({18: VerseSpan(17, 18)}, {18}),
  '1chronicles:16': _Ch({13: VerseSpan(12, 13), 40: VerseSpan(39, 40)}, {13, 40}),
  '1samuel:25': _Ch({31: VerseSpan(30, 31)}, {31}),
  '2chronicles:30': _Ch({19: VerseSpan(18, 19)}, {19}),
  '2samuel:3': _Ch({10: VerseSpan(9, 10)}, {10}),
  'acts:1': _Ch({25: VerseSpan(24, 25)}, {25}),
  'acts:4': _Ch({30: VerseSpan(29, 30)}, {30}),
  'colossians:2': _Ch({21: VerseSpan(20, 21)}, {21}),
  'deuteronomy:4': _Ch({33: VerseSpan(32, 33)}, {33}),
  'deuteronomy:13': _Ch({13: VerseSpan(12, 13), 18: VerseSpan(17, 18)}, {13, 18}),
  'deuteronomy:15': _Ch({5: VerseSpan(4, 5)}, {5}),
  'deuteronomy:28': _Ch({14: VerseSpan(13, 14), 59: VerseSpan(58, 59)}, {14, 59}),
  'deuteronomy:29': _Ch({11: VerseSpan(10, 11)}, {11}),
  'deuteronomy:30': _Ch({10: VerseSpan(9, 10)}, {10}),
  'ecclesiastes:7': _Ch({28: VerseSpan(27, 28)}, {28}),
  'ephesians:6': _Ch({3: VerseSpan(2, 3)}, {3}),
  'esther:1': _Ch({14: VerseSpan(13, 14)}, {14}),
  'esther:8': _Ch({12: VerseSpan(11, 12)}, {12}),
  'exodus:38': _Ch({15: VerseSpan(14, 15)}, {15}),
  'ezekiel:16': _Ch({57: VerseSpan(56, 57)}, {57}),
  'ezekiel:18': _Ch({11: VerseSpan(10, 11)}, {11}),
  'ezekiel:39': _Ch({27: VerseSpan(26, 27)}, {27}),
  'genesis:24': _Ch({30: VerseSpan(29, 30)}, {30}),
  'hosea:12': _Ch({5: VerseSpan(4, 5)}, {5}),
  'isaiah:4': _Ch({4: VerseSpan(3, 4)}, {4}),
  'isaiah:65': _Ch({7: VerseSpan(6, 7)}, {7}),
  'jeremiah:34': _Ch({9: VerseSpan(8, 9), 19: VerseSpan(18, 19)}, {9, 19}),
  'jeremiah:43': _Ch({6: VerseSpan(5, 6)}, {6}),
  'job:10': _Ch({21: VerseSpan(20, 21)}, {21}),
  'job:38': _Ch({38: VerseSpan(37, 38), 40: VerseSpan(39, 40)}, {38, 40}),
  'joshua:3': _Ch({11: VerseSpan(10, 11)}, {11}),
  'joshua:21': _Ch({10: VerseSpan(9, 10)}, {10}),
  'judges:20': _Ch({28: VerseSpan(27, 28)}, {28}),
  'leviticus:3': _Ch({15: VerseSpan(14, 15)}, {15}),
  'luke:1': _Ch({2: VerseSpan(1, 2)}, {2}),
  'luke:2': _Ch({35: VerseSpan(34, 35)}, {35}),
  'luke:21': _Ch({30: VerseSpan(29, 30)}, {30}),
  'nehemiah:12': _Ch({29: VerseSpan(28, 29)}, {29}),
  'numbers:1': _Ch({21: VerseSpan(20, 21), 23: VerseSpan(22, 23), 25: VerseSpan(24, 25), 27: VerseSpan(26, 27), 29: VerseSpan(28, 29), 31: VerseSpan(30, 31), 33: VerseSpan(32, 33), 35: VerseSpan(34, 35), 37: VerseSpan(36, 37), 39: VerseSpan(38, 39), 41: VerseSpan(40, 41), 43: VerseSpan(42, 43), 46: VerseSpan(45, 46)}, {21, 23, 25, 27, 29, 31, 33, 35, 37, 39, 41, 43, 46}),
  'numbers:4': _Ch({40: VerseSpan(39, 40), 44: VerseSpan(43, 44), 48: VerseSpan(47, 48)}, {40, 44, 48}),
  'proverbs:23': _Ch({32: VerseSpan(31, 32)}, {32}),
  'proverbs:26': _Ch({19: VerseSpan(18, 19)}, {19}),
  'psalms:8': _Ch({7: VerseSpan(6, 7), 8: VerseSpan(6, 8)}, {7, 8}),
  'psalms:49': _Ch({9: VerseSpan(8, 9)}, {9}),
  'psalms:63': _Ch({6: VerseSpan(5, 6)}, {6}),
  'psalms:76': _Ch({9: VerseSpan(8, 9)}, {9}),
  'psalms:92': _Ch({3: VerseSpan(2, 3)}, {3}),
  'psalms:105': _Ch({6: VerseSpan(5, 6)}, {6}),
  'psalms:116': _Ch({19: VerseSpan(18, 19)}, {19}),
  'psalms:135': _Ch({2: VerseSpan(1, 2)}, {2}),
  'zephaniah:2': _Ch({2: VerseSpan(1, 2)}, {2}),
};

class VerseNumbering {
  VerseNumbering._();

  static const _tables = <String, Map<String, _Ch>>{
    'korv': _korv,
    'chiun': _chiun,
  };

  static _Ch? _ch(String version, String bookKey, int chapter) =>
      _tables[version]?['$bookKey:$chapter'];

  /// 이 장에 번호를 맞출 것이 있는 번역본이 하나라도 있는지.
  static bool chapterDiffers(String bookKey, int chapter) =>
      _tables.values.any((t) => t.containsKey('$bookKey:$chapter'));

  /// 이 번역본·이 장에 번호를 맞출 것이 있는지.
  static bool hasTable(String version, String bookKey, int chapter) =>
      _ch(version, bookKey, chapter) != null;

  /// 표에 적힌 모든 장 ('book:chapter') — 검사용.
  static Iterable<String> chaptersOf(String version) =>
      _tables[version]?.keys ?? const <String>[];

  /// KJV 절 → 이 번역본의 절 범위. null이면 이 번역본 본문에 그 말씀이 없다.
  static VerseSpan? fromKjv(
      String version, String bookKey, int chapter, int verse) {
    final ch = _ch(version, bookKey, chapter);
    if (ch == null || !ch.map.containsKey(verse)) return VerseSpan(verse);
    return ch.map[verse];
  }

  /// 이 번역본의 절 → 그 말씀이 든 KJV 절 번호들 (없으면 빈 목록).
  static List<int> toKjv(
      String version, String bookKey, int chapter, int verse) {
    final ch = _ch(version, bookKey, chapter);
    if (ch == null) return [verse];
    final out = <int>[
      if (!ch.map.containsKey(verse)) verse,
      for (final e in ch.map.entries)
        if (e.value != null && e.value!.covers(verse)) e.key,
    ]..sort();
    return out;
  }

  /// 이 절을 고르면 함께 다루게 되는 범위 — 합쳐진 절이면 '8–9'처럼 넓어진다.
  static VerseSpan sourceSpan(
      String version, String bookKey, int chapter, int verse) {
    var lo = verse, hi = verse;
    for (final k in toKjv(version, bookKey, chapter, verse)) {
      final s = fromKjv(version, bookKey, chapter, k);
      if (s == null) continue;
      if (s.lo < lo) lo = s.lo;
      if (s.hi > hi) hi = s.hi;
    }
    return VerseSpan(lo, hi);
  }

  /// 이 번역본에서 글이 비어 있는 절.
  static Set<int> blankVerses(String version, String bookKey, int chapter) =>
      _ch(version, bookKey, chapter)?.blank ?? const <int>{};

  /// 말씀으로 보여 줄 수 없는 글: 빈 절, 개역한글의 '(없음)', 예전 和合本 자료의 'a' 한 글자(지금은 빈 절).
  static bool isBlankText(String? text) {
    final t = (text ?? '').trim();
    return t.isEmpty || t == '(없음)' || t == 'a';
  }
}
