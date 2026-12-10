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
import 'verse_memo_page.dart';
import 'dictionary_page.dart';
import 'search_page.dart';
import '../l10n/app_strings.dart';
import 'book_select_page.dart';
import 'sheets/commentary_sheet.dart';
import 'sheets/margin_note_panel.dart';
import 'meditation_scroll_page.dart';
import '../services/commentary_service.dart';
import 'sheets/cross_reference_sheet.dart';
import '../services/cross_reference_service.dart';
import '../services/experience_service.dart';
import '../services/reading_history.dart';
import '../services/ribbon_service.dart';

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
  /// 이어읽기: 읽던 절로 조용히 스크롤 (하이라이트 없이)
  final int?   resumeVerse;
  /// 본문 안에서 건너뛰어 열린 경우 true — 뒤로 가기 기록을 이어 간다.
  /// 홈·검색 등 바깥에서 열면 false라서 기록을 새로 시작한다.
  final bool   keepHistory;

  const BibleReadPage({
    super.key,
    required this.version,
    required this.bookKey,
    required this.bookName,
    required this.chapter,
    required this.totalChapters,
    this.highlightVerse,
    this.resumeVerse,
    this.keepHistory = false,
  });

  @override
  State<BibleReadPage> createState() => _BibleReadPageState();
}

