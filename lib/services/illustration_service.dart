// lib/services/illustration_service.dart
//
// 성경 그림: 귀스타브 도레의 성경 판화 (La Grande Bible de Tours, 1866, 공개 도메인) 219점.
// 장·절에 이어 둔 목록은 assets/data/illustrations.json (tools/illustrations/build_illustrations.py).
// 그림 파일은 앱에 넣지 않고 위키미디어 공용(Commons) 주소로 불러온다.

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

class BibleIllustration {
  final int number;
  final String title, titleEn, book, image, page;
  final int chapter, v1;
  final int? v2;
  final int width, height;

  const BibleIllustration({
    required this.number,
    required this.title,
    required this.titleEn,
    required this.book,
    required this.chapter,
    required this.v1,
    this.v2,
    required this.image,
    required this.width,
    required this.height,
    required this.page,
  });

  factory BibleIllustration.fromJson(Map<String, dynamic> j) => BibleIllustration(
        number: j['n'] as int,
        title: j['ko'] as String,
        titleEn: j['en'] as String,
        book: j['book'] as String,
        chapter: j['ch'] as int,
        v1: j['v1'] as int,
        v2: j['v2'] as int?,
        image: j['img'] as String,
        width: (j['w'] as num?)?.toInt() ?? 900,
        height: (j['h'] as num?)?.toInt() ?? 1200,
        page: j['page'] as String,
      );

  /// 목록에 쓰는 작은 그림 (Commons 표준 폭 330px). 원본이 작아 썸네일이 없으면 그대로.
  String get small => image.contains('/960px-') ? image.replaceFirst('/960px-', '/330px-') : image;

  /// '7:24' · '8:3–4'
  String get ref => v2 == null || v2 == v1 ? '$chapter:$v1' : '$chapter:$v1–$v2';

  bool covers(int verse) => verse >= v1 && verse <= (v2 ?? v1);

  static const credit = '귀스타브 도레 판화 (1866) · 공개 도메인 · 위키미디어 공용';
}

class IllustrationService {
  static final IllustrationService _instance = IllustrationService._();
  factory IllustrationService() => _instance;
  IllustrationService._();

  List<BibleIllustration>? _all;
  Future<List<BibleIllustration>>? _loading;

  Future<List<BibleIllustration>> all() {
    if (_all != null) return Future.value(_all!);
    return _loading ??= () async {
      try {
        parse(await rootBundle.loadString('assets/data/illustrations.json'));
      } catch (_) {
        _all = const [];
      }
      return _all!;
    }();
  }

  void parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    _all = [for (final e in (j['items'] as List)) BibleIllustration.fromJson(e as Map<String, dynamic>)];
  }

  /// 이 장의 그림 (절 순서)
  Future<List<BibleIllustration>> forChapter(String book, int chapter) async {
    final list = [
      for (final i in await all())
        if (i.book == book && i.chapter == chapter) i,
    ]..sort((a, b) => a.v1.compareTo(b.v1));
    return list;
  }
}
