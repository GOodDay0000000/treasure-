// lib/pages/bible_read_page.dart

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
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
import 'search_page.dart';
import '../l10n/app_strings.dart';
import 'book_select_page.dart';
import 'book_info_page.dart' show showBookInfoSheet;
import 'sheets/theme_toggle.dart';
import 'sheets/commentary_sheet.dart';
import 'sheets/margin_note_panel.dart';
import 'meditation_scroll_page.dart';
import '../services/commentary_service.dart';
import 'sheets/cross_reference_sheet.dart';
import '../services/cross_reference_service.dart';
import '../services/experience_service.dart';
import '../services/reading_history.dart';
import '../services/ribbon_service.dart';
import '../services/paragraph_service.dart';
import '../services/page_ink_service.dart';
import 'sheets/page_ink.dart';
import 'sheets/paper_background.dart';
import 'sheets/audio_player_bar.dart';
import '../services/audio_bible_service.dart';
import '../services/hymn_service.dart';
import 'sheets/hymn_panel.dart';
import 'sheets/reading_chrome.dart';
import 'sheets/treasure_icons.dart';
import 'verse_card_page.dart';
import '../services/verse_card_service.dart';

// 빈 절 자리에 보여 주는 앱 안내 kEmptyVerseNotice는 models/verse_ref.dart 한 곳에 있다.
// 성경 본문이 아니다 — 화면에 그릴 때만 쓰고(verseDisplayText),
// 복사·카드·말씀메모·듣기에는 절대 넘기지 않는다.
export '../models/verse_ref.dart' show kEmptyVerseNotice;

/// 장 JSON을 List<String>으로 파싱. isolate(compute)에서 호출되므로 top-level.
/// 저장된 그대로 돌려준다 — 빈 절은 빈 글('')인 채로 (본문 목록이 하나뿐인 기준).
@visibleForTesting
List<String> parseChapterJson(String raw) {
  final data = json.decode(raw) as List<dynamic>;
  return data.map((e) => e.toString()).toList();
}

/// 빈 절인지 (앞뒤 절에 합쳐진 절)
bool isMergedVerse(String text) => text.trim().isEmpty;

/// 화면에 그릴 글: 본문은 그대로, 빈 절만 안내로 바꾼다.
String verseDisplayText(String text) =>
    isMergedVerse(text) ? kEmptyVerseNotice : text;

/// 복사할 글: 고른 절 가운데 본문이 있는 절만 '번호 본문' 한 줄씩. 빈 절은 뺀다.
@visibleForTesting
List<String> copyLinesOf(List<String> verses, Iterable<int> selected) {
  final sorted = selected.toList()..sort();
  return [
    for (final n in sorted)
      if (n >= 1 && n <= verses.length && !isMergedVerse(verses[n - 1]))
        '$n ${verses[n - 1]}',
  ];
}

/// 말씀 카드에 담을 범위와 글. 빈 절은 글에서 빼고 범위도 본문이 있는 절로 좁힌다.
/// 본문이 있는 절이 하나도 없으면 null.
@visibleForTesting
({int v1, int v2, String text})? cardTextOf(List<String> verses, Iterable<int> selected) {
  final withText = [
    for (final n in selected.toList()..sort())
      if (n >= 1 && n <= verses.length && !isMergedVerse(verses[n - 1])) n,
  ];
  if (withText.isEmpty) return null;
  return (
    v1: withText.first,
    v2: withText.last,
    text: [for (final n in withText) verses[n - 1].trim()].join(' '),
  );
}

/// 고른 절 이름표: 한 절 '창세기 1:3', 이어진 절 '창세기 1:3-7 · 5절',
/// 띄엄띄엄 고른 절 '창세기 1:3 외 1절' (여백 노트와 같은 말투 — 이어진 범위처럼 보이지 않게).
@visibleForTesting
String verseRangeLabel(List<VerseRef> refs) {
  if (refs.isEmpty) return '';
  final first = refs.first;
  if (refs.length == 1) return first.label;
  final last = refs.last;
  final contiguous = last.verse - first.verse + 1 == refs.length;
  return contiguous
      ? '${first.label}-${last.verse} · ${refs.length}절'
      : '${first.label} 외 ${refs.length - 1}절';
}