class _BibleReadPageState extends State<BibleReadPage>
    with SingleTickerProviderStateMixin {

  // ── 페이지 ─────────────────────────────────────────────────
  late PageController _pageController;
  late int _currentChapter;
  // 넘기는 중에 바뀐 장 — 넘김이 멈춘 뒤(_commitPageChange)에 반영한다.
  // PageView는 반쯤 넘긴 순간 onPageChanged를 부르는데, 그때 화면 전체를
  // 다시 그리면 넘기는 애니메이션이 끊기고 떠나는 장이 맨 위로 튀기 때문.
  int? _pendingChapter;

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

  // ── 주석 표시 ─────────────────────────────────────────────
  Set<int> _commentaryVerses   = {};   // 이 장에서 주석이 붙은 절
  int      _commentaryCount    = 0;    // 이 장 주석 항목 수 (0이면 없음)
  bool     _showCommentaryMarks = true; // 보기 설정: 절 옆 주석 표시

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

  // ── 종이 성경 느낌 ─────────────────────────────────────────
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  String _readingFont = 'serif';          // serif(명조) | sans(고딕)
  String? get _bodyFont => _readingFont == 'serif' ? 'NanumMyeongjo' : null;
  int  _topVerse = 1;                     // 화면 맨 위 절 = 읽던 자리
  bool _resumed  = false;

  // ── 책갈피 (가름끈 세 가닥) ─────────────────────────────────
  List<ReadingSpot?> _ribbons = List.filled(RibbonService.ribbons.length, null);

  // ── 하이라이트 절 만료 여부 ──────────────────────────────────
  bool _highlightExpired = false;

  // ── 하단 바 숨김/표시 ────────────────────────────────────────
  bool     _bottomBarVisible = true;
  DateTime _lastScrollTime   = DateTime.now();

  @override
  void initState() {
    super.initState();
    _currentChapter = widget.chapter;
    _topVerse = widget.resumeVerse ?? widget.highlightVerse ?? 1;
    _pageController = PageController(initialPage: _currentChapter - 1);

    _barController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _barSlide = Tween<Offset>(
      begin: const Offset(0, 1),
      end:   Offset.zero,
    ).animate(CurvedAnimation(parent: _barController, curve: Curves.easeOut));

    if (!widget.keepHistory) ReadingHistory.clear();
    _loadPrefs();
    _loadRibbons();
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
      _showCommentaryMarks = prefs.getBool('show_commentary_marks') ?? true;
      _readingFont = prefs.getString('reading_font') ?? 'serif';
      // 'verse_tap_enabled' 키는 더 이상 사용하지 않음.
      // 기존 사용자 저장값은 방치 (충돌 없음, 나중에 정리 가능).
    });
  }

  Future<void> _loadRibbons() async {
    final r = await RibbonService.load();
    if (mounted) setState(() => _ribbons = r);
  }

  Future<void> _savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('font_size', _fontSize);
    await prefs.setBool('classic_mode', _classicMode);
    await prefs.setBool('show_commentary_marks', _showCommentaryMarks);
    await prefs.setString('reading_font', _readingFont);
  }

  Future<void> _saveLastRead() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_version',   widget.version);
    await prefs.setString('last_book_key',  widget.bookKey);
    await prefs.setString('last_book_name', widget.bookName);
    await prefs.setInt   ('last_chapter',   _currentChapter);
    await prefs.setInt   ('last_read_verse', _topVerse);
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
    _loadCommentaryMarks(chapter);
  }

  Future<void> _loadCommentaryMarks(int chapter) async {
    final ch = await CommentaryService().getChapter(widget.bookKey, chapter);
    if (!mounted || chapter != _currentChapter) return;
    setState(() {
      _commentaryVerses = ch?.coveredVerses() ?? <int>{};
      _commentaryCount  = ch?.entryCount ?? 0;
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
    // 바로 앞뒤 장 주석도 미리 읽어 둔다 — 넘긴 직후 JSON 해석이 몰리지 않게
    for (final n in [chapter + 1, chapter - 1]) {
      if (n < 1 || n > widget.totalChapters) continue;
      CommentaryService().getChapter(widget.bookKey, n);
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
      _maybeResume(chapter);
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
      _maybeResume(chapter);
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

  // ── 이어읽기: 읽던 절로 (처음 한 번만) ─────────────────────
  void _maybeResume(int chapter) {
    final v = widget.resumeVerse;
    if (_resumed || v == null || v <= 1 || chapter != widget.chapter) return;
    _resumed = true;
    _scrollToVerse(v);
  }

  // 화면 맨 위에 보이는 절을 읽던 자리로 저장한다.
  void _updateTopVerse() {
    final appBarBottom = MediaQuery.of(context).padding.top + kToolbarHeight;
    int? best;
    for (final e in _verseKeys.entries) {
      final box = e.value.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      final bottom = box.localToGlobal(Offset.zero).dy + box.size.height;
      if (bottom > appBarBottom + 12 && (best == null || e.key < best)) best = e.key;
    }
    if (best != null && best != _topVerse) {
      _topVerse = best;
      _saveLastVerse(best);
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
    _pendingChapter = pageIndex + 1;
  }

  // 넘김이 멈추면(가로 ScrollEnd) 그때 장 전환을 반영한다.
  void _commitPageChange() {
    final newChapter = _pendingChapter;
    _pendingChapter = null;
    if (newChapter == null || newChapter == _currentChapter) return;
    final cached = _chapterCache[newChapter];
    setState(() {
      _currentChapter = newChapter;
      // 선택 · 키 · 하이라이트 만료 · 하단바 표시 상태 전부 초기화
      _selectedVerses = <int>{};
      _topVerse = 1;
      _commentaryVerses = <int>{};
      _commentaryCount = 0;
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
    // PageView 자신의 넘김이 멈춤 → 장 전환 반영
    if (notification is ScrollEndNotification &&
        notification.depth == 0 &&
        notification.metrics.axis == Axis.horizontal) {
      _commitPageChange();
      return;
    }
    if (notification is ScrollEndNotification &&
        notification.metrics.axis == Axis.vertical) {
      _updateTopVerse();
    }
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

  // ── 말씀메모 저장 (다중) ──────────────────────────────────
  // 의미를 고르면 형광펜(HighlightService), 글을 쓰면 메모(MemoService),
  // 둘 다 없으면 '표시만'(BookmarkService)으로 저장한다.
  Future<void> _saveVerseMemo(String? meaning, String text,
      {bool writeMore = false}) async {
    final refs = _selectedRefs();
    if (refs.isEmpty) return;
    final initialMeaning = _computeSharedHighlight(_prunedSelection());
    for (final ref in refs) {
      final h = _highlightsByVerse[ref.verse];
      final b = _bookmarksByVerse[ref.verse];
      if (meaning != null) {
        if (h?.colorKey != meaning) await HighlightService.save(ref, meaning);
        if (b != null) await BookmarkService.delete(b.id);
      } else if (initialMeaning != null && h != null) {
        await HighlightService.delete(h.id); // 고른 의미를 해제한 경우
      }
    }
    Memo? memo;
    if (text.trim().isNotEmpty) {
      memo = await MemoService.create(content: text.trim(), initialVerses: refs);
    }
    if (meaning == null && memo == null && !writeMore) {
      for (final ref in refs) {
        final hasMeaning = initialMeaning == null && _highlightsByVerse[ref.verse] != null;
        if (!hasMeaning && !_bookmarksByVerse.containsKey(ref.verse)) {
          await BookmarkService.save(ref);
        }
      }
    }
    _clearSelection();
    _loadChapterData(_currentChapter);
    if (writeMore) {
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(
        builder: (_) => memo != null
            ? MemoDetailPage(existingMemo: memo)
            : MemoDetailPage(initialVerses: refs),
      ));
      _loadChapterData(_currentChapter);
    } else {
      _snack('말씀메모에 저장했어요');
    }
  }

  // 의미 표시와 '표시만'을 지운다. 글로 쓴 메모는 말씀메모 목록에 남는다.
  Future<void> _clearVerseMarks() async {
    final refs = _selectedRefs();
    for (final ref in refs) {
      final h = _highlightsByVerse[ref.verse];
      final b = _bookmarksByVerse[ref.verse];
      if (h != null) await HighlightService.delete(h.id);
      if (b != null) await BookmarkService.delete(b.id);
    }
    _clearSelection();
    _loadChapterData(_currentChapter);
    _snack('표시를 지웠어요');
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
  void _openCommentary({int? verse}) {
    final selected = _prunedSelection().where(_commentaryVerses.contains).toList()..sort();
    final focusVerse = verse ??
        (selected.isNotEmpty
            ? selected.first
            : (_prunedSelection().isEmpty ? null : (_prunedSelection().toList()..sort()).first));
    showCommentaryPanel(
      context,
      bookKey: widget.bookKey,
      chapter: _currentChapter,
      highlightVerse: focusVerse,
      onOpenChapter: (ch) {
        Navigator.pop(context);
        _recordHere();
        _pageController.jumpToPage(ch - 1);
        _commitPageChange(); // 바로 반영 (다시 여는 주석이 새 장을 쓰도록)
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openCommentary();
        });
      },
    );
  }

  // ── 뒤로 가기 (브라우저처럼 직전에 보던 자리로) ──────────────
  // 건너뛰기(참조·성경 전체·책갈피·주석 장 이동) 직전의 자리를 기록한다.
  // 좌우로 넘기며 읽는 건 기록하지 않는다 (책장을 넘기는 것이므로).
  void _recordHere() {
    _updateTopVerse();
    final sel = _prunedSelection().toList()..sort();
    ReadingHistory.push(ReadingSpot(
      bookKey: widget.bookKey,
      chapter: _currentChapter,
      verse: sel.isNotEmpty ? sel.first : _topVerse,
    ));
  }

  /// 다른 자리로 건너뛴다. [record]면 지금 자리를 뒤로 가기 기록에 남긴다.
  /// [quiet]면 하이라이트 없이 그 절로만 (뒤로 가기·책갈피).
  void _goTo(String bookKey, int chapter,
      {int? verse, bool record = true, bool quiet = false}) {
    if (record) _recordHere();
    _clearSelection();
    if (bookKey == widget.bookKey && chapter == _currentChapter) {
      setState(() {}); // 뒤로 가기 버튼 갱신
      if (verse != null) _scrollToVerse(verse);
      return;
    }
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (_, __, ___) => BibleReadPage(
          version: widget.version,
          bookKey: bookKey,
          bookName: BibleBookNames.get(bookKey, AppLocale.current),
          chapter: chapter,
          totalChapters: BookSelectPage.getChapterCount(bookKey),
          highlightVerse: quiet ? null : verse,
          resumeVerse: quiet ? verse : null,
          keepHistory: true,
        ),
        transitionsBuilder: (_, a, __, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }

  void _goBack() {
    final spot = ReadingHistory.pop();
    if (spot == null) return;
    _goTo(spot.bookKey, spot.chapter,
        verse: spot.verse, record: false, quiet: true);
  }

  String _spotLabel(ReadingSpot s) =>
      '${BibleBookNames.get(s.bookKey, AppLocale.current)} ${s.chapter}:${s.verse}';

  // ── 여백 노트 (오른쪽 필기 패널) ───────────────────────────
  void _openMarginNotes() {
    if (_classicMode) _updateTopVerse();
    _scaffoldKey.currentState?.openEndDrawer();
  }

  // ── 장 머리 (책처럼: 권 이름 + 큰 장 숫자 + 장식 선) ─────────
  Widget _chapterHeading(int chapter, Color primary) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = const Color(0xFFC9A84C);
    final sub = isDark ? const Color(0xFF7A90A4) : const Color(0xFF9A8F7E);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 14),
      child: Center(
        child: Column(children: [
          Text(BibleBookNames.get(widget.bookKey, AppLocale.current),
              style: TextStyle(fontSize: 13, color: sub, letterSpacing: 3,
                  fontFamily: _bodyFont)),
          const SizedBox(height: 2),
          Text('$chapter',
              style: TextStyle(
                  fontSize: _fontSize * 2.3,
                  height: 1.2,
                  fontWeight: FontWeight.bold,
                  color: isDark ? gold : primary,
                  fontFamily: _bodyFont)),
          const SizedBox(height: 6),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 36, height: 1, color: gold.withValues(alpha: 0.6)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Icon(Icons.anchor_rounded, size: 12, color: gold.withValues(alpha: 0.8)),
            ),
            Container(width: 36, height: 1, color: gold.withValues(alpha: 0.6)),
          ]),
        ]),
      ),
    );
  }

  // ── 한 절씩 묵상 ──────────────────────────────────────────
  Future<void> _openMeditation() async {
    final sel = _prunedSelection().toList()..sort();
    final start = sel.isNotEmpty ? sel.first : _topVerse;
    _clearSelection();
    final back = await Navigator.push<VerseRef>(context, MaterialPageRoute(
      builder: (_) => MeditationScrollPage(
        version: widget.version,
        bookKey: widget.bookKey,
        bookName: widget.bookName,
        chapter: _currentChapter,
        verse: start,
        totalChapters: widget.totalChapters,
      ),
    ));
    _loadChapterData(_currentChapter);
    // '본문' 버튼으로 돌아오면 그 절로 간다
    if (back != null && mounted) {
      if (back.chapter != _currentChapter) {
        _pageController.jumpToPage(back.chapter - 1);
        _commitPageChange();
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToVerse(back.verse));
    }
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
                  const SizedBox(height: 12),
                  Row(children: [
                    const Expanded(
                        child: Text('글꼴', style: TextStyle(fontSize: 16))),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 'serif', label: Text('명조', style: TextStyle(fontFamily: 'NanumMyeongjo'))),
                        ButtonSegment(value: 'sans', label: Text('고딕')),
                      ],
                      selected: {_readingFont},
                      onSelectionChanged: (v) {
                        setState(() => _readingFont = v.first);
                        _savePrefs();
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
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('주석 있는 절 표시', style: TextStyle(fontSize: 16)),
                    subtitle: const Text('절 오른쪽 작은 책 아이콘을 누르면 그 절 주석이 열려요.'),
                    value: _showCommentaryMarks,
                    onChanged: (v) {
                      setState(() => _showCommentaryMarks = v);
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

  // ── 말씀메모 시트 ──────────────────────────────────────────
  void _openVerseMemo() {
    final pruned = _prunedSelection();
    if (pruned.isEmpty) return;
    final refs = _selectedRefs();
    final hasMark = pruned.any(
        (n) => _highlightsByVerse.containsKey(n) || _bookmarksByVerse.containsKey(n));
    final memoCount = MemoService.getAll()
        .where((m) => m.verses.any((b) =>
            b.verseRef != null &&
            b.verseRef!.bookKey == widget.bookKey &&
            b.verseRef!.chapter == _currentChapter &&
            pruned.contains(b.verseRef!.verse)))
        .length;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _VerseMemoSheet(
        rangeLabel: refs.length == 1
            ? refs.first.label
            : '${refs.first.label}-${refs.last.verse} · ${refs.length}절',
        initialMeaning: _computeSharedHighlight(pruned),
        hasMark: hasMark,
        memoCount: memoCount,
        isDark: Theme.of(context).brightness == Brightness.dark,
        onSave: (meaning, text, writeMore) {
          Navigator.pop(context);
          _saveVerseMemo(meaning, text, writeMore: writeMore);
        },
        onClear: () {
          Navigator.pop(context);
          _clearVerseMarks();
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
          _goTo(r.bookKey, r.chapter, verse: r.verse);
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
          _goTo(bookKey, chapter, verse: verse);
        },
      ),
    );
  }

  // ── 책갈피 시트 ─────────────────────────────────────────────
  void _showRibbons() {
    final sel = _prunedSelection().toList()..sort();
    _updateTopVerse();
    final here = ReadingSpot(
      bookKey: widget.bookKey,
      chapter: _currentChapter,
      verse: sel.isNotEmpty ? sel.first : _topVerse,
    );
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => _RibbonSheet(
        spots: _ribbons,
        here: here,
        hereLabel: _spotLabel(here),
        labelOf: _spotLabel,
        onJump: (spot) {
          Navigator.pop(sheetCtx);
          _goTo(spot.bookKey, spot.chapter, verse: spot.verse, quiet: true);
        },
        onSet: (slot, spot) async {
          final r = await RibbonService.set(slot, spot);
          if (mounted) setState(() => _ribbons = r);
          return r;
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
      case _ReadMenuAction.meditation:
        _openMeditation();
        break;
      case _ReadMenuAction.verseMemos:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const VerseMemoPage()))
            .then((_) => _loadChapterData(_currentChapter));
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
                  bullet('💬 주석: 상단 책 아이콘 → 오른쪽에서 열림 (절을 선택하면 그 절부터, 오른쪽으로 밀면 닫힘)'),
                ]),
                section('건너뛰고 돌아오기', [
                  bullet('🔖 책갈피: 하단 책갈피 → 끈 세 가닥을 꽂아 두고 바로 넘어가기'),
                  bullet('← 뒤로: 참조·성경 전체·책갈피로 건너뛰면 왼쪽 아래에 이전 자리 버튼이 생겨요'),
                ]),
                section('복사하는 법', [
                  bullet('일반 모드: 절을 탭해서 선택 → 하단 바에서 복사'),
                  bullet('클래식 모드: 원하는 부분을 꾹 눌러 드래그 → 복사'),
                ]),
                section('선택한 절로 할 수 있는 것', [
                  bullet('복사 / 말씀메모 / 참조'),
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
      key: _scaffoldKey,
      backgroundColor: bgColor,
      endDrawerEnableOpenDragGesture: true,
      drawerEdgeDragWidth: 28,
      endDrawer: verses.isEmpty
          ? null
          : MarginNotePanel(
              key: ValueKey('margin-$_currentChapter'),
              bookName: BibleBookNames.get(widget.bookKey, AppLocale.current),
              bookKey: widget.bookKey,
              chapter: _currentChapter,
              verseCount: verses.length,
              initialVerses: _prunedSelection().isNotEmpty
                  ? (_prunedSelection().toList()..sort())
                  : [_topVerse],
              makeRef: _makeVerseRef,
              onGoToVerse: _scrollToVerse,
              onChanged: () => _loadChapterData(_currentChapter),
            ),
      appBar: AppBar(
        backgroundColor: bgColor,
        title: Text('${BibleBookNames.get(widget.bookKey, AppLocale.current)} ${AppLocale.s.chapter(_currentChapter)}',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        actions: [
          // 여백 노트: 오른쪽에서 열리는 필기
          IconButton(
            tooltip: '여백 노트',
            icon: const Icon(Icons.draw_outlined, size: 22),
            onPressed: _openMarginNotes,
          ),
          // 주석: 한 번에 열기
          IconButton(
            tooltip: _commentaryCount > 0
                ? '이 장 주석 $_commentaryCount개'
                : '이 장은 아직 주석이 없어요',
            onPressed: () => _openCommentary(),
            icon: Badge(
              isLabelVisible: _commentaryCount > 0,
              backgroundColor: const Color(0xFFC9A84C),
              textColor: const Color(0xFF0D1B2A),
              label: Text('$_commentaryCount'),
              child: Icon(
                _commentaryCount > 0
                    ? Icons.menu_book_rounded
                    : Icons.menu_book_outlined,
                size: 22,
                color: _commentaryCount > 0
                    ? null
                    : Theme.of(context).iconTheme.color?.withValues(alpha: 0.35),
              ),
            ),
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
                value: _ReadMenuAction.verseMemos,
                child: Row(children: const [
                  Icon(Icons.edit_note_rounded, size: 18),
                  SizedBox(width: 10),
                  Text('말씀메모'),
                ]),
              ),
              PopupMenuItem<_ReadMenuAction>(
                value: _ReadMenuAction.meditation,
                child: Row(children: const [
                  Icon(Icons.swipe_up_rounded, size: 18),
                  SizedBox(width: 10),
                  Text('한 절씩 묵상'),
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
                        // 이웃 → 현재로 바뀔 때는 같은 키 → 흐려졌다 나타나는 전환 없음
                        // (뼈대 → 본문으로 바뀔 때만 부드럽게 나타남)
                        : (isCurrent
                            ? KeyedSubtree(
                                key: ValueKey('ready-$ch'),
                                child: _buildVerseList(
                                    isDark, textColor, primary),
                              )
                            : KeyedSubtree(
                                key: ValueKey('ready-$ch'),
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
                  anyMemo: pruned.any((n) =>
                      _memoVerseNumbers.contains(n) ||
                      _highlightsByVerse.containsKey(n) ||
                      _bookmarksByVerse.containsKey(n)),
                  hasCommentary: pruned.any(_commentaryVerses.contains),
                  onClose: _clearSelection,
                  onCopy: _copyVerse,
                  onMemo: _openVerseMemo,
                  onCommentary: () => _openCommentary(),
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
                    onRibbons:     _showRibbons,
                    onBibleList:   () => _showBiblePicker(),
                  ),
                ),
              ),
            ),

          // ── 뒤로 가기: 건너뛰기 전에 보던 자리 ────────────
          if (!ReadingHistory.isEmpty && _prunedSelection().isEmpty)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              left: 12,
              bottom: MediaQuery.of(context).padding.bottom +
                  (_bottomBarVisible ? 54 + 10 : 14),
              child: _BackChip(
                label: _spotLabel(ReadingHistory.last!),
                isDark: isDark,
                primary: primary,
                onTap: _goBack,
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
              _chapterHeading(chapter, primary),
              RichText(
                text: TextSpan(
                  style: TextStyle(
                      fontSize: _fontSize, height: 2.0, color: textColor, fontFamily: _bodyFont),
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
          children: List.generate(vs.length + 1, (j) {
            if (j == 0) return _chapterHeading(chapter, primary);
            final i = j - 1;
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
                      fontFamily: _bodyFont,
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
        children: List.generate(verses.length + 1, (j) {
          if (j == 0) return _chapterHeading(_currentChapter, primary);
          final index = j - 1;
          final verseNum    = index + 1;
          final isSelected  = _selectedVerses.contains(verseNum);
          final isBookmarked = _bookmarksByVerse.containsKey(verseNum);
          final highlight   = _highlightsByVerse[verseNum];
          final hasMemo     = _memoVerseNumbers.contains(verseNum);
          final ribbonColors = [
            for (var r = 0; r < _ribbons.length; r++)
              if (_ribbons[r] != null &&
                  _ribbons[r]!.bookKey == widget.bookKey &&
                  _ribbons[r]!.chapter == _currentChapter &&
                  _ribbons[r]!.verse == verseNum)
                RibbonService.ribbons[r].color,
          ];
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
                              fontFamily: _bodyFont,
                              height: 1.9,
                              color: textColor,
                            ),
                          ),
                        ]),
                      ),
                    ),
                    if (!isSelected &&
                        (hasMemo || ribbonColors.isNotEmpty ||
                            (_showCommentaryMarks && _commentaryVerses.contains(verseNum))))
                      Padding(
                        padding: const EdgeInsets.only(top: 6, left: 4),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          // 책갈피 끈이 꽂힌 절
                          for (final c in ribbonColors)
                            Icon(Icons.bookmark_rounded, size: 16, color: c),
                          if (hasMemo)
                            Icon(Icons.edit_note_rounded,
                                size: 16, color: primary.withOpacity(0.6)),
                          if (_showCommentaryMarks && _commentaryVerses.contains(verseNum))
                            // 누르면 이 절 주석 바로 열기
                            InkResponse(
                              radius: 18,
                              onTap: () => _openCommentary(verse: verseNum),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(Icons.menu_book_rounded,
                                    size: 15,
                                    color: const Color(0xFFC9A84C).withValues(alpha: 0.85)),
                              ),
                            ),
                        ]),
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

    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 130),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 장 제목
          _chapterHeading(_currentChapter, primary),
          // 본문: 절번호 인라인, 연속 텍스트.
          // 클래식 모드는 탭 선택 기능 없이 읽기 중심 → selection 항상 활성.
          SelectableText.rich(
            TextSpan(
              style: TextStyle(
                fontSize: _fontSize,
                fontFamily: _bodyFont,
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
  final VoidCallback onRibbons;
  final VoidCallback onBibleList;

  const _FixedBottomBar({
    required this.isDark,
    required this.primary,
    required this.onDictionary,
    required this.onSearch,
    required this.onNextChapter,
    required this.onRibbons,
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
              _FBtn(icon: Icons.bookmarks_rounded, label: '책갈피', color: sub, onTap: onRibbons),
              _FBtn(icon: Icons.auto_stories_rounded, label: '성경 전체', color: sub, onTap: onBibleList),
            ],
          ),
        ),
      ),
    );
  }
}

// ── 뒤로 가기 칩 ──────────────────────────────────────────────
class _BackChip extends StatelessWidget {
  final String label;
  final bool isDark;
  final Color primary;
  final VoidCallback onTap;
  const _BackChip({
    required this.label,
    required this.isDark,
    required this.primary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final fg = isDark ? const Color(0xFFC9A84C) : primary;
    return Material(
      color: bg,
      elevation: 3,
      shadowColor: Colors.black.withValues(alpha: 0.25),
      shape: StadiumBorder(
          side: BorderSide(color: fg.withValues(alpha: 0.35))),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 7, 14, 7),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.arrow_back_rounded, size: 18, color: fg),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700, color: fg)),
          ]),
        ),
      ),
    );
  }
}

