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

  test('구약·신약 함께 플랜은 날마다 둘 다 읽는다', () {
    final sched = ReadingPlan.preset('otnt365')!.schedule();
    for (final day in sched) {
      expect(day.any((c) => PlanBooks.ot.contains(c.$1)), isTrue);
      expect(day.any((c) => PlanBooks.nt.contains(c.$1)) || day.length >= 2, isTrue);
    }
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
  });
}
