// lib/pages/bible_read_page.dart

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/verse_ref.dart';
import '../models/bookmark.dart';
import '../models/highlight.dart';
import '../models/memo.dart';
import '../services/bookmark_service.dart';
import '../services/highlight_service.dart';
import '../services/memo_service.dart';
import 'memo_detail_page.dart';
import 'memo_list_page.dart';
import 'bookmark_page.dart';
import 'highlight_list_page.dart';
import 'dictionary_page.dart';
import 'search_page.dart';
import '../l10n/app_strings.dart';
import 'book_select_page.dart';
import 'sheets/commentary_sheet.dart';
import 'sheets/cross_reference_sheet.dart';
import '../services/cross_reference_service.dart';
import '../services/experience_service.dart';

/// 장 JSON을 List<String>으로 파싱. isolate(compute)에서 호출되므로 top-level.
const _emptyVerseNotice = '(이 번역본에는 본문이 없거나 앞뒤 절에 포함되어 있습니다)';

List<String> _parseChapterJson(String raw) {
  final data = json.decode(raw) as List<dynamic>;
  return data.map((e) {
    final verse = e.toString();
    return verse.trim().isEmpty ? _emptyVerseNotice : verse;
  }).toList();
}

class BibleReadPage extends StatefulWidget {
  final String version;
  final String bookKey;
  final String bookName;
  final int    chapter;
  final int    totalChapters;
  final int?   highlightVerse;

  const BibleReadPage({
    super.key,
    required this.version,
    required this.bookKey,
    required this.bookName,
    required this.chapter,
    required this.totalChapters,
    this.highlightVerse,
  });

  @override
  State<BibleReadPage> createState() => _BibleReadPageState();
}

