import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 홈 화면 모양: 펼친 성경(기본) | 예전 카드 화면.
enum HomeStyle {
  open('펼친 성경'),
  classic('예전 홈');

  final String label;
  const HomeStyle(this.label);

  static const _key = 'home_style';
  static final ValueNotifier<HomeStyle> current = ValueNotifier(HomeStyle.open);

  static Future<void> load() async {
    final saved = (await SharedPreferences.getInstance()).getString(_key);
    current.value = values.firstWhere((s) => s.name == saved, orElse: () => open);
  }

  static Future<void> set(HomeStyle style) async {
    current.value = style;
    await (await SharedPreferences.getInstance()).setString(_key, style.name);
  }
}
