import 'dart:convert';
import 'package:flutter/services.dart';

/// 종이 성경처럼 문단으로 이어 쓰기 위한 문단 시작 절.
/// 데이터: assets/data/paragraphs.json (World English Bible 공개 도메인 USFM의
/// 문단·시 줄 표시, tools/paragraphs/build_paragraphs.dart). 1절은 늘 문단 시작.
class ParagraphService {
  static Map<String, dynamic>? _data;
  static Future<void>? _loading;

  static Future<void> load() => _loading ??= () async {
        try {
          _data = jsonDecode(await rootBundle.loadString('assets/data/paragraphs.json'))
              as Map<String, dynamic>;
        } catch (_) {
          _data = const {};
        }
      }();

  static bool get isLoaded => _data != null;

  /// 이 장에서 새 문단이 시작되는 절 (1절 포함). 아직 못 읽었으면 1절만.
  static Set<int> starts(String bookKey, int chapter) {
    final list = (_data?[bookKey] as Map<String, dynamic>?)?['$chapter'] as List?;
    return {1, ...?list?.cast<int>()};
  }
}