class _BibleReadPageState extends State<BibleReadPage>
    with SingleTickerProviderStateMixin {

  // ── 페이지 ─────────────────────────────────────────────────
  late PageController _pageController;
  late int _currentChapter;

  // ── 본문 ───────────────────────────────────────────────────
  List<String> verses   = [];
  bool         isLoading = true;

  // ── 장 캐시 (이전/다음 장 프리로드용) ────────────────────
  final Map<int, List<String>> _chapterCache = {};
  // 읽는 중인 장 — 프리로드와 실제 로드가 겹쳐도 같은 장을 한 번만 읽는다
  final Map<int, Future<List<String>>> _inflight = {};

  // ── 폰트 ───────────────────────────────────────────────────
  double _fontSize = 20.0;

  // ── 북마크/형광펜/메모 ────────────────────────────────────
  Map<int, Bookmark>  _bookmarksByVerse  = {};
  Map<int, Highlight> _highlightsByVerse = {};
  Set<int>            _memoVerseNumbers  = {};

  // ── 절 선택 (다중 토글) ───────────────────────────────────
  // 각 절 탭 = 그 절만 토글. 이미 선택이면 해제, 아니면 추가.
  // 연속/비연속 상관없이 자유 누적 선택.
  // 빈 곳 탭 또는 '전체 해제' 버튼 = 모두 해제.
  Set<int> _selectedVerses = {};
  late AnimationController _barController;
  late Animation<Offset>   _barSlide;

  bool get _hasSelection => _selectedVerses.isNotEmpty;

  // ── 스크롤 & 절 추적 ────────────────────────────────────────
  final ScrollController    _scrollController = ScrollController();
  final Map<int, GlobalKey> _verseKeys        = {};
  final GlobalKey           _highlightKey     = GlobalKey();


  // ── 클래식 모드 ────────────────────────────────────────────────
  bool _classicMode = false;

  // ── 하이라이트 절 만료 여부 ──────────────────────────────────
  bool _highlightExpired = false;

  // ── 하단 바 숨김/표시 ────────────────────────────────────────
  bool     _bottomBarVisible = true;
  DateTime _lastScrollTime   = DateTime.now();

  @override
  void initState() {
    super.initState();
    _currentChapter = widget.chapter;
    _pageController = PageController(initialPage: _currentChapter - 1);

    _barController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _barSlide = Tween<Offset>(
      begin: const Offset(0, 1),
      end:   Offset.zero,
    ).animate(CurvedAnimation(parent: _barController, curve: Curves.easeOut));

    _loadPrefs();
    _loadBibleText(_currentChapter);
    _loadChapterData(_currentChapter);
    _saveLastRead();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _barController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ── 설정 로드/저장 ─────────────────────────────────────────
  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _fontSize    = prefs.getDouble('font_size') ?? 20.0;
      _classicMode = prefs.getBool('classic_mode') ?? false;
      // 'verse_tap_enabled' 키는 더 이상 사용하지 않음.
      // 기존 사용자 저장값은 방치 (충돌 없음, 나중에 정리 가능).
    });
  }

  Future<void> _savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('font_size', _fontSize);
    await prefs.setBool('classic_mode', _classicMode);
  }

  Future<void> _saveLastRead() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_version',   widget.version);
    await prefs.setString('last_book_key',  widget.bookKey);
    await prefs.setString('last_book_name', widget.bookName);
    await prefs.setInt   ('last_chapter',   _currentChapter);
    // 연구소 탭이 사용하는 last_read_* 키도 함께 갱신
    await prefs.setString('last_read_book',    widget.bookKey);
    await prefs.setInt   ('last_read_chapter', _currentChapter);
  }

  Future<void> _saveLastVerse(int v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('last_read_verse', v);
  }

  // ── 데이터 로드 ────────────────────────────────────────────
  void _loadChapterData(int chapter) {
    setState(() {
      _bookmarksByVerse  = BookmarkService.getByChapter(widget.bookKey, chapter);
      _highlightsByVerse = HighlightService.getByChapter(widget.bookKey, chapter);
      _memoVerseNumbers  = MemoService.getVerseNumbersWithMemos(widget.bookKey, chapter);
    });
  }

  Future<List<String>> _fetchChapter(int chapter) {
    final cached = _chapterCache[chapter];
    if (cached != null) return Future.value(cached);
    // whenComplete 콜백은 아무것도 반환하지 않아야 한다 — remove()가 돌려주는
    // 이 Future 자신을 기다리게 되면 영원히 끝나지 않는다.
    return _inflight[chapter] ??= _readChapter(chapter).whenComplete(() {
      _inflight.remove(chapter);
    });
  }

  Future<List<String>> _readChapter(int chapter) async {
    final path = 'assets/bible/${widget.version}/${widget.bookKey}/$chapter.json';
    final raw  = await rootBundle.loadString(path);
    // jsonDecode를 isolate에서 실행 — 메인 스레드 프레임 드롭 방지
    final list = await compute(_parseChapterJson, raw);
    _chapterCache[chapter] = list;
    // 현재 장에서 ±3 범위 밖은 메모리 정리 (프리로드 범위 확대)
    _chapterCache.removeWhere((k, _) => (k - _currentChapter).abs() > 3);
    return list;
  }

  void _preloadNeighbors(int chapter) {
    // ±2 장을 선제 로드 — 스와이프 연속 시 체감 지연 제거
    for (final n in [chapter - 2, chapter - 1, chapter + 1, chapter + 2]) {
      if (n < 1 || n > widget.totalChapters) continue;
      if (_chapterCache.containsKey(n) || _inflight.containsKey(n)) continue;
      // 실패는 조용히 무시 (선제 로드일 뿐)
      _fetchChapter(n).catchError((_) => <String>[]);
    }
  }

  Future<void> _loadBibleText(int chapter) async {
    // 캐시 히트 → 즉시 표시, 스피너 없음
    final cached = _chapterCache[chapter];
    if (cached != null) {
      setState(() {
        verses = cached;
        isLoading = false;
        _verseKeys.clear();
        _highlightExpired = false;
        // 방어적 초기화 — chapter가 바뀐 직후 선택 잔존 방지
        if (chapter != _currentChapter || _selectedVerses.isNotEmpty) {
          _selectedVerses = <int>{};
        }
      });
      if (_selectedVerses.isEmpty) _barController.reverse();
      // 첫 방문 장만 +10 EXP (중복 방지는 서비스가 처리)
      ExperienceService.markChapterRead(widget.bookKey, chapter);
      if (widget.highlightVerse != null && chapter == widget.chapter) {
        _scrollToVerse(widget.highlightVerse!);
        Future.delayed(const Duration(milliseconds: 1500), () {
          if (mounted) setState(() => _highlightExpired = true);
        });
      }
      _preloadNeighbors(chapter);
      return;
    }

    setState(() {
      isLoading = true;
      _verseKeys.clear();
      _highlightExpired = false;
      // 방어적 초기화
      _selectedVerses = <int>{};
    });
    _barController.reverse();
    try {
      final list = await _fetchChapter(chapter);
      if (!mounted) return;
      setState(() {
        verses    = list;
        isLoading = false;
      });
      // 첫 방문 장만 +10 EXP — ExperienceService가 중복 방지
      ExperienceService.markChapterRead(widget.bookKey, chapter);
      if (widget.highlightVerse != null && chapter == widget.chapter) {
        _scrollToVerse(widget.highlightVerse!);
        // 1.5초 후 하이라이트 자동 소멸
        Future.delayed(const Duration(milliseconds: 1500), () {
          if (mounted) setState(() => _highlightExpired = true);
        });
      }
      _preloadNeighbors(chapter);
    } catch (e) {
      if (!mounted) return;
      setState(() { verses = ['해당 장을 불러올 수 없어요.']; isLoading = false; });
    }
  }

  // ── 절 스크롤 추적 ─────────────────────────────────────────
  void _scrollToVerse(int verseNum) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 150), () {
        final key = _verseKeys[verseNum];
        final ctx = key?.currentContext;
        if (ctx == null) return;
        Scrollable.ensureVisible(
          ctx,
          duration:  const Duration(milliseconds: 450),
          curve:     Curves.easeOutCubic,
          alignment: 0.1,
        );
      });
    });
  }

  // ── 페이지 전환 ────────────────────────────────────────────
  void _onPageChanged(int pageIndex) {
    final newChapter = pageIndex + 1;
    final cached = _chapterCache[newChapter];
    setState(() {
      _currentChapter = newChapter;
      // 선택 · 키 · 하이라이트 만료 · 하단바 표시 상태 전부 초기화
      _selectedVerses = <int>{};
      _verseKeys.clear();
      _highlightExpired = false;
      _bottomBarVisible = true;
      // 캐시 히트면 즉시 새 장 텍스트로, 아니면 잠시 빈 채로
      verses = cached ?? <String>[];
      isLoading = cached == null;
    });
    // 액션바 강제 숨김
    _barController.reverse();
    _loadBibleText(newChapter);
    _loadChapterData(newChapter);
    _saveLastRead();
  }

  // ── 절 선택 (토글) ─────────────────────────────────────────
  void _selectVerse(int verseNum) {
    if (verses.isEmpty) return;
    final idx = verseNum - 1;
    if (idx < 0 || idx >= verses.length) return;

    setState(() {
      if (_selectedVerses.contains(verseNum)) {
        // 이미 선택 → 그 절만 해제 (다른 선택은 유지)
        _selectedVerses = {..._selectedVerses}..remove(verseNum);
      } else {
        // 새 절 → 선택 추가 (누적)
        _selectedVerses = {..._selectedVerses, verseNum};
      }
    });

    if (_hasSelection) {
      _barController.forward();
      HapticFeedback.selectionClick();
      _scrollToVerse(verseNum);
      _saveLastVerse(verseNum);
    } else {
      _barController.reverse();
    }
  }

  void _clearSelection() {
    if (_selectedVerses.isEmpty) return;
    setState(() => _selectedVerses = {});
    _barController.reverse();
  }

  // 스테일 verseNum이 섞이지 않도록 현재 verses.length 기준으로 걸러줌.
  // 장 전환 레이스에서 이전 장의 인덱스가 살아남는 상황 방어.
  Set<int> _prunedSelection() =>
      _selectedVerses.where((n) => n >= 1 && n <= verses.length).toSet();

  // ── 폰트 버튼 조절 ─────────────────────────────────────────
  void _changeFontSize(double delta) {
    setState(() { _fontSize = (_fontSize + delta).clamp(12.0, 32.0); });
    _savePrefs();
  }

  // ── 스크롤 시 하단 바 숨김 ─────────────────────────────────
  void _onScrollNotification(ScrollNotification notification) {
    if (notification is ScrollUpdateNotification) {
      if (_bottomBarVisible) setState(() => _bottomBarVisible = false);
      _lastScrollTime = DateTime.now();
      Future.delayed(const Duration(milliseconds: 600), () {
        if (!mounted) return;
        if (DateTime.now().difference(_lastScrollTime).inMilliseconds >= 550) {
          setState(() => _bottomBarVisible = true);
        }
      });
    }
  }

  // ── 선택된 절들을 VerseRef 리스트로 (범위 체크 포함) ────────
  List<VerseRef> _selectedRefs() {
    final sorted = _prunedSelection().toList()..sort();
    return sorted.map(_makeVerseRef).toList();
  }

  // 선택된 절들의 공통 하이라이트 키. 전부 동일하면 그 키, 아니면 null.
  String? _computeSharedHighlight(Set<int> selection) {
    if (selection.isEmpty) return null;
    final keys =
        selection.map((n) => _highlightsByVerse[n]?.colorKey).toSet();
    return keys.length == 1 ? keys.first : null;
  }

  // ── 형광펜 (다중) ──────────────────────────────────────────
  Future<void> _applyHighlight(String colorKey) async {
    final refs = _selectedRefs();
    if (refs.isEmpty) return;
    // 모두 같은 색이면 토글로 지워지고, 아니면 일괄 적용됨
    final pruned = _prunedSelection();
    final colors =
        pruned.map((n) => _highlightsByVerse[n]?.colorKey).toSet();
    final allSame = colors.length == 1 && colors.first == colorKey;
    for (final ref in refs) {
      await HighlightService.save(ref, colorKey);
    }
    _loadChapterData(_currentChapter);
    _snack(allSame
        ? '형광펜을 지웠어요'
        : '${refs.length}절에 ${HighlightColor.fromKey(colorKey).label} 형광펜');
  }

  // ── 북마크 (다중) ──────────────────────────────────────────
  Future<void> _toggleBookmark() async {
    final refs = _selectedRefs();
    if (refs.isEmpty) return;
    final allMarked =
        refs.every((r) => _bookmarksByVerse.containsKey(r.verse));
    if (allMarked) {
      for (final ref in refs) {
        await BookmarkService.toggle(ref);
      }
      _snack('${refs.length}절 북마크 해제');
    } else {
      for (final ref in refs) {
        if (!_bookmarksByVerse.containsKey(ref.verse)) {
          await BookmarkService.toggle(ref);
        }
      }
      _snack('${refs.length}절 북마크 저장 ★');
    }
    _loadChapterData(_currentChapter);
  }

  // ── 복사 (다중) ────────────────────────────────────────────
  void _copyVerse() {
    final pruned = _prunedSelection();
    if (pruned.isEmpty) return;
    final sorted = pruned.toList()..sort();
    final lines = <String>[];
    for (final n in sorted) {
      final idx = n - 1;
      if (idx < 0 || idx >= verses.length) continue;
      lines.add('$n ${verses[idx]}');
    }
    if (lines.isEmpty) return;
    Clipboard.setData(ClipboardData(text: lines.join('\n')));
    _snack('${lines.length}절 복사됐어요');
  }

  // ── 주석 시트 ──────────────────────────────────────────────
  void _openCommentary() {
    final focusVerse = _prunedSelection().isEmpty
        ? null
        : (_prunedSelection().toList()..sort()).first;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => CommentarySheet(
        bookKey: widget.bookKey,
        chapter: _currentChapter,
        highlightVerse: focusVerse,
      ),
    );
  }

  // ── 보기 설정 시트 (글자 크기 · 클래식 모드) ────────────────
  void _showViewSettings() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheet) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('보기 설정',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  Row(children: [
                    const Expanded(
                        child: Text('글자 크기', style: TextStyle(fontSize: 16))),
                    IconButton.outlined(
                      tooltip: '글자 작게',
                      icon: const Icon(Icons.text_decrease_rounded),
                      onPressed: _fontSize <= 12
                          ? null
                          : () {
                              _changeFontSize(-2);
                              setSheet(() {});
                            },
                    ),
                    SizedBox(
                      width: 48,
                      child: Text('${_fontSize.round()}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                    IconButton.outlined(
                      tooltip: '글자 크게',
                      icon: const Icon(Icons.text_increase_rounded),
                      onPressed: _fontSize >= 32
                          ? null
                          : () {
                              _changeFontSize(2);
                              setSheet(() {});
                            },
                    ),
                  ]),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('클래식 모드', style: TextStyle(fontSize: 16)),
                    subtitle: const Text('절을 이어서 문단처럼 읽어요. 이때는 절 선택이 꺼져요.'),
                    value: _classicMode,
                    onChanged: (v) {
                      setState(() => _classicMode = v);
                      _savePrefs();
                      setSheet(() {});
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ── 형광펜 색 선택 모달 ────────────────────────────────────
  // 플로팅 액션바의 🖍️ 아이콘 탭 시 호출.
  // 색 탭 → _applyHighlight(key) (토글 동작 — 같은 색 다시 누르면 해제).
  // "지우기" 버튼 → 공유색(sharedHighlightKey) 있을 때만 활성, 탭 시 그 색으로
  // _applyHighlight 호출 → 내부 토글로 제거됨.
  void _showHighlightModal() {
    final shared = _computeSharedHighlight(_prunedSelection());
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _HighlightModal(
        sharedKey: shared,
        isDark: Theme.of(context).brightness == Brightness.dark,
        onPick: (key) {
          Navigator.pop(context);
          _applyHighlight(key);
        },
        onClear: shared == null
            ? null
            : () {
                Navigator.pop(context);
                // 토글 로직: 같은 색으로 save 호출 → 내부에서 delete됨
                _applyHighlight(shared);
              },
      ),
    );
  }

  // ── 교차 참조 시트 ─────────────────────────────────────────
  void _openCrossReference() {
    final pruned = _prunedSelection();
    if (pruned.isEmpty) return;
    final sorted = pruned.toList()..sort();
    final verse = sorted.first;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => CrossReferenceSheet(
        version: widget.version,
        bookKey: widget.bookKey,
        chapter: _currentChapter,
        verse: verse,
        onSelect: (CrossRef r) {
          Navigator.pop(context);
          _clearSelection();
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => BibleReadPage(
                version: widget.version,
                bookKey: r.bookKey,
                bookName: BibleBookNames.get(r.bookKey, AppLocale.current),
                chapter: r.chapter,
                totalChapters: BookSelectPage.getChapterCount(r.bookKey),
                highlightVerse: r.verse,
              ),
            ),
          );
        },
      ),
    );
  }

  // ── 메모 (다중) ────────────────────────────────────────────
  void _goToMemo() {
    final refs = _selectedRefs();
    if (refs.isEmpty) return;
    _clearSelection();
    _showMemoSelector(refs);
  }

  void _showMemoSelector(List<VerseRef> verseRefs) {
    final memos  = MemoService.getAll();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _MemoSelectorSheet(
        verseRefs:    verseRefs,
        memos:        memos,
        isDark:       isDark,
        primaryColor: Theme.of(context).colorScheme.primary,
        onNewMemo: () {
          Navigator.pop(context);
          Navigator.push(context,
            MaterialPageRoute(
              builder: (_) => MemoDetailPage(initialVerses: verseRefs),
            ),
          ).then((_) => _loadChapterData(_currentChapter));
        },
        onExistingMemo: (memo) async {
          Navigator.pop(context);
          int added = 0;
          for (final vr in verseRefs) {
            if (await MemoService.addVerse(memo.id, vr)) added++;
          }
          _loadChapterData(_currentChapter);
          _snack(added > 0
              ? '"${memo.previewTitle}"에 $added절 추가'
              : '이미 추가된 구절이에요');
        },
      ),
    );
  }

  // ── 성경 전체 Bottom Sheet ───────────────────────────────────
  void _showBiblePicker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _BiblePickerSheet(
        version: widget.version,
        onSelect: (bookKey, bookName, chapter, {int? verse}) {
          Navigator.pop(context); // Bottom Sheet 닫기
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => BibleReadPage(
                version:       widget.version,
                bookKey:       bookKey,
                bookName:      bookName,
                chapter:       chapter,
                totalChapters: BookSelectPage.getChapterCount(bookKey),
                highlightVerse: verse,
              ),
            ),
          );
        },
      ),
    );
  }

  // ── 헬퍼 ───────────────────────────────────────────────────
  // verses 범위를 방어해서 장 이동 중 out-of-range로 빨간 화면 뜨는 것 방지
  VerseRef _makeVerseRef(int verseNum) {
    final idx = verseNum - 1;
    final text = (idx >= 0 && idx < verses.length) ? verses[idx] : '';
    return VerseRef(
      version:   widget.version,
      bookKey:   widget.bookKey,
      bookName:  widget.bookName,
      chapter:   _currentChapter,
      verse:     verseNum,
      verseText: text,
    );
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      duration: const Duration(seconds: 1),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  // ── ⋯ 메뉴 핸들러 ──────────────────────────────────────────
  void _onMenuSelected(_ReadMenuAction action) {
    switch (action) {
      case _ReadMenuAction.bookmarks:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const BookmarkPage()));
        break;
      case _ReadMenuAction.highlights:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const HighlightListPage()));
        break;
      case _ReadMenuAction.memos:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const MemoListPage()));
        break;
      case _ReadMenuAction.help:
        _showReadingHelp();
        break;
    }
  }

  void _showReadingHelp() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final textColor =
        isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final subColor =
        isDark ? const Color(0xFF7A90A4) : Colors.grey.shade600;
    final bg = isDark ? const Color(0xFF1B2D3F) : Colors.white;

    Widget section(String title, List<Widget> items) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.play_arrow_rounded, size: 14, color: primary),
              const SizedBox(width: 4),
              Text(title,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: primary)),
            ]),
            const SizedBox(height: 6),
            ...items,
            const SizedBox(height: 14),
          ],
        );

    Widget bullet(String t) => Padding(
          padding: const EdgeInsets.only(left: 16, bottom: 4),
          child: Text('• $t',
              style: TextStyle(
                  fontSize: 12.5, color: textColor, height: 1.55)),
        );

    Widget note(String t) => Padding(
          padding: const EdgeInsets.only(left: 16, top: 2, bottom: 2),
          child: Text(t,
              style: TextStyle(
                  fontSize: 11.5,
                  color: subColor,
                  fontStyle: FontStyle.italic,
                  height: 1.5)),
        );

    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: bg,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(Icons.help_outline_rounded,
                      color: primary, size: 22),
                  const SizedBox(width: 8),
                  Text('본문 읽기 도움말',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: textColor)),
                ]),
                const SizedBox(height: 16),
                section('읽기', [
                  bullet('← → 좌우 스와이프로 장 이동'),
                  bullet('📜 클래식 모드: 장 전체를 이어진 글처럼 읽기 (상단 글자 아이콘 → 보기 설정)'),
                  bullet('🔤 글자 크기: 상단 글자 아이콘 → 보기 설정'),
                  bullet('💬 주석: 상단 말풍선 아이콘 (절을 선택하면 그 절부터)'),
                ]),
                section('복사하는 법', [
                  bullet('일반 모드: 절을 탭해서 선택 → 하단 바에서 복사'),
                  bullet('클래식 모드: 원하는 부분을 꾹 눌러 드래그 → 복사'),
                ]),
                section('선택한 절로 할 수 있는 것', [
                  bullet('복사 / 형광펜 / 보물 표시 / 메모 / 참조'),
                  note('화면 하단 바에서 선택'),
                ]),
                section('관리', [
                  bullet('⋯ 메뉴에서 북마크 / 형광펜 / 메모 목록 확인'),
                ]),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text('닫기',
                        style: TextStyle(
                            color: primary,
                            fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Build ───────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isDark    = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final bgColor   = isDark ? const Color(0xFF1A2535) : const Color(0xFFFFF8F0);
    final primary   = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        title: Text('${BibleBookNames.get(widget.bookKey, AppLocale.current)} ${AppLocale.s.chapter(_currentChapter)}',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        actions: [
          // 주석: 한 번에 열기
          IconButton(
            icon: const Icon(Icons.comment_rounded, size: 20),
            tooltip: '주석',
            onPressed: _openCommentary,
          ),
          // 보기 설정: 글자 크기 · 클래식 모드
          IconButton(
            icon: const Icon(Icons.text_fields_rounded, size: 22),
            tooltip: '보기 설정',
            onPressed: _showViewSettings,
          ),
          // ⋯ 메뉴: 관리/도움말
          PopupMenuButton<_ReadMenuAction>(
            tooltip: '더보기',
            icon: const Icon(Icons.more_vert_rounded, size: 20),
            onSelected: _onMenuSelected,
            itemBuilder: (_) => [
              PopupMenuItem<_ReadMenuAction>(
                value: _ReadMenuAction.bookmarks,
                child: Row(children: const [
                  Icon(Icons.bookmark_rounded, size: 18),
                  SizedBox(width: 10),
                  Text('북마크 관리'),
                ]),
              ),
              PopupMenuItem<_ReadMenuAction>(
                value: _ReadMenuAction.highlights,
                child: Row(children: const [
                  Icon(Icons.brush_rounded, size: 18),
                  SizedBox(width: 10),
                  Text('형광펜 관리'),
                ]),
              ),
              PopupMenuItem<_ReadMenuAction>(
                value: _ReadMenuAction.memos,
                child: Row(children: const [
                  Icon(Icons.edit_note_rounded, size: 18),
                  SizedBox(width: 10),
                  Text('메모 관리'),
                ]),
              ),
              const PopupMenuDivider(),
              PopupMenuItem<_ReadMenuAction>(
                value: _ReadMenuAction.help,
                child: Row(children: const [
                  Icon(Icons.help_outline_rounded, size: 18),
                  SizedBox(width: 10),
                  Text('본문 읽기 도움말'),
                ]),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Stack(
        children: [
          // ── PageView + 스크롤 감지 ────────────────────────
          NotificationListener<ScrollNotification>(
            onNotification: (n) { _onScrollNotification(n); return false; },
            child: PageView.builder(
              controller:    _pageController,
              onPageChanged: _onPageChanged,
              itemCount:     widget.totalChapters,
              physics:       const PageScrollPhysics(),
              itemBuilder: (_, pageIndex) {
                final ch = pageIndex + 1;
                final isCurrent = ch == _currentChapter;
                // 페이지별 독립 데이터 조회 — 캐시 hit면 즉시 렌더
                final List<String>? cached = _chapterCache[ch];
                final List<String>? pageVerses = isCurrent
                    ? (verses.isNotEmpty ? verses : cached)
                    : cached;
                // 이웃 페이지 캐시 miss → 백그라운드 로드 (fire-and-forget)
                if (pageVerses == null && !isCurrent) {
                  _fetchChapter(ch).then((_) {
                    if (mounted) setState(() {});
                  }).catchError((_) {});
                }
                final ready =
                    pageVerses != null && pageVerses.isNotEmpty;
                return GestureDetector(
                  onTap: isCurrent ? _clearSelection : null,
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOut,
                    switchOutCurve: Curves.easeIn,
                    child: !ready
                        ? _VerseSkeleton(
                            key: ValueKey('sk-$ch'),
                            isDark: isDark,
                            fontSize: _fontSize,
                          )
                        : (isCurrent
                            ? KeyedSubtree(
                                key: ValueKey('cur-$ch'),
                                child: _buildVerseList(
                                    isDark, textColor, primary),
                              )
                            : KeyedSubtree(
                                key: ValueKey('nb-$ch'),
                                child: _buildNeighborVerseList(
                                    pageVerses,
                                    ch,
                                    isDark,
                                    textColor,
                                    primary),
                              )),
                  ),
                );
              },
            ),
          ),

          // ── 절 선택 액션바 ────────────────────────────────
          Positioned(
            left: 0, right: 0, bottom: 0,
            child: SlideTransition(
              position: _barSlide,
              child: () {
                final pruned = _prunedSelection();
                if (pruned.isEmpty || verses.isEmpty) return const SizedBox();
                final sortedNums = pruned.toList()..sort();
                final refs = sortedNums.map(_makeVerseRef).toList();
                return _VerseActionBar(
                  verseRefs: refs,
                  isDark: isDark,
                  allBookmarked: pruned.every(_bookmarksByVerse.containsKey),
                  sharedHighlightKey: _computeSharedHighlight(pruned),
                  anyMemo: pruned.any(_memoVerseNumbers.contains),
                  onClose: _clearSelection,
                  onHighlight: _showHighlightModal,
                  onBookmark: _toggleBookmark,
                  onCopy: _copyVerse,
                  onMemo: _goToMemo,
                  onCrossRef: _openCrossReference,
                );
              }(),
            ),
          ),

          // ── 하단 고정 버튼 (스크롤 시 숨김) ─────────────
          if (_prunedSelection().isEmpty)
            Positioned(
              left: 0, right: 0, bottom: 0,
              child: AnimatedSlide(
                offset:   _bottomBarVisible ? Offset.zero : const Offset(0, 1),
                duration: const Duration(milliseconds: 250),
                curve:    Curves.easeInOut,
                child: AnimatedOpacity(
                  opacity:  _bottomBarVisible ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: _FixedBottomBar(
                    isDark:   isDark,
                    primary:  primary,
                    onDictionary:  () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => DictionaryPage())),
                    onSearch: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SearchPage())),
                    onNextChapter: () => _pageController.nextPage(
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeInOut),
                    onBibleList:   () => _showBiblePicker(),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── 이웃 페이지 렌더 (스와이프 중 미리보기) ─────────────────
  // 비인터랙티브 · 장식 없음 · 스냅 즉시 _buildVerseList로 교체됨
  Widget _buildNeighborVerseList(
    List<String> vs,
    int chapter,
    bool isDark,
    Color textColor,
    Color primary,
  ) {
    if (_classicMode) {
      return IgnorePointer(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 130),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Text('$chapter장',
                    style: TextStyle(
                        fontSize: _fontSize * 1.1,
                        fontWeight: FontWeight.bold,
                        color: primary)),
              ),
              RichText(
                text: TextSpan(
                  style: TextStyle(
                      fontSize: _fontSize, height: 2.0, color: textColor),
                  children: List.generate(vs.length, (i) {
                    final n = i + 1;
                    return TextSpan(children: [
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 3),
                          child: Text('$n ',
                              style: TextStyle(
                                  fontSize: _fontSize * 0.6,
                                  color: primary.withOpacity(0.7),
                                  fontWeight: FontWeight.bold,
                                  height: 1)),
                        ),
                      ),
                      TextSpan(text: '${vs[i]} '),
                    ]);
                  }),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return IgnorePointer(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(
            left: 20, right: 20, top: 12, bottom: 130),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: List.generate(vs.length, (i) {
            final n = i + 1;
            return Padding(
              padding: const EdgeInsets.only(
                  right: 8, top: 10, bottom: 10),
              child: RichText(
                text: TextSpan(children: [
                  TextSpan(
                    text: '$n  ',
                    style: TextStyle(
                      fontSize: _fontSize * 0.7,
                      color: Colors.grey.shade500,
                      height: 1.9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  TextSpan(
                    text: vs[i],
                    style: TextStyle(
                      fontSize: _fontSize,
                      height: 1.9,
                      color: textColor,
                    ),
                  ),
                ]),
              ),
            );
          }),
        ),
      ),
    );
  }

  // ── 절 목록 렌더링 ──────────────────────────────────────────
  Widget _buildVerseList(bool isDark, Color textColor, Color primary) {
    if (_classicMode) return _buildClassicView(isDark, textColor, primary);
    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.only(left: 20, right: 20, top: 12, bottom: 130),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(verses.length, (index) {
          final verseNum    = index + 1;
          final isSelected  = _selectedVerses.contains(verseNum);
          final isBookmarked = _bookmarksByVerse.containsKey(verseNum);
          final highlight   = _highlightsByVerse[verseNum];
          final hasMemo     = _memoVerseNumbers.contains(verseNum);
          final isTarget    = !_highlightExpired &&
                              widget.highlightVerse == verseNum &&
                              widget.chapter == _currentChapter;

          final key = _verseKeys.putIfAbsent(verseNum, () => GlobalKey());

          // 보물 컨셉: 북마크는 테마와 무관하게 골드로 통일
          const treasureGold = Color(0xFFC9A84C);
          Color? bg;
          if (isSelected)        bg = primary.withOpacity(isDark ? 0.2 : 0.1);
          else if (highlight != null) {
            final base = highlight.highlightColor.color;
            bg = isDark ? base.withOpacity(0.35) : base.withOpacity(0.65);
          } else if (isBookmarked) {
            bg = isDark
                ? treasureGold.withOpacity(0.18)
                : treasureGold.withOpacity(0.10);
          } else if (isTarget) {
            bg = primary.withOpacity(isDark ? 0.15 : 0.08);
          }

          Color? borderColor;
          if (isSelected)        borderColor = primary;
          else if (isBookmarked) borderColor = treasureGold;
          else if (hasMemo)      borderColor = primary.withOpacity(0.5);
          else if (isTarget)     borderColor = primary.withOpacity(0.4);

          Color numColor = Colors.grey.shade500;
          if (isSelected || hasMemo || isTarget) numColor = primary;
          else if (isBookmarked) numColor = treasureGold;

          // 일반 모드는 탭=절 선택 단일 행동. 선택된 절은 하단 플로팅 바에서
          // 복사/형광펜/북마크/메모/교차참조. 꾹 누르기 복사는 클래식 모드에서.
          return KeyedSubtree(
            key: key,
            child: GestureDetector(
              key: isTarget ? _highlightKey : null,
              onTap: () => _selectVerse(verseNum),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: const EdgeInsets.symmetric(vertical: 2),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(10),
                  border: borderColor != null
                      ? Border(left: BorderSide(color: borderColor, width: 3))
                      : null,
                ),
                padding: EdgeInsets.only(
                  left: borderColor != null ? 10 : 0,
                  right: 8, top: 10, bottom: 10,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      // 일반 모드는 탭-선택 전용 → RichText (GestureDetector가
                      // 탭 이벤트를 안정적으로 받도록). 꾹 눌러 복사는
                      // 클래식 모드 SelectableText에서만 가능.
                      child: RichText(
                        text: TextSpan(children: [
                          TextSpan(
                            text: '$verseNum  ',
                            style: TextStyle(
                              fontSize: _fontSize * 0.7,
                              color: numColor,
                              height: 1.9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          TextSpan(
                            text: verses[index],
                            style: TextStyle(
                              fontSize: _fontSize,
                              height: 1.9,
                              color: textColor,
                            ),
                          ),
                        ]),
                      ),
                    ),
                    if (hasMemo && !isSelected)
                      Padding(
                        padding: const EdgeInsets.only(top: 6, left: 4),
                        child: Icon(Icons.edit_note_rounded,
                            size: 16, color: primary.withOpacity(0.6)),
                      ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

// ── 클래식 모드 뷰 (책처럼 읽기) ────────────────────────────
extension _ClassicView on _BibleReadPageState {
  Widget _buildClassicView(bool isDark, Color textColor, Color primary) {

    // 제목 줄 (장 번호)
    final chapterTitle = '$_currentChapter장';

    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 130),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 장 제목
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Text(
              chapterTitle,
              style: TextStyle(
                fontSize: _fontSize * 1.1,
                fontWeight: FontWeight.bold,
                color: primary,
              ),
            ),
          ),
          // 본문: 절번호 인라인, 연속 텍스트.
          // 클래식 모드는 탭 선택 기능 없이 읽기 중심 → selection 항상 활성.
          SelectableText.rich(
            TextSpan(
              style: TextStyle(
                fontSize: _fontSize,
                height: 2.0,
                color: textColor,
              ),
              children: List.generate(verses.length, (i) {
                final verseNum = i + 1;
                return TextSpan(children: [
                  // 절 번호 (위첨자 스타일)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 3),
                      child: Text(
                        '$verseNum ',
                        style: TextStyle(
                          fontSize: _fontSize * 0.6,
                          color: primary.withOpacity(0.7),
                          fontWeight: FontWeight.bold,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
                  // 절 본문
                  TextSpan(text: '${verses[i]} '),
                ]);
              }),
            ),
            contextMenuBuilder: (ctx, state) =>
                AdaptiveTextSelectionToolbar.editableText(
              editableTextState: state,
            ),
          ),
        ],
      ),
    );
  }
}

// ── 로딩 스켈레톤 (shimmer) ───────────────────────────────────
class _VerseSkeleton extends StatefulWidget {
  final bool isDark;
  final double fontSize;
  const _VerseSkeleton({
    super.key,
    required this.isDark,
    required this.fontSize,
  });

  @override
  State<_VerseSkeleton> createState() => _VerseSkeletonState();
}

class _VerseSkeletonState extends State<_VerseSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.isDark
        ? Colors.white.withOpacity(0.08)
        : Colors.black.withOpacity(0.06);
    final highlight = widget.isDark
        ? Colors.white.withOpacity(0.18)
        : Colors.black.withOpacity(0.12);
    final lineH = widget.fontSize * 1.4;

    return SingleChildScrollView(
      padding: const EdgeInsets.only(left: 20, right: 20, top: 12, bottom: 130),
      physics: const NeverScrollableScrollPhysics(),
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List.generate(12, (i) {
              // 줄마다 길이가 다르도록 (자연스러움)
              final widths = const [0.95, 0.82, 0.72, 0.90, 0.60, 0.88, 0.78];
              final wFactor1 = widths[i % widths.length];
              final wFactor2 = widths[(i + 3) % widths.length];

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _shimmerBar(
                      widthFactor: wFactor1,
                      height: lineH * 0.55,
                      base: base,
                      highlight: highlight,
                    ),
                    const SizedBox(height: 6),
                    _shimmerBar(
                      widthFactor: wFactor2,
                      height: lineH * 0.55,
                      base: base,
                      highlight: highlight,
                    ),
                  ],
                ),
              );
            }),
          );
        },
      ),
    );
  }

  Widget _shimmerBar({
    required double widthFactor,
    required double height,
    required Color base,
    required Color highlight,
  }) {
    // Gradient stops 이동으로 shimmer 효과
    final t = _ctrl.value;
    return FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: widthFactor,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          gradient: LinearGradient(
            begin: Alignment(-1 + t * 2, 0),
            end: Alignment(1 + t * 2, 0),
            colors: [base, highlight, base],
            stops: const [0.0, 0.5, 1.0],
          ),
        ),
      ),
    );
  }
}