/// 맨 위 절(읽던 자리) 고르기: 첫머리가 [topLine] 위로 넘어간 마지막 절,
/// 그런 절이 없으면 화면에 있는 첫 절. [ys] = 절 번호 → 첫머리 화면 y.
@visibleForTesting
int? topVerseOf(Map<int, double> ys, double topLine) {
  int? top, first;
  ys.forEach((n, y) {
    if (first == null || n < first!) first = n;
    if (y <= topLine && (top == null || n > top!)) top = n;
  });
  return top ?? first;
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
  /// 이어 갈 뒤로 가기 기록 (keepHistory일 때 앞 본문 화면이 넘겨 준다)
  final ReadingHistory? history;
  /// 열자마자 음성 성경으로 읽기 시작 (홈 '듣기')
  final bool   autoListen;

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
    this.history,
    this.autoListen = false,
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
  // 이 장을 불러오지 못했다. 본문 자리에 안내와 '다시 시도'만 보인다 —
  // 안내 글을 verses에 넣지 않는다 (말씀처럼 고르고 복사하고 듣게 되므로).
  bool         _loadFailed = false;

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
  Set<int> _hymnVerses = {};          // 이 장에서 찬송 근거가 시작되는 절 (음표 표시)
  int      _hymnCount  = 0;           // 이 장과 이어진 찬송 수
  bool     _showHymnMarks = true;     // 보기 설정: 절 옆 찬송 표시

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
  final Map<int, GlobalKey> _verseKeys        = {};   // 각 절 첫머리 (문단 속 0폭 표지)
  final List<TapGestureRecognizer> _verseTaps = [];  // 절 탭 인식기 (빌드마다 새로)

  // ── 쪽 머리: 지금 화면에 보이는 마지막 절 ──────────────────
  int _visibleEnd = 0;
  DateTime _lastRangeCheck = DateTime.now();

  // ── 본문 필기 (종이에 펜으로 쓰듯) ──────────────────────────
  bool _inkMode = false;
  InkTool _inkTool = InkTool.pen;
  int _penColor = kInkPairs.first.$1;
  int _hlColor = kHighlighterColors.first;
  List<InkStroke> _ink = [];                       // 이 장 필기 전체 (모든 보기)
  final List<(bool added, InkStroke stroke, int index)> _inkUndo = [];
  String _inkLayout = '';                          // 지금 보기 상태 키


  // ── 보기 방식 ──────────────────────────────────────────────────
  // 기본 = 클래식(종이 성경처럼 문단으로 이어 쓰기), 절마다 보기 = 예전 모습(한 절씩 줄 바꿈)
  // 'reading_layout' = 'classic' | 'lines'. 예전 'classic_mode'(이어진 글, 선택 불가)는 클래식에 합쳐져 안 씀.
  bool _verseLines = false;

  // ── 종이 성경 느낌 ─────────────────────────────────────────
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  String _readingFont = 'serif';          // serif(명조) | sans(고딕)
  String? get _bodyFont => _readingFont == 'serif' ? 'NanumMyeongjo' : null;
  int  _topVerse = 1;                     // 화면 맨 위 절 = 읽던 자리
  bool _resumed  = false;

  // ── 책갈피 (가름끈 세 가닥) ─────────────────────────────────
  List<ReadingSpot?> _ribbons = List.filled(RibbonService.ribbons.length, null);

  // ── 음성 성경 (기기 음성으로 읽어 주기) ──────────────────────
  final AudioBible _audio = AudioBible.instance;
  int _audioShown = 0;                     // 마지막으로 따라간 절
  DateTime _lastUserScroll = DateTime(2000);
  int get _audioVerse => _audio.active &&
          _audio.bookKey == widget.bookKey &&
          _audio.chapter == _currentChapter
      ? _audio.verse
      : 0;

  // ── 하이라이트 절 만료 여부 ──────────────────────────────────
  bool _highlightExpired = false;
  bool _highlightDone = false;   // 그 절로 가서 비추는 일은 처음 한 번만

  // ── 뒤로 가기 기록 (이 본문 줄기만의 것) ──────────────────────
  late final ReadingHistory _history;

  // ── 떠 있는 막대 펼침/접힘 (접히면 자리 알약) ──────────────────
  bool     _bottomBarVisible = true;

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

    // 뒤로 가기 기록은 이 본문 줄기의 것 — 위에 다른 본문이 열려도 지워지지 않는다
    _history = (widget.keepHistory ? widget.history : null) ?? ReadingHistory();
    _audio.addListener(_onAudio);
    ParagraphService.load().then((_) {
      if (mounted) setState(() {});
      _refreshRangeSoon();
    });
    _loadPrefs();
    _loadRibbons();
    _loadBibleText(_currentChapter);
    _loadChapterData(_currentChapter);
    // 읽던 자리(_saveLastRead)는 본문이 펴진 뒤 _loadBibleText가 적는다
  }

  @override
  void dispose() {
    _audio.removeListener(_onAudio);
    _audio.onChapterEnd = null;
    _audio.stop();
    _pageController.dispose();
    _barController.dispose();
    _scrollController.dispose();
    for (final r in _verseTaps) {
      r.dispose();
    }
    super.dispose();
  }

  // ── 설정 로드/저장 ─────────────────────────────────────────
  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _fontSize    = prefs.getDouble('font_size') ?? 20.0;
      _verseLines  = prefs.getString('reading_layout') == 'lines';
      _showCommentaryMarks = prefs.getBool('show_commentary_marks') ?? true;
      _showHymnMarks = prefs.getBool('show_hymn_marks') ?? true;
      _readingFont = prefs.getString('reading_font') ?? 'serif';
      // 'verse_tap_enabled' 키는 더 이상 사용하지 않음.
      // 기존 사용자 저장값은 방치 (충돌 없음, 나중에 정리 가능).
    });
    // 새 배치 안내 (한 번만): 버튼이 숨어 있으니 여는 법을 알려 준다
    if (!(prefs.getBool('reading_chrome_hint') ?? false)) {
      await prefs.setBool('reading_chrome_hint', true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('읽는 동안엔 버튼이 숨어요. 본문 여백을 탭하면 다시 나와요.'),
        duration: Duration(seconds: 5),
      ));
    }
  }

  Future<void> _loadRibbons() async {
    final r = await RibbonService.load();
    if (mounted) setState(() => _ribbons = r);
  }

  Future<void> _savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('font_size', _fontSize);
    await prefs.setString('reading_layout', _verseLines ? 'lines' : 'classic');
    await prefs.setBool('show_commentary_marks', _showCommentaryMarks);
    await prefs.setBool('show_hymn_marks', _showHymnMarks);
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
    if (_loadFailed || verses.isEmpty) return; // 본문이 없는 장의 절을 읽던 자리로 적지 않는다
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
    _loadHymnMarks(chapter);
    _loadInk(chapter);
  }

  Future<void> _loadInk(int chapter) async {
    final strokes = await PageInkService.load(widget.bookKey, chapter);
    if (!mounted || chapter != _currentChapter) return;
    setState(() => _ink = strokes);
  }

  // ── 음성 성경 ──────────────────────────────────────────────
  void _onAudio() {
    if (!mounted) return;
    setState(() {});
    final v = _audioVerse;
    if (v > 0 && v != _audioShown) {
      _audioShown = v;
      // 손으로 스크롤한 지 얼마 안 됐으면 따라가지 않는다
      if (DateTime.now().difference(_lastUserScroll).inSeconds >= 4) _scrollToVerse(v);
    }
  }

  bool _autoListened = false;

  Future<void> _startAudio({int? fromVerse}) async {
    if (_blockedByLoadError()) return;
    if (verses.isEmpty) return;
    if (_inkMode) _toggleInkMode();
    final sel = _prunedSelection().toList()..sort();
    if (fromVerse == null) _updateTopVerse();
    final from = fromVerse ?? (sel.isNotEmpty ? sel.first : _topVerse);
    _clearSelection();
    _audio.onChapterEnd = _audioChapterEnd;
    _audioShown = 0;
    _lastUserScroll = DateTime(2000);
    await _audio.start(
      version: widget.version,
      bookKey: widget.bookKey,
      bookName: BibleBookNames.get(widget.bookKey, AppLocale.current),
      chapter: _currentChapter,
      verses: verses,
      fromVerse: from,
    );
  }

  bool _audioAdvancing = false;

  // 장 끝 → 다음 장으로 넘기고 이어서 읽기
  Future<bool> _audioChapterEnd(int chapter) async {
    if (!mounted || chapter >= widget.totalChapters) {
      if (mounted) _snack('${BibleBookNames.get(widget.bookKey, AppLocale.current)} 끝까지 읽었어요');
      return false;
    }
    final next = chapter + 1;
    final vs = await _fetchChapter(next);
    if (!mounted) return false;
    _audioAdvancing = true;
    _pageController.jumpToPage(next - 1);
    _pendingChapter = next;
    _commitPageChange();
    _audioAdvancing = false;
    _lastUserScroll = DateTime(2000);
    await _audio.start(
      version: widget.version,
      bookKey: widget.bookKey,
      bookName: BibleBookNames.get(widget.bookKey, AppLocale.current),
      chapter: next,
      verses: vs,
    );
    return true;
  }

  // 손으로 다른 장으로 넘기면: 읽는 중이면 그 장 처음부터, 멈춰 있으면 플레이어를 닫는다
  void _audioFollowPage(int chapter) {
    if (_audioAdvancing || !_audio.active) return;
    if (!_audio.playing) {
      _audio.stop();
      return;
    }
    _fetchChapter(chapter).then((vs) {
      if (!mounted || chapter != _currentChapter) return;
      _audio.start(
        version: widget.version,
        bookKey: widget.bookKey,
        bookName: BibleBookNames.get(widget.bookKey, AppLocale.current),
        chapter: chapter,
        verses: vs,
      );
    }, onError: (_) {
      // 그 장을 못 불러왔다 — 읽을 본문이 없으니 플레이어를 닫는다
      if (mounted && chapter == _currentChapter) _audio.stop();
    });
  }

  // ── 본문 필기 ──────────────────────────────────────────────
  void _toggleInkMode() {    setState(() {
      _inkMode = !_inkMode;
      _inkUndo.clear();
      if (_inkMode) _selectedVerses = {};
    });
    if (_inkMode) {
      _barController.reverse();
      HapticFeedback.selectionClick();
    }
  }

  void _saveInk() => PageInkService.save(widget.bookKey, _currentChapter, _ink);

  void _addStroke(InkStroke s) {
    setState(() {
      _ink = [..._ink, s];
      _inkUndo.add((true, s, _ink.length - 1));
    });
    _saveInk();
  }

  void _eraseStroke(InkStroke s) {
    final i = _ink.indexOf(s);
    if (i < 0) return;
    setState(() {
      _ink = [..._ink]..removeAt(i);
      _inkUndo.add((false, s, i));
    });
    _saveInk();
  }

  void _undoInk() {
    if (_inkUndo.isEmpty) return;
    final (added, s, i) = _inkUndo.removeLast();
    setState(() {
      _ink = added
          ? ([..._ink]..remove(s))
          : ([..._ink]..insert(i.clamp(0, _ink.length), s));
    });
    _saveInk();
  }

  void _inkScrollBy(double dy) {
    if (!_scrollController.hasClients) return;
    final p = _scrollController.position;
    _scrollController.jumpTo((p.pixels + dy).clamp(0.0, p.maxScrollExtent));
  }

  // 다른 글씨 크기·글꼴로 쓴 필기를 그 보기로 돌려 보여 주기
  void _showInkLayout(String layout) {
    final l = parseInkLayout(layout);
    if (l == null) return;
    setState(() {
      _fontSize = l.fontSize;
      _readingFont = l.font;
      _verseLines = l.lines;
    });
    _savePrefs();
  }

  Future<void> _loadCommentaryMarks(int chapter) async {
    final ch = await CommentaryService().getChapter(widget.bookKey, chapter, version: widget.version);
    if (!mounted || chapter != _currentChapter) return;
    setState(() {
      _commentaryVerses = ch?.coveredVerses() ?? <int>{};
      _commentaryCount  = ch?.entryCount ?? 0;
    });
  }

  Future<void> _loadHymnMarks(int chapter) async {
    final list = await HymnService().forChapter(widget.bookKey, chapter);
    if (!mounted || chapter != _currentChapter) return;
    setState(() {
      _hymnVerses = HymnService.markVerses(list);
      _hymnCount  = list.length;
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
    // cache: false — rootBundle은 실패한 읽기도 붙잡아 두어서, 한 번 못 읽은 장은 '다시 시도'해도 계속 실패한다.
    // 읽은 장은 _chapterCache가 따로 들고 있다.
    final raw  = await rootBundle.loadString(path, cache: false);
    // jsonDecode를 isolate에서 실행 — 메인 스레드 프레임 드롭 방지
    final list = await compute(parseChapterJson, raw);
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
      CommentaryService().getChapter(widget.bookKey, n, version: widget.version);
    }
  }

  Future<void> _loadBibleText(int chapter) async {
    // 캐시 히트 → 즉시 표시, 스피너 없음
    final cached = _chapterCache[chapter];
    if (cached != null) {
      setState(() {
        verses = cached;
        isLoading = false;
        _loadFailed = false;
        _verseKeys.clear();
        // 방어적 초기화 — chapter가 바뀐 직후 선택 잔존 방지
        if (chapter != _currentChapter || _selectedVerses.isNotEmpty) {
          _selectedVerses = <int>{};
        }
      });
      if (_selectedVerses.isEmpty) _barController.reverse();
      _refreshRangeSoon();
      _saveLastRead();
      // 펼친 장 기록
      ExperienceService.markChapterRead(widget.bookKey, chapter);
      _maybeResume(chapter);
      _maybeHighlight(chapter);
      _preloadNeighbors(chapter);
      return;
    }

    setState(() {
      isLoading = true;
      _loadFailed = false;
      _verseKeys.clear();
      // 방어적 초기화
      _selectedVerses = <int>{};
    });
    _barController.reverse();
    try {
      final list = await _fetchChapter(chapter);
      // 기다리는 사이 다른 장으로 넘어갔으면 그 장의 본문을 덮어쓰지 않는다
      if (!mounted || chapter != _currentChapter) return;
      if (list.isEmpty) throw const FormatException('빈 장');
      setState(() {
        verses    = list;
        isLoading = false;
        _loadFailed = false;
      });
      _refreshRangeSoon();
      // 읽던 자리는 본문을 실제로 편 뒤에만 적는다 (못 불러온 장을 읽던 자리로 남기지 않게)
      _saveLastRead();
      // 펼친 장 기록
      ExperienceService.markChapterRead(widget.bookKey, chapter);
      _maybeResume(chapter);
      _maybeHighlight(chapter);
      _preloadNeighbors(chapter);
    } catch (e) {
      if (!mounted || chapter != _currentChapter) return;
      // 본문은 빈 채로 둔다 → 고르기·복사·카드·말씀메모·듣기가 모두 막힌다 (verses.isEmpty)
      setState(() {
        verses = const <String>[];
        _selectedVerses = <int>{};
        _loadFailed = true;
        isLoading = false;
      });
      _barController.reverse();
    }
  }

  // 본문이 그려진 다음 프레임에 쪽 머리 범위 다시 재기
  void _refreshRangeSoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _updateTopVerse();
    });
  }

  // ── 찾아온 절로 가서 잠깐 비추기 (처음 한 번만) ─────────────
  // 다른 장으로 넘겼다가 처음 연 장으로 돌아올 때마다 되풀이하지 않는다.
  void _maybeHighlight(int chapter) {
    final v = widget.highlightVerse;
    if (_highlightDone || v == null || chapter != widget.chapter) return;
    _highlightDone = true;
    _scrollToVerse(v);
    // 1.5초 후 하이라이트 자동 소멸
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _highlightExpired = true);
    });
  }

  // ── 이어읽기: 읽던 절로 (처음 한 번만) ─────────────────────
  void _maybeResume(int chapter) {
    if (widget.autoListen && !_autoListened && chapter == widget.chapter) {
      _autoListened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startAudio(fromVerse: widget.resumeVerse ?? 1);
      });
    }
    final v = widget.resumeVerse;
    if (_resumed || v == null || v <= 1 || chapter != widget.chapter) return;
    _resumed = true;
    _scrollToVerse(v);
  }

  // 화면 맨 위에 보이는 절을 읽던 자리로 저장한다.
  // 각 절 첫머리 표지의 화면 위치로: 맨 위 절 = 첫머리가 화면 위쪽 선을 넘은
  // 마지막 절(그 절이 위로 이어져 보이는 중), 쪽 머리 끝 = 화면 안에서 시작한 마지막 절.
  //
  // 앱이 어떤 절로 옮겨 준 자리(_scrollToVerse)에서는 그 절이 읽던 자리다:
  // 옮기는 동안에는 지나가는 절을 저장하지 않고, 다 옮긴 뒤 손으로 넘기기 전까지는
  // 그 절을 그대로 둔다 (장 끝이라 맨 위까지 못 올라간 절도 앞 절로 밀리지 않게).
  void _updateTopVerse() {
    final mq = MediaQuery.of(context);
    final topLine = _topLine;
    final bottomLine = mq.size.height - mq.padding.bottom - 40;
    final ys = <int, double>{};
    int? end;
    for (final e in _verseKeys.entries) {
      final box = e.value.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      final y = box.localToGlobal(Offset.zero).dy;
      ys[e.key] = y;
      if (y < bottomLine && (end == null || e.key > end)) end = e.key;
    }
    int? best;
    if (_jumping > 0) {
      best = null; // 옮기는 중 — 읽던 자리는 건드리지 않는다
    } else if (_jumpedVerse != null &&
        _scrollController.hasClients &&
        (_scrollController.position.pixels - _jumpedPixels).abs() < 1 &&
        (ys[_jumpedVerse] ?? -1) >= 0 &&
        ys[_jumpedVerse]! < bottomLine) {
      best = _jumpedVerse; // 옮겨 준 자리 그대로
    } else {
      _jumpedVerse = null;
      best = topVerseOf(ys, topLine);
    }
    if (best != null && best != _topVerse) {
      _topVerse = best;
      _saveLastVerse(best);
    }
    // 쪽 머리에는 읽던 자리가 아니라 지금 화면 맨 위에 보이는 절을 적는다
    // (장 끝 쪽 절로 옮겨 주면 그 절이 맨 위까지 못 올라온다)
    final shown = _jumping > 0 ? _headVerse : (topVerseOf(ys, topLine) ?? _headVerse);
    if (mounted && ((end != null && end != _visibleEnd) || shown != _headVerse)) {
      setState(() {
        if (end != null) _visibleEnd = end;
        _headVerse = shown;
      });
    }
  }

  // 쪽 머리: '창세기 1:1–13' (보이는 범위), 모르면 '창세기 1장'
  String _runningHead() {
    final book = BibleBookNames.get(widget.bookKey, AppLocale.current);
    if (_visibleEnd == 0 || verses.isEmpty) {
      return '$book ${AppLocale.s.chapter(_currentChapter)}';
    }
    final a = (_headVerse ?? _topVerse).clamp(1, verses.length);
    final b = _visibleEnd.clamp(a, verses.length);
    return a == b ? '$book $_currentChapter:$a' : '$book $_currentChapter:$a–$b';
  }

  // ── 절 스크롤 추적 ─────────────────────────────────────────
  // 맨 위 절을 가르는 선과 절을 옮겨 놓는 선. 옮겨 놓는 선이 가르는 선보다 조금 위라서
  // 옮겨 온 절이 곧 '맨 위 절'이 된다 (예전엔 화면 16% 자리에 놓아서 가르는 선 아래였고,
  // 이어 읽을 때마다 읽던 자리가 한 절씩 앞으로 밀렸다).
  double get _topLine =>
      MediaQuery.of(context).padding.top + kToolbarHeight + _fontSize * 0.8;
  double get _jumpLine =>
      MediaQuery.of(context).padding.top + kToolbarHeight + _fontSize * 0.5;

  int _jumping = 0;            // 아직 끝나지 않은 '그 절로 옮기기' 수
  int? _jumpedVerse;           // 마지막으로 옮겨 준 절
  int? _headVerse;             // 쪽 머리에 적는 첫 절 (화면 맨 위에 보이는 절)
  double _jumpedPixels = 0;    // 그때의 스크롤 자리

  void _scrollToVerse(int verseNum) {
    _jumping++;
    // 다음 프레임이 꼭 오게 (안 오면 아래 콜백이 안 불려 '옮기는 중'으로 남는다)
    WidgetsBinding.instance.ensureVisualUpdate();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 150), () async {
        try {
          if (!mounted || !_scrollController.hasClients) return;
          final box = _verseKeys[verseNum]?.currentContext?.findRenderObject() as RenderBox?;
          if (box == null || !box.attached) return;
          final pos = _scrollController.position;
          final y = box.localToGlobal(Offset.zero).dy;
          final target = (pos.pixels + y - _jumpLine)
              .clamp(pos.minScrollExtent, pos.maxScrollExtent);
          await _scrollController.animateTo(
            target,
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
          );
          if (!mounted || !_scrollController.hasClients) return;
          // 손으로 끊지 않고 끝까지 옮겼을 때만 그 절을 읽던 자리로 붙잡아 둔다
          if ((_scrollController.position.pixels - target).abs() < 1) {
            _jumpedVerse = verseNum;
            _jumpedPixels = _scrollController.position.pixels;
          }
        } finally {
          _jumping--;
          if (mounted && _jumping == 0) _updateTopVerse();
        }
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
      // 선택 · 키 · 하단바 표시 상태 전부 초기화
      // (하이라이트는 되살리지 않는다 — 처음 연 장으로 돌아올 때마다 다시 비추지 않게)
      _selectedVerses = <int>{};
      _topVerse = 1;
      _jumpedVerse = null;
      _headVerse = null;
      _commentaryVerses = <int>{};
      _commentaryCount = 0;
      _hymnVerses = <int>{};
      _hymnCount = 0;
      _verseKeys.clear();
      _visibleEnd = 0;
      _ink = [];
      _inkUndo.clear();
      _bottomBarVisible = true;
      // 캐시 히트면 즉시 새 장 텍스트로, 아니면 잠시 빈 채로
      verses = cached ?? <String>[];
      isLoading = cached == null;
      _loadFailed = false;
    });
    // 액션바 강제 숨김
    _barController.reverse();
    // 읽던 자리(_saveLastRead)는 본문이 펴진 뒤 _loadBibleText가 적는다
    _loadBibleText(newChapter);
    _loadChapterData(newChapter);
    _audioFollowPage(newChapter);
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
    if (notification is ScrollStartNotification && notification.dragDetails != null) {
      _lastUserScroll = DateTime.now();
    }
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
    // 읽으며 내려가면 막대·머리를 접고, 손으로 되올리면 다시 펼친다 (iOS 26 방식).
    // 사람이 넘길 때만 — 앱이 펼친 자리로 옮기는 스크롤에는 반응하지 않는다
    if (notification is UserScrollNotification &&
        notification.metrics.axis == Axis.vertical &&
        !_inkMode) {
      if (notification.direction == ScrollDirection.reverse && _bottomBarVisible) {
        setState(() {
          _bottomBarVisible = false;
          _listenOpen = false;
        });
      } else if (notification.direction == ScrollDirection.forward && !_bottomBarVisible) {
        setState(() => _bottomBarVisible = true);
      }
    }
    if (notification is ScrollUpdateNotification) {
      // 쪽 머리 범위는 넘기는 동안에도 (0.12초마다) 따라 바뀐다
      if (notification.metrics.axis == Axis.vertical &&
          DateTime.now().difference(_lastRangeCheck).inMilliseconds > 120) {
        _lastRangeCheck = DateTime.now();
        _updateTopVerse();
      }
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

  // 여백 노트를 적을 절: 고른 절(없으면 읽던 절) 가운데 본문이 있는 절만.
  // 본문이 없는 절(앞뒤 절에 합쳐진 절)뿐이면 가장 가까운 본문 있는 절.
  List<int> _noteVerses() {
    final sel = _prunedSelection();
    final want = sel.isNotEmpty ? (sel.toList()..sort()) : [_topVerse];
    bool has(int n) => n >= 1 && n <= verses.length && !isMergedVerse(verses[n - 1]);
    final ok = want.where(has).toList();
    if (ok.isNotEmpty || verses.isEmpty) return ok.isNotEmpty ? ok : want;
    for (var d = 1; d < verses.length; d++) {
      if (has(want.first + d)) return [want.first + d];
      if (has(want.first - d)) return [want.first - d];
    }
    return want;
  }

  // ── 말씀메모 저장 (다중) ──────────────────────────────────
  // 의미를 고르면 형광펜(HighlightService), 글을 쓰면 메모(MemoService),
  // 둘 다 없으면 '표시만'(BookmarkService)으로 저장한다.
  Future<void> _saveVerseMemo(String? meaning, String text,
      {bool writeMore = false}) async {
    final all = _selectedRefs();
    if (all.isEmpty) return;
    // 새로 남기는 것은 본문이 있는 절에만 — 빈 절(앞뒤 절에 합쳐진 절)에는 저장할 말씀이 없다.
    // 이미 있던 표시를 푸는 일은 고른 절 모두에.
    final refs = all.where((r) => !isMergedVerse(r.verseText)).toList();
    final initialMeaning = _computeSharedHighlight(_prunedSelection());
    var cleared = false;
    for (final ref in all) {
      final h = _highlightsByVerse[ref.verse];
      final b = _bookmarksByVerse[ref.verse];
      if (meaning != null) {
        if (isMergedVerse(ref.verseText)) continue;
        if (h?.colorKey != meaning) await HighlightService.save(ref, meaning);
        if (b != null) await BookmarkService.delete(b.id);
      } else if (initialMeaning != null && h != null) {
        await HighlightService.delete(h.id); // 고른 의미를 해제한 경우
        cleared = true;
      }
    }
    if (refs.isEmpty) {
      // 본문이 없는 절만 골랐다 — 예전에 남은 표시는 여기서 지워 준다
      for (final ref in all) {
        final b = _bookmarksByVerse[ref.verse];
        if (meaning == null && b != null) {
          await BookmarkService.delete(b.id);
          cleared = true;
        }
      }
      _clearSelection();
      _loadChapterData(_currentChapter);
      _snack(cleared ? '표시를 지웠어요' : '이 번역본에 본문이 없는 절이라 저장하지 않았어요');
      return;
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
    // 빈 절(앞뒤 절에 합쳐진 절)의 안내 글은 본문이 아니므로 복사하지 않는다
    final lines = copyLinesOf(verses, pruned);
    if (lines.isEmpty) {
      _snack('이 번역본에 본문이 없는 절이라 복사할 말씀이 없어요');
      return;
    }
    Clipboard.setData(ClipboardData(text: lines.join('\n')));
    _snack('${lines.length}절 복사됐어요');
  }

  // ── 말씀 카드 (고른 절을 예쁜 바탕에) ───────────────────────
  void _makeCard() {
    final sorted = _prunedSelection().toList()..sort();
    if (sorted.isEmpty) return;
    final contiguous = sorted.last - sorted.first == sorted.length - 1;
    if (!contiguous) {
      _snack('카드에는 이어진 절을 골라 주세요');
      return;
    }
    // 카드에는 성경 본문만 — 빈 절(앞뒤 절에 합쳐진 절)뿐이면 만들지 않는다
    final card = cardTextOf(verses, sorted);
    if (card == null) {
      _snack('이 번역본에 본문이 없는 절이라 카드를 만들 수 없어요');
      return;
    }
    final text = card.text;
    if (text.length > 260) {
      _snack('카드에 담기엔 길어요. 한두 절만 골라 주세요');
      return;
    }
    openVerseCardMaker(context,
        start: VerseCardSpec(
            book: widget.bookKey, chapter: _currentChapter,
            v1: card.v1, v2: card.v2, text: text));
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
      version: widget.version,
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

  // 여백 탭: 절을 고른 중이면 고르기 풀기, 아니면 막대 보이기/숨기기
  void _onBlankTap() {
    if (_prunedSelection().isNotEmpty) {
      _clearSelection();
      return;
    }
    setState(() => _bottomBarVisible = !_bottomBarVisible);
  }

  // ── 찬송 옆 패널 ──────────────────────────────────────────
  void _openHymns({int? verse}) {
    final sel = _prunedSelection().toList()..sort();
    showHymnPanel(
      context,
      bookKey: widget.bookKey,
      chapter: _currentChapter,
      highlightVerse: verse ?? (sel.isEmpty ? null : sel.first),
      onOpenChapter: (ch) {
        Navigator.pop(context);
        _recordHere();
        _pageController.jumpToPage(ch - 1);
        _commitPageChange();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openHymns();
        });
      },
    );
  }

  // ── 듣기: 막대 바로 위 재생목록 ─────────────────────────────
  bool _listenOpen = false;

  void _toggleListen() {
    if (!_listenOpen) {
      _audio.prepare(widget.version);
      _updateTopVerse();
      // 다음 장 절 수를 보여 주려고 미리 불러 둔다
      for (var ch = _currentChapter + 1;
          ch <= (_currentChapter + 4).clamp(1, widget.totalChapters);
          ch++) {
        _fetchChapter(ch).then((_) {
          if (mounted && _listenOpen) setState(() {});
        }, onError: (_) {});
      }
    }
    setState(() => _listenOpen = !_listenOpen);
  }

  // 재생목록에서 고른 장·절부터 듣기 (다른 장이면 그 장으로 넘긴 뒤)
  Future<void> _playFrom(int chapter, int fromVerse) async {
    setState(() => _listenOpen = false);
    if (chapter == _currentChapter) {
      await _startAudio(fromVerse: fromVerse);
      return;
    }
    final List<String> vs;
    try {
      vs = await _fetchChapter(chapter);
    } catch (_) {
      if (mounted) _snack('그 장을 불러오지 못했어요. 잠시 뒤에 다시 해 주세요.');
      return;
    }
    if (!mounted || vs.isEmpty) return;
    if (_inkMode) _toggleInkMode();
    _clearSelection();
    _recordHere();
    _audioAdvancing = true;
    _pageController.jumpToPage(chapter - 1);
    _pendingChapter = chapter;
    _commitPageChange();
    _audioAdvancing = false;
    _audio.onChapterEnd = _audioChapterEnd;
    _audioShown = 0;
    _lastUserScroll = DateTime(2000);
    await _audio.start(
      version: widget.version,
      bookKey: widget.bookKey,
      bookName: BibleBookNames.get(widget.bookKey, AppLocale.current),
      chapter: chapter,
      verses: vs,
      fromVerse: fromVerse,
    );
  }

  // ── 뒤로 가기 (브라우저처럼 직전에 보던 자리로) ──────────────
  // 건너뛰기(참조·성경 전체·책갈피·주석 장 이동) 직전의 자리를 기록한다.
  // 좌우로 넘기며 읽는 건 기록하지 않는다 (책장을 넘기는 것이므로).
  void _recordHere() {
    _updateTopVerse();
    final sel = _prunedSelection().toList()..sort();
    _history.push(ReadingSpot(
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
          history: _history,
        ),
        transitionsBuilder: (_, a, __, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }

  void _goBack() {
    final spot = _history.pop();
    if (spot == null) return;
    _goTo(spot.bookKey, spot.chapter,
        verse: spot.verse, record: false, quiet: true);
  }

  String _spotLabel(ReadingSpot s) =>
      '${BibleBookNames.get(s.bookKey, AppLocale.current)} ${s.chapter}:${s.verse}';

  // ── 여백 노트 (오른쪽 필기 패널) ───────────────────────────
  void _openMarginNotes() {
    if (_blockedByLoadError()) return;
    _updateTopVerse();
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
          // 권 이름을 누르면 책 머리말 (높이는 그대로 — 필기 위치가 어긋나지 않게)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => showBookInfoSheet(context, widget.bookKey,
                currentChapter: chapter,
                onOpen: (ch, v) => _goTo(widget.bookKey, ch, verse: v)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(BibleBookNames.get(widget.bookKey, AppLocale.current),
                  style: TextStyle(fontSize: 13, color: sub, letterSpacing: 3,
                      fontFamily: _bodyFont)),
              Icon(Icons.info_outline_rounded, size: 12,
                  color: sub.withValues(alpha: 0.7)),
            ]),
          ),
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

  // 장을 못 불러왔을 때는 절에 딸린 기능(책갈피·여백 노트·묵상·듣기)을 열지 않는다
  bool _blockedByLoadError() {
    if (!_loadFailed) return false;
    _snack('이 장을 불러오지 못했어요. 다시 시도해 주세요.');
    return true;
  }

  // ── 한 절씩 묵상 ──────────────────────────────────────────
  Future<void> _openMeditation() async {
    if (_blockedByLoadError()) return;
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
      isScrollControlled: true,
      constraints: BoxConstraints(
          maxWidth: 640, maxHeight: MediaQuery.sizeOf(context).height * 0.85),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheet) {
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('보기 설정',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  const ThemeModeRow(),
                  const SizedBox(height: 12),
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
                  const SizedBox(height: 4),
                  Row(children: [
                    const Expanded(
                        child: Text('보기 방식', style: TextStyle(fontSize: 16))),
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: false, label: Text('클래식')),
                        ButtonSegment(value: true, label: Text('절마다')),
                      ],
                      selected: {_verseLines},
                      onSelectionChanged: (v) {
                        setState(() {
                          _verseLines = v.first;
                          _verseKeys.clear();
                          _visibleEnd = 0;
                        });
                        _savePrefs();
                        _refreshRangeSoon();
                        setSheet(() {});
                      },
                    ),
                  ]),
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 4),
                    child: Text(
                      _verseLines
                          ? '한 절씩 줄을 바꿔 읽어요 (예전 모습)'
                          : '종이 성경처럼 문단으로 이어 읽어요',
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('주석 있는 절 표시', style: TextStyle(fontSize: 16)),
                    subtitle: Text(_verseLines
                        ? '절 오른쪽 작은 책 아이콘을 누르면 그 절 주석이 열려요.'
                        : '절 끝 작은 금빛 점을 누르면 그 절 주석이 열려요.'),
                    value: _showCommentaryMarks,
                    onChanged: (v) {
                      setState(() => _showCommentaryMarks = v);
                      _savePrefs();
                      setSheet(() {});
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('찬송 있는 절 표시', style: TextStyle(fontSize: 16)),
                    subtitle: const Text('찬송가가 바탕을 둔 말씀 첫 절에 작은 음표가 붙어요. 누르면 그 찬송이 열려요.'),
                    value: _showHymnMarks,
                    onChanged: (v) {
                      setState(() => _showHymnMarks = v);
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
    // 빈 절(앞뒤 절에 합쳐진 절)만 골랐고 지울 표시도 없으면 남길 말씀이 없다
    if (!hasMark && refs.every((r) => isMergedVerse(r.verseText))) {
      _snack('이 번역본에 본문이 없는 절이라 말씀메모를 남길 수 없어요');
      return;
    }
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
        rangeLabel: verseRangeLabel(refs),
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
      builder: (_) => BiblePickerSheet(
        version: widget.version,
        recentKey: widget.bookKey,
        recentChapter: _currentChapter,
        startWithVerses: true,
        onSelect: (bookKey, bookName, chapter, {int? verse}) {
          Navigator.pop(context); // Bottom Sheet 닫기
          _goTo(bookKey, chapter, verse: verse);
        },
      ),
    );
  }

  // ── 책갈피 시트 ─────────────────────────────────────────────
  void _showRibbons() {
    if (_blockedByLoadError()) return;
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
  void _onReadingMenu(ReadingMenuItem item) {
    switch (item) {
      case ReadingMenuItem.hymns:
        _openHymns();
        break;
      case ReadingMenuItem.commentary:
        _openCommentary();
        break;
      case ReadingMenuItem.ribbons:
        _showRibbons();
        break;
      case ReadingMenuItem.pen:
        if (verses.isNotEmpty) _toggleInkMode();
        break;
      case ReadingMenuItem.search:
        Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchPage()));
        break;
      case ReadingMenuItem.viewSettings:
        _showViewSettings();
        break;
      case ReadingMenuItem.meditation:
        _openMeditation();
        break;
      case ReadingMenuItem.marginNotes:
        _openMarginNotes();
        break;
      case ReadingMenuItem.verseMemos:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const VerseMemoPage()))
            .then((_) => _loadChapterData(_currentChapter));
        break;
      case ReadingMenuItem.help:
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

    // 그림이 있으면 점 대신 앱이 직접 그린 아이콘을 앞에 둔다 (이모지는 쓰지 않음)
    Widget bullet(String t, [TG? g]) => Padding(
          padding: const EdgeInsets.only(left: 16, bottom: 4),
          child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    g == null
                        ? SizedBox(
                            width: 16,
                            child: Text('•',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 12.5, color: textColor, height: 1.55)))
                        : Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: TIcon(g, size: 16, color: textColor),
                          ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(t,
                          style: TextStyle(
                              fontSize: 12.5, color: textColor, height: 1.55)),
                    ),
                  ],
                ),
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
                  bullet('← → 좌우 스와이프로 장 이동, 장 끝의 \'다음 장 계속 읽기\''),
                  bullet('읽는 동안엔 버튼이 숨고 아래에 지금 자리(28:12)만 보여요. 본문 여백을 탭하거나 위로 조금 올리면 막대가 나와요', TG.tap),
                  bullet('위쪽 제목(창세기 28:1–8)이나 막대의 \'성경\'을 누르면 책·장 고르기', TG.bible),
                  bullet('클래식(기본): 종이 성경처럼 문단으로 이어 읽기 / 절마다: 한 절씩 줄 바꿔 읽기 (더 보기 → 보기 설정 → 보기 방식)', TG.verses),
                  bullet('검색: 더 보기 → 검색. 말씀·사전·원어·찬송·내 메모를 한 번에 찾고, \'요 3:16\'처럼 적으면 그 절로 가요', TG.find),
                  bullet('글자 크기: 더 보기 → 보기 설정', TG.text),
                  bullet('어두운 화면: 더 보기 → 보기 설정, 또는 홈 맨 위 달 아이콘', TG.moon),
                  bullet('듣기: 막대의 듣기 → 바로 위에 재생목록(이 장부터 다음 장들). 누르면 그 장부터, \'절 골라 듣기\'로 원하는 절부터. 본문에서 절을 누르고 \'여기부터 듣기\'도 돼요. 빠르기 · 목소리 · 타이머는 바로 아래 줄에서', TG.listen),
                bullet('주석: 막대의 주석(숫자 = 이 장 주석 수) · 찬송: 듣기 재생목록 맨 아래. 절 옆 금빛 점·음표나 장 끝 \'이 장과 함께\'로도 → 오른쪽에서 열림 (오른쪽으로 밀면 닫힘)', TG.commentary),
                ]),
                section('펜으로 쓰기', [
                  bullet('더 보기 → 펜 → 본문 위에 바로 쓰기 (펜 · 형광펜 · 지우개 · 되돌리기)', TG.pen),
                  bullet('필기 중엔 한 손가락으로 쓰고, 두 손가락으로 위아래 넘기기'),
                  note('필기는 쓸 때의 글씨 크기·글꼴에 맞춰 있어요. 크기를 바꾸면 잠시 숨겨지고, "그 보기로"를 누르면 다시 보여요'),
                  bullet('여백 노트: 더 보기 또는 화면 오른쪽 끝을 밀어서 (절에 붙는 글·손글씨 메모)', TG.margin),
                ]),
                section('건너뛰고 돌아오기', [
                  bullet('책갈피: 막대의 책갈피 → 끈 세 가닥을 꽂아 두고 바로 넘어가기', TG.ribbon),
                  bullet('← 뒤로: 참조·성경 전체·책갈피로 건너뛰면 왼쪽 아래에 이전 자리 버튼이 생겨요 (폰의 뒤로 버튼도 같아요)'),
                ]),
                section('복사하는 법', [
                  bullet('절을 탭해서 선택 (여러 절 가능) → 아래 액션바에서 복사'),
                ]),
                section('선택한 절로 할 수 있는 것', [
                  bullet('복사 / 말씀메모 / 참조'),
                  note('절을 고르면 아래에 나오는 액션바에서'),
                ]),
                section('관리', [
                  bullet('더 보기 → 말씀메모에서 표시·메모 목록 확인'),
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
    // 종이 성경: 라이트는 흰 종이 (2026-12-10, 크림에서 바꿈)
    final bgColor   = isDark ? PaperBackground.darkPaper : PaperBackground.lightPaper;
    final primary   = Theme.of(context).colorScheme.primary;
    final ruleColor = isDark ? const Color(0xFF2C3D52) : const Color(0xFFE4DCCB);

    // 폰의 뒤로 버튼(시스템 뒤로): 건너뛰기 기록이 있으면 먼저 그 자리로,
    // 없으면 평소처럼 화면을 닫는다. 위쪽 ← 버튼은 늘 홈으로 나간다.
    return PopScope(
      canPop: _history.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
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
              initialVerses: _noteVerses(),
              makeRef: _makeVerseRef,
              onGoToVerse: _scrollToVerse,
              onChanged: () => _loadChapterData(_currentChapter),
            ),
      body: PaperBackground(
        isDark: isDark,
        child: Stack(
        children: [
          // ── PageView + 스크롤 감지 ────────────────────────
          NotificationListener<ScrollNotification>(
            onNotification: (n) { _onScrollNotification(n); return false; },
            child: PageView.builder(
              controller:    _pageController,
              onPageChanged: _onPageChanged,
              itemCount:     widget.totalChapters,
              // 필기 중엔 장을 넘기지 않는다 (손가락이 펜)
              physics:       _inkMode
                  ? const NeverScrollableScrollPhysics()
                  : const PageScrollPhysics(),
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
                  onTap: isCurrent && !_inkMode ? _onBlankTap : null,
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOut,
                    switchOutCurve: Curves.easeIn,
                    child: !ready && isCurrent && _loadFailed
                        ? _ChapterLoadError(
                            key: ValueKey('err-$ch'),
                            isDark: isDark,
                            onRetry: () => _loadBibleText(_currentChapter),
                          )
                        : !ready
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

          // 떠 있는 막대 뒤 본문이 비치지 않게 아래쪽을 종이색으로 흐림
          if (_prunedSelection().isEmpty && !_inkMode && !_audio.active)
            Positioned(
              left: 0, right: 0, bottom: 0,
              height: MediaQuery.of(context).padding.bottom + 96,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0, 0.55, 1],
                      colors: [
                        bgColor.withValues(alpha: 0),
                        bgColor.withValues(alpha: 0.82),
                        bgColor,
                      ],
                    ),
                  ),
                ),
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
                  onCard: _makeCard,
                  onMemo: _openVerseMemo,
                  onCommentary: () => _openCommentary(),
                  onCrossRef: _openCrossReference,
                  onListen: _startAudio,
                );
              }(),
            ),
          ),

          // ── 필기 도구 막대 ──────────────────────────────
          if (_inkMode)
            Positioned(
              left: 0, right: 0, bottom: 0,
              child: PageInkToolbar(
                tool: _inkTool,
                penColor: _penColor,
                highlightColor: _hlColor,
                isDark: isDark,
                canUndo: _inkUndo.isNotEmpty,
                onTool: (t) => setState(() => _inkTool = t),
                onPenColor: (c) => setState(() => _penColor = c),
                onHighlightColor: (c) => setState(() => _hlColor = c),
                onUndo: _undoInk,
                onDone: _toggleInkMode,
              ),
            ),

          // ── 음성 성경 플레이어 ───────────────────────────
          if (_audio.active && _prunedSelection().isEmpty && !_inkMode)
            Positioned(
              left: 0, right: 0, bottom: 0,
              // '이전 자리' 칩은 플레이어 바로 위에 쌓는다 (글씨가 커져 플레이어가 높아져도 안 겹치게)
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!_history.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 12, bottom: 8),
                      child: _BackChip(
                        label: _spotLabel(_history.last!),
                        isDark: isDark,
                        primary: primary,
                        onTap: _goBack,
                      ),
                    ),
                  AudioPlayerBar(
                    audio: _audio,
                    isDark: isDark,
                    label: '${_audio.chapter}:${_audio.verse}',
                    book: BibleBookNames.get(widget.bookKey, AppLocale.current),
                  ),
                ],
              ),
            ),

          // ── 떠 있는 막대 (읽는 동안엔 자리 알약) ──────────
          if (_prunedSelection().isEmpty && !_inkMode && !_audio.active)
            Positioned(
              left: 0, right: 0,
              bottom: MediaQuery.of(context).padding.bottom + 14,
              child: Center(
                child: ReadingFloatingBar(
                  expanded: _bottomBarVisible,
                  isDark: isDark,
                  primary: primary,
                  position: '$_currentChapter:$_topVerse',
                  hymnCount: _hymnCount,
                  commentaryCount: _commentaryCount,
                  onExpand: () => setState(() => _bottomBarVisible = true),
                  onBible: () => _showBiblePicker(),
                  onListen: _toggleListen,
                  onCommentary: () => _openCommentary(),
                  onRibbons: _showRibbons,
                  onMenu: _onReadingMenu,
                ),
              ),
            ),
          // ── 듣기 재생목록 (막대 바로 위) ─────────────────
          if (_listenOpen && _prunedSelection().isEmpty && !_inkMode && !_audio.active) ...[
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _listenOpen = false),
              ),
            ),
            Positioned(
              left: 16, right: 16,
              bottom: MediaQuery.of(context).padding.bottom + 14 + 58 + 10,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    builder: (_, t, child) => Opacity(
                      opacity: t,
                      child: Transform.translate(offset: Offset(0, 12 * (1 - t)), child: child),
                    ),
                    child: ListenPlaylist(
                      isDark: isDark,
                      primary: primary,
                      bookKey: widget.bookKey,
                      bookName: BibleBookNames.get(widget.bookKey, AppLocale.current),
                      chapter: _currentChapter,
                      totalChapters: widget.totalChapters,
                      topVerse: _topVerse,
                      hymnCount: _hymnCount,
                      verseCount: (ch) => ch == _currentChapter
                          ? (verses.isEmpty ? null : verses.length)
                          : _chapterCache[ch]?.length,
                      onPlay: _playFrom,
                      onHymns: () {
                        setState(() => _listenOpen = false);
                        _openHymns();
                      },
                      onClose: () => setState(() => _listenOpen = false),
                    ),
                  ),
                ),
              ),
            ),
          ],
          // ── 뒤로 가기: 건너뛰기 전에 보던 자리 ────────────
          // 듣기 창이 열리면 숨기고, 재생 중에는 플레이어 위에 따로 쌓는다
          if (!_history.isEmpty &&
              _prunedSelection().isEmpty &&
              !_inkMode &&
              !_listenOpen &&
              !_audio.active)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              left: 12,
              bottom: MediaQuery.of(context).padding.bottom +
                  (_bottomBarVisible ? 58 + 26 : 36 + 26),
              child: _BackChip(
                label: _spotLabel(_history.last!),
                isDark: isDark,
                primary: primary,
                onTap: _goBack,
              ),
            ),
          // ── 쪽 머리 (읽으며 내려가면 막대와 함께 위로 숨음) ──
          Positioned(
            left: 0, right: 0, top: 0,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              offset: _bottomBarVisible || _inkMode ? Offset.zero : const Offset(0, -1),
              // 높이를 정해 준다 — Stack 안에서는 높이 제한이 없어 AppBar 속 Flexible이
              // 디버그 빌드·위젯 테스트에서 오류를 냈다 (본문 위쪽 여백 _headerHeight와 같은 높이)
              child: SizedBox(
              height: _headerHeight,
              child: AppBar(
                backgroundColor: bgColor,
                surfaceTintColor: Colors.transparent,
                scrolledUnderElevation: 0,
                // 쪽 머리 아래 가는 겹줄 (종이 성경 머리글 선)
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(4),
                  child: Column(children: [
                    Container(height: 0.8, color: ruleColor),
                    const SizedBox(height: 1.6),
                    Container(height: 0.5, color: ruleColor),
                  ]),
                ),
                leading: IconButton(
                  tooltip: '닫기',
                  icon: const Icon(Icons.arrow_back_rounded),
                  // maybePop이 아니라 pop — 뒤로 가기 기록과 상관없이 본문을 닫는다
                  onPressed: () => Navigator.pop(context),
                ),
                // 쪽 머리: 이 화면에 보이는 범위 (종이 성경 윗단처럼)
                // 쪽 머리: 이 화면에 보이는 범위. 누르면 성경 전체 (책·장 고르기)
                title: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _showBiblePicker(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(_runningHead(),
                              maxLines: 1,
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.4,
                                  fontFamily: _bodyFont)),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(Icons.expand_more_rounded, size: 18, color: textColor.withValues(alpha: 0.5)),
                    ]),
                  ),
                ),
                centerTitle: true,
                actions: [
                  // 오른쪽 균형용 (← 버튼과 같은 넓이) — 버튼은 아래 떠 있는 막대 ⋯ 메뉴에
                  const SizedBox(width: 48),
                ],
              ),
              ),
            ),
          ),
          // 머리가 숨어도 상태 표시줄 밑으로 글자가 비치지 않게
          Positioned(
            left: 0, right: 0, top: 0,
            height: MediaQuery.of(context).padding.top,
            child: ColoredBox(color: bgColor),
          ),
        ],
      ),
      ),
    ));
  }

  // ── 이웃 페이지 렌더 (스와이프 중 미리보기) ─────────────────
  // 비인터랙티브 · 장식 없음 · 스냅 즉시 _buildVerseList로 교체됨
  // 모양은 현재 장과 똑같이 (넘긴 뒤 글자가 튀지 않게)
  Widget _buildNeighborVerseList(
    List<String> vs,
    int chapter,
    bool isDark,
    Color textColor,
    Color primary,
  ) {
    return IgnorePointer(
      child: SingleChildScrollView(
        padding: _pagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _chapterHeading(chapter, primary),
            ...(_verseLines
                ? _verseLineWidgets(vs, chapter, isDark, textColor, primary, interactive: false)
                : _paragraphs(vs, chapter, isDark, textColor, primary, interactive: false)),
          ],
        ),
      ),
    );
  }

  // 위쪽은 겹쳐 떠 있는 쪽 머리 높이만큼 비움
  double get _headerHeight => MediaQuery.of(context).padding.top + kToolbarHeight + 4;
  EdgeInsets get _pagePadding => EdgeInsets.fromLTRB(22, 12 + _headerHeight, 22, 130);

  // ── 본문: 종이 성경처럼 문단으로 이어 쓰기 ──────────────────
  // 절 번호는 작은 위첨자, 새 문단에서만 줄을 바꾼다 (문단: assets/data/paragraphs.json).
  // 1절은 큰 장 숫자가 대신하므로 번호를 적지 않는다.
  // interactive: 절 탭 선택 · 표시(형광·밑줄) · 책갈피/메모/주석 표시 · 절 위치 표지
  List<Widget> _paragraphs(
    List<String> vs,
    int chapter,
    bool isDark,
    Color textColor,
    Color primary, {
    required bool interactive,
  }) {
    const treasureGold = Color(0xFFC9A84C);
    final numBase = isDark ? const Color(0xFF7A90A4) : const Color(0xFF8C8273);
    final starts = ParagraphService.starts(widget.bookKey, chapter);
    final base = TextStyle(
      fontSize: _fontSize,
      fontFamily: _bodyFont,
      height: 1.85,
      color: textColor,
    );

    final out = <Widget>[];
    var spans = <InlineSpan>[];
    void flush() {
      if (spans.isEmpty) return;
      out.add(Padding(
        padding: EdgeInsets.only(bottom: _fontSize * 0.55),
        child: Text.rich(
          TextSpan(style: base, children: spans),
          // 양쪽 맞춤은 한글 띄어쓰기 사이가 들쭉날쭉해져서 왼쪽 맞춤
          textAlign: TextAlign.start,
        ),
      ));
      spans = [];
    }

    for (var i = 0; i < vs.length; i++) {
      final n = i + 1;
      if (starts.contains(n)) flush();

      final isSelected   = interactive && _selectedVerses.contains(n);
      final highlight    = interactive ? _highlightsByVerse[n] : null;
      final isBookmarked = interactive && _bookmarksByVerse.containsKey(n);
      final hasMemo      = interactive && _memoVerseNumbers.contains(n);
      final isTarget     = interactive &&
          ((!_highlightExpired &&
                  widget.highlightVerse == n &&
                  widget.chapter == chapter) ||
              _audioVerse == n);
      final ribbonColors = !interactive
          ? const <Color>[]
          : [
              for (var r = 0; r < _ribbons.length; r++)
                if (_ribbons[r] != null &&
                    _ribbons[r]!.bookKey == widget.bookKey &&
                    _ribbons[r]!.chapter == chapter &&
                    _ribbons[r]!.verse == n)
                  RibbonService.ribbons[r].color,
            ];

      // 절 첫머리 표지 (화면 위치 계산 · 그 절로 스크롤)
      if (interactive) {
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: SizedBox(
              key: _verseKeys.putIfAbsent(n, () => GlobalKey()),
              width: 0,
              height: _fontSize),
        ));
      }

      // 위첨자 절 번호
      if (n > 1) {
        final numColor = isSelected || hasMemo || isTarget
            ? primary
            : isBookmarked
                ? treasureGold
                : numBase;
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Transform.translate(
            offset: Offset(0, -_fontSize * 0.3),
            child: Padding(
              padding: EdgeInsets.only(left: starts.contains(n) ? 0 : 1, right: 2),
              child: Text('$n',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: _fontSize * 0.56,
                    height: 1,
                    fontWeight: FontWeight.w700,
                    color: numColor,
                    fontFamily: _bodyFont,
                  )),
            ),
          ),
        ));
      }

      // 절 본문: 표시는 형광펜·밑줄처럼 글자 위에
      Color? bg;
      TextDecoration? deco;
      Color? decoColor;
      TextDecorationStyle? decoStyle;
      if (isSelected) {
        bg = primary.withValues(alpha: isDark ? 0.22 : 0.10);
        deco = TextDecoration.underline;
        decoColor = primary;
      } else if (highlight != null) {
        bg = highlight.highlightColor.color.withValues(alpha: isDark ? 0.32 : 0.5);
      } else if (isBookmarked) {
        deco = TextDecoration.underline;
        decoColor = treasureGold;
        decoStyle = TextDecorationStyle.dotted;
      } else if (isTarget) {
        bg = primary.withValues(alpha: isDark ? 0.15 : 0.08);
      }
      TapGestureRecognizer? tap;
      if (interactive) {
        tap = TapGestureRecognizer()..onTap = () => _selectVerse(n);
        _verseTaps.add(tap);
      }
      spans.add(TextSpan(
        text: verseDisplayText(vs[i]),
        recognizer: tap,
        style: TextStyle(
          // 빈 절 안내는 본문과 헷갈리지 않게 흐린 색으로 (크기는 그대로 — 줄 높이·필기 자리 보존)
          color: isMergedVerse(vs[i]) ? numBase : null,
          backgroundColor: bg,
          decoration: deco,
          decorationColor: decoColor,
          decorationStyle: decoStyle,
          decorationThickness: 1.6,
        ),
      ));

      // 절 끝 작은 표시: 주석은 관주 표시처럼 위첨자 금빛 점, 책갈피 끈 · 메모는 작은 아이콘
      final showCommentary =
          interactive && _showCommentaryMarks && _commentaryVerses.contains(n);
      if (showCommentary && !isSelected) {
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _openCommentary(verse: n),
            // 누르기 쉬운 넓이, 보이는 건 작은 점
            child: Transform.translate(
              offset: Offset(0, -_fontSize * 0.32),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(1, 4, 3, 4),
                child: Container(
                  width: _fontSize * 0.26,
                  height: _fontSize * 0.26,
                  decoration: BoxDecoration(
                    color: treasureGold.withValues(alpha: 0.75),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
        ));
      }
      if (interactive && _showHymnMarks && _hymnVerses.contains(n) && !isSelected) {
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _openHymns(verse: n),
            child: Transform.translate(
              offset: Offset(0, -_fontSize * 0.3),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(1, 2, 3, 2),
                child: Icon(Icons.music_note_rounded,
                    size: _fontSize * 0.62,
                    color: treasureGold.withValues(alpha: 0.85)),
              ),
            ),
          ),
        ));
      }
      if (!isSelected && (ribbonColors.isNotEmpty || hasMemo)) {
        final s = _fontSize * 0.72;
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (final c in ribbonColors) Icon(Icons.bookmark_rounded, size: s, color: c),
              if (hasMemo)
                Icon(Icons.edit_note_rounded, size: s, color: primary.withValues(alpha: 0.6)),
            ]),
          ),
        ));
      }

      // 다음 절이 같은 문단이면 띄어 쓰기
      if (n < vs.length && !starts.contains(n + 1)) spans.add(const TextSpan(text: ' '));
    }
    flush();
    return out;
  }

  // ── 절 목록 렌더링 (현재 장) ────────────────────────────────
  Widget _buildVerseList(bool isDark, Color textColor, Color primary) {
    for (final r in _verseTaps) {
      r.dispose();
    }
    _verseTaps.clear();

    return LayoutBuilder(builder: (context, constraints) {
      // 필기는 쓸 때의 글씨 크기 · 글꼴 · 화면 폭에서만 글자와 맞는다
      _inkLayout = inkLayoutKey(
          fontSize: _fontSize,
          font: _readingFont,
          width: constraints.maxWidth,
          lines: _verseLines);
      final shown = _ink.where((s) => s.layout == _inkLayout).toList();
      final hidden = _ink.where((s) => s.layout != _inkLayout).toList();

      return SingleChildScrollView(
        controller: _scrollController,
        // 필기 중엔 한 손가락이 펜 — 두 손가락으로 넘김 (PageInkInput)
        physics: _inkMode ? const NeverScrollableScrollPhysics() : null,
        child: Stack(children: [
          Padding(
            padding: _pagePadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _chapterHeading(_currentChapter, primary),
                ...(_verseLines
                    ? _verseLineWidgets(verses, _currentChapter, isDark, textColor, primary,
                        interactive: true)
                    : _paragraphs(verses, _currentChapter, isDark, textColor, primary,
                        interactive: true)),
                ChapterEndSection(
                  version: widget.version,
                  bookKey: widget.bookKey,
                  chapter: _currentChapter,
                  totalChapters: widget.totalChapters,
                  isDark: isDark,
                  primary: primary,
                  onHymns: () => _openHymns(),
                  onCommentary: () => _openCommentary(),
                  onPrev: _currentChapter > 1
                      ? () => _pageController.previousPage(
                          duration: const Duration(milliseconds: 350), curve: Curves.easeInOut)
                      : null,
                  onNext: _currentChapter < widget.totalChapters
                      ? () => _pageController.nextPage(
                          duration: const Duration(milliseconds: 350), curve: Curves.easeInOut)
                      : null,
                ),
              ],
            ),
          ),
          // 써 둔 필기 (글자 위, 누름은 통과)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: PageInkPainter(strokes: shown, isDark: isDark),
              ),
            ),
          ),
          if (_inkMode)
            Positioned.fill(
              child: PageInkInput(
                tool: _inkTool,
                color: _inkTool == InkTool.highlighter ? _hlColor : _penColor,
                layout: _inkLayout,
                isDark: isDark,
                strokes: shown,
                onStroke: _addStroke,
                onErase: _eraseStroke,
                onScrollBy: _inkScrollBy,
              ),
            ),
          // 다른 보기에서 쓴 필기 안내 — 본문 위에 겹쳐 띄운다 (장 머리 옆 빈 자리).
          // 본문 줄 사이에 끼워 넣으면 글이 그만큼 밀려 써 둔 필기가 글자와 어긋난다.
          if (hidden.isNotEmpty)
            Positioned(
              top: 12 + _headerHeight + 4,
              right: 14,
              child: _hiddenInkChip(hidden, isDark, primary),
            ),
        ]),
      );
    });
  }

  // 숨겨 둔 필기가 있다는 작은 표시 (누르면 안내와 '그 보기로')
  Widget _hiddenInkChip(List<InkStroke> hidden, bool isDark, Color primary) {
    final sub = isDark ? const Color(0xFF7A90A4) : const Color(0xFF8C8273);
    return Semantics(
      button: true,
      label: '숨겨 둔 필기 ${hidden.length}획',
      child: InkWell(
        key: const ValueKey('hidden-ink-chip'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => showModalBottomSheet(
          context: context,
          showDragHandle: true,
          builder: (sheetCtx) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 12),
              child: _hiddenInkNote(hidden, isDark, primary,
                  onShown: () => Navigator.pop(sheetCtx)),
            ),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: sub.withValues(alpha: 0.45), width: 0.8),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.edit_outlined, size: 13, color: sub),
            const SizedBox(width: 4),
            Text('${hidden.length}',
                textScaler: TextScaler.noScaling,
                style: TextStyle(fontSize: 12, color: sub, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }

  // 지금과 다른 보기(글씨 크기·글꼴·화면 폭)에서 쓴 필기 안내
  Widget _hiddenInkNote(List<InkStroke> hidden, bool isDark, Color primary,
      {VoidCallback? onShown}) {
    final counts = <String, int>{};
    for (final s in hidden) {
      counts[s.layout] = (counts[s.layout] ?? 0) + 1;
    }
    final layout = (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
        .first
        .key;
    final l = parseInkLayout(layout);
    final sameText = l != null &&
        l.fontSize.round() == _fontSize.round() &&
        l.font == _readingFont &&
        l.lines == _verseLines;
    final sub = isDark ? const Color(0xFF7A90A4) : const Color(0xFF8C8273);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        Icon(Icons.edit_outlined, size: 15, color: sub),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            sameText || l == null
                ? '다른 화면 폭에서 쓴 필기 ${hidden.length}획은 글자와 어긋나서 숨겨 두었어요'
                : '${l.lines ? '절마다 보기' : '클래식'} · 글씨 ${l.fontSize.round()} · ${l.font == 'serif' ? '명조' : '고딕'}에서 쓴 필기 ${hidden.length}획이 있어요',
            style: TextStyle(fontSize: 13.5, height: 1.5, color: sub),
          ),
        ),
        if (!sameText && l != null)
          TextButton(
            onPressed: () {
              onShown?.call();
              _showInkLayout(layout);
            },
            style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8)),
            child: Text('그 보기로', style: TextStyle(fontSize: 13.5, color: primary)),
          ),
      ]),
    );
  }
}

