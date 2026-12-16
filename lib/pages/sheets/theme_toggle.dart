import 'package:flutter/material.dart';

import '../../main.dart';

/// 홈 맨 위 밝게/어둡게 단추 — 누르면 바로 바뀐다. (해 = 밝게, 달 = 어둡게)
class ThemeToggleButton extends StatelessWidget {
  final Color color;
  const ThemeToggleButton({super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: isDark ? '밝은 화면으로' : '어두운 화면으로',
      icon: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
          color: color, size: 23),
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
              icon: Icon(Icons.light_mode_rounded, size: 18),
              label: Text('밝게')),
          ButtonSegment(
              value: true,
              icon: Icon(Icons.dark_mode_rounded, size: 18),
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
