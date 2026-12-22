// 성경 지도 자료 — 곳(OpenBible.info, CC BY 4.0)과 땅 모양(Natural Earth, 공개 도메인).
// 두 파일 모두 tools/map/build_map.py가 만든다. 길(map_routes.json)은 build_routes.py. 직접 고치지 말 것.
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart';

class MapPlace {
  final String name; // 개역한글 표기
  final String en;
  final String kind; // city | mount | island | water | region
  final int tier; // 1 = 멀리서도, 2 = 조금 당기면, 3 = 가까이서
  final double lon, lat;
  final int count; // 이 곳이 나오는 절 수
  final List<String> refs; // 'book:ch:v'
  final bool guess; // 학자들 견해가 갈려 가장 유력한 자리를 찍은 곳

  const MapPlace({
    required this.name, required this.en, required this.kind, required this.tier,
    required this.lon, required this.lat, required this.count, required this.refs,
    this.guess = false,
  });

  factory MapPlace.fromJson(Map<String, dynamic> j) => MapPlace(
        name: j['name'] as String,
        en: j['en'] as String,
        kind: j['kind'] as String,
        tier: j['tier'] as int,
        lon: (j['lon'] as num).toDouble(),
        lat: (j['lat'] as num).toDouble(),
        count: j['count'] as int,
        refs: (j['refs'] as List).cast<String>(),
        guess: j['guess'] == true,
      );

  String get kindLabel => switch (kind) {
        'mount' => '산',
        'island' => '섬',
        'water' => '바다·호수',
        'region' => '땅 이름',
        _ => '성읍',
      };

  Offset get scene => MapData.project(lon, lat);
}

/// 길 — 본문에 나오는 순서대로 이은 곳들 (tools/map/build_routes.py)
class MapRoute {
  final String id, name, range; // range = '행 13:1–14:28'
  final List<MapStop> stops;
  const MapRoute(this.id, this.name, this.range, this.stops);
}

class MapStop {
  final MapPlace place;
  final String ref; // 그 곳 이름이 나오는 절 'acts:13:4'
  const MapStop(this.place, this.ref);
}

class MapData {
  final List<MapPlace> places;
  final Path land, lakes, rivers;
  final List<MapRoute> routes;
  const MapData(this.places, this.land, this.lakes, this.rivers, [this.routes = const []]);

  // 지도 범위 (build_map.py와 같아야 한다)
  static const west = 8.0, east = 52.0, south = 6.0, north = 54.0;
  static const sceneWidth = 1000.0;
  static final _cos = math.cos(34 * math.pi / 180); // 이스라엘 위도에서 가로세로 비율을 맞춤
  static final _k = sceneWidth / ((east - west) * _cos);
  static double get sceneHeight => (north - south) * _k;

  /// 경도·위도 → 지도 그림 위의 자리
  static Offset project(double lon, double lat) =>
      Offset((lon - west) * _cos * _k, (north - lat) * _k);

  /// 경도·위도 네모 → 지도 그림 위의 네모
  static Rect box(double w, double e, double s, double n) =>
      Rect.fromPoints(project(w, n), project(e, s));

  static Future<MapData>? _cache;
  static Future<MapData> load() => _cache ??= _load();

  static Future<MapData> _load() async {
    final p = jsonDecode(await rootBundle.loadString('assets/data/map_places.json'))
        as Map<String, dynamic>;
    final g = jsonDecode(await rootBundle.loadString('assets/data/map_land.json'))
        as Map<String, dynamic>;
    Path build(List rings, bool close) {
      final path = Path();
      for (final r in rings) {
        final l = r as List;
        for (var i = 0; i + 1 < l.length; i += 2) {
          final o = project((l[i] as num).toDouble(), (l[i + 1] as num).toDouble());
          i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
        }
        if (close) path.close();
      }
      return path;
    }

    final places = [
      for (final e in p['places'] as List) MapPlace.fromJson(e as Map<String, dynamic>)
    ];
    final byName = {for (final e in places) e.name: e};
    final r = jsonDecode(await rootBundle.loadString('assets/data/map_routes.json'))
        as Map<String, dynamic>;
    final routes = [
      for (final e in r['routes'] as List)
        MapRoute(e['id'] as String, e['name'] as String, e['range'] as String, [
          for (final s in e['stops'] as List)
            if (byName[s['place']] != null) MapStop(byName[s['place']]!, s['ref'] as String),
        ]),
    ];
    return MapData(
      places,
      build(g['land'] as List, true),
      build(g['lakes'] as List, true),
      build(g['rivers'] as List, false),
      routes,
    );
  }
}

/// 장마다 나오는 곳 (assets/data/map_chapters.json, build_map.py) — 땅 모양을 읽지 않아 가볍다.
/// 자료(OpenBible.info)가 그 절이라 하고 본문에도 그 이름이 있는 절만 들어 있다.
class MapChapters {
  static Future<Map<String, List<(String, int)>>>? _cache;

  static Future<Map<String, List<(String, int)>>> _load() async {
    final j = jsonDecode(await rootBundle.loadString('assets/data/map_chapters.json'))
        as Map<String, dynamic>;
    return {
      for (final e in (j['chapters'] as Map<String, dynamic>).entries)
        e.key: [for (final p in e.value as List) (p[0] as String, p[1] as int)],
    };
  }

  /// 이 장에 나오는 곳 이름과 그 장에서 처음 나오는 절, 절 차례로
  static Future<List<(String, int)>> of(String bookKey, int chapter) async =>
      (await (_cache ??= _load()))['$bookKey:$chapter'] ?? const [];
}