// ── 절마다 보기 (예전 읽기 모습: 한 절씩 줄을 바꿔 카드처럼) ─────────
extension _VerseLinesView on _BibleReadPageState {
  List<Widget> _verseLineWidgets(
    List<String> vs,
    int chapter,
    bool isDark,
    Color textColor,
    Color primary, {
    required bool interactive,
  }) {
    const treasureGold = Color(0xFFC9A84C);
    return List.generate(vs.length, (index) {
      final verseNum     = index + 1;
      final isSelected   = interactive && _selectedVerses.contains(verseNum);
      final isBookmarked = interactive && _bookmarksByVerse.containsKey(verseNum);
      final highlight    = interactive ? _highlightsByVerse[verseNum] : null;
      final hasMemo      = interactive && _memoVerseNumbers.contains(verseNum);
      final ribbonColors = !interactive
          ? const <Color>[]
          : [
              for (var r = 0; r < _ribbons.length; r++)
                if (_ribbons[r] != null &&
                    _ribbons[r]!.bookKey == widget.bookKey &&
                    _ribbons[r]!.chapter == chapter &&
                    _ribbons[r]!.verse == verseNum)
                  RibbonService.ribbons[r].color,
            ];
      final isTarget = interactive &&
          ((!_highlightExpired &&
                  widget.highlightVerse == verseNum &&
                  widget.chapter == chapter) ||
              _audioVerse == verseNum);
      final showCommentary =
          interactive && _showCommentaryMarks && _commentaryVerses.contains(verseNum);
      final showHymn =
          interactive && _showHymnMarks && _hymnVerses.contains(verseNum);

      Color? bg;
      if (isSelected) {
        bg = primary.withValues(alpha: isDark ? 0.2 : 0.1);
      } else if (highlight != null) {
        final base = highlight.highlightColor.color;
        bg = base.withValues(alpha: isDark ? 0.35 : 0.65);
      } else if (isBookmarked) {
        bg = treasureGold.withValues(alpha: isDark ? 0.18 : 0.10);
      } else if (isTarget) {
        bg = primary.withValues(alpha: isDark ? 0.15 : 0.08);
      }

      Color? borderColor;
      if (isSelected) {
        borderColor = primary;
      } else if (isBookmarked) {
        borderColor = treasureGold;
      } else if (hasMemo) {
        borderColor = primary.withValues(alpha: 0.5);
      } else if (isTarget) {
        borderColor = primary.withValues(alpha: 0.4);
      }

      Color numColor = Colors.grey.shade500;
      if (isSelected || hasMemo || isTarget) {
        numColor = primary;
      } else if (isBookmarked) {
        numColor = treasureGold;
      }

      final card = AnimatedContainer(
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
                    text: verseDisplayText(vs[index]),
                    style: TextStyle(
                      fontSize: _fontSize,
                      fontFamily: _bodyFont,
                      height: 1.9,
                      // 빈 절 안내는 본문과 헷갈리지 않게 흐린 색으로
                      color: isMergedVerse(vs[index]) ? numColor : textColor,
                    ),
                  ),
                ]),
              ),
            ),
            if (!isSelected && (hasMemo || ribbonColors.isNotEmpty || showCommentary || showHymn))
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  for (final c in ribbonColors)
                    Icon(Icons.bookmark_rounded, size: 16, color: c),
                  if (hasMemo)
                    Icon(Icons.edit_note_rounded,
                        size: 16, color: primary.withValues(alpha: 0.6)),
                  if (showCommentary)
                    InkResponse(
                      radius: 18,
                      onTap: () => _openCommentary(verse: verseNum),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(Icons.menu_book_rounded,
                            size: 15,
                            color: treasureGold.withValues(alpha: 0.85)),
                      ),
                    ),
                  if (showHymn)
                    InkResponse(
                      radius: 18,
                      onTap: () => _openHymns(verse: verseNum),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(Icons.music_note_rounded,
                            size: 15,
                            color: treasureGold.withValues(alpha: 0.85)),
                      ),
                    ),
                ]),
              ),
          ],
        ),
      );

      if (!interactive) return card;
      return KeyedSubtree(
        key: _verseKeys.putIfAbsent(verseNum, () => GlobalKey()),
        child: GestureDetector(onTap: () => _selectVerse(verseNum), child: card),
      );
    });
  }
}

