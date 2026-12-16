import 'package:flutter/material.dart';

import '../../main.dart';
import 'treasure_icons.dart';

/// 홈 맨 위 밝게/어둡게 단추 — 누르면 바로 바뀐다. (해 = 밝게, 달 = 어둡게)
class ThemeToggleButton extends StatelessWidget {
  final Color color;
  const ThemeToggleButton({super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: isDark ? '밝은 화면으로' : '어두운 화면으로',
      icon: TIcon(isDark ? TG.sun : TG.moon, color: color, size: 25),
      onPressed: () => BibleApp.of(context)?.toggleTheme(),
    );
  }
}

/// 본문 보기 설정의 '화면 색' 줄 (밝게 | 어둡게).
class ThemeModeRow extends StatelessWidget {
  const ThemeModeRow({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(children: [
      const Expanded(child: Text('화면 색', style: TextStyle(fontSize: 16))),
      SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(
              value: false,
              icon: TIcon(TG.sun, size: 20),
              label: Text('밝게')),
          ButtonSegment(
              value: true,
              icon: TIcon(TG.moon, size: 20),
              label: Text('어둡게')),
        ],
        selected: {isDark},
        onSelectionChanged: (v) {
          if (v.first != isDark) BibleApp.of(context)?.toggleTheme();
        },
      ),
    ]);
  }
}
