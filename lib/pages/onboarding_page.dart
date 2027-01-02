// lib/pages/onboarding_page.dart
//
// 최초 실행 온보딩 4단계: 환영 → 언어 → 번역본 → 읽기 편하게(화면 색·글씨 크기·글꼴, 2026-12-20)
// 마지막 단계는 고른 번역본의 시편 23:1을 종이 위에 미리 보여 준다 — 본문 화면과 같은 설정 키('font_size', 'reading_font')에 저장.
// (알림 단계는 실제 알림 기능이 생길 때 다시 넣는다)

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import '../l10n/app_strings.dart';
import '../main.dart';
import 'book_select_page.dart';
import 'main_navigation_page.dart';
import '../models/verse_ref.dart';
import 'sheets/paper_background.dart';
import 'sheets/theme_toggle.dart';
import 'sheets/lang_badge.dart';

class OnboardingPage extends StatefulWidget {
  /// 다 마쳤을 때 할 일 (없으면 앱 첫 화면으로 넘어간다)
  final VoidCallback? onDone;
  const OnboardingPage({super.key, this.onDone});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _pc = PageController();
  int _step = 0;

  AppLanguage _selectedLang = AppLanguage.ko;
  String _selectedVersion = kDefaultVersion;
  double _fontSize = 20;
  String _readingFont = 'serif';
  static const _steps = 4;