// ── 장을 못 불러왔을 때 ────────────────────────────────────────
// 본문 글꼴(명조)이 아닌 앱 글꼴로, 절 번호 없이 — 말씀처럼 보이지 않게.
class _ChapterLoadError extends StatelessWidget {
  final bool isDark;
  final VoidCallback onRetry;
  const _ChapterLoadError({super.key, required this.isDark, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? const Color(0xFF7A90A4) : const Color(0xFF6B6558);
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: EdgeInsets.only(
          left: 32, right: 32,
          top: MediaQuery.of(context).padding.top + kToolbarHeight, bottom: 130),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('이 장을 불러오지 못했어요',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: text)),
            const SizedBox(height: 8),
            Text('잠시 뒤에 다시 시도해 주세요.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: sub)),
            const SizedBox(height: 20),
            OutlinedButton(
              key: const ValueKey('chapter-retry'),
              onPressed: onRetry,
              style: OutlinedButton.styleFrom(
                foregroundColor: primary,
                side: BorderSide(color: primary.withValues(alpha: 0.6)),
              ),
              child: const Text('다시 시도'),
            ),
          ],
        ),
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
      padding: EdgeInsets.only(left: 20, right: 20, top: 16 + MediaQuery.of(context).padding.top + kToolbarHeight, bottom: 130),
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

// ── 절 액션바 (한 줄 심플 바) ────────────────────────────────
class _VerseActionBar extends StatelessWidget {
  final List<VerseRef> verseRefs;
  final bool           isDark;
  final bool           anyMemo;   // 선택한 절에 말씀메모(표시·글)가 있음
  final bool           hasCommentary; // 선택한 절에 주석이 있음
  final VoidCallback onClose;
  final VoidCallback onCopy;
  final VoidCallback onCard;
  final VoidCallback onMemo;      // 말씀메모 시트 열기
  final VoidCallback onCommentary;
  final VoidCallback onCrossRef;
  final VoidCallback onListen;    // 고른 절부터 듣기

