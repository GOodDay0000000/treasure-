// lib/pages/main_navigation_page.dart

import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import 'book_select_page.dart';
import 'lab_page.dart';
import 'share_page.dart';
import 'profile_page.dart';
import 'sheets/treasure_icons.dart';

class MainNavigationPage extends StatefulWidget {
  const MainNavigationPage({super.key});

  /// 하위 위젯에서 탭 전환하기 위한 진입점.
  /// 예: `MainNavigationPage.of(context)?.goToTab(1);` // 찾기
  static MainNavigationPageState? of(BuildContext context) =>
      context.findAncestorStateOfType<MainNavigationPageState>();

  @override
  State<MainNavigationPage> createState() => MainNavigationPageState();
}

class MainNavigationPageState extends State<MainNavigationPage> {
  int _currentIndex = 0;
  // 한 번이라도 연 탭만 만든다 — 앱 시작 때 찾기·나눔 탭까지 미리 그리지 않도록
  final Set<int> _opened = {0};

  /// 탭 전환 API. 범위를 벗어나면 무시.
  void goToTab(int index) {
    if (index < 0 || index >= _pages.length) return;
    if (_currentIndex == index) return;
    setState(() {
      _currentIndex = index;
      _opened.add(index);
    });
  }

  final List<Widget> _pages = const [
    BookSelectPage(),
    LabPage(),
    SharePage(),
    ProfilePage(),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // 막대가 떠 보이도록 바탕은 지금 탭과 같은 색
    final bg = _currentIndex >= 2
        ? (isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF2F2F7))
        : (isDark ? const Color(0xFF0D1B2A) : const Color(0xFFF7F9FC));
    final items = [
      (TG.bible, AppLocale.s.navBible),
      (TG.find, '찾기'),
      (TG.share, '나눔'),
      (TG.person, '마이'),
    ];
    // 폰 뒤로 버튼: 다른 탭에서는 먼저 성경 탭으로, 성경 탭에서는 앱을 닫는다.
    // 탭 위에 연 화면·시트는 저마다 길(route)이라 이 화면이 맨 위일 때만 여기로 온다 → 그쪽은 늘 하던 대로 닫힌다.
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) goToTab(0);
      },
      child: Scaffold(
      backgroundColor: bg,
      body: IndexedStack(
        index: _currentIndex,
        children: [
          for (var i = 0; i < _pages.length; i++)
            _opened.contains(i) ? _pages[i] : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Material(
                color: isDark ? const Color(0xFF1B2D3F) : Colors.white,
                elevation: 5,
                shadowColor: Colors.black.withValues(alpha: isDark ? 0.5 : 0.16),
                shape: StadiumBorder(side: BorderSide(
                    color: isDark ? const Color(0xFF2C3E50) : const Color(0xFFE6E1D6),
                    width: 0.6)),
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Row(children: [
                    for (final (i, (glyph, label)) in items.indexed)
                      _NavItem(
                        glyph: glyph,
                        label: label,
                        selected: _currentIndex == i,
                        onTap: () => goToTab(i),
                      ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final TG glyph;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _NavItem({required this.glyph, required this.label,
      required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final color = selected
        ? (isDark ? const Color(0xFFF3EEE2) : primary)
        : (isDark ? const Color(0xFF9AAABB) : const Color(0xFF6B6B70));
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            height: 52,
            decoration: ShapeDecoration(
              shape: const StadiumBorder(),
              color: selected
                  ? primary.withValues(alpha: isDark ? 0.2 : 0.1)
                  : primary.withValues(alpha: 0),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              TIcon(glyph, size: 25, color: color, on: selected,
                  accent: selected ? null : color),
              const SizedBox(height: 2),
              Text(label,
                  maxLines: 1,
                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                  style: TextStyle(
                      fontSize: 11.5, height: 1.15, color: color,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
            ]),
          ),
        ),
      ),
    );
  }
}