// ── 책갈피 시트 (가름끈 세 가닥) ─────────────────────────────
class _RibbonSheet extends StatefulWidget {
  final List<ReadingSpot?> spots;
  final ReadingSpot here;
  final String hereLabel;
  final String Function(ReadingSpot) labelOf;
  final ValueChanged<ReadingSpot> onJump;
  final Future<List<ReadingSpot?>> Function(int slot, ReadingSpot? spot) onSet;

  const _RibbonSheet({
    required this.spots,
    required this.here,
    required this.hereLabel,
    required this.labelOf,
    required this.onJump,
    required this.onSet,
  });

  @override
  State<_RibbonSheet> createState() => _RibbonSheetState();
}

class _RibbonSheetState extends State<_RibbonSheet> {
  late List<ReadingSpot?> _spots = widget.spots;

  Future<void> _set(int slot, ReadingSpot? spot) async {
    final r = await widget.onSet(slot, spot);
    if (mounted) setState(() => _spots = r);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : Colors.white;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? const Color(0xFF7A90A4) : Colors.grey.shade600;
    final primary = Theme.of(context).colorScheme.primary;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(
                    color: sub.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text('책갈피',
                  style: TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w800, color: text)),
              const SizedBox(height: 2),
              Text('끈을 누르면 그 자리로 바로 넘어가요 · 지금 자리 ${widget.hereLabel}',
                  style: TextStyle(fontSize: 12, color: sub)),
              const SizedBox(height: 10),
              for (var i = 0; i < RibbonService.ribbons.length; i++)
                _row(i, text, sub, primary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(int i, Color text, Color sub, Color primary) {
    final ribbon = RibbonService.ribbons[i];
    final spot = _spots[i];
    final isHere = spot != null && spot.sameAs(widget.here);
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 0, right: 0),
      leading: Icon(Icons.bookmark_rounded, color: ribbon.color, size: 30),
      title: Text(
        spot == null ? '비어 있음' : widget.labelOf(spot),
        style: TextStyle(
          fontSize: 15,
          fontWeight: spot == null ? FontWeight.w400 : FontWeight.w700,
          color: spot == null ? sub : text,
        ),
      ),
      subtitle: Text(ribbon.name, style: TextStyle(fontSize: 11.5, color: sub)),
      onTap: spot == null || isHere ? null : () => widget.onJump(spot),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (!isHere)
          TextButton(
            onPressed: () => _set(i, widget.here),
            child: Text(spot == null ? '여기 꽂기' : '여기로 옮기기',
                style: TextStyle(color: primary, fontWeight: FontWeight.w700)),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text('지금 자리', style: TextStyle(fontSize: 12, color: sub)),
          ),
        if (spot != null)
          IconButton(
            tooltip: '빼기',
            icon: Icon(Icons.close_rounded, size: 18, color: sub),
            onPressed: () => _set(i, null),
          ),
      ]),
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

// ── 절 액션바 (한 줄 심플 바) ────────────────────────────────
class _VerseActionBar extends StatelessWidget {
  final List<VerseRef> verseRefs;
  final bool           isDark;
  final bool           anyMemo;   // 선택한 절에 말씀메모(표시·글)가 있음
  final bool           hasCommentary; // 선택한 절에 주석이 있음
  final VoidCallback onClose;
  final VoidCallback onCopy;
  final VoidCallback onMemo;      // 말씀메모 시트 열기
  final VoidCallback onCommentary;
  final VoidCallback onCrossRef;

