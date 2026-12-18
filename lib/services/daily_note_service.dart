// lib/services/daily_note_service.dart
//
// '나의 오늘' (2026-12-18): 하루에 말씀 한 절과 한 줄 느낌을 색종이 한 장으로 남긴다.
// 지금은 폰 안에만(SharedPreferences 'daily_notes', 날짜 → 한 장). 나중에 서버가 생기면 같은 한 장을 '우리 방'에도 올린다
// (셋로그처럼 초대받은 사람끼리 — 시안 design/share_drafts.html).

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DailyNote {
  final String date; // '2026-12-18'
  final String book;
  final int chapter, v1, v2;
  final String text;
  final String say; // 한 줄 느낌 (없어도 됨)
  final int color; // 종이 색 0~3
  const DailyNote({
    required this.date, required this.book, required this.chapter, required this.v1, required this.v2,
    required this.text, this.say = '', this.color = 0,
  });

  static const maxSay = 60;
  String get verses => v1 == v2 ? '$v1' : '$v1–$v2';
  DateTime get day => DateTime.parse(date);

  DailyNote copyWith({String? say, int? color}) => DailyNote(
      date: date, book: book, chapter: chapter, v1: v1, v2: v2, text: text,
      say: say ?? this.say, color: color ?? this.color);

  Map<String, dynamic> toJson() =>
      {'date': date, 'book': book, 'ch': chapter, 'v1': v1, 'v2': v2, 'text': text, 'say': say, 'color': color};

  factory DailyNote.fromJson(Map<String, dynamic> j) => DailyNote(
      date: j['date'] as String, book: j['book'] as String, chapter: j['ch'] as int,
      v1: j['v1'] as int, v2: j['v2'] as int, text: j['text'] as String,
      say: j['say'] as String? ?? '', color: (j['color'] as int? ?? 0).clamp(0, 3));
}

class DailyNotes {
  static const _key = 'daily_notes';
  static final ValueNotifier<int> changes = ValueNotifier(0);

  static String keyOf(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// 날짜 → 한 장
  static Future<Map<String, DailyNote>> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return {};
    try {
      return {
        for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries)
          e.key: DailyNote.fromJson(e.value as Map<String, dynamic>)
      };
    } catch (_) {
      return {};
    }
  }

  static Future<void> _save(Map<String, DailyNote> all) async {
    (await SharedPreferences.getInstance())
        .setString(_key, jsonEncode({for (final e in all.entries) e.key: e.value.toJson()}));
    changes.value++;
  }

  /// 그날 것이 있으면 바꿔 쓴다 (하루 한 장)
  static Future<void> save(DailyNote n) async {
    final all = await load();
    all[n.date] = n;
    await _save(all);
  }

  static Future<void> remove(String date) async {
    final all = await load();
    if (all.remove(date) != null) await _save(all);
  }

  /// 새 날짜가 앞에
  static List<DailyNote> newestFirst(Map<String, DailyNote> all) =>
      all.values.toList()..sort((a, b) => b.date.compareTo(a.date));

  /// 오늘(아직 안 적었으면 어제)까지 며칠 이어 적었는지
  static int streak(Map<String, DailyNote> all, DateTime today) {
    var d = DateTime(today.year, today.month, today.day);
    if (!all.containsKey(keyOf(d))) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (all.containsKey(keyOf(d))) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }
}
