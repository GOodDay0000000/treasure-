import 'dart:convert';
import 'dart:ui';
import 'package:shared_preferences/shared_preferences.dart';

/// 본문 위에 손으로 쓴 필기 한 획.
/// 좌표는 그 장 본문(장 머리 포함) 안의 위치. 글씨 크기·글꼴·화면 폭이 바뀌면
/// 글자 자리가 달라지므로, 쓸 때의 보기 상태(layout)를 함께 저장하고
/// 같은 보기일 때만 그린다.
class InkStroke {
  final List<Offset> points;
  final int color;        // ARGB (라이트 잉크 기준, 다크에선 inkFor로 짝 색)
  final double width;
  final bool highlighter; // 형광펜: 굵고 반투명
  final String layout;
  const InkStroke({
    required this.points,
    required this.color,
    required this.width,
    required this.highlighter,
    required this.layout,
  });

  Map<String, dynamic> toJson() => {
        'c': color,
        'w': width,
        if (highlighter) 'h': 1,
        'l': layout,
        // x,y를 소수 한 자리로 납작하게
        'p': [
          for (final p in points) ...[
            (p.dx * 10).round() / 10,
            (p.dy * 10).round() / 10,
          ]
        ],
      };

  factory InkStroke.fromJson(Map<String, dynamic> m) {
    final raw = (m['p'] as List).cast<num>();
    return InkStroke(
      points: [
        for (var i = 0; i + 1 < raw.length; i += 2)
          Offset(raw[i].toDouble(), raw[i + 1].toDouble()),
      ],
      color: m['c'] as int,
      width: (m['w'] as num).toDouble(),
      highlighter: m['h'] == 1,
      layout: m['l'] as String,
    );
  }
}

/// 보기 상태 → 필기 짝맞춤 키. 폭은 8px 단위로 묶어 작은 차이는 같은 보기로 본다.
/// lines: 절마다 보기(한 절씩 줄 바꿈). 클래식(문단)은 예전 키와 같게 꼬리표 없음.
String inkLayoutKey({
  required double fontSize,
  required String font,
  required double width,
  bool lines = false,
}) =>
    '${fontSize.toStringAsFixed(0)}|$font|${(width / 8).round() * 8}${lines ? '|lines' : ''}';

/// 레이아웃 키에서 보기 상태 꺼내기 (다른 보기로 쓴 필기 안내용)
({double fontSize, String font, double width, bool lines})? parseInkLayout(String key) {
  final p = key.split('|');
  if (p.length < 3) return null;
  return (
    fontSize: double.tryParse(p[0]) ?? 20,
    font: p[1],
    width: double.tryParse(p[2]) ?? 0,
    lines: p.length > 3 && p[3] == 'lines',
  );
}

class PageInkService {
  static String _key(String bookKey, int chapter) => 'page_ink:$bookKey:$chapter';

  static Future<List<InkStroke>> load(String bookKey, int chapter) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(bookKey, chapter));
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => InkStroke.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(String bookKey, int chapter, List<InkStroke> strokes) async {
    final prefs = await SharedPreferences.getInstance();
    if (strokes.isEmpty) {
      await prefs.remove(_key(bookKey, chapter));
    } else {
      await prefs.setString(
          _key(bookKey, chapter), jsonEncode([for (final s in strokes) s.toJson()]));
    }
  }
}