  @override
  void initState() {
    super.initState();
    _selectedLang = AppLocale.current;
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        _fontSize = p.getDouble('font_size') ?? 20;
        _readingFont = p.getString('reading_font') ?? 'serif';
      });
    });
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _next() {
    if (_step < _steps - 1) {
      _pc.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finish();
    }
  }

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_done', true);
    await prefs.setString('last_version', _selectedVersion);
    await prefs.setDouble('font_size', _fontSize);
    await prefs.setString('reading_font', _readingFont);
    if (!mounted) return;
    if (widget.onDone != null) return widget.onDone!();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const MainNavigationPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : const Color(0xFFF7F9FC);
    final gold = const Color(0xFFC9A84C);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: [
            // 단계 점
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_steps, (i) {
                  final active = i == _step;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 22 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: active
                          ? gold
                          : (isDark ? Colors.white24 : Colors.black12),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  );
                }),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pc,
                onPageChanged: (i) => setState(() => _step = i),
                children: [
                  _WelcomeStep(isDark: isDark),
                  _LanguageStep(
                    selected: _selectedLang,
                    onSelect: (lang) {
                      setState(() => _selectedLang = lang);
                      BibleApp.of(context)?.setLanguage(lang);
                    },
                    isDark: isDark,
                  ),
                  _VersionStep(
                    selected: _selectedVersion,
                    onSelect: (key) => setState(() => _selectedVersion = key),
                    isDark: isDark,
                  ),
                  _ReadingStep(
                    version: _selectedVersion,
                    fontSize: _fontSize,
                    font: _readingFont,
                    onFontSize: (v) => setState(() => _fontSize = v),
                    onFont: (v) => setState(() => _readingFont = v),
                    isDark: isDark,
                  ),
                ],
              ),
            ),
            // 하단 액션
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Row(
                children: [
                  if (_step > 0)
                    TextButton(
                      onPressed: () => _pc.previousPage(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut),
                      child: Text('이전',
                          style: TextStyle(
                              color: isDark
                                  ? Colors.white70
                                  : Colors.black54)),
                    )
                  else
                    const SizedBox(width: 64),
                  const Spacer(),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      key: const ValueKey('onboarding-next'),
                      onPressed: _next,
                      style: FilledButton.styleFrom(
                        backgroundColor: gold,
                        foregroundColor: const Color(0xFF0D1B2A),
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        _step == 0
                            ? '시작하기'
                            : _step == _steps - 1
                                ? '성경 펴기'
                                : '다음',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 1단계: 환영 ───────────────────────────────────────────────
class _WelcomeStep extends StatelessWidget {
  final bool isDark;
  const _WelcomeStep({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final textColor = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final splashAsset = isDark
        ? 'assets/images/splash_dark.png'
        : 'assets/images/splash_light.png';

    return Stack(
      children: [
        // 스플래시 이미지 재사용 (있을 때만)
        Positioned.fill(
          child: Image.asset(
            splashAsset,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox(),
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 56, 28, 0),
            // 로고·슬로건은 스플래시 이미지 하단에 포함 → 환영 문구는 비어 있는 상단 하늘에 표시
            child: Text('Treasure에 오신 것을 환영합니다',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: textColor)),
          ),
        ),
      ],
    );
  }
}

// ── 2단계: 언어 선택 ─────────────────────────────────────────
class _LanguageStep extends StatelessWidget {
  final AppLanguage selected;
  final ValueChanged<AppLanguage> onSelect;
  final bool isDark;
  const _LanguageStep({
    required this.selected,
    required this.onSelect,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final gold = const Color(0xFFC9A84C);
    final textColor = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.white60 : Colors.black54;
    final cardBg = isDark ? const Color(0xFF1B2D3F) : Colors.white;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('언어를 선택해주세요',
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: textColor)),
          const SizedBox(height: 6),
          Text('앱 전체에 적용되며 언제든 변경할 수 있어요',
              style: TextStyle(fontSize: 13, color: sub)),
          const SizedBox(height: 20),
          Expanded(
            child: GridView.builder(
              padding: EdgeInsets.zero,
              itemCount: AppLanguage.values.length,
              gridDelegate:
                  const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                childAspectRatio: 1.2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
              ),
              itemBuilder: (_, i) {
                final lang = AppLanguage.values[i];
                final sel = lang == selected;
                return GestureDetector(
                  onTap: () => onSelect(lang),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    decoration: BoxDecoration(
                      color: sel ? gold.withOpacity(0.15) : cardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: sel
                            ? gold
                            : (isDark
                                ? const Color(0xFF2C3E50)
                                : const Color(0xFFE5E5EA)),
                        width: sel ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        LangBadge(lang,
                            size: 28,
                            selected: sel,
                            color: sel
                                ? gold
                                : (isDark
                                    ? const Color(0xFF7A90A4)
                                    : const Color(0xFF1B4F72))),
                        const SizedBox(height: 6),
                        Padding(
                          padding:
                              const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            lang.label,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: sel
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: sel ? gold : textColor),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── 3단계: 번역본 선택 ───────────────────────────────────────
class _VersionStep extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelect;
  final bool isDark;
  const _VersionStep({
    required this.selected,
    required this.onSelect,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final gold = const Color(0xFFC9A84C);
    final textColor = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.white60 : Colors.black54;
    final cardBg = isDark ? const Color(0xFF1B2D3F) : Colors.white;

    final available =
        BookSelectPage.versions.where((v) => v.available).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('번역본을 선택해주세요',
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: textColor)),
          const SizedBox(height: 6),
          Text('기본 번역본이에요. 마이페이지에서 언제든 바꿀 수 있어요',
              style: TextStyle(fontSize: 13, color: sub)),
          const SizedBox(height: 20),
          Expanded(
            child: ListView.separated(
              padding: EdgeInsets.zero,
              itemCount: available.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final v = available[i];
                final sel = v.key == selected;
                return GestureDetector(
                  onTap: () => onSelect(v.key),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: sel ? gold.withOpacity(0.12) : cardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: sel
                            ? gold
                            : (isDark
                                ? const Color(0xFF2C3E50)
                                : const Color(0xFFE5E5EA)),
                        width: sel ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: sel ? gold : sub, width: 2),
                            color: sel ? gold : Colors.transparent,
                          ),
                          child: sel
                              ? const Icon(Icons.check_rounded,
                                  size: 14,
                                  color: Color(0xFF0D1B2A))
                              : null,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(v.name,
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: sel ? gold : textColor)),
                              const SizedBox(height: 2),
                              Text(v.desc,
                                  style: TextStyle(
                                      fontSize: 12, color: sub)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── 4단계: 읽기 편하게 ───────────────────────────────────────
class _ReadingStep extends StatefulWidget {
  final String version;
  final double fontSize;
  final String font; // serif | sans
  final ValueChanged<double> onFontSize;
  final ValueChanged<String> onFont;
  final bool isDark;
  const _ReadingStep({
    required this.version,
    required this.fontSize,
    required this.font,
    required this.onFontSize,
    required this.onFont,
    required this.isDark,
  });

  @override
  State<_ReadingStep> createState() => _ReadingStepState();
}

class _ReadingStepState extends State<_ReadingStep> {
  static const _sizes = [(17.0, '작게'), (20.0, '보통'), (23.0, '크게'), (26.0, '아주 크게')];
  String _loaded = '';
  List<String> _verses = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_ReadingStep old) {
    super.didUpdateWidget(old);
    if (widget.version != _loaded) _load();
  }

  // 고른 번역본의 시편 23:1–2 (본문 그대로)
  Future<void> _load() async {
    final version = widget.version;
    _loaded = version;
    try {
      final raw = await rootBundle.loadString('assets/bible/$version/psalms/23.json');
      final list = [for (final v in (jsonDecode(raw) as List).take(2)) v.toString().trim()];
      if (mounted && _loaded == version) setState(() => _verses = list);
    } catch (_) {
      if (mounted && _loaded == version) setState(() => _verses = const []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    const gold = Color(0xFFC9A84C);
    final textColor = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.white60 : Colors.black54;
    final line = isDark ? const Color(0xFF2C3E50) : const Color(0xFFE5E5EA);
    final family = widget.font == 'serif' ? 'NanumMyeongjo' : null;
    final bookName = BibleBookNames.get('psalms', AppLocale.current);

    Widget choice(String label, bool sel, VoidCallback onTap, {Key? key, TextStyle? style}) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: InkWell(
              key: key,
              onTap: onTap,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: sel ? gold.withValues(alpha: 0.15) : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: sel ? gold : line, width: sel ? 2 : 1),
                ),
                child: FittedBox(
                  child: Text(label,
                      style: (style ?? const TextStyle(fontSize: 14.5))
                          .copyWith(fontWeight: sel ? FontWeight.w700 : FontWeight.w500, color: textColor)),
                ),
              ),
            ),
          ),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      children: [
        Text('읽기 편하게 맞춰 보세요',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: textColor)),
        const SizedBox(height: 6),
        Text('본문의 보기 설정에서 언제든 바꿀 수 있어요', style: TextStyle(fontSize: 13, color: sub)),
        const SizedBox(height: 16),
        // 미리 보기: 종이 한 쪽
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: DecoratedBox(
            decoration: BoxDecoration(border: Border.all(color: line), borderRadius: BorderRadius.circular(14)),
            child: PaperBackground(
              isDark: isDark,
              child: Padding(
                key: const ValueKey('onboarding-preview'),
                padding: const EdgeInsets.fromLTRB(22, 18, 26, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$bookName 23',
                        style: TextStyle(fontFamily: 'NanumMyeongjo', fontSize: 13, color: sub)),
                    const SizedBox(height: 8),
                    Text.rich(
                      TextSpan(children: [
                        for (final (i, v) in _verses.indexed) ...[
                          if (i > 0)
                            WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Padding(
                                // 위첨자처럼 조금 올려 둔다
                                padding: EdgeInsets.only(left: 4, right: 2, bottom: widget.fontSize * 0.5),
                                child: Text('${i + 1}',
                                    style: TextStyle(fontSize: widget.fontSize * 0.55, color: sub)),
                              ),
                            ),
                          TextSpan(text: v),
                        ],
                      ]),
                      style: TextStyle(
                          fontFamily: family, fontSize: widget.fontSize, height: 1.75, color: textColor),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        DefaultTextStyle.merge(style: TextStyle(color: textColor), child: const ThemeModeRow()),
        const SizedBox(height: 14),
        Text('글씨 크기', style: TextStyle(fontSize: 16, color: textColor)),
        const SizedBox(height: 8),
        Row(children: [
          for (final (size, label) in _sizes)
            choice(label, widget.fontSize == size, () => widget.onFontSize(size),
                key: ValueKey('onboarding-size-${size.toInt()}')),
        ]),
        const SizedBox(height: 14),
        Text('글꼴', style: TextStyle(fontSize: 16, color: textColor)),
        const SizedBox(height: 8),
        Row(children: [
          choice('명조 (책처럼)', widget.font == 'serif', () => widget.onFont('serif'),
              key: const ValueKey('onboarding-font-serif'),
              style: const TextStyle(fontFamily: 'NanumMyeongjo', fontSize: 15)),
          choice('고딕 (또렷하게)', widget.font == 'sans', () => widget.onFont('sans'),
              key: const ValueKey('onboarding-font-sans')),
        ]),
      ],
    );
  }
}
