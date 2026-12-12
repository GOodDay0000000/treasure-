// lib/pages/sheets/illustration_view.dart
//
// 성경 그림 보여 주기 — 주석 패널 위 가로 줄(ChapterIllustrationStrip)과
// 누르면 열리는 크게 보기(showIllustration: 두 손가락으로 확대, 제목·구절·출처).

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_strings.dart';
import '../../services/illustration_service.dart';

const _gold = Color(0xFFC9A84C);

/// 그림 한 장 (불러오는 동안 종이색 칸, 실패하면 그림 아이콘)
class IllustrationImage extends StatelessWidget {
  final BibleIllustration item;
  final BoxFit fit;
  final bool large;
  const IllustrationImage(this.item, {super.key, this.fit = BoxFit.cover, this.large = false});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ph = isDark ? const Color(0xFF16273A) : const Color(0xFFF1ECE2);
    return Image.network(
      large ? item.image : item.small,
      fit: fit,
      loadingBuilder: (_, child, p) => p == null ? child : ColoredBox(color: ph),
      errorBuilder: (_, __, ___) => ColoredBox(
        color: ph,
        child: Center(child: Icon(Icons.image_outlined, color: isDark ? Colors.white38 : Colors.black26)),
      ),
    );
  }
}

/// 이 장의 그림을 가로로. 그림이 없으면 아무것도 그리지 않음.
class ChapterIllustrationStrip extends StatelessWidget {
  final String bookKey;
  final int chapter;
  final int? highlightVerse;
  const ChapterIllustrationStrip({super.key, required this.bookKey, required this.chapter, this.highlightVerse});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    final fg = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    return FutureBuilder<List<BibleIllustration>>(
      future: IllustrationService().forChapter(bookKey, chapter),
      builder: (_, snap) {
        var list = snap.data ?? const <BibleIllustration>[];
        if (list.isEmpty) return const SizedBox.shrink();
        final hv = highlightVerse;
        if (hv != null) {
          // 고른 절 그림을 앞으로
          list = [...list.where((i) => i.covers(hv)), ...list.where((i) => !i.covers(hv))];
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('그림 ${list.length}',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: sub)),
          const SizedBox(height: 8),
          SizedBox(
            height: 176,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (ctx, i) {
                final it = list[i];
                return GestureDetector(
                  onTap: () => showIllustration(ctx, it),
                  child: SizedBox(
                    width: list.length == 1 ? 220 : 132,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox.expand(child: IllustrationImage(it)),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(it.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: fg)),
                      Text('${it.ref}절', style: TextStyle(fontSize: 11, color: sub)),
                    ]),
                  ),
                );
              },
            ),
          ),
        ]);
      },
    );
  }
}

/// 그림 크게 보기 (어두운 화면 가득, 두 손가락 확대)
Future<void> showIllustration(BuildContext context, BibleIllustration it, {VoidCallback? onOpenVerse}) {
  final book = BibleBookNames.get(it.book, AppLocale.current);
  return Navigator.of(context).push(PageRouteBuilder<void>(
    opaque: false,
    barrierDismissible: true,
    pageBuilder: (ctx, _, __) => Scaffold(
      backgroundColor: const Color(0xF5080B10), // 거의 검정 — 뒤 화면이 비치지 않게
      body: SafeArea(
        child: Column(children: [
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              tooltip: '닫기',
              icon: const Icon(Icons.close_rounded, color: Colors.white70),
              onPressed: () => Navigator.pop(ctx),
            ),
          ),
          Expanded(
            child: InteractiveViewer(
              maxScale: 5,
              child: Center(child: IllustrationImage(it, fit: BoxFit.contain, large: true)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(it.title,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
              const SizedBox(height: 4),
              Row(children: [
                Text('$book ${it.ref}절', style: const TextStyle(fontSize: 14, color: _gold)),
                if (onOpenVerse != null) ...[
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      Navigator.pop(ctx);
                      onOpenVerse();
                    },
                    child: const Text('본문 보기',
                        style: TextStyle(fontSize: 13, color: Colors.white70, decoration: TextDecoration.underline)),
                  ),
                ],
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: Text('${it.titleEn} · ${BibleIllustration.credit}',
                      style: const TextStyle(fontSize: 11, color: Colors.white54)),
                ),
                IconButton(
                  tooltip: '그림 출처 보기',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.info_outline_rounded, size: 18, color: Colors.white54),
                  onPressed: () => launchUrl(Uri.parse(it.page), mode: LaunchMode.externalApplication),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    ),
    transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
  ));
}
