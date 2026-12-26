// 사전 탭의 깊이 읽기 화면(주제별 탐구·통계)이 함께 쓰는 종이책 모양과 조각들
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_strings.dart';
import '../../models/verse_ref.dart';
import '../bible_read_page.dart';
import '../book_select_page.dart';
import 'paper_background.dart';

class StudyColors {
  final bool isDark;
  final Color primary;
  const StudyColors(this.isDark, this.primary);
  factory StudyColors.of(BuildContext c) => StudyColors(
      Theme.of(c).brightness == Brightness.dark, Theme.of(c).colorScheme.primary);

  Color get paper => isDark ? PaperBackground.darkPaper : PaperBackground.lightPaper;
  Color get ink => isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
  Color get sub => isDark ? const Color(0xFF9DACBA) : const Color(0xFF6B645A);
  Color get line => isDark ? const Color(0xFF34485B) : const Color(0xFFDDD6C8);
  Color get gold => isDark ? const Color(0xFFC9A84C) : const Color(0xFF8A6A1C);

  TextStyle serif(double size, {Color? color, double height = 1.4}) => TextStyle(
      fontFamily: 'NanumMyeongjo', fontSize: size, height: height,
      fontWeight: FontWeight.w700, color: color ?? ink);
  TextStyle get body => TextStyle(fontSize: 16, height: 1.75, color: ink);
  TextStyle get small => TextStyle(fontSize: 13.5, height: 1.55, color: sub);
}

/// 종이 바탕 + 가운데 제목
class StudyScaffold extends StatelessWidget {
  final String title;
  final Widget child;
  const StudyScaffold({super.key, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    return Scaffold(
      backgroundColor: c.paper,
      appBar: AppBar(
        backgroundColor: c.paper,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(title, style: c.serif(17)),
        bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 0.8, color: c.line)),
      ),
      body: PaperBackground(isDark: c.isDark, child: SafeArea(top: false, child: child)),
    );
  }
}

/// 장 제목: 금색 작은 선 + 명조
class StudyHeading extends StatelessWidget {
  final String title;
  final String? note;
  const StudyHeading(this.title, {super.key, this.note});

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 40, bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 28, height: 2, color: c.gold),
        const SizedBox(height: 10),
        Text(title, style: c.serif(21)),
        if (note != null) ...[
          const SizedBox(height: 4),
          Text(note!, style: c.small),
        ],
      ]),
    );
  }
}

/// 이름 · 막대 · 수. 한 가지 색만 쓴다 (크기만 견주는 그림).
class StudyBar extends StatelessWidget {
  final String label, value;
  final double fraction;
  final VoidCallback? onTap;
  const StudyBar({super.key, required this.label, required this.value,
      required this.fraction, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    return Semantics(
      button: onTap != null,
      label: '$label $value',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: onTap == null ? 32 : 40,
          child: Row(children: [
            SizedBox(
              width: 104,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(label, style: TextStyle(fontSize: 14, color: c.ink)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: fraction.clamp(0.012, 1.0),
                  child: Container(
                    height: 12,
                    decoration: BoxDecoration(
                      color: c.primary.withValues(alpha: 0.85),
                      borderRadius:
                          const BorderRadius.horizontal(right: Radius.circular(4)),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 62,
              child: Text(value,
                  maxLines: 1,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontSize: 13, color: c.sub,
                      fontFeatures: const [FontFeature.tabularFigures()])),
            ),
          ]),
        ),
      ),
    );
  }
}

String bookNameOf(String key) => BibleBookNames.get(key, AppLocale.current);

/// 'john:3:16' → '요한복음 3:16', 'john:3' → '요한복음 3장'
String refLabel(String ref, {bool chapterOnly = false}) {
  final p = ref.split(':');
  return p.length > 2 && !chapterOnly
      ? '${bookNameOf(p[0])} ${p[1]}:${p[2]}'
      : '${bookNameOf(p[0])} ${p[1]}${p[0] == 'psalms' ? '편' : '장'}';
}

/// 본문에서 그 절로. 'book:ch'면 장 처음부터.
Future<void> openRef(BuildContext context, String ref) async {
  final p = ref.split(':');
  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return;
  await Navigator.push(context, MaterialPageRoute(
    builder: (_) => BibleReadPage(
      version: prefs.getString('last_version') ?? kDefaultVersion,
      bookKey: p[0],
      bookName: bookNameOf(p[0]),
      chapter: int.parse(p[1]),
      totalChapters: BookSelectPage.getChapterCount(p[0]),
      highlightVerse: p.length > 2 ? int.parse(p[2]) : null,
    ),
  ));
}

/// 지금 고른 번역본의 절 글. [version]을 주면 그 번역본의 글
/// (통계처럼 개역한글에서 센 숫자 옆에는 개역한글 본문이 와야 한다).
Future<String> loadVerseText(String ref, {String? version}) async {
  final p = ref.split(':');
  version ??= (await SharedPreferences.getInstance()).getString('last_version') ??
      kDefaultVersion;
  try {
    final l = jsonDecode(await rootBundle
        .loadString('assets/bible/$version/${p[0]}/${p[1]}.json')) as List;
    return l[int.parse(p[2]) - 1].toString().trim();
  } catch (_) {
    return '';
  }
}

/// 구절 이름 + 본문 글. 누르면 본문으로.
class VerseQuote extends StatefulWidget {
  final String verseRef;
  final String? trailing;
  /// 비워 두면 지금 읽는 번역본. 'korv'처럼 주면 늘 그 번역본의 글을 보여 준다
  final String? version;
  VerseQuote(this.verseRef, {this.trailing, this.version})
      : super(key: ValueKey('quote-$verseRef'));
  @override
  State<VerseQuote> createState() => _VerseQuoteState();
}

class _VerseQuoteState extends State<VerseQuote> {
  late final Future<String> _text =
      loadVerseText(widget.verseRef, version: widget.version);

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    return InkWell(
      onTap: () => openRef(context, widget.verseRef),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration:
            BoxDecoration(border: Border(bottom: BorderSide(color: c.line, width: 0.7))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(refLabel(widget.verseRef),
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700, color: c.gold)),
            ),
            if (widget.trailing != null) Text(widget.trailing!, style: c.small),
            Icon(Icons.chevron_right_rounded, size: 18, color: c.sub),
          ]),
          const SizedBox(height: 4),
          FutureBuilder<String>(
            future: _text,
            builder: (_, s) => Text(s.data ?? '',
                style: c.serif(16, height: 1.75).copyWith(fontWeight: FontWeight.w400)),
          ),
        ]),
      ),
    );
  }
}

/// 네모난 종이 꼬리표 (구절·장·주제로 가는 작은 단추)
class StudyTag extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const StudyTag(this.label, {super.key, required this.onTap, this.selected = false});

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.primary : Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
            side: BorderSide(color: selected ? c.primary : c.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Text(label,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? (c.isDark ? const Color(0xFF0D1B2A) : Colors.white)
                        : c.ink)),
          ),
        ),
      ),
    );
  }
}
