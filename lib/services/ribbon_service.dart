// lib/services/ribbon_service.dart
//
// 책갈피 — 종이 성경의 가름끈처럼 세 가닥을 꽂아 두고 바로 넘어간다.
// 말씀메모의 '표시만'(BookmarkService)과는 다르다: 끈은 세 개뿐이고,
// 옮겨 꽂으면 이전 자리는 사라진다.
// 저장: SharedPreferences 'reading_ribbons' = JSON [ {b,c,v} | null, ... ]

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'reading_history.dart';

class Ribbon {
  final String name;
  final Color color;
  const Ribbon(this.name, this.color);
}

class RibbonService {
  RibbonService._();

  static const _kKey = 'reading_ribbons';

  /// 끈 세 가닥 (순서 = 저장 슬롯 번호)
  static const ribbons = [
    Ribbon('빨간 끈', Color(0xFFB23A48)),
    Ribbon('금색 끈', Color(0xFFC9A84C)),
    Ribbon('파란 끈', Color(0xFF2E6DA4)),
  ];

  static Future<List<ReadingSpot?>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final out = List<ReadingSpot?>.filled(ribbons.length, null);
    final raw = prefs.getString(_kKey);
    if (raw == null) return out;
    try {
      final list = jsonDecode(raw) as List;
      for (var i = 0; i < list.length && i < out.length; i++) {
        final m = list[i];
        if (m is Map) {
          out[i] = ReadingSpot(
            bookKey: m['b'] as String,
            chapter: m['c'] as int,
            verse: m['v'] as int,
          );
        }
      }
    } catch (_) {
      // 깨진 값은 빈 끈으로
    }
    return out;
  }

  static Future<void> _save(List<ReadingSpot?> spots) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kKey,
      jsonEncode([
        for (final s in spots)
          s == null ? null : {'b': s.bookKey, 'c': s.chapter, 'v': s.verse},
      ]),
    );
  }

  /// [slot] 끈을 [spot]에 꽂는다 (null이면 뺀다).
  static Future<List<ReadingSpot?>> set(int slot, ReadingSpot? spot) async {
    final spots = await load();
    spots[slot] = spot;
    await _save(spots);
    return spots;
  }
}