  const _VerseActionBar({
    required this.verseRefs, required this.isDark,
    required this.anyMemo, required this.hasCommentary,
    required this.onClose,
    required this.onCopy, required this.onMemo,
    required this.onCommentary,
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
    final count = verseRefs.length;
    final canCrossRef = count == 1;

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
                icon: anyMemo
                    ? Icons.edit_note_rounded
                    : Icons.edit_note_outlined,
                tooltip: '말씀메모',
                isDark: isDark,
                iconColor: anyMemo ? primary : null,
                onTap: onMemo,
              ),
              _BarIconBtn(
                icon: hasCommentary
                    ? Icons.menu_book_rounded
                    : Icons.menu_book_outlined,
                tooltip: hasCommentary ? '주석' : '이 절에는 주석이 없어요 · 장 전체 주석 보기',
                isDark: isDark,
                iconColor: hasCommentary ? const Color(0xFFC9A84C) : null,
                onTap: onCommentary,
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

// ── 말씀메모 시트 ────────────────────────────────────────────
// 의미(형광펜 색) 고르기 + 짧은 메모 + 자세히 쓰기 + 표시 지우기를 한 곳에서.
class _VerseMemoSheet extends StatefulWidget {
  final String rangeLabel;
  final String? initialMeaning;   // 선택한 절들이 모두 같은 의미면 그 키
  final bool hasMark;             // 의미 표시나 '표시만'이 하나라도 있음
  final int memoCount;            // 이 절들에 이미 쓴 글 메모 수
  final bool isDark;
  final void Function(String? meaning, String text, bool writeMore) onSave;
  final VoidCallback onClear;

  const _VerseMemoSheet({
    required this.rangeLabel, required this.initialMeaning,
    required this.hasMark, required this.memoCount, required this.isDark,
    required this.onSave, required this.onClear,
  });

  @override
  State<_VerseMemoSheet> createState() => _VerseMemoSheetState();
}

class _VerseMemoSheetState extends State<_VerseMemoSheet> {
  final _textCtrl = TextEditingController();
  late String? _meaning = widget.initialMeaning;

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark  = widget.isDark;
    final primary = Theme.of(context).colorScheme.primary;
    final bg      = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final text    = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub     = isDark ? const Color(0xFF7A90A4) : const Color(0xFF8E8E93);
    final border  = isDark ? const Color(0xFF2A3F52) : const Color(0xFFE5E5EA);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(
                    color: sub.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                )),
                const SizedBox(height: 14),
                Text('말씀메모 · ${widget.rangeLabel}',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: text)),
                const SizedBox(height: 14),
                Text('의미 (선택)', style: TextStyle(fontSize: 13, color: sub)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in HighlightColor.values)
                      GestureDetector(
                        onTap: () => setState(
                            () => _meaning = _meaning == c.key ? null : c.key),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: c.color.withValues(alpha: _meaning == c.key ? 1 : 0.45),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: _meaning == c.key ? text : Colors.transparent,
                              width: 1.5,
                            ),
                          ),
                          child: Text(c.label,
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: c.textColor)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _textCtrl,
                  minLines: 2,
                  maxLines: 4,
                  style: TextStyle(fontSize: 15, color: text),
                  decoration: InputDecoration(
                    hintText: '짧은 생각을 적어 보세요 (선택)',
                    hintStyle: TextStyle(color: sub),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: border),
                    ),
                  ),
                ),
                if (widget.memoCount > 0) ...[
                  const SizedBox(height: 8),
                  Text('이 구절에 쓴 메모 ${widget.memoCount}개는 말씀메모 목록에 있어요',
                      style: TextStyle(fontSize: 12, color: sub)),
                ],
                const SizedBox(height: 12),
                Row(children: [
                  TextButton.icon(
                    onPressed: () => widget.onSave(_meaning, _textCtrl.text, true),
                    icon: const Icon(Icons.edit_note_rounded, size: 18),
                    label: const Text('자세히 쓰기'),
                  ),
                  const Spacer(),
                  if (widget.hasMark)
                    TextButton(
                      onPressed: widget.onClear,
                      child: Text('표시 지우기', style: TextStyle(color: sub)),
                    ),
                  const SizedBox(width: 4),
                  FilledButton(
                    onPressed: () => widget.onSave(_meaning, _textCtrl.text, false),
                    style: FilledButton.styleFrom(backgroundColor: primary),
                    child: const Text('저장'),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
    return FutureBuilder(
      future: loadChapterMarks(),
      builder: (_, snap) {
        final withCommentary = snap.data?.commentary[book['key']] ?? const <int>{};
        final read = snap.data == null
            ? const <int>{}
            : readChaptersOf(snap.data!.read, book['key'] as String);
        return Column(children: [
          CommentaryLegend(
              count: withCommentary.length, total: chapters, readCount: read.length),
          Expanded(
            child: GridView.builder(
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
                    child: ChapterCellLabel(
                      chapter: ch,
                      fontSize: 16,
                      hasCommentary: withCommentary.contains(ch),
                      read: read.contains(ch),
                      color: sel ? primary : (isDark ? Colors.white : Colors.black),
                      bold: sel,
                    ),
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
  verseMemos,
  meditation,
  help,
}
