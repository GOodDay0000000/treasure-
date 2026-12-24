// 홈 '펼친 성경' — 읽던 자리가 펼쳐진 종이 성경 한 쪽.
// 왼쪽 위 가름끈(꽂아 둔 것만) · 오른쪽 옆면 색인(구약 검정, 신약 빨강) · 이어서 읽기.
import 'package:flutter/material.dart';

import '../../l10n/app_strings.dart';
import '../../services/home_style.dart';
import '../../services/reading_history.dart';
import '../../services/ribbon_service.dart';
import 'leather_index.dart';
import 'paper_background.dart';

/// 홈에 펼쳐 보일 첫 절. 장 끝이라 남은 글이 짧으면 앞 절부터 보여 준다.
int homeStartVerse(List<String> verses, int verse) {
  if (verses.isEmpty) return 1;
  var start = verse.clamp(1, verses.length);
  var length = verses.skip(start - 1).fold(0, (n, v) => n + v.length);
  while (start > 1 && length < 180) {
    start--;
    length += verses[start - 1].length;
  }
  return start;
}

class OpenBiblePage extends StatelessWidget {
  final bool isDark;
  final double height;
  final String versionName, dateLabel, bookName;
  final int chapter, verse;
  final List<String> verses;
  final List<ReadingSpot?> ribbons;
  final VoidCallback onResume, onVersion, onPicker;
  final ValueChanged<ReadingSpot> onRibbon;
  final void Function(bool isNew, int group) onIndex;

  const OpenBiblePage({
    super.key,
    required this.isDark,
    required this.height,
    required this.versionName,
    required this.dateLabel,
    required this.bookName,
    required this.chapter,
    required this.verse,
    required this.verses,
    required this.ribbons,
    required this.onResume,
    required this.onVersion,
    required this.onPicker,
    required this.onRibbon,
    required this.onIndex,
  });

  static const double _indexW = 30;

