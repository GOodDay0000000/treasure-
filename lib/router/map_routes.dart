// lib/router/map_routes.dart
//
// 보물지도 V2 라우팅 테이블.
// MaterialApp.onGenerateRoute에 연결해 /region/* 및 /journey/* 처리.
// Phase 1: 전부 PlaceholderRegionPage로 연결.
// Phase 4~5: 각 지역/여정별 전용 페이지로 교체 예정.

import 'package:flutter/material.dart';
import '../pages/region/placeholder_region_page.dart';

/// 라우트 메타: 제목 + 배경 이미지 경로.
class _RouteEntry {
  final String title;
  final String? imagePath;
  const _RouteEntry(this.title, this.imagePath);
}

/// routeName → (한글 제목, 배경 이미지) 매핑.
/// Phase 1은 전부 PlaceholderRegionPage로 구현.
const Map<String, _RouteEntry> _entries = {
  // 7개 지역 (overview 카르투쉬)
  '/region/canaan':
      _RouteEntry('성지 (가나안)', 'assets/images/maps/canaan.png'),
  '/region/mesopotamia':
      _RouteEntry('메소포타미아', 'assets/images/maps/mesopotamia.png'),
  '/region/egypt_sinai':
      _RouteEntry('이집트·시내', 'assets/images/maps/egypt_sinai.png'),
  '/region/asia_minor':
      _RouteEntry('소아시아', 'assets/images/maps/asia_minor.png'),
  '/region/greece_rome':
      _RouteEntry('그리스·로마', 'assets/images/maps/greece_rome.png'),
  '/region/persia':
      _RouteEntry('페르시아', 'assets/images/maps/persia.png'),
  // Arabia는 전용 베이스맵 없음 → 빈 placeholder
  '/region/arabia': _RouteEntry('아라비아', null),

  // 예루살렘 인셋 (가나안 페이지에서 진입할 수도 있고, 직접 라우트도 가능)
  '/region/jerusalem':
      _RouteEntry('예루살렘', 'assets/images/maps/jerusalem.png'),

  // 3개 인물 여정
  '/journey/jesus':
      _RouteEntry('예수의 사역', 'assets/images/maps/ministry_of_jesus.png'),
  '/journey/paul':
      _RouteEntry('바울의 전도여행', 'assets/images/maps/paul_journeys.png'),
  '/journey/exodus':
      _RouteEntry('출애굽 경로', 'assets/images/maps/exodus.png'),
};

/// MaterialApp.onGenerateRoute로 전달.
/// 매칭 실패 시 null 반환 → Flutter의 기본 unknown route 처리로 폴백.
Route<dynamic>? mapOnGenerateRoute(RouteSettings settings) {
  final entry = _entries[settings.name];
  if (entry == null) return null;
  return MaterialPageRoute(
    settings: settings,
    builder: (_) => PlaceholderRegionPage(
      regionId: settings.name!.split('/').last,
      regionTitle: entry.title,
      backgroundImage: entry.imagePath,
    ),
  );
}