  const _VerseActionBar({
    required this.verseRefs, required this.isDark,
    required this.anyMemo, required this.hasCommentary,
    required this.onClose,
    required this.onCopy, required this.onMemo, required this.onCard,
    required this.onCommentary,
    required this.onCrossRef,
    required this.onListen,
  });

  // 범위 라벨: 단일 "창세기 1:3", 이어진 절 "창세기 1:3-7 · 5절", 띄엄띄엄 "창세기 1:3 외 1절"
  String get _rangeLabel => verseRangeLabel(verseRefs);

  @override
  Widget build(BuildContext context) {
    // 팔레트:
    //   라이트 = 흰색 (본문도 흰 종이 — 위쪽 가는 금빛 선으로 경계)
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
          padding: const EdgeInsets.fromLTRB(16, 4, 6, 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              // 범위 라벨 (1절: "창 1:3" / 다중: "창 1:3-7 · 5절")
              Expanded(
                child: Text(
                  _rangeLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: labelColor,
                  ),
                ),
              ),
              IconButton(
                tooltip: '선택 해제',
                icon: Icon(Icons.close_rounded, size: 22, color: sub),
                onPressed: onClose,
              ),
            ]),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Row(children: [
                _BarIconBtn(
                  icon: TG.listen,
                  label: '듣기',
                  semanticLabel: '여기부터 듣기',
                  isDark: isDark,
                  onTap: onListen,
                ),
                _BarIconBtn(
                  icon: TG.memo,
                  on: anyMemo,
                  label: '말씀메모',
                  isDark: isDark,
                  onTap: onMemo,
                ),
                _BarIconBtn(
                  icon: TG.copy,
                  label: '복사',
                  isDark: isDark,
                  onTap: onCopy,
                ),
                _BarIconBtn(
                  icon: TG.card,
                  label: '카드',
                  isDark: isDark,
                  onTap: onCard,
                ),
                _BarIconBtn(
                  icon: TG.commentary,
                  on: hasCommentary,
                  label: '주석',
                  isDark: isDark,
                  onTap: onCommentary,
                ),
                // 참조는 한 절만 골랐을 때
                _BarIconBtn(
                  icon: TG.link,
                  label: '참조',
                  isDark: isDark,
                  disabled: !canCrossRef,
                  onTap: onCrossRef,
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ── 바 내부 단일 아이콘 버튼 ─────────────────────────────────
class _BarIconBtn extends StatelessWidget {
  final TG icon;
  final bool on;
  final String label;
  final bool isDark;
  final bool disabled;
  final VoidCallback onTap;

  const _BarIconBtn({
    required this.icon,
    required this.label,
    required this.isDark,
    required this.onTap,
    this.disabled = false,
    this.on = false,
    this.semanticLabel,
  });

  /// 화면 글자가 짧을 때 읽어 줄 온전한 이름
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final ink = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1B4F72);
    final fade = disabled ? 0.3 : 1.0;
    return Expanded(
      child: Semantics(
        button: true,
        label: semanticLabel,
        enabled: !disabled,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: disabled ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TIcon(icon, size: 25, on: on, color: ink.withValues(alpha: fade)),
              const SizedBox(height: 4),
              FittedBox(
                child: Text(label,
                    maxLines: 1,
                    style: TextStyle(
                        fontSize: 12.5,
                        color: (isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A))
                            .withValues(alpha: fade))),
              ),
            ]),
          ),
        ),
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


