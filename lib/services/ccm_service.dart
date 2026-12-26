// lib/services/ccm_service.dart
//
// 찬양팀(마커스워십 · 어노인팅 · 제이어스 · 위러브 · 예수전도단)이 유튜브에 새로 올린 곡.
// GitHub Actions가 매일 모아 ccm-feed 브랜치에 올린 ccm_feed.json을 받아 온다
// (tools/ccm/build_ccm_feed.py, .github/workflows/ccm_feed.yml).
// 받지 못하면 지난번 받은 것(SharedPreferences) → 앱에 든 파일 순서로.
// 영상은 내려받지 않고 유튜브 공식 임베드 플레이어로 튼다.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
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

  // 받아 둔 것을 앱이 꺼질 때까지 쥐고 있지 않는다: 얼마 지나면 다음에 물을 때 다시 받는다.
  // 받지 못했을 때(지난번 것·앱에 든 파일로 보여 주는 중)는 더 빨리 다시 물어본다.
  static const freshFor = Duration(minutes: 30);
  static const retryAfter = Duration(minutes: 2);
  DateTime? _asked; // 마지막으로 받으러 간 때
  bool _remote = false; // 그때 새로 받았는가

  /// 시험에서 바꿔 끼우는 것: 받아 오기 · 지금 시각
  @visibleForTesting
  Future<http.Response> Function(Uri) fetch = http.get;
  @visibleForTesting
  DateTime Function() clock = DateTime.now;

  /// 다음에 물으면 다시 받으러 갈 때가 되었는가 (처음이거나, 받은 지 오래되었거나)
  bool get stale {
    if (_songs == null) return true;
    final asked = _asked;
    if (asked == null) return false; // parse()로 직접 넣은 것 (시험)
    return clock().difference(asked).abs() >= (_remote ? freshFor : retryAfter);
  }

  /// [refresh]: 당겨서 새로 고침 — 때가 안 되었어도 다시 받는다
  Future<List<CcmSong>> songs({bool refresh = false}) {
    final loading = _loading;
    if (loading != null) return loading;
    final have = _songs;
    if (!refresh && have != null) {
      // 손에 든 것이 있으면 바로 주고, 오래되었으면 뒤에서 다시 받아 둔다 (듣기 창이 통신을 기다리지 않게)
      if (stale) unawaited((_loading = _load().whenComplete(() => _loading = null)).catchError((_) => have));
      return Future.value(have);
    }
    return _loading = _load().whenComplete(() => _loading = null);
  }

  Future<List<CcmSong>> _load() async {
    _asked = clock();
    _remote = false;
    try {
      final r = await fetch(Uri.parse(feedUrl)).timeout(const Duration(seconds: 6));
      if (r.statusCode == 200) {
        final raw = utf8.decode(r.bodyBytes);
        parse(raw); // 깨진 파일이면 여기서 던져서 아래로 (그때 _songs는 그대로 남는다)
        _remote = true;
        (await SharedPreferences.getInstance()).setString(_cacheKey, raw);
        return _songs!;
      }
    } catch (_) {}
    // 받지 못함. 이미 보여 주던 것이 있으면 그대로 둔다 (더 오래된 것으로 바꾸지 않게)
    if (_songs != null) return _songs!;
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_cacheKey);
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

  /// 시험이 끝나면 처음 상태로
  @visibleForTesting
  void reset() {
    _songs = null;
    _loading = null;
    _asked = null;
    _remote = false;
    fetch = http.get;
    clock = DateTime.now;
  }

  /// 테스트에서도 쓰려고 문자열로 받는다.
  void parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final list = [for (final e in (j['items'] as List)) CcmSong.fromJson(e as Map<String, dynamic>)];
    // 곡이 하나도 없는 파일은 잘못 만들어진 것으로 본다 (받아 둔 곡 목록을 빈 것으로 바꾸지 않게)
    if (list.isEmpty) throw const FormatException('empty ccm feed');
    _songs = list;
  }

  /// 이 장 말씀에 바탕을 둔 곡 (영상 설명에 이 장이 적힌 것)
  Future<List<CcmSong>> forChapter(String book, int chapter) async => [
        for (final s in await songs())
          if (s.refs.any((r) => r.book == book && r.chapter == chapter)) s,
      ];

  /// 새로 올라온 곡 (최신순)
  Future<List<CcmSong>> latest(int n, {bool refresh = false}) async =>
      (await songs(refresh: refresh)).take(n).toList();
}
