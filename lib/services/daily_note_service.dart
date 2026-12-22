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
  static Future<Map<String, DailyNote>> load() async => (await _read()).notes;

  /// 한 장씩 읽는다. 못 읽는 장 하나 때문에 나머지를 버리지 않는다.
  /// kept = 못 읽은 장(적힌 그대로 다시 써 둔다), broken = 통째로 못 읽은 원래 글(덮어쓰기 전에 따로 남긴다)
  static Future<({Map<String, DailyNote> notes, Map<String, dynamic> kept, String? broken})> _read() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    final notes = <String, DailyNote>{};
    final kept = <String, dynamic>{};
    if (raw == null) return (notes: notes, kept: kept, broken: null);
    Map<String, dynamic> map;
    try {
      map = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return (notes: notes, kept: kept, broken: raw);
    }
    for (final e in map.entries) {
      try {
        notes[e.key] = DailyNote.fromJson(e.value as Map<String, dynamic>);
      } catch (_) {
        kept[e.key] = e.value;
      }
    }
    return (notes: notes, kept: kept, broken: null);
  }

  static Future<void> _save(Map<String, DailyNote> all,
      {Map<String, dynamic> kept = const {}, String? broken}) async {
    final p = await SharedPreferences.getInstance();
    // 읽지 못한 옛 글은 지우지 않고 다른 이름으로 남겨 둔다
    if (broken != null) await p.setString('${_key}_unreadable_${DateTime.now().millisecondsSinceEpoch}', broken);
    await p.setString(
        _key, jsonEncode({...kept, for (final e in all.entries) e.key: e.value.toJson()}));
    changes.value++;
  }

  /// 그날 것이 있으면 바꿔 쓴다 (하루 한 장)
  static Future<void> save(DailyNote n) async {
    final r = await _read();
    r.notes[n.date] = n;
    await _save(r.notes, kept: r.kept, broken: r.broken);
  }

  static Future<void> remove(String date) async {
    final r = await _read();
    if (r.notes.remove(date) != null) await _save(r.notes, kept: r.kept, broken: r.broken);
  }

  /// 새 날짜가 앞에
  static List<DailyNote> newestFirst(Map<String, DailyNote> all) =>
      all.values.toList()..sort((a, b) => b.date.compareTo(a.date));

  /// 오늘(아직 안 적었으면 어제)까지 며칠 이어 적었는지
  static int streak(Map<String, DailyNote> all, DateTime today) {
    var d = DateTime(today.year, today.month, today.day);
    // 달력으로 하루 앞 (24시간을 빼면 서머타임이 바뀐 다음 날 하루를 건너뛴다)
    if (!all.containsKey(keyOf(d))) d = DateTime(d.year, d.month, d.day - 1);
    var n = 0;
    while (all.containsKey(keyOf(d))) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }
}
