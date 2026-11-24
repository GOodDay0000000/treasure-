// lib/services/cross_reference_service.dart
//
// 구절 교차참조 서비스.
// 에셋: assets/data/cross_references.json
//   OpenBible.info 교차참조 (CC BY 4.0) → tools/build_cross_ref.py로 변환
// 포맷: {"genesis:1:1": ["exodus:20:11", ...], ...}

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// compute()에서 호출되므로 top-level.
Map<String, List<String>> _parseIndex(String raw) {
  final obj = jsonDecode(raw) as Map<String, dynamic>;
  return {
    for (final e in obj.entries) e.key: (e.value as List).cast<String>(),
  };
}

class CrossRef {
  final String bookKey;
  final int chapter;
  final int verse;

  const CrossRef({
    required this.bookKey,
    required this.chapter,
    required this.verse,
  });

  /// "matthew:1:1" → CrossRef
  static CrossRef? parse(String raw) {
    final parts = raw.split(':');
    if (parts.length != 3) return null;
    final c = int.tryParse(parts[1]);
    final v = int.tryParse(parts[2]);
    if (c == null || v == null) return null;
    return CrossRef(bookKey: parts[0], chapter: c, verse: v);
  }

  String get key => '$bookKey:$chapter:$verse';
  String get label => '$bookKey $chapter:$verse';
}

class CrossReferenceService {
  static final CrossReferenceService _i = CrossReferenceService._();
  factory CrossReferenceService() => _i;
  CrossReferenceService._();

  Map<String, List<String>>? _index;
  bool _loading = false;

  /// 앱 시작 시 fire-and-forget으로 호출 가능 (main isolate 백그라운드 로드).
  /// 이미 로드됐거나 로드 중이면 즉시 반환.
  Future<void> preload() => _ensureLoaded();

  Future<void> _ensureLoaded() async {
    if (_index != null) return;
    // 동시 호출 시 한 번만 로드
    while (_loading) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    if (_index != null) return;
    _loading = true;
    try {
      final raw = await rootBundle.loadString('assets/data/cross_references.json');
      // 5MB 넘는 JSON 해석은 isolate에서 — 앱 시작 직후 화면 멈춤(ANR) 방지
      _index = await compute(_parseIndex, raw);
    } catch (_) {
      _index = {};
    } finally {
      _loading = false;
    }
  }

  /// 특정 구절의 교차참조. 없으면 빈 리스트.
  Future<List<CrossRef>> getReferences(
      String bookKey, int chapter, int verse) async {
    await _ensureLoaded();
    final key = '$bookKey:$chapter:$verse';
    final raw = _index?[key] ?? const [];
    return raw.map(CrossRef.parse).whereType<CrossRef>().toList();
  }
}
