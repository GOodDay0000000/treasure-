// lib/services/news_service.dart
//
// '나눔' 탭의 소식과 오늘의 말씀.
// 소식은 보물이 확인한 글만: 저장소 main의 assets/data/news.json을 고쳐 올리면 앱이 받아 온다.
// 받지 못하면 지난번 받은 것(SharedPreferences) → 앱에 든 파일 순서로. (CcmService와 같은 방식)
// 바깥 분의 글은 by·church(교회·교단)를 꼭 적고, CONTENT_POLICY.md 기준으로 사람이 읽은 뒤에만 넣는다.

import 'dart:convert';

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

  Future<List<NewsItem>> items() {
    if (_items != null) return Future.value(_items!);
    return _loading ??= _load();
  }

  Future<List<NewsItem>> _load() async {
    try {
      final r = await http.get(Uri.parse(feedUrl)).timeout(const Duration(seconds: 6));
      if (r.statusCode == 200) {
        final raw = utf8.decode(r.bodyBytes);
        parse(raw); // 깨진 파일이면 여기서 던져서 아래로
        (await SharedPreferences.getInstance()).setString(_cacheKey, raw);
        return _items!;
      }
    } catch (_) {}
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
