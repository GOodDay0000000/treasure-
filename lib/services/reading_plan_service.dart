// lib/services/reading_plan_service.dart
//
// 바이블 트래커 읽기 플랜: 날마다 읽을 장을 고르게 나눈 일정과 진행 계산.
// 저장 (SharedPreferences):
//   tracker_plan         플랜 id ('custom'이면 tracker_custom 사용)
//   tracker_start        시작일 'YYYY-MM-DD'
//   tracker_custom       {"books": [...], "days": n, "name": "..."}
//   tracker_manual_done  손으로 체크한 장 ["book:ch", ...] (이 플랜 동안)
// 진행 = 시작일 이후 읽기 기록(reading_log)에 있는 장 + 손으로 체크한 장.

import '../pages/sheets/treasure_icons.dart';

typedef Chapter = (String book, int chapter);

class PlanBooks {
  static const ot = [
    'genesis', 'exodus', 'leviticus', 'numbers', 'deuteronomy', 'joshua', 'judges',
    'ruth', '1samuel', '2samuel', '1kings', '2kings', '1chronicles', '2chronicles',
    'ezra', 'nehemiah', 'esther', 'job', 'psalms', 'proverbs', 'ecclesiastes',
    'songofsolomon', 'isaiah', 'jeremiah', 'lamentations', 'ezekiel', 'daniel',
    'hosea', 'joel', 'amos', 'obadiah', 'jonah', 'micah', 'nahum', 'habakkuk',
    'zephaniah', 'haggai', 'zechariah', 'malachi',
  ];
  static const nt = [
    'matthew', 'mark', 'luke', 'john', 'acts', 'romans', '1corinthians',
    '2corinthians', 'galatians', 'ephesians', 'philippians', 'colossians',
    '1thessalonians', '2thessalonians', '1timothy', '2timothy', 'titus',
    'philemon', 'hebrews', 'james', '1peter', '2peter', '1john', '2john',
    '3john', 'jude', 'revelation',
  ];
  static const gospels = ['matthew', 'mark', 'luke', 'john'];
  static const core = [
    'genesis', 'exodus', 'psalms', 'proverbs', 'isaiah', 'daniel', ...nt,
  ];

  /// 각 책의 장 수 (개역한글 기준)
  static const chapters = <String, int>{
    'genesis': 50, 'exodus': 40, 'leviticus': 27, 'numbers': 36, 'deuteronomy': 34,
    'joshua': 24, 'judges': 21, 'ruth': 4, '1samuel': 31, '2samuel': 24,
    '1kings': 22, '2kings': 25, '1chronicles': 29, '2chronicles': 36, 'ezra': 10,
    'nehemiah': 13, 'esther': 10, 'job': 42, 'psalms': 150, 'proverbs': 31,
    'ecclesiastes': 12, 'songofsolomon': 8, 'isaiah': 66, 'jeremiah': 52,
    'lamentations': 5, 'ezekiel': 48, 'daniel': 12, 'hosea': 14, 'joel': 3,
    'amos': 9, 'obadiah': 1, 'jonah': 4, 'micah': 7, 'nahum': 3, 'habakkuk': 3,
    'zephaniah': 3, 'haggai': 2, 'zechariah': 14, 'malachi': 4, 'matthew': 28,
    'mark': 16, 'luke': 24, 'john': 21, 'acts': 28, 'romans': 16,
    '1corinthians': 16, '2corinthians': 13, 'galatians': 6, 'ephesians': 6,
    'philippians': 4, 'colossians': 4, '1thessalonians': 5, '2thessalonians': 3,
    '1timothy': 6, '2timothy': 4, 'titus': 3, 'philemon': 1, 'hebrews': 13,
    'james': 5, '1peter': 5, '2peter': 3, '1john': 5, '2john': 1, '3john': 1,
    'jude': 1, 'revelation': 22,
  };

  static List<Chapter> expand(List<String> books) => [
        for (final b in books)
          for (var c = 1; c <= (chapters[b] ?? 0); c++) (b, c),
      ];
}

class ReadingPlan {
  final String id;
  /// 플랜 그림 (앱이 직접 그린 아이콘 — 저장하지 않는다, 플랜은 id로만 저장)
  final TG icon;
  final String name;
  final String desc;
  final int days;
  /// 줄(갈래)마다 따로 고르게 나눠 같은 날에 합친다. 예: [구약, 신약] → 날마다 구약 몇 장 + 신약 한 장
  /// (장 수가 일수보다 적은 줄은 분량이 없는 날이 생긴다 — 신약 260장을 365일에 나누면 105일)
  final List<List<String>> tracks;

  const ReadingPlan({
    required this.id,
    required this.icon,
    required this.name,
    required this.desc,
    required this.days,
    required this.tracks,
  });