  @override
  Widget build(BuildContext context) {
    final paper = isDark ? PaperBackground.darkPaper : PaperBackground.lightPaper;
    final ink = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? const Color(0xFF93A3B3) : const Color(0xFF756D62);
    final line = isDark ? const Color(0xFF2C3E50) : const Color(0xFFD9D2C4);
    final gold = isDark ? const Color(0xFFC9A84C) : const Color(0xFF9A7722);
    final primary = Theme.of(context).colorScheme.primary;
    final small = TextStyle(
        fontFamily: 'NanumMyeongjo', fontSize: 12.5,
        fontWeight: FontWeight.w700, color: sub);
    final placed = [
      for (final (i, spot) in ribbons.indexed)
        if (spot != null) (RibbonService.ribbons[i], spot),
    ];

    return SizedBox(
      height: height,
      child: Stack(children: [
        Positioned.fill(
          right: _indexW,
          child: Container(
            clipBehavior: Clip.hardEdge,
            decoration: BoxDecoration(
              color: paper,
              border: Border(
                left: BorderSide(color: line, width: 5), // 책등 쪽
                top: BorderSide(color: line),
                bottom: BorderSide(color: line),
                right: const BorderSide(color: Color(0xFFCFAE5E), width: 3), // 금박
              ),
            ),
            child: PaperBackground(
              isDark: isDark,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 쪽 머리: 날짜
                    SizedBox(
                      height: 44,
                      child: Row(children: [
                        SizedBox(width: placed.length * 17.0),
                        Expanded(
                          child: Text(dateLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              style: small),
                        ),
                      ]),
                    ),
                    Container(
                      height: 3,
                      decoration: BoxDecoration(
                          border: Border.symmetric(
                              horizontal: BorderSide(color: line, width: 0.8))),
                    ),
                    // 펼친 자리 — 어디를 눌러도 이어서 읽는다
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onResume,
                        child: Column(children: [
                          const SizedBox(height: 10),
                          Text(bookName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: small.copyWith(fontSize: 15)),
                          Text('$chapter',
                              style: TextStyle(
                                  fontFamily: 'NanumMyeongjo',
                                  fontSize: 40, height: 1.15,
                                  fontWeight: FontWeight.w700, color: gold)),
                          const SizedBox(height: 8),
                          Expanded(
                            child: Stack(children: [
                              Positioned.fill(child: _text(ink, sub)),
                              Align(
                                alignment: Alignment.bottomCenter,
                                child: FilledButton(
                                  key: const ValueKey('home-resume'),
                                  onPressed: onResume,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: primary,
                                    foregroundColor:
                                        isDark ? const Color(0xFF0D1B2A) : Colors.white,
                                    minimumSize: const Size(0, 46),
                                    padding: const EdgeInsets.symmetric(horizontal: 22),
                                    shape: const StadiumBorder(),
                                    textStyle: const TextStyle(
                                        fontFamily: 'NanumMyeongjo',
                                        fontSize: 16, fontWeight: FontWeight.w700),
                                  ),
                                  // 이 장에 없는 절 번호는 적지 않는다
                                  child: Text(verse > 1 && (verses.isEmpty || verse <= verses.length)
                                      ? '$verse절부터 이어서 읽기' : '이어서 읽기'),
                                ),
                              ),
                            ]),
                          ),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: Semantics(
                          button: true,
                          label: '번역본 바꾸기',
                          child: OutlinedButton(
                            key: const ValueKey('home-version'),
                            onPressed: onVersion,
                            style: _buttonStyle(OutlinedButton.styleFrom(
                                foregroundColor: ink, side: BorderSide(color: line))),
                            child: FittedBox(
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                Text(versionName),
                                Icon(Icons.expand_more_rounded, size: 19, color: sub),
                              ]),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: onPicker,
                          style: _buttonStyle(OutlinedButton.styleFrom(
                              foregroundColor: ink, side: BorderSide(color: line))),
                          child: const FittedBox(child: Text('성경 전체')),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
            ),
          ),
        ),
        // 가름끈 — 누르면 꽂아 둔 자리로
        for (final (i, (ribbon, spot)) in placed.indexed)
          Positioned(
            left: 10 + i * 17.0,
            top: 0,
            child: Semantics(
              button: true,
              label: '${ribbon.name} ${spot.chapter}장 ${spot.verse}절로',
              child: GestureDetector(
                key: ValueKey('home-ribbon-$i'),
                behavior: HitTestBehavior.opaque,
                onTap: () => onRibbon(spot),
                child: SizedBox(
                  width: 17,
                  height: 80,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ClipPath(
                      clipper: const _RibbonClipper(),
                      child: Container(
                          width: 10, height: const [74.0, 58.0, 66.0][i % 3],
                          color: ribbon.color),
                    ),
                  ),
                ),
              ),
            ),
          ),
        // 옆면 색인
        Positioned(
          right: 0, top: 56, bottom: 14, width: _indexW,
          child: Column(children: [
            for (final (i, g) in kOtGroups.indexed) _tab(g, false, i),
            for (final (i, g) in kNtGroups.indexed) _tab(g, true, i),
          ]),
        ),
      ]),
    );
  }

  static ButtonStyle _buttonStyle(ButtonStyle base) => base.copyWith(
        minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 8)),
        shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(3))),
        textStyle: const WidgetStatePropertyAll(TextStyle(
            fontFamily: 'NanumMyeongjo', fontSize: 16, fontWeight: FontWeight.w700)),
      );

  Widget _text(Color ink, Color sub) {
    final start = homeStartVerse(verses, verse);
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.black, Colors.black, Colors.transparent],
        stops: [0, 0.5, 0.88],
      ).createShader(r),
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: SizedBox(
          width: double.infinity,
          child: Text.rich(
            TextSpan(children: [
              for (var n = start; n <= verses.length && n < start + 14; n++)
                if (verses[n - 1].trim().isNotEmpty) ...[
                  if (n > 1)
                    WidgetSpan(
                      child: Transform.translate(
                        offset: const Offset(0, -6),
                        child: Text('$n ', style: TextStyle(fontSize: 10, color: sub)),
                      ),
                    ),
                  TextSpan(text: '${verses[n - 1].trim()} '),
                ],
            ]),
            style: TextStyle(
                fontFamily: 'NanumMyeongjo', fontSize: 17.5, height: 1.8, color: ink),
          ),
        ),
      ),
    );
  }

  Widget _tab((String, String, int) g, bool isNew, int i) {
    const shape = BorderRadius.horizontal(right: Radius.circular(11));
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: Semantics(
          button: true,
          label: '${isNew ? '신약' : '구약'} ${g.$1}',
          excludeSemantics: true,
          child: Material(
            color: leatherOf(isNew),
            shape: RoundedRectangleBorder(
                borderRadius: shape,
                side: BorderSide(color: kGoldLeaf.withValues(alpha: 0.4), width: 0.6)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: ValueKey('home-index-${isNew ? 'nt' : 'ot'}-$i'),
              onTap: () => onIndex(isNew, i),
              child: SizedBox.expand(
                child: AppLocale.current == AppLanguage.ko
                    ? Center(
                        child: FittedBox(child: Text(g.$2, style: goldLeafStyle(14))))
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RibbonClipper extends CustomClipper<Path> {
  const _RibbonClipper();
  @override
  Path getClip(Size s) => Path()
    ..lineTo(s.width, 0)
    ..lineTo(s.width, s.height)
    ..lineTo(s.width / 2, s.height - 7)
    ..lineTo(0, s.height)
    ..close();
  @override
  bool shouldReclip(_RibbonClipper old) => false;
}

/// 홈 모양 고르기 (홈 편집 시트 · 마이페이지 화면 설정).
class HomeStylePicker extends StatelessWidget {
  const HomeStylePicker({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<HomeStyle>(
        valueListenable: HomeStyle.current,
        builder: (_, style, _) => SegmentedButton<HomeStyle>(
          showSelectedIcon: false,
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          segments: [
            for (final s in HomeStyle.values)
              ButtonSegment(value: s, label: FittedBox(child: Text(s.label, maxLines: 1))),
          ],
          selected: {style},
          onSelectionChanged: (s) => HomeStyle.set(s.first),
        ),
      );
}
