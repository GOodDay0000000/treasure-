// lib/pages/meditation_scroll_page.dart
//
// 한 절씩 묵상 — 한 화면에 한 절, 위로 넘기며 천천히 읽는 보조 모드.
// 본문 읽기(종이 성경)를 대신하지 않고, 묵상·암송용으로 곁에 둔다.
// 장 끝에 닿으면 다음 장을 이어서 불러온다.

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/verse_ref.dart';
import '../services/bookmark_service.dart';
import 'memo_detail_page.dart';

/// 한 장의 절 목록 → 묵상 쪽 목록. 본문이 빈 절(이 번역본에서 앞뒤 절에 합쳐진 절)은
/// 쪽으로 만들지 않는다 — 글 없는 쪽이 자료가 빠진 것처럼 보이고, 빈 글이 복사·표시되기 때문.
List<VerseRef> meditationVerses({
  required String version,
  required String bookKey,
  required String bookName,
  required int chapter,
  required List<String> texts,
}) =>
    [
      for (var i = 0; i < texts.length; i++)
        if (texts[i].trim().isNotEmpty)
          VerseRef(
            version: version,
            bookKey: bookKey,
            bookName: bookName,
            chapter: chapter,
            verse: i + 1,
            verseText: texts[i],
          ),
    ];

class MeditationScrollPage extends StatefulWidget {
  final String version;
  final String bookKey;
  final String bookName;
  final int chapter;
  final int verse;
  final int totalChapters;

  const MeditationScrollPage({
    super.key,
    required this.version,
    required this.bookKey,
    required this.bookName,
    required this.chapter,
    required this.verse,
    required this.totalChapters,
  });

  @override
  State<MeditationScrollPage> createState() => _MeditationScrollPageState();
}

class _MeditationScrollPageState extends State<MeditationScrollPage> {
  final List<VerseRef> _items = [];
  int _lastLoadedChapter = 0;
  bool _loading = false;
  PageController? _pc;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _pc?.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    await _loadChapter(widget.chapter);
    if (!mounted) return;
    // 고른 절이 빈 절이라 빠졌으면 그다음 절부터
    final start = _items.indexWhere((r) => r.verse >= widget.verse);
    _index = start >= 0 ? start : (_items.isEmpty ? 0 : _items.length - 1);
    setState(() => _pc = PageController(initialPage: _index));
  }

  Future<void> _loadChapter(int ch) async {
    if (_loading || ch > widget.totalChapters) return;
    _loading = true;
    try {
      final raw = await rootBundle.loadString('assets/bible/${widget.version}/${widget.bookKey}/$ch.json');
      final list = [for (final e in jsonDecode(raw) as List) e.toString()];
      _items.addAll(meditationVerses(
        version: widget.version,
        bookKey: widget.bookKey,
        bookName: widget.bookName,
        chapter: ch,
        texts: list,
      ));
      _lastLoadedChapter = ch;
    } catch (_) {
      // 장이 없으면 그대로 끝
    } finally {
      _loading = false;
      if (mounted) setState(() {});
    }
  }

  void _onPage(int i) {
    setState(() => _index = i);
    if (i >= _items.length - 3) _loadChapter(_lastLoadedChapter + 1);
  }

  Future<void> _toggleMark(VerseRef r) async {
    final marked = await BookmarkService.toggle(r);
    if (!mounted) return;
    setState(() {});
    _snack(marked ? '말씀메모에 표시했어요' : '표시를 지웠어요');
  }

  void _snack(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(milliseconds: 1400)));

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = const Color(0xFFC9A84C);
    final ink  = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub  = isDark ? const Color(0xFF7A90A4) : const Color(0xFF8A7F6E);
    final bg = isDark
        ? const [Color(0xFF0D1B2A), Color(0xFF1A2535)]
        : const [Color(0xFFFFFFFF), Color(0xFFF6F2EA)]; // 본문과 같은 흰 종이

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        foregroundColor: ink,
        title: Text(
          _items.isEmpty ? '한 절씩 묵상' : '${widget.bookName} ${_items[_index].chapter}장',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: bg),
        ),
        child: _pc == null
            ? const Center(child: CircularProgressIndicator())
            : PageView.builder(
                controller: _pc,
                scrollDirection: Axis.vertical,
                itemCount: _items.length,
                onPageChanged: _onPage,
                itemBuilder: (_, i) {
                  final r = _items[i];
                  final marked = BookmarkService.hasBookmark(r.bookKey, r.chapter, r.verse);
                  return SafeArea(
                    child: Stack(children: [
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(32, 40, 72, 40),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${r.chapter}:${r.verse}',
                                  style: TextStyle(
                                      fontSize: 15, color: gold, fontWeight: FontWeight.w700,
                                      letterSpacing: 1)),
                              const SizedBox(height: 18),
                              Text(r.verseText,
                                  style: TextStyle(
                                      fontFamily: 'NanumMyeongjo',
                                      fontSize: 26,
                                      height: 1.75,
                                      color: ink)),
                              const SizedBox(height: 22),
                              Text('${r.bookName} ${r.chapter}:${r.verse}',
                                  style: TextStyle(fontSize: 14, color: sub)),
                            ],
                          ),
                        ),
                      ),
                      // 오른쪽 세로 버튼
                      Positioned(
                        right: 12,
                        bottom: 90,
                        child: Column(children: [
                          _SideBtn(
                            icon: marked ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded,
                            label: '표시',
                            color: marked ? gold : sub,
                            onTap: () => _toggleMark(r),
                          ),
                          _SideBtn(
                            icon: Icons.edit_note_rounded,
                            label: '메모',
                            color: sub,
                            onTap: () => Navigator.push(context, MaterialPageRoute(
                                builder: (_) => MemoDetailPage(initialVerses: [r]))),
                          ),
                          _SideBtn(
                            icon: Icons.copy_rounded,
                            label: '복사',
                            color: sub,
                            onTap: () {
                              Clipboard.setData(ClipboardData(
                                  text: '${r.verseText}\n— ${r.bookName} ${r.chapter}:${r.verse}'));
                              _snack('복사했어요');
                            },
                          ),
                          _SideBtn(
                            icon: Icons.menu_book_rounded,
                            label: '본문',
                            color: sub,
                            onTap: () => Navigator.pop(context, r),
                          ),
                        ]),
                      ),
                      if (i == 0)
                        Positioned(
                          left: 0, right: 0, bottom: 24,
                          child: Column(children: [
                            Icon(Icons.keyboard_arrow_up_rounded, color: sub),
                            Text('위로 넘기면 다음 절', style: TextStyle(fontSize: 12, color: sub)),
                          ]),
                        ),
                    ]),
                  );
                },
              ),
      ),
    );
  }
}

class _SideBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _SideBtn({required this.icon, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: InkResponse(
          onTap: onTap,
          radius: 28,
          child: Column(children: [
            Icon(icon, size: 28, color: color),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 11, color: color)),
          ]),
        ),
      );
}