// ── 하단 고정 버튼 바 ─────────────────────────────────────────
class _FixedBottomBar extends StatelessWidget {
  final bool         isDark;
  final Color        primary;
  final VoidCallback onDictionary;
  final VoidCallback onSearch;
  final VoidCallback onNextChapter;
  final VoidCallback onBibleList;

  const _FixedBottomBar({
    required this.isDark,
    required this.primary,
    required this.onDictionary,
    required this.onSearch,
    required this.onNextChapter,
    required this.onBibleList,
  });

  @override
  Widget build(BuildContext context) {
    final bg  = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final sub = const Color(0xFF8E8E93);
    final div = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA);

    return Container(
      decoration: BoxDecoration(
        color: bg,
        border: Border(top: BorderSide(color: div, width: 0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.06),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 54,
          child: Row(
            children: [
              _FBtn(icon: Icons.chrome_reader_mode_rounded, label: AppLocale.s.dictionary,   color: sub, onTap: onDictionary),
              _FBtn(icon: Icons.search_rounded,             label: AppLocale.s.search,   color: sub, onTap: onSearch),
              // 중앙 다음 장 강조
              Expanded(
                child: GestureDetector(
                  onTap: onNextChapter,
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.skip_next_rounded, color: primary, size: 26),
                      Text('다음 장',
                          style: TextStyle(
                              fontSize: 10,
                              color: primary,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
              _FBtn(icon: Icons.auto_stories_rounded, label: '성경 전체', color: sub, onTap: onBibleList),
            ],
          ),
        ),
      ),
    );
  }
}

class _FBtn extends StatelessWidget {
  final IconData icon; final String label;
  final Color color;   final VoidCallback onTap;
  const _FBtn({required this.icon, required this.label,
      required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(fontSize: 10, color: color)),
            ],
          ),
        ),
      );
}

