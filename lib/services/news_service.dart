// lib/services/news_service.dart
//
// '나눔' 탭의 소식과 오늘의 말씀.
// 소식은 보물이 확인한 글만: 저장소 main의 assets/data/news.json을 고쳐 올리면 앱이 받아 온다.
// 받지 못하면 지난번 받은 것(SharedPreferences) → 앱에 든 파일 순서로. (CcmService와 같은 방식)
// 바깥 분의 글은 by·church(교회·교단)를 꼭 적고, CONTENT_POLICY.md 기준으로 사람이 읽은 뒤에만 넣는다.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class NewsItem {
  final String id, date, kind, title, body;
  final String? by, church; // 글쓴이와 교회·교단 (보물이 쓴 글이면 없음)
  final String? book; // 함께 읽을 본문
  final int? chapter, verse;
  const NewsItem(this.id, this.date, this.kind, this.title, this.body,
      {this.by, this.church, this.book, this.chapter, this.verse});

  factory NewsItem.fromJson(Map<String, dynamic> j) => NewsItem(
        j['id'] as String,
        j['date'] as String,
        j['kind'] as String? ?? '소식',
        j['title'] as String,
        j['body'] as String? ?? '',
        by: j['by'] as String?,
        church: j['church'] as String?,
        book: j['book'] as String?,
        chapter: j['ch'] as int?,
        verse: j['v'] as int?,
      );

  /// '오늘' · '3일 전' · '2주 전' · '2026.10.30'
  String agoFrom(DateTime now) {
    final d = DateTime.tryParse(date);
    if (d == null) return date;
    final days = DateTime(now.year, now.month, now.day).difference(d).inDays;
    if (days <= 0) return '오늘';
    if (days < 7) return '$days일 전';
    if (days < 35) return '${days ~/ 7}주 전';
    return '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';
  }
}

class NewsService {
  static final NewsService _instance = NewsService._();
  factory NewsService() => _instance;
  NewsService._();

  static const feedUrl =
      'https://raw.githubusercontent.com/GOodDay0000000/treasure-/main/assets/data/news.json';
  static const _cacheKey = 'news_feed_cache';

  List<NewsItem>? _items;
  Future<List<NewsItem>>? _loading;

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
    if (_items == null) return true;
    final asked = _asked;
    if (asked == null) return false; // parse()로 직접 넣은 것 (시험)
    return clock().difference(asked).abs() >= (_remote ? freshFor : retryAfter);
  }

  /// [refresh]: 당겨서 새로 고침 — 때가 안 되었어도 다시 받는다
  Future<List<NewsItem>> items({bool refresh = false}) {
    final loading = _loading;
    if (loading != null) return loading;
    final have = _items;
    if (!refresh && have != null) {
      // 손에 든 것이 있으면 바로 주고, 오래되었으면 뒤에서 다시 받아 둔다 (듣기 창이 통신을 기다리지 않게)
      if (stale) unawaited((_loading = _load().whenComplete(() => _loading = null)).catchError((_) => have));
      return Future.value(have);
    }
    return _loading = _load().whenComplete(() => _loading = null);
  }

  Future<List<NewsItem>> _load() async {
    _asked = clock();
    _remote = false;
    try {
      final r = await fetch(Uri.parse(feedUrl)).timeout(const Duration(seconds: 6));
      if (r.statusCode == 200) {
        final raw = utf8.decode(r.bodyBytes);
        parse(raw); // 깨진 파일이면 여기서 던져서 아래로 (그때 _items는 그대로 남는다)
        _remote = true;
        (await SharedPreferences.getInstance()).setString(_cacheKey, raw);
        return _items!;
      }
    } catch (_) {}
    // 받지 못함. 이미 보여 주던 것이 있으면 그대로 둔다 (더 오래된 것으로 바꾸지 않게)
    if (_items != null) return _items!;
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_cacheKey);
      if (raw != null) {
        parse(raw);
        return _items!;
      }
    } catch (_) {}
    try {
      parse(await rootBundle.loadString('assets/data/news.json'));
    } catch (_) {
      _items = const [];
    }
    return _items!;
  }

  /// 시험이 끝나면 처음 상태로
  @visibleForTesting
  void reset() {
    _items = null;
    _loading = null;
    _asked = null;
    _remote = false;
    fetch = http.get;
    clock = DateTime.now;
  }

  /// 새 글이 위로. 테스트에서도 쓰려고 문자열로 받는다.
  void parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    _items = [for (final e in (j['items'] as List)) NewsItem.fromJson(e as Map<String, dynamic>)]
      ..sort((a, b) => b.date.compareTo(a.date));
  }
}

/// 오늘의 말씀: 미리 골라 둔 절(assets/data/daily_verses.json, tools/news/build_daily_verses.py)이
/// 날마다 하나씩 돌아간다. 풀이 없이 본문 그대로.
class DailyVerse {
  final String book;
  final int chapter, v1, v2;
  final String text;
  const DailyVerse(this.book, this.chapter, this.v1, this.v2, this.text);

  String get verses => v1 == v2 ? '$v1' : '$v1–$v2';

  static Future<List<dynamic>>? _list;

  /// 그날에 몇 번째 절인지. 성경 순서대로 나오지 않게 건너뛰며 고른다.
  static int indexFor(DateTime day, int count) {
    final n = DateTime.utc(day.year, day.month, day.day)
        .difference(DateTime.utc(2026, 1, 1))
        .inDays;
    return (n * 67) % count; // 67은 절 수와 서로소여야 모든 절이 한 번씩 나온다
  }

  static Future<DailyVerse?> forDay(DateTime day, String version) async {
    try {
      final list = await (_list ??= rootBundle
          .loadString('assets/data/daily_verses.json')
          .then((s) => jsonDecode(s) as List));
      final r = list[indexFor(day, list.length)] as Map<String, dynamic>;
      final book = r['book'] as String, ch = r['ch'] as int;
      final v1 = r['v1'] as int, v2 = r['v2'] as int;
      final verses = jsonDecode(
          await rootBundle.loadString('assets/bible/$version/$book/$ch.json')) as List;
      final text = [
        for (var v = v1; v <= v2 && v <= verses.length; v++) verses[v - 1].toString().trim()
      ].where((t) => t.isNotEmpty).join(' ');
      if (text.isEmpty) return null;
      return DailyVerse(book, ch, v1, v2, text);
    } catch (_) {
      return null;
    }
  }
}