  static const presets = <ReadingPlan>[
    ReadingPlan(
      id: 'bible365', icon: TG.bible, name: '1년 성경 통독',
      desc: '창세기부터 요한계시록까지 차례대로 · 하루 3~4장',
      days: 365, tracks: [[...PlanBooks.ot, ...PlanBooks.nt]],
    ),
    ReadingPlan(
      id: 'otnt365', icon: TG.books, name: '1년 구약·신약 함께',
      // 신약은 260장이라 365일 가운데 105일은 신약 분량이 없다 → 설명도 그렇게 적는다
      desc: '날마다 구약 2~3장 · 신약은 1장씩 (신약이 없는 날도 있어요)',
      days: 365, tracks: [PlanBooks.ot, PlanBooks.nt],
    ),
    ReadingPlan(
      id: 'core90', icon: TG.compass, name: '90일 신구약 핵심',
      desc: '창세기·출애굽기·시편·잠언·이사야·다니엘 + 신약 전체',
      days: 90, tracks: [PlanBooks.core],
    ),
    ReadingPlan(
      id: 'nt90', icon: TG.cross, name: '90일 신약 통독',
      desc: '신약 27권을 하루 3장씩',
      days: 90, tracks: [PlanBooks.nt],
    ),
    ReadingPlan(
      id: 'nt30', icon: TG.bolt, name: '30일 신약 완독',
      desc: '신약 27권을 한 달에 · 하루 8~9장',
      days: 30, tracks: [PlanBooks.nt],
    ),
    ReadingPlan(
      id: 'gospels40', icon: TG.dove, name: '40일 사복음서',
      desc: '마태·마가·누가·요한복음으로 예수님의 생애를',
      days: 40, tracks: [PlanBooks.gospels],
    ),
    ReadingPlan(
      id: 'wisdom60', icon: TG.hymn, name: '60일 시편·잠언',
      desc: '시편 150편과 잠언 31장을 하루 3장씩',
      days: 60, tracks: [['psalms', 'proverbs']],
    ),
  ];

  static ReadingPlan? preset(String id) {
    // 예전 '맥체인' 플랜은 구약·신약 함께 읽기로 이어 간다
    if (id == 'mcheyne365') id = 'otnt365';
    for (final p in presets) {
      if (p.id == id) return p;
    }
    return null;
  }

  static ReadingPlan custom(List<String> books, int days, {String? name}) => ReadingPlan(
        id: 'custom',
        icon: TG.pen,
        name: name ?? '직접 만든 플랜',
        desc: '${PlanBooks.expand(books).length}장을 $days일에',
        days: days,
        tracks: [books],
      );

  /// 날마다 읽을 장 (길이 = days)
  List<List<Chapter>> schedule() {
    final out = List.generate(days, (_) => <Chapter>[]);
    for (final t in tracks) {
      final all = PlanBooks.expand(t);
      for (var d = 0; d < days; d++) {
        final from = (d * all.length / days).floor();
        final to = ((d + 1) * all.length / days).floor();
        out[d].addAll(all.sublist(from, to));
      }
    }
    return out;
  }

  int get totalChapters => tracks.fold(0, (s, t) => s + PlanBooks.expand(t).length);
}

/// 달력 날짜로 센 날 수 ([from] → [to]). 시각은 보지 않는다.
/// 지역 시각 자정끼리 빼면 서머타임이 시작되는 날(23시간)을 사이에 두고 하루가 모자라게 나온다.
int calendarDaysBetween(DateTime from, DateTime to) => DateTime.utc(to.year, to.month, to.day)
    .difference(DateTime.utc(from.year, from.month, from.day))
    .inDays;

/// 플랜 [d]째 날(0부터)의 날짜 — 달력 날짜로 더한다 (24시간씩 더하면 서머타임이 끝나는 날 같은 날짜가 두 번 나온다)
DateTime planDate(DateTime start, int d) => DateTime(start.year, start.month, start.day + d);

/// 지금 플랜 상태 (화면 표시용)
class PlanProgress {
  final ReadingPlan plan;
  final DateTime start;
  final List<List<Chapter>> schedule;
  final Set<String> done; // 'book:ch'
  final int dayIndex;     // 오늘이 몇째 날인지 (0부터, 마지막 날에서 멈춤)

  PlanProgress._(this.plan, this.start, this.schedule, this.done, this.dayIndex);

  factory PlanProgress.of(ReadingPlan plan, DateTime start, Set<String> done,
      {DateTime? today}) {
    final t = DateTime((today ?? DateTime.now()).year, (today ?? DateTime.now()).month,
        (today ?? DateTime.now()).day);
    final s = DateTime(start.year, start.month, start.day);
    final idx = calendarDaysBetween(s, t).clamp(0, plan.days - 1);
    return PlanProgress._(plan, s, plan.schedule(), done, idx);
  }

  static String key(Chapter c) => '${c.$1}:${c.$2}';
  bool isDone(Chapter c) => done.contains(key(c));

  List<Chapter> get today => schedule[dayIndex];

  /// 지난 날 분량 중 아직 안 읽은 장
  List<Chapter> get behind => [
        for (var d = 0; d < dayIndex; d++)
          for (final c in schedule[d])
            if (!isDone(c)) c,
      ];

  int get doneCount => schedule.fold(0, (s, day) => s + day.where(isDone).length);
  int get total => schedule.fold(0, (s, day) => s + day.length);
  double get ratio => total == 0 ? 0 : doneCount / total;
  bool get finished => total > 0 && doneCount >= total;
  bool get todayDone => today.every(isDone);

  /// 어제까지 읽었어야 할 장 수 대비 앞섬(+)/밀림(-) 장 수 (오늘 분량은 아직 밀린 게 아님)
  int get lead {
    var expected = 0;
    for (var d = 0; d < dayIndex; d++) {
      expected += schedule[d].length;
    }
    return doneCount - expected;
  }

  /// 다음에 읽을 장: 밀린 것 → 오늘 → 그 다음 날들
  Chapter? get next {
    for (var d = 0; d < schedule.length; d++) {
      for (final c in schedule[d]) {
        if (!isDone(c)) return c;
      }
    }
    return null;
  }

  int get daysLeft => (plan.days - 1 - dayIndex).clamp(0, plan.days);
}