// 형광펜 색상에 의미 라벨을 매핑 — 단순 색이름이 아닌 '용도'로 인식하도록
const Map<String, String> _hlMeaning = {
  'yellow': '핵심',
  'green':  '적용',
  'blue':   '질문',
  'pink':   '감동',
  'orange': '기도',
};

// ── 절 액션바 (한 줄 심플 바) ────────────────────────────────
class _VerseActionBar extends StatelessWidget {
  final List<VerseRef> verseRefs;
  final bool           isDark;
  final bool           allBookmarked;
  final String?        sharedHighlightKey; // 모두 동일 색이면 그 키, 아니면 null
  final bool           anyMemo;
  final VoidCallback onClose;
  final VoidCallback onHighlight; // 색 선택 모달 열기
  final VoidCallback onBookmark;
  final VoidCallback onCopy;
  final VoidCallback onMemo;
  final VoidCallback onCrossRef;

  const _VerseActionBar({
    required this.verseRefs, required this.isDark,
    required this.allBookmarked, required this.sharedHighlightKey,
    required this.anyMemo, required this.onClose,
    required this.onHighlight, required this.onBookmark,
    required this.onCopy, required this.onMemo,
    required this.onCrossRef,
  });

  // 범위 라벨: 단일 "창세기 1:3", 다중 "창세기 1:3-7 · 5절"
  String get _rangeLabel {
    if (verseRefs.isEmpty) return '';
    final first = verseRefs.first;
    if (verseRefs.length == 1) return first.label;
    final last = verseRefs.last;
    return '${first.bookName} ${first.chapter}:${first.verse}-${last.verse} · ${verseRefs.length}절';
  }

