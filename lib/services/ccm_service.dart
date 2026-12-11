// lib/services/ccm_service.dart
//
// 찬양팀(마커스워십 · 어노인팅 · 제이어스 · 위러브 · 예수전도단)이 유튜브에 새로 올린 곡.
// GitHub Actions가 매일 모아 ccm-feed 브랜치에 올린 ccm_feed.json을 받아 온다
// (tools/ccm/build_ccm_feed.py, .github/workflows/ccm_feed.yml).
// 받지 못하면 지난번 받은 것(SharedPreferences) → 앱에 든 파일 순서로.
// 영상은 내려받지 않고 유튜브 공식 임베드 플레이어로 튼다.

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class CcmRef {
  final String book;
  final int chapter;
  final int? v1, v2;
  const CcmRef(this.book, this.chapter, this.v1, this.v2);

  factory CcmRef.fromJson(Map<String, dynamic> j) =>
      CcmRef(j['book'] as String, j['ch'] as int, j['v1'] as int?, j['v2'] as int?);

  String get label => v1 == null
      ? '$chapter장'
      : (v2 == null || v2 == v1 ? '$chapter:$v1' : '$chapter:$v1–$v2');
}

class CcmSong {
  final String id, title, team, published;
  final List<CcmRef> refs;
  const CcmSong(this.id, this.title, this.team, this.published, this.refs);

  factory CcmSong.fromJson(Map<String, dynamic> j) => CcmSong(
        j['id'] as String,
        j['title'] as String,
        j['team'] as String,
        j['published'] as String,
        [for (final r in (j['refs'] as List? ?? const [])) CcmRef.fromJson(r as Map<String, dynamic>)],
      );

  DateTime? get date => DateTime.tryParse(published);

  /// '오늘' · '3일 전' · '2주 전' · '2026.10.30'
  String agoFrom(DateTime now) {
    final d = date;
    if (d == null) return published;
    final days = now.difference(d).inDays;
    if (days <= 0) return '오늘';
    if (days < 7) return '$days일 전';
    if (days < 35) return '${days ~/ 7}주 전';
    return '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';
  }
}

class CcmService {
  static final CcmService _instance = CcmService._();
  factory CcmService() => _instance;
  CcmService._();

  static const feedUrl =
      'https://raw.githubusercontent.com/GOodDay0000000/treasure-/ccm-feed/ccm_feed.json';
  static const _cacheKey = 'ccm_feed_cache';

  List<CcmSong>? _songs;
  Future<List<CcmSong>>? _loading;

  Future<List<CcmSong>> songs() {
    if (_songs != null) return Future.value(_songs!);
    return _loading ??= _load();
  }

  Future<List<CcmSong>> _load() async {
    String? raw;
    try {
      final r = await http.get(Uri.parse(feedUrl)).timeout(const Duration(seconds: 6));
      if (r.statusCode == 200) {
        raw = utf8.decode(r.bodyBytes);
        parse(raw); // 깨진 파일이면 여기서 던져서 아래로
        (await SharedPreferences.getInstance()).setString(_cacheKey, raw);
        return _songs!;
      }
    } catch (_) {}
    try {
      raw = (await SharedPreferences.getInstance()).getString(_cacheKey);
      if (raw != null) {
        parse(raw);
        return _songs!;
      }
    } catch (_) {}
    try {
      parse(await rootBundle.loadString('assets/data/ccm_feed.json'));
    } catch (_) {
      _songs = const [];
    }
    return _songs!;
  }

  /// 테스트에서도 쓰려고 문자열로 받는다.
  void parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    _songs = [for (final e in (j['items'] as List)) CcmSong.fromJson(e as Map<String, dynamic>)];
  }

  /// 이 장 말씀에 바탕을 둔 곡 (영상 설명에 이 장이 적힌 것)
  Future<List<CcmSong>> forChapter(String book, int chapter) async => [
        for (final s in await songs())
          if (s.refs.any((r) => r.book == book && r.chapter == chapter)) s,
      ];

  /// 새로 올라온 곡 (최신순)
  Future<List<CcmSong>> latest(int n) async => (await songs()).take(n).toList();
}
