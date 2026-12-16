// lib/services/experience_service.dart
//
// 펼친 장 기록 ('읽은 장' 표시 · 트래커). 예전 항해 레벨·경험치는 2026-12-16에 없앴다.

import 'package:shared_preferences/shared_preferences.dart';
import 'reading_log_service.dart';

class ExperienceService {
  static const _kReadChSet = 'voyager_read_chapters'; // "book:chapter" set

  /// 펼친 장을 기록한다. 처음 펼친 장이면 true.
  static Future<bool> markChapterRead(String bookKey, int chapter) async {
    // 날짜별 읽기 기록은 매번 (트래커 연속 읽기·플랜 진행)
    await ReadingLogService.log(bookKey, chapter);
    final prefs = await SharedPreferences.getInstance();
    final key = '$bookKey:$chapter';
    final set = (prefs.getStringList(_kReadChSet) ?? <String>[]).toSet();
    if (!set.add(key)) return false;
    await prefs.setStringList(_kReadChSet, set.toList());
    return true;
  }

  static Future<Set<String>> getReadChapters() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_kReadChSet) ?? <String>[]).toSet();
  }
}