  @override
  Widget build(BuildContext context) {
    // 양피지 톤 팔레트:
    //   라이트 = 흰색 (본문 #FFF8F0이 이미 크림이라 바까지 크림이면 둔탁)
    //   다크   = 딥오션 카드 #1B2D3F (테마 공용)
    final bg = isDark
        ? const Color(0xFF1B2D3F)
        : Colors.white;
    final topBorder = isDark
        ? const Color(0xFF2A3F52)
        : const Color(0xFFE8DFC5);
    final labelColor = isDark
        ? const Color(0xFFC9A84C) // 골드
        : const Color(0xFF1B4F72); // 네이비
    final sub = isDark
        ? const Color(0xFF7A90A4)
        : const Color(0xFF8E8E93);
    final primary = Theme.of(context).colorScheme.primary;
    const treasureGold = Color(0xFFC9A84C);
    final count = verseRefs.length;
    final canCrossRef = count == 1;

    // 형광펜 아이콘 색 힌트: 공유색 있으면 그 색, 없으면 null → 기본색
    final highlightTint = sharedHighlightKey != null
        ? HighlightColor.fromKey(sharedHighlightKey!).color
        : null;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        border: Border(top: BorderSide(color: topBorder, width: 0.8)),
        boxShadow: [
          BoxShadow(
            color: isDark ? Colors.black45 : Colors.black.withOpacity(0.08),
            blurRadius: 14,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          child: Row(
            children: [
              // 범위 라벨 (1절: "창 1:3" / 다중: "창 1:3-7 · 5절")
              Expanded(
                child: Text(
                  _rangeLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: labelColor,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _BarIconBtn(
                icon: Icons.copy_rounded,
                tooltip: '복사',
                isDark: isDark,
                onTap: onCopy,
              ),
              _BarIconBtn(
                icon: Icons.format_color_fill_rounded,
                tooltip: '형광펜',
                isDark: isDark,
                iconColor: highlightTint,
                onTap: onHighlight,
              ),
              _BarIconBtn(
                icon: allBookmarked
                    ? Icons.diamond
                    : Icons.diamond_outlined,
                tooltip: allBookmarked ? '보물 해제' : '보물 표시',
                isDark: isDark,
                iconColor: allBookmarked ? treasureGold : null,
                onTap: onBookmark,
              ),
              _BarIconBtn(
                icon: anyMemo
                    ? Icons.push_pin_rounded
                    : Icons.push_pin_outlined,
                tooltip: anyMemo ? '메모 수정' : '메모',
                isDark: isDark,
                iconColor: anyMemo ? primary : null,
                onTap: onMemo,
              ),
              _BarIconBtn(
                icon: Icons.account_tree_outlined,
                tooltip: canCrossRef
                    ? '참조'
                    : '한 절만 선택하면 참조를 볼 수 있어요',
                isDark: isDark,
                disabled: !canCrossRef,
                onTap: onCrossRef,
              ),
              // ✕ 닫기 (선택 해제) — 다른 아이콘과 동일한 플랫 스타일.
              // secondary action이므로 색은 sub gray로 톤 다운.
              _BarIconBtn(
                icon: Icons.close_rounded,
                tooltip: '선택 해제',
                isDark: isDark,
                iconColor: sub,
                onTap: onClose,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── 바 내부 단일 아이콘 버튼 ─────────────────────────────────
class _BarIconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool isDark;
  final bool disabled;
  final Color? iconColor; // null이면 테마 기본
  final VoidCallback onTap;

  const _BarIconBtn({
    required this.icon,
    required this.tooltip,
    required this.isDark,
    required this.onTap,
    this.disabled = false,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    // 양피지 톤 바에 어울리는 기본 아이콘 색
    //   라이트 = 네이비 / 다크 = 골드
    final defaultColor = isDark
        ? const Color(0xFFC9A84C)
        : const Color(0xFF1B4F72);
    final color = disabled
        ? defaultColor.withOpacity(0.28)
        : (iconColor ?? defaultColor);
    return Tooltip(
      message: tooltip,
      child: IconButton(
        icon: Icon(icon, size: 22, color: color),
        onPressed: disabled ? null : onTap,
        splashRadius: 22,
      ),
    );
  }
}

// ── 형광펜 색 선택 모달 ──────────────────────────────────────
class _HighlightModal extends StatelessWidget {
  final String? sharedKey; // 공유색 (없으면 null)
  final bool isDark;
  final ValueChanged<String> onPick;
  final VoidCallback? onClear; // null이면 지우기 비활성

  const _HighlightModal({
    required this.sharedKey,
    required this.isDark,
    required this.onPick,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    // 양피지 톤 모달 배경 — 라이트는 본문보다 진한 크림, 다크는 테마 카드
    final bg = isDark
        ? const Color(0xFF1B2D3F)
        : const Color(0xFFFDF7E8);
    final text = isDark
        ? const Color(0xFFE8E3D8)
        : const Color(0xFF1A1A1A);
    final sub = isDark
        ? const Color(0xFF7A90A4)
        : const Color(0xFF8E8E93);
    // 모달 타이틀 아이콘/텍스트 강조: 라이트 네이비 / 다크 골드
    final accent = isDark
        ? const Color(0xFFC9A84C)
        : const Color(0xFF1B4F72);
    final canClear = onClear != null;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // drag handle
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: sub.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              Row(children: [
                Icon(Icons.format_color_fill_rounded,
                    size: 18, color: accent),
                const SizedBox(width: 8),
                Text('형광펜',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: text)),
              ]),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 지우기 버튼
                  _ClearBtn(
                    isDark: isDark,
                    enabled: canClear,
                    onTap: canClear ? onClear! : () {},
                  ),
                  const SizedBox(width: 6),
                  // 색상 목록
                  ...HighlightColor.values.map((hc) {
                    final sel = sharedKey == hc.key;
                    final meaning = _hlMeaning[hc.key] ?? '';
                    return Expanded(
                      child: GestureDetector(
                        onTap: () => onPick(hc.key),
                        behavior: HitTestBehavior.opaque,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              width: sel ? 38 : 32,
                              height: sel ? 38 : 32,
                              decoration: BoxDecoration(
                                color: hc.color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: sel
                                      ? accent
                                      : Colors.transparent,
                                  width: 2.5,
                                ),
                                boxShadow: sel
                                    ? [
                                        BoxShadow(
                                          color: hc.color.withOpacity(0.55),
                                          blurRadius: 8,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: sel
                                  ? const Icon(Icons.check_rounded,
                                      size: 16, color: Colors.black54)
                                  : null,
                            ),
                            const SizedBox(height: 6),
                            Text(meaning,
                                style: TextStyle(
                                    fontSize: 11,
                                    color: sel ? accent : sub,
                                    fontWeight: sel
                                        ? FontWeight.w700
                                        : FontWeight.w500)),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClearBtn extends StatelessWidget {
  final bool isDark;
  final bool enabled;
  final VoidCallback onTap;
  const _ClearBtn({
    required this.isDark,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sub = isDark
        ? const Color(0xFF7A90A4)
        : const Color(0xFF8E8E93);
    // 활성 시 산호 톤 외곽선 — "지우기" 액션의 경고적 느낌.
    const coral = Color(0xFFC9583C);
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF2A3F52)
                  : const Color(0xFFF5EDD6),
              shape: BoxShape.circle,
              border: Border.all(
                color: enabled ? coral : Colors.transparent,
                width: enabled ? 1.4 : 1,
              ),
            ),
            child: Icon(
              Icons.format_color_reset_rounded,
              size: 18,
              color: enabled ? coral : sub.withOpacity(0.3),
            ),
          ),
          const SizedBox(height: 6),
          Text('지우기',
              style: TextStyle(
                  fontSize: 11,
                  color: enabled ? coral : sub.withOpacity(0.4),
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

// ── 메모 선택 시트 ────────────────────────────────────────────
class _MemoSelectorSheet extends StatelessWidget {
  final List<VerseRef> verseRefs;
  final List<Memo>     memos;
  final bool           isDark;
  final Color          primaryColor;
  final VoidCallback   onNewMemo;
  final ValueChanged<Memo> onExistingMemo;

  const _MemoSelectorSheet({
    required this.verseRefs, required this.memos,
    required this.isDark, required this.primaryColor,
    required this.onNewMemo, required this.onExistingMemo,
  });

  String get _headerLabel {
    if (verseRefs.isEmpty) return '';
    final first = verseRefs.first;
    if (verseRefs.length == 1) return first.label;
    final last = verseRefs.last;
    return '${first.bookName} ${first.chapter}:${first.verse}-${last.verse} · ${verseRefs.length}절';
  }

  @override
  Widget build(BuildContext context) {
    final bg     = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final text   = isDark ? Colors.white : Colors.black;
    final sub    = const Color(0xFF8E8E93);
    final div    = isDark ? const Color(0xFF38383A) : const Color(0xFFE5E5EA);
    final cardBg = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7);

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.65),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(width: 36, height: 4,
                decoration: BoxDecoration(color: sub, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 14),
            Text('노트에 추가',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: text)),
            const SizedBox(height: 3),
            Text(_headerLabel, style: TextStyle(fontSize: 13, color: sub)),
            const SizedBox(height: 12),
            Divider(height: 1, color: div),
            _SelectorItem(icon: Icons.add_circle_outline_rounded,
                label: '새 노트 작성', color: primaryColor, onTap: onNewMemo),
            if (memos.isNotEmpty) ...[
              Divider(height: 1, color: div),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('기존 노트에 추가', style: TextStyle(fontSize: 12, color: sub)),
                ),
              ),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: memos.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final memo = memos[i];
                    return GestureDetector(
                      onTap: () => onExistingMemo(memo),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                            color: cardBg, borderRadius: BorderRadius.circular(10)),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(memo.previewTitle,
                                      style: TextStyle(fontSize: 14,
                                          fontWeight: FontWeight.w600, color: text),
                                      maxLines: 1, overflow: TextOverflow.ellipsis),
                                  if (memo.versesLabel.isNotEmpty)
                                    Text(memo.versesLabel,
                                        style: TextStyle(fontSize: 12, color: sub)),
                                ],
                              ),
                            ),
                            Icon(Icons.add_rounded, color: primaryColor, size: 20),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ] else ...[
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text('아직 작성된 노트가 없어요\n새 노트로 시작해보세요',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: sub, height: 1.6)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── 작은 위젯들 ───────────────────────────────────────────────
class _SelectorItem extends StatelessWidget {
  final IconData icon; final String label;
  final Color color;   final VoidCallback onTap;
  const _SelectorItem({required this.icon, required this.label,
      required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(width: 16),
        Text(label, style: TextStyle(color: color, fontSize: 16)),
      ]),
    ),
  );
}

// ── 성경 선택 Bottom Sheet (읽기 화면 내부용) ─────────────────
class _BiblePickerSheet extends StatefulWidget {
  final String version;
  final void Function(String bookKey, String bookName, int chapter, {int? verse}) onSelect;

  const _BiblePickerSheet({
    required this.version,
    required this.onSelect,
  });

  @override
  State<_BiblePickerSheet> createState() => _BiblePickerSheetState();
}

class _BiblePickerSheetState extends State<_BiblePickerSheet>
    // TabController 재생성을 위해 여러 ticker 허용 mixin 사용
    // (이전 controller는 addPostFrameCallback에서 dispose → ticker 누수 방지)
    with TickerProviderStateMixin {

  late TabController _tab;
  Map<String, dynamic>? _selectedBook;
  int? _selectedChapter;
  int  _verseCount   = 0;
  bool _showVerseTab = true;

  @override
  void initState() {
    super.initState();
    _initTab();
  }

  void _initTab({int initialIndex = 0}) {
    final len = _showVerseTab ? 3 : 2;
    _tab = TabController(
        length: len, vsync: this,
        initialIndex: initialIndex.clamp(0, len - 1));
    _tab.addListener(() {
      if (!_tab.indexIsChanging) return;
      final idx = _tab.index;
      if (idx == 1 && _selectedBook == null) _tab.animateTo(0);
      if (_showVerseTab && idx == 2 && _selectedChapter == null) {
        _tab.animateTo(_selectedBook == null ? 0 : 1);
      }
    });
  }

  void _toggleVerseTab() {
    final cur = _tab.index;
    final old = _tab;
    // _showVerseTab 변경과 _tab 재생성을 한 setState 블록 안에서 원자적으로
    // → rebuild 시점에 tabs 개수와 controller.length가 항상 일치 (RangeError 방지)
    setState(() {
      _showVerseTab = !_showVerseTab;
      _initTab(initialIndex: cur.clamp(0, _showVerseTab ? 2 : 1));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void dispose() { _tab.dispose(); super.dispose(); }

  void _selectBook(Map<String, dynamic> book) {
    setState(() { _selectedBook = book; _selectedChapter = null; _verseCount = 0; });
    _tab.animateTo(1);
  }

  Future<void> _selectChapter(int chapter) async {
    setState(() => _selectedChapter = chapter);
    try {
      final path = 'assets/bible/${widget.version}/${_selectedBook!['key']}/$chapter.json';
      final raw  = await rootBundle.loadString(path);
      final list = json.decode(raw) as List;
      setState(() => _verseCount = list.length);
      if (_showVerseTab) _tab.animateTo(2);
      else widget.onSelect(_selectedBook!['key'], _selectedBook!['name'], chapter);
    } catch (_) {
      widget.onSelect(_selectedBook!['key'], _selectedBook!['name'], chapter);
    }
  }

  void _selectVerse(int verse) {
    widget.onSelect(
      _selectedBook!['key'], _selectedBook!['name'], _selectedChapter!, verse: verse);
  }

  @override
  Widget build(BuildContext context) {
    final isDark  = Theme.of(context).brightness == Brightness.dark;
    final bg      = isDark ? const Color(0xFF1A2535) : const Color(0xFFFFF8F0);
    final primary = Theme.of(context).colorScheme.primary;
    final sub     = const Color(0xFF8E8E93);

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      maxChildSize:     0.95,
      minChildSize:     0.5,
      builder: (_, ctrl) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                  color: sub.withOpacity(0.4), borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 4),

            // 탭바 + 절 탭 토글
            Row(
              children: [
                Expanded(
                  child: TabBar(
                    controller: _tab,
                    indicatorColor: primary,
                    labelColor: primary,
                    unselectedLabelColor: sub,
                    tabs: [
                      const Tab(text: '권'),
                      Tab(child: Text('장', style: TextStyle(
                          color: _selectedBook != null ? primary : sub))),
                      if (_showVerseTab)
                        Tab(child: Text('절', style: TextStyle(
                            color: _selectedChapter != null ? primary : sub))),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: _toggleVerseTab,
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(
                      color: _showVerseTab ? primary.withOpacity(0.12) : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.format_list_numbered_rounded,
                            size: 14, color: _showVerseTab ? primary : sub),
                        const SizedBox(width: 3),
                        Text('절', style: TextStyle(
                            fontSize: 11,
                            color: _showVerseTab ? primary : sub,
                            fontWeight: _showVerseTab ? FontWeight.w600 : FontWeight.normal)),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            Expanded(
              child: TabBarView(
                controller: _tab,
                physics: const ClampingScrollPhysics(),
                children: [
                  // 권
                  _BibleBookGrid(
                    isDark: isDark,
                    selectedKey: _selectedBook?['key'],
                    onSelect: _selectBook,
                  ),
                  // 장
                  _selectedBook != null
                      ? _BibleChapterGrid(
                          isDark: isDark,
                          book: _selectedBook!,
                          selectedChapter: _selectedChapter,
                          onSelect: _selectChapter,
                        )
                      : _BibleEmptyHint(
                          icon: Icons.auto_stories_rounded,
                          message: '권 탭에서 책을 선택해주세요',
                          isDark: isDark),
                  // 절
                  if (_showVerseTab)
                    _selectedChapter != null && _verseCount > 0
                        ? _BibleVerseGrid(
                            isDark: isDark,
                            verseCount: _verseCount,
                            onSelect: _selectVerse,
                          )
                        : _BibleEmptyHint(
                            icon: Icons.format_list_numbered_rounded,
                            message: '장을 선택하면 절을 고를 수 있어요',
                            isDark: isDark),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 그리드 위젯들 ─────────────────────────────────────────────
class _BibleBookGrid extends StatelessWidget {
  final bool isDark;
  final String? selectedKey;
  final ValueChanged<Map<String, dynamic>> onSelect;
  const _BibleBookGrid({required this.isDark, required this.selectedKey, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final sectionBg   = isDark ? const Color(0xFF1E2E42) : const Color(0xFFEEEEEE);
    final sectionText = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    return ListView(
      children: [
        _sectionHeader('구약', sectionBg, sectionText),
        _buildGrid(context, BookSelectPage.oldTestament),
        _sectionHeader('신약', sectionBg, sectionText),
        _buildGrid(context, BookSelectPage.newTestament),
        const SizedBox(height: 40),
      ],
    );
  }

  Widget _sectionHeader(String title, Color bg, Color color) => Container(
    color: bg,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color)),
  );

  Widget _buildGrid(BuildContext context, List<Map<String, dynamic>> books) {
    final cellBg  = isDark ? const Color(0xFF1A2535) : Colors.white;
    final border  = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA);
    final primary = Theme.of(context).colorScheme.primary;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 5, childAspectRatio: 1.0),
      itemCount: books.length,
      itemBuilder: (_, i) {
        final book = books[i];
        final sel  = book['key'] == selectedKey;
        final abbr = book['abbr'] as String;
        return GestureDetector(
          onTap: () => onSelect(book),
          child: Container(
            decoration: BoxDecoration(
              color: sel ? primary.withOpacity(0.08) : cellBg,
              border: Border.all(color: border, width: 0.5),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(abbr, style: TextStyle(
                  fontSize: abbr.length > 2 ? 13 : 18,
                  fontWeight: FontWeight.bold,
                  color: sel ? primary : (isDark ? Colors.white : Colors.black))),
              const SizedBox(height: 2),
              Text(book['name'] as String, style: TextStyle(
                  fontSize: 9, color: sel ? primary : Colors.grey.shade500),
                  textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        );
      },
    );
  }
}

class _BibleChapterGrid extends StatelessWidget {
  final bool isDark;
  final Map<String, dynamic> book;
  final int? selectedChapter;
  final ValueChanged<int> onSelect;
  const _BibleChapterGrid({required this.isDark, required this.book,
      required this.selectedChapter, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final chapters = book['chapters'] as int;
    final cellBg   = isDark ? const Color(0xFF1A2535) : Colors.white;
    final border   = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA);
    final primary  = Theme.of(context).colorScheme.primary;
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 6, childAspectRatio: 1.0),
      itemCount: chapters,
      itemBuilder: (_, i) {
        final ch  = i + 1;
        final sel = ch == selectedChapter;
        return GestureDetector(
          onTap: () => onSelect(ch),
          child: Container(
            decoration: BoxDecoration(
              color: sel ? primary.withOpacity(0.08) : cellBg,
              border: Border.all(color: border, width: 0.5),
            ),
            child: Center(child: Text('$ch', style: TextStyle(
                fontSize: 16,
                fontWeight: sel ? FontWeight.bold : FontWeight.normal,
                color: sel ? primary : (isDark ? Colors.white : Colors.black)))),
          ),
        );
      },
    );
  }
}

class _BibleVerseGrid extends StatelessWidget {
  final bool isDark;
  final int verseCount;
  final ValueChanged<int> onSelect;
  const _BibleVerseGrid({required this.isDark, required this.verseCount, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final cellBg  = isDark ? const Color(0xFF1A2535) : Colors.white;
    final border  = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA);
    final sub     = const Color(0xFF8E8E93);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text('절을 선택하면 해당 위치로 바로 이동해요',
              style: TextStyle(fontSize: 12, color: sub)),
        ),
        Expanded(
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 6, childAspectRatio: 1.0),
            itemCount: verseCount,
            itemBuilder: (_, i) {
              final v = i + 1;
              return GestureDetector(
                onTap: () => onSelect(v),
                child: Container(
                  decoration: BoxDecoration(
                    color: cellBg, border: Border.all(color: border, width: 0.5)),
                  child: Center(child: Text('$v', style: TextStyle(
                      fontSize: 15, color: isDark ? Colors.white : Colors.black))),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _BibleEmptyHint extends StatelessWidget {
  final IconData icon; final String message; final bool isDark;
  const _BibleEmptyHint({required this.icon, required this.message, required this.isDark});
  @override
  Widget build(BuildContext context) => Center(
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, size: 56, color: isDark ? Colors.grey.shade700 : Colors.grey.shade300),
      const SizedBox(height: 16),
      Text(message, style: TextStyle(fontSize: 14,
          color: isDark ? Colors.grey.shade500 : Colors.grey.shade400)),
    ]),
  );
}

// ── ⋯ AppBar 메뉴 액션 ────────────────────────────────────────
enum _ReadMenuAction {
  bookmarks,
  highlights,
  memos,
  help,
}
