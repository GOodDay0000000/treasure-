// lib/services/reading_log_service.dart
//
// 날짜별 읽은 장 기록 (바이블 트래커의 연속 읽기·달력·플랜 진행의 바탕).
// 본문에서 장을 펼칠 때마다(ExperienceService.markChapterRead) 오늘 날짜에 쌓인다.
// SharedPreferences 'reading_log' = {"2026-12-10": ["genesis:1", ...], ...}

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// 하루 전 날짜. 달력 날짜로 뺀다 — 24시간을 빼면 서머타임이 시작되는 날(23시간)을 건너뛴다.
DateTime dayBefore(DateTime d) => DateTime(d.year, d.month, d.day - 1);

/// 바이블 트래커 켜기/끄기 ('tracker_enabled', 기본 켜짐).
/// 끄면 홈 단축·활동 탭에서 트래커가 사라지고 날짜별 기록도 멈춘다.
/// 켜 둔 동안 쌓인 기록·플랜은 지우지 않는다.
class TrackerSettings {
  static const _key = 'tracker_enabled';
  static final ValueNotifier<bool> enabled = ValueNotifier(true);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    enabled.value = prefs.getBool(_key) ?? true;
  }

  static Future<void> set(bool on) async {
    enabled.value = on;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, on);
  }
}

class ReadingLogService {
  static const _key = 'reading_log';

  static Future<Map<String, List<String>>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return {};
    try {
      return (jsonDecode(raw) as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, (v as List).cast<String>()));
    } catch (_) {
      return {};
    }
  }

  /// 오늘 이 장을 읽었다고 적는다 (같은 날 같은 장은 한 번만)
  static Future<void> log(String bookKey, int chapter, {DateTime? at}) async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool('tracker_enabled') ?? true)) return; // 트래커 꺼짐
    final all = await load();
    final day = isoDate(at ?? DateTime.now());
    final list = all[day] ??= [];
    final k = '$bookKey:$chapter';
    if (list.contains(k)) return;
    list.add(k);
    await prefs.setString(_key, jsonEncode(all));
  }

  /// 연속 읽기: 오늘(또는 어제)부터 거꾸로 하루도 빠짐없이 읽은 날 수
  static int currentStreak(Set<String> days, {DateTime? today}) {
    var cursor = dateOnly(today ?? DateTime.now());
    if (!days.contains(isoDate(cursor))) {
      cursor = dayBefore(cursor);
      if (!days.contains(isoDate(cursor))) return 0;
    }
    var n = 0;
    while (days.contains(isoDate(cursor))) {
      n++;
      cursor = dayBefore(cursor);
    }
    return n;
  }

  /// 가장 길었던 연속 읽기
  static int longestStreak(Set<String> days) {
    // 날짜만 UTC로 옮겨 센다 (지역 시각 자정끼리의 차이는 서머타임 날에 23시간이라 연속이 끊긴 것처럼 보인다)
    final sorted = days
        .map(DateTime.tryParse)
        .whereType<DateTime>()
        .map((d) => DateTime.utc(d.year, d.month, d.day))
        .toSet()
        .toList()
      ..sort();
    var best = 0, run = 0;
    DateTime? prev;
    for (final d in sorted) {
      run = prev != null && d.difference(prev).inDays == 1 ? run + 1 : 1;
      if (run > best) best = run;
      prev = d;
    }
    return best;
  }
}
