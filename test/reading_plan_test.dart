import 'package:bible_app/services/reading_log_service.dart';
import 'package:bible_app/services/reading_plan_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('플랜 일정은 모든 장을 빠짐없이 한 번씩 나눈다', () {
    for (final p in ReadingPlan.presets) {
      final sched = p.schedule();
      expect(sched.length, p.days, reason: p.id);
      final flat = sched.expand((d) => d).toList();
      expect(flat.length, p.totalChapters, reason: p.id);
      expect(flat.toSet().length, flat.length, reason: p.id);
    }
    expect(PlanBooks.expand([...PlanBooks.ot, ...PlanBooks.nt]).length, 1189);
  });

  test('구약·신약 함께 플랜: 구약은 날마다 2~3장, 신약은 1장이거나 없다 (설명 그대로)', () {
    final plan = ReadingPlan.preset('otnt365')!;
    var noNt = 0;
    for (final day in plan.schedule()) {
      final ot = day.where((c) => PlanBooks.ot.contains(c.$1)).length;
      final nt = day.where((c) => PlanBooks.nt.contains(c.$1)).length;
      expect(ot, inInclusiveRange(2, 3));
      expect(nt, inInclusiveRange(0, 1));
      if (nt == 0) noNt++;
    }
    expect(noNt, 105); // 신약 260장을 365일에
    // 설명이 '날마다 신약 1장'이라고 하지 않는다
    expect(plan.desc, contains('구약 2~3장'));
    expect(plan.desc, contains('없는 날'));
  });

  test('직접 만든 플랜도 모든 장을 한 번씩 나눈다', () {
    for (final days in [1, 7, 30, 89, 400]) {
      final p = ReadingPlan.custom(['psalms', 'john', 'jude'], days);
      final flat = p.schedule().expand((d) => d).toList();
      expect(p.schedule().length, days);
      expect(flat.length, 150 + 21 + 1, reason: '$days일');
      expect(flat.toSet().length, flat.length, reason: '$days일');
    }
  });

  test('날 수는 달력 날짜로 센다 (시각·서머타임과 상관없이)', () {
    expect(calendarDaysBetween(DateTime(2026, 3, 1), DateTime(2026, 3, 9)), 8);
    expect(calendarDaysBetween(DateTime(2026, 3, 1, 23, 59), DateTime(2026, 3, 2, 0, 1)), 1);
    expect(calendarDaysBetween(DateTime(2026, 12, 31), DateTime(2027, 1, 1)), 1);
    expect(calendarDaysBetween(DateTime(2026, 3, 9), DateTime(2026, 3, 1)), -8);
    // 일정표 날짜: 하루씩 늘고 같은 날짜가 두 번 나오지 않는다
    final start = DateTime(2026, 10, 30);
    final dates = [for (var d = 0; d < 400; d++) planDate(start, d)];
    expect(dates.map(isoDate).toSet().length, 400);
    expect(isoDate(dates[3]), '2026-11-02');
    for (var d = 0; d < 400; d++) {
      expect(calendarDaysBetween(start, dates[d]), d);
      expect(dates[d].hour, 0);
    }
    // 오늘이 몇째 날인지
    final plan = ReadingPlan.preset('bible365')!;
    final p = PlanProgress.of(plan, DateTime(2026, 3, 1, 15), {}, today: DateTime(2026, 3, 9, 1));
    expect(p.dayIndex, 8);
  });

  test('진행: 밀린 장과 다음 장', () {
    final plan = ReadingPlan.preset('nt30')!;
    final start = DateTime(2026, 12, 1);
    final today = DateTime(2026, 12, 3); // 셋째 날
    final first = plan.schedule().first;
    final p = PlanProgress.of(plan, start, {PlanProgress.key(first.first)}, today: today);
    expect(p.dayIndex, 2);
    expect(p.doneCount, 1);
    expect(p.behind.length, plan.schedule()[0].length + plan.schedule()[1].length - 1);
    expect(p.next, first[1]);
    expect(p.lead, lessThan(0));
  });

  test('연속 읽기', () {
    final today = DateTime(2026, 12, 10);
    final days = {'2026-12-10', '2026-12-09', '2026-12-08', '2026-12-05'};
    expect(ReadingLogService.currentStreak(days, today: today), 3);
    expect(ReadingLogService.currentStreak({'2026-12-09'}, today: today), 1);
    expect(ReadingLogService.currentStreak({'2026-12-07'}, today: today), 0);
    expect(ReadingLogService.longestStreak({...days, '2026-12-04', '2026-12-03', '2026-12-02', '2026-12-01'}), 5);
    // 달·해를 넘어가도 이어진다
    final across = {'2026-02-27', '2026-02-28', '2026-03-01', '2026-03-02'};
    expect(ReadingLogService.currentStreak(across, today: DateTime(2026, 3, 2, 22)), 4);
    expect(ReadingLogService.longestStreak(across), 4);
    expect(ReadingLogService.longestStreak({'2026-12-31', '2027-01-01', '2027-01-03'}), 2);
    expect(isoDate(dayBefore(DateTime(2026, 3, 1))), '2026-02-28');
    expect(dayBefore(DateTime(2026, 3, 9)).hour, 0);
    // 서머타임이 시작되는 주(미국 2026-03-08)를 날마다 읽은 경우
    final march = {for (var d = 1; d <= 15; d++) '2026-03-${d.toString().padLeft(2, '0')}'};
    expect(ReadingLogService.longestStreak(march), 15);
    expect(ReadingLogService.currentStreak(march, today: DateTime(2026, 3, 15)), 15);
  });
}
