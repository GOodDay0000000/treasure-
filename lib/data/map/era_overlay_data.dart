// lib/data/map/era_overlay_data.dart
//
// 시대별 지도 오버레이 공용 모델.
// 좌표는 assets/images/bible_map.png의 0~1 비율 (해상도 독립).

import 'package:flutter/material.dart';
import 'eras.dart';

enum PlaceType { capital, city, town, mountain, sea, river, region }

class TerritoryRegion {
  final String name;
  final Color fillColor;
  final List<Offset> polygon;     // 0~1 비율 좌표
  final String? labelText;        // 기본: name
  final Offset? labelPosition;    // 기본: polygon 중심

  // ── 디테일 메타데이터 (Phase 2) ──────────────────
  final String? hebrew;           // 히브리어 원문 (예: 'יְהוּדָה')
  final String? meaning;          // 이름의 뜻 (예: '찬양')
  final String? shortDesc;        // 1~2줄 설명
  final List<String> cities;      // 주요 도시명
  final String? capitalCity;
  final String? bookKey;          // 관련 성경 책 (bible_read_page 이동용)

  const TerritoryRegion({
    required this.name,
    required this.fillColor,
    required this.polygon,
    this.labelText,
    this.labelPosition,
    this.hebrew,
    this.meaning,
    this.shortDesc,
    this.cities = const [],
    this.capitalCity,
    this.bookKey,
  });

  /// polygon의 bounding box (0~1 정규화). 자동 줌인 대상 영역.
  Rect get bounds {
    if (polygon.isEmpty) return Rect.zero;
    double minX = polygon.first.dx, maxX = polygon.first.dx;
    double minY = polygon.first.dy, maxY = polygon.first.dy;
    for (final p in polygon) {
      if (p.dx < minX) minX = p.dx;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy < minY) minY = p.dy;
      if (p.dy > maxY) maxY = p.dy;
    }
    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }
}

class PlaceLabel {
  final String name;
  final Offset position;
  final PlaceType type;
  final int minZoomLevel; // Phase 3에서 줌 시스템 구축 시 사용

  const PlaceLabel({
    required this.name,
    required this.position,
    this.type = PlaceType.city,
    this.minZoomLevel = 0,
  });
}

class MapBorder {
  final String? name;
  final List<Offset> path;
  final Color color;
  final double strokeWidth;
  final bool dashed;

  const MapBorder({
    this.name,
    required this.path,
    this.color = const Color(0xFF8B7355),
    this.strokeWidth = 1.5,
    this.dashed = false,
  });
}

/// 한 시대의 지도 레이어 전체 — 영토, 지명, 국경.
class EraOverlay {
  final BiblicalEra era;
  final List<TerritoryRegion> territories;
  final List<PlaceLabel> places;
  final List<MapBorder> borders;

  const EraOverlay({
    required this.era,
    this.territories = const [],
    this.places = const [],
    this.borders = const [],
  });
}
