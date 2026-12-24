// lib/pages/book_select_page.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../l10n/app_strings.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'bible_read_page.dart';
import 'search_page.dart';
import 'verse_memo_page.dart';
import 'bible_tracker_page.dart';
import 'kids_bible_page.dart';
import 'main_navigation_page.dart';
import '../services/reading_log_service.dart';
import 'my_page.dart';
import 'dictionary_page.dart';
import '../models/verse_ref.dart';
import '../utils/hangul.dart';
import 'sheets/commentary_sheet.dart';
import 'sheets/leather_index.dart';
import 'sheets/open_bible_home.dart';
import 'sheets/theme_toggle.dart';
import '../services/home_style.dart';
import '../services/reading_history.dart';
import '../services/ribbon_service.dart';
import 'sheets/treasure_icons.dart';

// ── 번역본 모델 ────────────────────────────────────────────────
class BibleVersion {
  final String key;
  final String name;
  final String nameEn;
  final String desc;
  final bool   available;
  final String lang;

  const BibleVersion({
    required this.key,
    required this.name,
    required this.nameEn,
    required this.desc,
    required this.available,
    required this.lang,
  });
}

// ── BookSelectPage ─────────────────────────────────────────────
class BookSelectPage extends StatefulWidget {
  const BookSelectPage({super.key});

  static const List<BibleVersion> versions = [
    BibleVersion(key:'korv',  name:'개역성경', nameEn:'KORV', desc:'개역한글 (1952)',            available:true,  lang:'ko'),
    BibleVersion(key:'kjv',   name:'KJV',      nameEn:'KJV',  desc:'King James Version (1769)', available:true,  lang:'en'),
    BibleVersion(key:'chiun', name:'和合本',   nameEn:'CUV',  desc:'중국어 번체 (1919)',         available:true,  lang:'zh'),
  ];

  static const List<Map<String, dynamic>> oldTestament = [
    {'key':'genesis',       'name':'창세기',       'abbr':'창',  'chapters':50},
    {'key':'exodus',        'name':'출애굽기',     'abbr':'출',  'chapters':40},
    {'key':'leviticus',     'name':'레위기',       'abbr':'레',  'chapters':27},
    {'key':'numbers',       'name':'민수기',       'abbr':'민',  'chapters':36},
    {'key':'deuteronomy',   'name':'신명기',       'abbr':'신',  'chapters':34},
    {'key':'joshua',        'name':'여호수아',     'abbr':'수',  'chapters':24},
    {'key':'judges',        'name':'사사기',       'abbr':'삿',  'chapters':21},
    {'key':'ruth',          'name':'룻기',         'abbr':'룻',  'chapters':4},
    {'key':'1samuel',       'name':'사무엘상',     'abbr':'삼상','chapters':31},
    {'key':'2samuel',       'name':'사무엘하',     'abbr':'삼하','chapters':24},
    {'key':'1kings',        'name':'열왕기상',     'abbr':'왕상','chapters':22},
    {'key':'2kings',        'name':'열왕기하',     'abbr':'왕하','chapters':25},
    {'key':'1chronicles',   'name':'역대상',       'abbr':'대상','chapters':29},
    {'key':'2chronicles',   'name':'역대하',       'abbr':'대하','chapters':36},
    {'key':'ezra',          'name':'에스라',       'abbr':'스',  'chapters':10},
    {'key':'nehemiah',      'name':'느헤미야',     'abbr':'느',  'chapters':13},
    {'key':'esther',        'name':'에스더',       'abbr':'에',  'chapters':10},
    {'key':'job',           'name':'욥기',         'abbr':'욥',  'chapters':42},
    {'key':'psalms',        'name':'시편',         'abbr':'시',  'chapters':150},
    {'key':'proverbs',      'name':'잠언',         'abbr':'잠',  'chapters':31},
    {'key':'ecclesiastes',  'name':'전도서',       'abbr':'전',  'chapters':12},
    {'key':'songofsolomon', 'name':'아가',         'abbr':'아',  'chapters':8},
    {'key':'isaiah',        'name':'이사야',       'abbr':'사',  'chapters':66},
    {'key':'jeremiah',      'name':'예레미야',     'abbr':'렘',  'chapters':52},
    {'key':'lamentations',  'name':'예레미야애가', 'abbr':'애',  'chapters':5},
    {'key':'ezekiel',       'name':'에스겔',       'abbr':'겔',  'chapters':48},
    {'key':'daniel',        'name':'다니엘',       'abbr':'단',  'chapters':12},
    {'key':'hosea',         'name':'호세아',       'abbr':'호',  'chapters':14},
    {'key':'joel',          'name':'요엘',         'abbr':'욜',  'chapters':3},
    {'key':'amos',          'name':'아모스',       'abbr':'암',  'chapters':9},
    {'key':'obadiah',       'name':'오바댜',       'abbr':'옵',  'chapters':1},
    {'key':'jonah',         'name':'요나',         'abbr':'욘',  'chapters':4},
    {'key':'micah',         'name':'미가',         'abbr':'미',  'chapters':7},
    {'key':'nahum',         'name':'나훔',         'abbr':'나',  'chapters':3},
    {'key':'habakkuk',      'name':'하박국',       'abbr':'합',  'chapters':3},
    {'key':'zephaniah',     'name':'스바냐',       'abbr':'습',  'chapters':3},
    {'key':'haggai',        'name':'학개',         'abbr':'학',  'chapters':2},
    {'key':'zechariah',     'name':'스가랴',       'abbr':'슥',  'chapters':14},
    {'key':'malachi',       'name':'말라기',       'abbr':'말',  'chapters':4},
  ];

  static const List<Map<String, dynamic>> newTestament = [
    {'key':'matthew',        'name':'마태복음',      'abbr':'마',  'chapters':28},
    {'key':'mark',           'name':'마가복음',      'abbr':'막',  'chapters':16},
    {'key':'luke',           'name':'누가복음',      'abbr':'눅',  'chapters':24},
    {'key':'john',           'name':'요한복음',      'abbr':'요',  'chapters':21},
    {'key':'acts',           'name':'사도행전',      'abbr':'행',  'chapters':28},
    {'key':'romans',         'name':'로마서',        'abbr':'롬',  'chapters':16},
    {'key':'1corinthians',   'name':'고린도전서',    'abbr':'고전','chapters':16},
    {'key':'2corinthians',   'name':'고린도후서',    'abbr':'고후','chapters':13},
    {'key':'galatians',      'name':'갈라디아서',    'abbr':'갈',  'chapters':6},
    {'key':'ephesians',      'name':'에베소서',      'abbr':'엡',  'chapters':6},
    {'key':'philippians',    'name':'빌립보서',      'abbr':'빌',  'chapters':4},
    {'key':'colossians',     'name':'골로새서',      'abbr':'골',  'chapters':4},
    {'key':'1thessalonians', 'name':'데살로니가전서','abbr':'살전','chapters':5},
    {'key':'2thessalonians', 'name':'데살로니가후서','abbr':'살후','chapters':3},
    {'key':'1timothy',       'name':'디모데전서',    'abbr':'딤전','chapters':6},
    {'key':'2timothy',       'name':'디모데후서',    'abbr':'딤후','chapters':4},
    {'key':'titus',          'name':'디도서',        'abbr':'딛',  'chapters':3},
    {'key':'philemon',       'name':'빌레몬서',      'abbr':'몬',  'chapters':1},
    {'key':'hebrews',        'name':'히브리서',      'abbr':'히',  'chapters':13},
    {'key':'james',          'name':'야고보서',      'abbr':'약',  'chapters':5},
    {'key':'1peter',         'name':'베드로전서',    'abbr':'벧전','chapters':5},
    {'key':'2peter',         'name':'베드로후서',    'abbr':'벧후','chapters':3},
    {'key':'1john',          'name':'요한일서',      'abbr':'요일','chapters':5},
    {'key':'2john',          'name':'요한이서',      'abbr':'요이','chapters':1},
    {'key':'3john',          'name':'요한삼서',      'abbr':'요삼','chapters':1},
    {'key':'jude',           'name':'유다서',        'abbr':'유',  'chapters':1},
    {'key':'revelation',     'name':'요한계시록',    'abbr':'계',  'chapters':22},
  ];

  static const List<Map<String, dynamic>> allBooks = [
    ...oldTestament,
    ...newTestament,
  ];

  static int getChapterCount(String bookKey) {
    final book = allBooks.firstWhere(
      (b) => b['key'] == bookKey,
      orElse: () => {'chapters': 1},
    );
    return book['chapters'] as int;
  }

  @override
  State<BookSelectPage> createState() => _BookSelectPageState();
}

// ── State ──────────────────────────────────────────────────────
class _BookSelectPageState extends State<BookSelectPage> {
  String _version     = kDefaultVersion;
  String _bookKey     = 'genesis';
  String _bookName    = '창세기';
  int    _chapter     = 1;
  int    _verse       = 1;   // 읽던 절 (책갈피 끈)
  static const _maxShortcuts = 8; // 두 줄 × 4
  static const _defaultShortcuts = [
    'search', 'memo', 'dictionary', 'tracker',
    'listen', 'kids', 'lab', 'mypage',
  ];
  List<String> _shortcuts = List.of(_defaultShortcuts);
  List<String> _pageVerses = const [];       // 홈에 펼쳐 보일 장
  List<ReadingSpot?> _ribbons = const [];

  @override
  void initState() {
    super.initState();
    HomeStyle.load();
    _loadPrefs();
  }

  // 홈은 탭 뒤에 살아 있다(IndexedStack). 다른 탭에서 본문을 읽거나 번역본을 바꾸고
  // 돌아오면 읽던 자리·번역본을 다시 읽는다 — 안 그러면 예전 자리로 열고 번역본을 되돌려 쓴다
  bool _shown = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = Visibility.of(context);
    if (shown && !_shown) _loadPrefs();
    _shown = shown;
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final savedVersion = prefs.getString('last_version') ?? kDefaultVersion;
    final version  = savedVersion;
    final bookKey  = prefs.getString('last_book_key')  ?? 'genesis';
    final bookName = prefs.getString('last_book_name') ?? '창세기';
    final chapter  = prefs.getInt('last_chapter')      ?? 1;
    final verse    = prefs.getInt('last_read_verse')   ?? 1;
    // 예전에 저장한 단축(북마크·형광펜·다크모드 등)은 빼고, 빈 자리는 기본값으로 채운다.
    final saved = (prefs.getStringList('main_shortcuts') ?? _defaultShortcuts)
        .where(_QuickActions.allShortcuts.containsKey)
        .toSet()
        .toList();
    // 예전(4개 한 줄)에 저장한 사람도 새 기본값으로 두 줄을 채운다
    final shortcuts = prefs.getStringList('main_shortcuts') == null ||
            prefs.getInt('main_shortcuts_v') != 2
        ? [
            ...saved,
            ..._defaultShortcuts.where((k) => !saved.contains(k)),
          ].take(_maxShortcuts).toList()
        : saved.take(_maxShortcuts).toList();

    if (mounted) {
      setState(() {
        _version      = version;
        _bookKey      = bookKey;
        _bookName     = bookName;
        _chapter      = chapter;
        _verse        = verse;
        _shortcuts    = shortcuts;
      });
    }
    await _loadOpenPage();
  }

  /// 홈 '펼친 성경'에 보일 본문과 가름끈.
  Future<void> _loadOpenPage() async {
    final (version, book, chapter) = (_version, _bookKey, _chapter);
    var verses = const <String>[];
    try {
      verses = (json.decode(await rootBundle
              .loadString('assets/bible/$version/$book/$chapter.json')) as List)
          .cast<String>();
    } catch (_) {
      // 본문을 못 읽어도 장 제목과 단추는 보인다
    }
    final ribbons = await RibbonService.load();
    // 읽는 사이 자리가 바뀌었으면 나중 것이 맞다
    if (!mounted || (version, book, chapter) != (_version, _bookKey, _chapter)) return;
    setState(() {
      // 이 장에 없는 절이 저장돼 있으면 장 처음부터 ('99절부터 이어서 읽기'가 되지 않게)
      if (verses.isNotEmpty && (_verse < 1 || _verse > verses.length)) _verse = 1;
      _pageVerses = verses;
      _ribbons = ribbons;
    });
  }

  Future<void> _saveShortcuts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('main_shortcuts', _shortcuts);
    await prefs.setInt('main_shortcuts_v', 2);
  }

  // ── 읽기 화면 이동 ─────────────────────────────────────────
  void _openReading({
    required String bookKey,
    required String bookName,
    required int    chapter,
    int?            verse,
    int?            resumeVerse,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BibleReadPage(
          version:        _version,
          bookKey:        bookKey,
          bookName:       bookName,
          chapter:        chapter,
          totalChapters:  BookSelectPage.getChapterCount(bookKey),
          highlightVerse: verse,
          resumeVerse:    resumeVerse,
        ),
      ),
    ).then((_) => _loadPrefs());
  }

  // ── 단축 버튼 실행 ─────────────────────────────────────────
  void _runShortcut(String key) {
    switch (key) {
      case 'search':
        openSearch(context).then((_) => _loadPrefs()); // 찾아서 읽고 온 자리
        break;
      case 'memo':
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const VerseMemoPage()))
            .then((_) => _loadPrefs());
        break;
      case 'dictionary':
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => DictionaryPage()))
            .then((_) => _loadPrefs());
        break;
      case 'tracker':
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const BibleTrackerPage()))
            .then((_) => _loadPrefs());
        break;
      case 'listen':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => BibleReadPage(
              version:       _version,
              bookKey:       _bookKey,
              bookName:      _bookName,
              chapter:       _chapter,
              totalChapters: BookSelectPage.getChapterCount(_bookKey),
              resumeVerse:   _verse,
              autoListen:    true,
            ),
          ),
        ).then((_) => _loadPrefs());
        break;
      case 'lab':
        MainNavigationPage.of(context)?.goToTab(1);
        break;
      case 'kids':
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const KidsBiblePage()))
            .then((_) => _loadPrefs());
        break;
      case 'mypage':
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => MyPage()))
            .then((_) => _loadPrefs()); // 설정에서 바꾼 번역본
        break;
    }
  }

  // ── 책 선택 Bottom Sheet ───────────────────────────────────
  void _showBookPicker({bool? startNew, int? startGroup}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BiblePickerSheet(
        version: _version,
        recentKey: _bookKey,
        recentChapter: _chapter,
        startNew: startNew,
        startGroup: startGroup,
        onSelect: (bookKey, bookName, chapter, {int? verse}) {
          Navigator.pop(context);
          _openReading(
            bookKey:  bookKey,
            bookName: bookName,
            chapter:  chapter,
            verse:    verse,
          );
        },
      ),
    );
  }

  // ── 번역본 선택 ────────────────────────────────────────────
  void _showVersionPicker() {
    final isDark  = Theme.of(context).brightness == Brightness.dark;
    final bg      = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final text    = isDark ? Colors.white : Colors.black;
    final sub     = const Color(0xFF8E8E93);
    final div     = isDark ? const Color(0xFF38383A) : const Color(0xFFE5E5EA);
    final primary = Theme.of(context).colorScheme.primary;

    final groups = <String, List<BibleVersion>>{
      '한국어':  BookSelectPage.versions.where((v) => v.lang == 'ko').toList(),
      'English': BookSelectPage.versions.where((v) => v.lang == 'en').toList(),
      '中文':    BookSelectPage.versions.where((v) => v.lang == 'zh').toList(),
    };

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                Container(width: 36, height: 4,
                    decoration: BoxDecoration(
                        color: sub.withOpacity(0.4),
                        borderRadius: BorderRadius.circular(2))),
                const SizedBox(height: 16),
                Text('번역본 선택',
                    style: TextStyle(fontSize: 16,
                        fontWeight: FontWeight.w600, color: text)),
                const SizedBox(height: 12),
                Divider(height: 1, color: div),
                ...groups.entries.expand((entry) => [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(entry.key,
                          style: TextStyle(fontSize: 12,
                              fontWeight: FontWeight.w600, color: sub)),
                    ),
                  ),
                  ...entry.value.map((v) {
                    final sel = v.key == _version;
                    return GestureDetector(
                      onTap: v.available ? () async {
                        Navigator.pop(ctx);
                        setState(() => _version = v.key);
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setString('last_version', v.key);
                        _loadPrefs();
                      } : null,
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 12),
                        child: Row(
                          children: [
                            Container(
                              width: 20, height: 20,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: sel
                                        ? primary
                                        : sub.withOpacity(0.4),
                                    width: 2),
                                color: sel ? primary : Colors.transparent,
                              ),
                              child: sel
                                  ? const Icon(Icons.check_rounded,
                                      size: 12, color: Colors.white)
                                  : null,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(v.name,
                                      style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: sel
                                              ? FontWeight.w600
                                              : FontWeight.normal,
                                          color: v.available
                                              ? (sel ? primary : text)
                                              : sub)),
                                  Text(v.desc,
                                      style: TextStyle(
                                          fontSize: 12, color: sub)),
                                ],
                              ),
                            ),
                            if (!v.available)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: sub.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text('준비 중',
                                    style: TextStyle(
                                        fontSize: 11, color: sub)),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
                ]),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── 단축 버튼 커스텀 시트 ──────────────────────────────────
  void _showShortcutCustomizer() {
    final isDark  = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final bg      = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final text    = isDark ? Colors.white : Colors.black;
    final sub     = const Color(0xFF8E8E93);
    final div     = isDark ? const Color(0xFF38383A) : const Color(0xFFE5E5EA);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      // 위쪽을 조금 남겨 바깥을 눌러 닫을 수 있게
      constraints: BoxConstraints(
          maxWidth: 640, maxHeight: MediaQuery.sizeOf(context).height * 0.85),
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 8),
                  Container(
                    width: 36, height: 4,
                    decoration: BoxDecoration(
                        color: sub.withOpacity(0.4),
                        borderRadius: BorderRadius.circular(2)),
                  ),
                  const SizedBox(height: 16),
                  Text('홈 화면 모양',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: text)),
                  const SizedBox(height: 10),
                  const SizedBox(width: 280, child: HomeStylePicker()),
                  const SizedBox(height: 20),
                  Text('바로가기 설정',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: text)),
                  const SizedBox(height: 6),
                  Text('원하는 기능을 8개까지 고르세요 (두 줄)',
                      style: TextStyle(fontSize: 13, color: sub)),
                  const SizedBox(height: 16),
                  // 현재 선택 미리보기
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 18,
                      runSpacing: 10,
                      children: _shortcuts.map((key) {
                        final info = _QuickActions.allShortcuts[key]
                            ?? _QuickActions.allShortcuts['search']!;
                        return Column(
                          children: [
                            Container(
                              width: 48, height: 48,
                              decoration: BoxDecoration(
                                color: primary.withOpacity(0.12),
                                shape: BoxShape.circle,
                              ),
                              child: TIcon(info['icon'] as TG,
                                  color: primary, size: 22),
                            ),
                            const SizedBox(height: 4),
                            Text(info['label'] as String,
                                style:
                                    TextStyle(fontSize: 11, color: sub)),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Divider(height: 1, color: div),
                  // 전체 옵션
                  ..._QuickActions.allShortcuts.entries
                      .where((e) => e.key != 'tracker' || TrackerSettings.enabled.value)
                      .map((entry) {
                    final isSel = _shortcuts.contains(entry.key);
                    final info  = entry.value;
                    final avail = info['available'] as bool;
                    return GestureDetector(
                      onTap: avail
                          ? () {
                              if (isSel) {
                                if (_shortcuts.length > 1) {
                                  setState(() =>
                                      _shortcuts.remove(entry.key));
                                  setModal(() {});
                                }
                              } else if (_shortcuts.length < _maxShortcuts) {
                                setState(() => _shortcuts.add(entry.key));
                                setModal(() {});
                              } else {
                                setState(() {
                                  _shortcuts.removeLast();
                                  _shortcuts.add(entry.key);
                                });
                                setModal(() {});
                              }
                              _saveShortcuts();
                            }
                          : null,
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 12),
                        child: Row(
                          children: [
                            Container(
                              width: 36, height: 36,
                              decoration: BoxDecoration(
                                color: isSel
                                    ? primary.withOpacity(0.15)
                                    : (isDark
                                        ? const Color(0xFF3A3A3C)
                                        : Colors.grey.shade100),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: TIcon(info['icon'] as TG,
                                  size: 20,
                                  color: isSel
                                      ? primary
                                      : (avail
                                          ? sub
                                          : sub.withOpacity(0.3))),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(info['label'] as String,
                                  style: TextStyle(
                                      fontSize: 15,
                                      color: avail
                                          ? text
                                          : sub.withOpacity(0.5))),
                            ),
                            if (isSel)
                              Icon(Icons.check_circle_rounded,
                                  color: primary, size: 22)
                            else if (avail)
                              Icon(Icons.add_circle_outline_rounded,
                                  color: sub, size: 22)
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: sub.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text('준비 중',
                                    style: TextStyle(
                                        fontSize: 11, color: sub)),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── 날짜 ───────────────────────────────────────────────────
  String _getDateLabel() {
    final now = DateTime.now();
    const days = ['월요일','화요일','수요일','목요일','금요일','토요일','일요일'];
    return '${days[now.weekday - 1]}, ${now.month}월 ${now.day}일';
  }

  String get _versionName => BookSelectPage.versions
      .firstWhere((v) => v.key == _version,
          orElse: () => BookSelectPage.versions.first)
      .name;

  // ── Build ───────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isDark  = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final bg      = isDark ? const Color(0xFF0D1B2A) : const Color(0xFFF7F9FC);
    final cardBg  = isDark ? const Color(0xFF16213E) : Colors.white;
    final sub     = isDark ? Colors.grey.shade500 : Colors.grey.shade400;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            Icon(Icons.anchor_rounded,
                size: 22,
                color: primary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'Treasure',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: GoogleFonts.dancingScript(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: primary,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
        actions: [
          ThemeToggleButton(color: isDark ? const Color(0xFFE8E3D8) : primary),
          IconButton(
            tooltip: '검색',
            icon: TIcon(TG.find, color: isDark ? const Color(0xFFE8E3D8) : primary, size: 25),
            onPressed: () => openSearch(context).then((_) => _loadPrefs()),
          ),
          // 연구모드 토글
          // 마이페이지
          GestureDetector(
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => MyPage()))
                .then((_) => _loadPrefs()),
            child: Container(
              width: 32, height: 32,
              margin: const EdgeInsets.only(right: 16),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: primary.withOpacity(0.15),
              ),
              child: TIcon(TG.person, size: 20, color: primary),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ValueListenableBuilder<HomeStyle>(
          valueListenable: HomeStyle.current,
          builder: (context, style, _) => LayoutBuilder(
          builder: (context, constraints) {
            if (style == HomeStyle.open) {
              return _openBibleHome(constraints, isDark, primary);
            }
            final isTablet = constraints.maxWidth >= 600;
            final maxW = isTablet ? 520.0 : double.infinity;
            final hPad = isTablet ? 32.0 : 24.0;

            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxW),
                child: SingleChildScrollView(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: hPad),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(height: isTablet ? 24 : 12),

                        // 날짜
                        Text(_getDateLabel(),
                            style: TextStyle(fontSize: 13, color: sub)),
                        const SizedBox(height: 16),

                        // ── 메인 카드: 성경 전체 보기 ──────────
                        _BibleSelectCard(
                          isDark:       isDark,
                          cardBg:       cardBg,
                          primary:      primary,
                          sub:          sub,
                          versionName:  _versionName,
                          onTap:        _showBookPicker,
                          onVersionTap: _showVersionPicker,
                        ),
                        const SizedBox(height: 12),

                        // ── 이어읽기 (작은 행) ─────────────────
                        _ResumeRow(
                          bookName:     _bookName,
                          chapter:      _chapter,
                          verse:        _verse,
                          cardBg:       cardBg,
                          primary:      primary,
                          sub:          sub,
                            onTap: () => _openReading(
                            bookKey:  _bookKey,
                            bookName: _bookName,
                            chapter:  _chapter,
                            resumeVerse: _verse,
                          ),
                        ),
                        const SizedBox(height: 28),

                        // ── 단축 버튼 ──────────────────────────
                        _QuickActions(
                          isDark:      isDark,
                          primary:     primary,
                          sub:         sub,
                          shortcuts:   _shortcuts,
                          onTap:       _runShortcut,
                          onCustomize: _showShortcutCustomizer,
                        ),
                        SizedBox(height: isTablet ? 40 : 24),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
          ),
        ),
      ),
    );
  }

  /// 펼친 성경: 읽던 쪽이 화면을 거의 채우고, 아래에 바로가기.
  Widget _openBibleHome(BoxConstraints box, bool isDark, Color primary) {
    final rows = (_shortcuts.length / 4).ceil();
    final pageH = (box.maxHeight - rows * 60 - 44).clamp(400.0, 680.0);
    void openSpot(ReadingSpot spot) => _openReading(
          bookKey: spot.bookKey,
          bookName: BookSelectPage.allBooks
              .firstWhere((b) => b['key'] == spot.bookKey)['name'] as String,
          chapter: spot.chapter,
          resumeVerse: spot.verse,
        );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(14, 0, 6, 8),
          child: Column(children: [
            OpenBiblePage(
              isDark: isDark,
              height: pageH,
              versionName: _versionName,
              dateLabel: _getDateLabel(),
              bookName: BibleBookNames.get(_bookKey, AppLocale.current),
              chapter: _chapter,
              verse: _verse,
              verses: _pageVerses,
              ribbons: _ribbons,
              onResume: () => _openReading(
                bookKey: _bookKey,
                bookName: _bookName,
                chapter: _chapter,
                resumeVerse: _verse,
              ),
              onVersion: _showVersionPicker,
              onPicker: _showBookPicker,
              onRibbon: openSpot,
              onIndex: (isNew, group) =>
                  _showBookPicker(startNew: isNew, startGroup: group),
            ),
            const SizedBox(height: 10),
            _QuickActions(
              plain: true,
              isDark: isDark,
              primary: primary,
              sub: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
              shortcuts: _shortcuts,
              onTap: _runShortcut,
              onCustomize: _showShortcutCustomizer,
            ),
          ]),
        ),
      ),
    );
  }
}

// ── 성경 전체 보기 메인 카드 ──────────────────────────────────
class _BibleSelectCard extends StatelessWidget {
  final bool isDark;
  final Color cardBg, primary, sub;
  final String versionName;
  final VoidCallback onTap, onVersionTap;

  const _BibleSelectCard({
    required this.isDark,
    required this.cardBg,
    required this.primary,
    required this.sub,
    required this.versionName,
    required this.onTap,
    required this.onVersionTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.07),
              blurRadius: 24,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 번역본 배지
                  GestureDetector(
                    onTap: onVersionTap,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(versionName,
                              style: TextStyle(
                                  fontSize: 12,
                                  color: primary,
                                  fontWeight: FontWeight.w600)),
                          const SizedBox(width: 2),
                          Icon(Icons.expand_more_rounded,
                              size: 14, color: primary),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(AppLocale.s.bible,
                      style: TextStyle(
                          fontSize: 13,
                          color: sub,
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 6),
                  Text(AppLocale.s.browseBible,
                      style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: isDark
                              ? const Color(0xFFE8E3D8)
                              : const Color(0xFF1A1A1A),
                          height: 1.2)),
                  const SizedBox(height: 8),
                  Text('${AppLocale.s.oldTestament} 39${AppLocale.s.navBible.length > 0 ? "권" : ""} · ${AppLocale.s.newTestament} 27${AppLocale.s.navBible.length > 0 ? "권" : ""}',
                      style: TextStyle(fontSize: 13, color: sub)),
                ],
              ),
            ),
            Container(
              width: 52, height: 52,
              decoration: BoxDecoration(
                color: primary.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.auto_stories_rounded,
                  color: primary, size: 26),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 이어읽기 작은 행 ──────────────────────────────────────────
class _ResumeRow extends StatelessWidget {
  final String bookName;
  final int    chapter;
  final int    verse;
  final Color  cardBg, primary, sub;
  final VoidCallback onTap;

  const _ResumeRow({
    required this.bookName,
    required this.chapter,
    required this.verse,
    required this.cardBg,
    required this.primary,
    required this.sub,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(Icons.play_circle_rounded, color: primary, size: 28),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(AppLocale.s.continueReading,
                          style: TextStyle(
                              fontSize: 12,
                              color: sub,
                              fontWeight: FontWeight.w500)),

                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(verse > 1 ? '$bookName $chapter장 $verse절' : '$bookName $chapter장',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: primary)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: sub, size: 20),
          ],
        ),
      ),
    );
  }
}


// ── 커스텀 단축 버튼 ──────────────────────────────────────────
class _QuickActions extends StatelessWidget {
  final bool         plain; // 동그라미 없이 아이콘만 (펼친 성경 홈)
  final bool         isDark;
  final Color        primary, sub;
  final List<String> shortcuts;
  final ValueChanged<String> onTap;
  final VoidCallback onCustomize;

  const _QuickActions({
    this.plain = false,
    required this.isDark,
    required this.primary,
    required this.sub,
    required this.shortcuts,
    required this.onTap,
    required this.onCustomize,
  });

  static const Map<String, Map<String, dynamic>> allShortcuts = {
    'search':     {'label': '검색',   'icon': TG.find,             'available': true},
    'memo':       {'label': '말씀메모', 'icon': TG.memo,        'available': true},
    'dictionary': {'label': '원어사전', 'icon': TG.alpha, 'available': true},
    'tracker':    {'label': '트래커', 'icon': TG.compass,      'available': true},
    'listen':     {'label': '듣기',   'icon': TG.listen,         'available': true},
    'kids':       {'label': '어린이',  'icon': TG.kids,        'available': true},
    'lab':        {'label': '성경사전', 'icon': TG.books,   'available': true},
    'mypage':     {'label': '마이',   'icon': TG.person,             'available': true},
  };

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? const Color(0xFF16213E) : Colors.white;
    return ValueListenableBuilder<bool>(
      valueListenable: TrackerSettings.enabled,
      builder: (_, trackerOn, _) {
        // 트래커를 끄면 그 자리는 빼고, 4칸씩 두 줄로 놓는다
        final keys = shortcuts.where((k) => k != 'tracker' || trackerOn).toList();
        final rows = <List<String>>[
          for (var i = 0; i < keys.length; i += 4)
            keys.sublist(i, (i + 4).clamp(0, keys.length)),
        ];
        return Column(
      children: [
        for (final row in rows) ...[
          Row(
            children: [
              for (final key in row)
                Expanded(
                  child: Center(
                    child: _QBtn(
                      plain:       plain,
                      icon:        (allShortcuts[key] ?? allShortcuts['search']!)['icon'] as TG,
                      label:       (allShortcuts[key] ?? allShortcuts['search']!)['label'] as String,
                      isDark:      isDark,
                      primary:     primary,
                      cardBg:      cardBg,
                      onTap:       () => onTap(key),
                      onLongPress: onCustomize,
                    ),
                  ),
                ),
              for (var i = row.length; i < 4; i++) const Expanded(child: SizedBox()),
            ],
          ),
          SizedBox(height: plain ? 8 : 16),
        ],
        GestureDetector(
          onTap: onCustomize,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.edit_rounded, size: 11,
                  color: sub.withOpacity(plain ? 0.9 : 0.5)),
              const SizedBox(width: 4),
              Text(plain ? '홈 화면 편집' : '길게 눌러 편집',
                  style: TextStyle(
                      fontSize: 11, color: sub.withOpacity(plain ? 0.9 : 0.5))),
            ],
          ),
        ),
      ],
    );
      },
    );
  }
}

class _QBtn extends StatelessWidget {
  final bool     plain;
  final TG       icon;
  final String   label;
  final bool     isDark;
  final Color    primary, cardBg;
  final VoidCallback onTap, onLongPress;

  const _QBtn({
    this.plain = false,
    required this.icon,
    required this.label,
    required this.isDark,
    required this.primary,
    required this.cardBg,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap:       onTap,
      onLongPress: onLongPress,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (plain)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: TIcon(icon, color: isDark ? const Color(0xFFE8E3D8) : primary, size: 27),
            )
          else
            Container(
              width: 52, height: 52,
              decoration: BoxDecoration(
                color: cardBg,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(isDark ? 0.2 : 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: TIcon(icon, color: isDark ? const Color(0xFFE8E3D8) : primary, size: 27),
            ),
          SizedBox(height: plain ? 3 : 6),
          Text(label,
              style: TextStyle(
                  fontSize: 11,
                  color: isDark
                      ? Colors.grey.shade400
                      : Colors.grey.shade600,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

// ── 성경 전체 보기 (권 › 장 › 절) ─────────────────────────────
// 홈 '전체 보기' 카드와 본문 하단 '성경 전체'가 함께 쓰는 고르기 시트.
class BiblePickerSheet extends StatefulWidget {
  final String version;
  /// 최근(지금) 읽는 권·장 — 처음 보일 구약/신약과 장 격자 '읽던 곳' 표시.
  final String recentKey;
  final int? recentChapter;
  /// true면 처음부터 절까지 고른다 (본문 화면에서 열 때).
  final bool startWithVerses;
  /// 옆면 색인에서 열 때: 신약/구약과 갈래 번호.
  final bool? startNew;
  final int? startGroup;
  final void Function(String, String, int, {int? verse}) onSelect;

  const BiblePickerSheet({
    super.key,
    required this.version,
    required this.recentKey,
    this.recentChapter,
    this.startWithVerses = false,
    this.startNew,
    this.startGroup,
    required this.onSelect,
  });

  @override
  State<BiblePickerSheet> createState() => _BiblePickerSheetState();
}

class _BiblePickerSheetState extends State<BiblePickerSheet>
    // TabController 재생성을 위해 여러 ticker 허용 mixin 사용
    // (이전 controller는 addPostFrameCallback에서 dispose → ticker 누수 방지)
    with TickerProviderStateMixin {
  late TabController      _tab;
  Map<String, dynamic>?   _selectedBook;
  int?                    _selectedChapter;
  int                     _verseCount   = 0;
  late bool               _showVerseTab = widget.startWithVerses;

  @override
  void initState() {
    super.initState();
    _initTab();
  }

  void _initTab({int idx = 0}) {
    final len = _showVerseTab ? 3 : 2;
    _tab = TabController(
        length: len, vsync: this,
        initialIndex: idx.clamp(0, len - 1));
    _tab.addListener(() {
      if (!_tab.indexIsChanging) return;
      final i = _tab.index;
      if (i == 1 && _selectedBook == null)      _tab.animateTo(0);
      if (_showVerseTab && i == 2 && _selectedChapter == null) {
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
      _initTab(idx: cur.clamp(0, _showVerseTab ? 2 : 1));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void dispose() { _tab.dispose(); super.dispose(); }

  void _selectBook(Map<String, dynamic> book) {
    setState(() {
      _selectedBook    = book;
      _selectedChapter = null;
      _verseCount      = 0;
    });
    _tab.animateTo(1);
  }

  Future<void> _selectChapter(int chapter) async {
    setState(() => _selectedChapter = chapter);
    if (!_showVerseTab) {
      widget.onSelect(_selectedBook!['key'], _selectedBook!['name'], chapter);
      return;
    }
    try {
      final path = 'assets/bible/${widget.version}/${_selectedBook!['key']}/$chapter.json';
      final raw  = await rootBundle.loadString(path);
      final list = json.decode(raw) as List;
      if (!mounted) return;
      setState(() => _verseCount = list.length);
      _tab.animateTo(2);
    } catch (_) {
      widget.onSelect(
          _selectedBook!['key'], _selectedBook!['name'], chapter);
    }
  }

  void _selectVerse(int verse) => widget.onSelect(
      _selectedBook!['key'], _selectedBook!['name'],
      _selectedChapter!, verse: verse);

  @override
  Widget build(BuildContext context) {
    final isDark  = Theme.of(context).brightness == Brightness.dark;
    final bg      = isDark ? const Color(0xFF0D1B2A) : const Color(0xFFF7F9FC);
    final primary = Theme.of(context).colorScheme.primary;
    final text    = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    const sub     = Color(0xFF8E8E93);
    final book    = _selectedBook;
    final bookName = book == null
        ? null
        : BibleBookNames.get(book['key'] as String, AppLocale.current);

    // 탭 이름이 고른 것으로 바뀐다: 권 › 창세기 › 28장
    // 색은 TabBar가 정한다 (보고 있는 탭 = primary)
    Widget tabLabel(String label, bool chosen) => Text(label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
            fontSize: 15,
            fontWeight: chosen ? FontWeight.w700 : FontWeight.w500));

    return DraggableScrollableSheet(
      expand: false, // 시트 바깥(위쪽 어두운 곳)을 누르면 닫히게
      initialChildSize: 0.88,
      maxChildSize:     0.95,
      minChildSize:     0.5,
      builder: (_, ctrl) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                  color: sub.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2)),
            ),
            // 제목 + 절까지 고르기
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 2),
              child: Row(children: [
                Text('성경 전체',
                    style: TextStyle(
                        fontSize: 19, fontWeight: FontWeight.w800, color: text)),
                const Spacer(),
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: _toggleVerseTab,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: _showVerseTab
                          ? primary.withValues(alpha: 0.12)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: _showVerseTab
                              ? primary.withValues(alpha: 0.5)
                              : sub.withValues(alpha: 0.4)),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(
                          _showVerseTab
                              ? Icons.check_rounded
                              : Icons.format_list_numbered_rounded,
                          size: 15,
                          color: _showVerseTab ? primary : sub),
                      const SizedBox(width: 4),
                      Text('절까지 고르기',
                          style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: _showVerseTab ? primary : sub)),
                    ]),
                  ),
                ),
              ]),
            ),
            TabBar(
              controller: _tab,
              indicatorColor: primary,
              labelColor: primary,
              unselectedLabelColor: sub,
              dividerColor: sub.withValues(alpha: 0.2),
              tabs: [
                Tab(child: tabLabel('권', false)),
                Tab(child: tabLabel(bookName ?? '장', book != null)),
                if (_showVerseTab)
                  Tab(child: tabLabel(
                      _selectedChapter != null ? '$_selectedChapter장' : '절',
                      _selectedChapter != null)),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tab,
                physics: const ClampingScrollPhysics(),
                children: [
                  _BookTabWidget(
                      isDark: isDark,
                      selectedKey: _selectedBook?['key'],
                      recentKey: widget.recentKey,
                      startNew: widget.startNew,
                      startGroup: widget.startGroup,
                      onSelect: _selectBook),
                  book != null
                      ? _ChapterTabWidget(
                          isDark: isDark,
                          book: book,
                          bookName: bookName!,
                          selectedChapter: _selectedChapter,
                          recentChapter: book['key'] == widget.recentKey
                              ? widget.recentChapter
                              : null,
                          onSelect: _selectChapter)
                      : _EmptyHintWidget(
                          icon: Icons.auto_stories_rounded,
                          message: '권 탭에서 책을 선택해주세요',
                          isDark: isDark),
                  if (_showVerseTab)
                    _selectedChapter != null && _verseCount > 0
                        ? _VerseTabWidget(
                            isDark: isDark,
                            title: '$bookName $_selectedChapter장',
                            verseCount: _verseCount,
                            onSelect: _selectVerse)
                        : _EmptyHintWidget(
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

// ── 책 목록 ──────────────────────────────────────────────────
class _BookTabWidget extends StatefulWidget {
  final bool isDark;
  final String? selectedKey;
  final String? recentKey;
  final bool? startNew;
  final int? startGroup;
  final ValueChanged<Map<String, dynamic>> onSelect;
  const _BookTabWidget({required this.isDark, required this.selectedKey,
      required this.recentKey, this.startNew, this.startGroup,
      required this.onSelect});

  @override
  State<_BookTabWidget> createState() => _BookTabWidgetState();
}

class _BookTabWidgetState extends State<_BookTabWidget> {
  String _query = '';
  late bool _showNew;
  Set<String> _read = const {};   // 펼쳐 본 장 "book:chapter"

  static const _allBooks = [
    ...BookSelectPage.oldTestament,
    ...BookSelectPage.newTestament,
  ];

  @override
  void initState() {
    super.initState();
    final key = widget.selectedKey ?? widget.recentKey;
    _showNew = (key == widget.recentKey ? widget.startNew : null) ??
        BookSelectPage.newTestament.any((b) => b['key'] == key);
    final group = widget.startGroup;
    if (group != null && widget.selectedKey == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _jumpToGroup(group);
      });
    }
    loadChapterMarks().then((m) {
      if (mounted) setState(() => _read = m.read);
    });
  }

  String _nameOf(Map<String, dynamic> b) =>
      BibleBookNames.get(b['key'] as String, AppLocale.current);

  bool _matches(Map<String, dynamic> b, String q) {
    final name  = _nameOf(b).toLowerCase().replaceAll(' ', '');
    final korean = b['name'] as String;
    return name.contains(q) ||
        korean.contains(q) ||
        (b['abbr'] as String).startsWith(q) ||
        toChosung(korean).startsWith(q);
  }

  void _select(Map<String, dynamic> book) {
    FocusScope.of(context).unfocus();
    widget.onSelect(book);
  }

  @override
  Widget build(BuildContext context) {
    final isDark  = widget.isDark;
    final primary = Theme.of(context).colorScheme.primary;
    final cardBg  = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final border  = isDark ? const Color(0xFF2C3E50) : const Color(0xFFE5E5EA);
    final text    = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    const sub     = Color(0xFF8E8E93);

    // 갈래 이름: 밝은 화면은 색인과 같은 검정·빨강, 어두운 화면은 금박
    final groupInk = isDark ? kGoldLeaf : leatherOf(_showNew);

    final q = _query.trim().toLowerCase().replaceAll(' ', '');
    final searching = q.isNotEmpty;
    final books = searching
        ? _allBooks.where((b) => _matches(b, q)).toList()
        : (_showNew ? BookSelectPage.newTestament : BookSelectPage.oldTestament);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: TextField(
          onChanged: (v) => setState(() => _query = v),
          onSubmitted: (_) {
            if (books.isNotEmpty) _select(books.first);
          },
          textInputAction: TextInputAction.search,
          style: TextStyle(fontSize: 16, color: text),
          decoration: InputDecoration(
            hintText: '성경 찾기 (예: 시편, ㅅㅍ)',
            hintStyle: const TextStyle(fontSize: 16, color: sub),
            prefixIcon: const Icon(Icons.search_rounded, color: sub),
            filled: true,
            fillColor: cardBg,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: primary),
            ),
          ),
        ),
      ),
      if (!searching)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(children: [
            Expanded(child: _testamentButton('구약', !_showNew, false)),
            const SizedBox(width: 8),
            Expanded(child: _testamentButton('신약', _showNew, true)),
          ]),
        ),
      if (!searching) _thumbIndex(),
      Expanded(
        child: books.isEmpty
            ? const Center(child: Text('찾는 성경이 없어요',
                style: TextStyle(fontSize: 16, color: sub)))
            : searching
                ? GridView.builder(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.fromLTRB(16, 0, 16,
                        24 + MediaQuery.of(context).viewInsets.bottom),
                    gridDelegate: _bookGridDelegate,
                    itemCount: books.length,
                    itemBuilder: (_, i) =>
                        _bookTile(books[i], primary, cardBg, border, text),
                  )
                : CustomScrollView(
                    controller: _listCtrl,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      for (final g in _groups) ...[
                        SliverToBoxAdapter(
                          child: SizedBox(
                            height: _headerH,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(20, 0, 16, 6),
                              child: Align(
                                alignment: Alignment.bottomLeft,
                                child: Text(g.name,
                                    style: TextStyle(
                                        fontFamily: 'NanumMyeongjo', fontSize: 14,
                                        fontWeight: FontWeight.w700, color: groupInk)),
                              ),
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          sliver: SliverGrid.builder(
                            gridDelegate: _bookGridDelegate,
                            itemCount: g.books.length,
                            itemBuilder: (_, i) => _bookTile(
                                g.books[i], primary, cardBg, border, text),
                          ),
                        ),
                      ],
                      const SliverToBoxAdapter(child: SizedBox(height: 24)),
                    ],
                  ),
      ),
    ]);
  }

  static const _bookGridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2,
      mainAxisSpacing: _gap,
      crossAxisSpacing: 8,
      mainAxisExtent: _tileH);

  // ── 엄지 색인 — 종이 성경 옆면의 갈래 표시처럼, 누르면 그 갈래로 넘어간다
  static const double _headerH = 36, _tileH = 56, _gap = 8;
  final _listCtrl = ScrollController();

  @override
  void dispose() {
    _listCtrl.dispose();
    super.dispose();
  }

  /// 갈래 머리까지의 거리 (머리 높이 + 두 줄씩 놓인 칸 높이의 합).
  void _jumpToGroup(int index) {
    double y = 0;
    final gs = _groups;
    for (var i = 0; i < index; i++) {
      final rows = (gs[i].books.length + 1) ~/ 2;
      y += _headerH + rows * _tileH + (rows - 1) * _gap;
    }
    if (!_listCtrl.hasClients) return;
    _listCtrl.animateTo(y.clamp(0, _listCtrl.position.maxScrollExtent),
        duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
  }

  List<({String name, List<Map<String, dynamic>> books})> get _groups {
    final src  = _showNew ? BookSelectPage.newTestament : BookSelectPage.oldTestament;
    final defs = _showNew ? kNtGroups : kOtGroups;
    var i = 0;
    return [
      for (final (name, _, n) in defs)
        (name: name, books: src.sublist(i, i += n)),
    ];
  }

  Widget _thumbIndex() {
    // 옆면에 붙은 가죽 색인처럼 한쪽(바깥)만 둥글게
    const shape = BorderRadius.horizontal(
        left: Radius.circular(2), right: Radius.circular(17));
    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        children: [
          for (final (gi, g) in _groups.indexed)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Material(
                color: leatherOf(_showNew),
                shape: RoundedRectangleBorder(
                    borderRadius: shape,
                    side: BorderSide(color: kGoldLeaf.withOpacity(0.45), width: 0.6)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _jumpToGroup(gi),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(11, 0, 14, 0),
                    child: Center(
                        widthFactor: 1,
                        child: Text(g.name, style: goldLeafStyle(13.5))),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _bookTile(Map<String, dynamic> b, Color primary, Color cardBg,
      Color border, Color text) {
    const sub = Color(0xFF8E8E93);
    final sel = b['key'] == widget.selectedKey;
    final total = b['chapters'] as int;
    final readN = readChaptersOf(_read, b['key'] as String).length;
    final isNew = BookSelectPage.newTestament.any((n) => n['key'] == b['key']);
    final korean = AppLocale.current == AppLanguage.ko; // 약자는 한글뿐이라 다른 말에서는 색 띠만
    return Material(
      color: sel ? primary.withOpacity(0.12) : cardBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _select(b),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: sel ? primary : border, width: sel ? 1.5 : 0.5),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // 색인 표 — 구약 검정 · 신약 빨강 가죽에 금박 약자 (창, 출, 마, 막 …)
            Container(
              width: korean ? 34 : 10,
              alignment: Alignment.center,
              color: leatherOf(isNew),
              child: korean
                  ? Text(b['abbr'] as String,
                      maxLines: 1, style: goldLeafStyle(14))
                  : null,
            ),
            Expanded(
              child: Stack(children: [
                Positioned.fill(
                  left: 10, right: 8,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(_nameOf(b),
                            maxLines: 1,
                            style: TextStyle(fontSize: 17, height: 1.2,
                                fontWeight: FontWeight.w600,
                                color: sel ? primary : text)),
                      ),
                      Text(readN > 0 ? '$readN/$total장' : '$total장',
                          style: const TextStyle(fontSize: 12, height: 1.3, color: sub)),
                    ],
                  ),
                ),
                // 읽은 만큼 아래에 얇은 줄 — 손때 자국
                if (readN > 0)
                  Positioned(
                    left: 10, right: 10, bottom: 3,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: readN / total,
                        minHeight: 2.5,
                        backgroundColor: border.withOpacity(0.5),
                        color: const Color(0xFFC9A84C),
                      ),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _testamentButton(String label, bool selected, bool isNew) {
    // 두 쪽 모두 제 색을 지키고, 펼친 쪽이 색인처럼 더 길게 나온다
    return Semantics(
      button: true,
      selected: selected,
      child: SizedBox(
        height: 48,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            height: selected ? 48 : 38,
            child: Material(
              color: leatherOf(isNew),
              shape: RoundedRectangleBorder(
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(10), bottom: Radius.circular(2)),
                side: BorderSide(
                    color: kGoldLeaf.withOpacity(selected ? 1 : 0.3),
                    width: selected ? 1.6 : 0.6),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  setState(() => _showNew = isNew);
                  if (_listCtrl.hasClients) _listCtrl.jumpTo(0);
                },
                child: Center(
                  child: Text(label, style: goldLeafStyle(selected ? 18 : 15)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── 장 격자 ──────────────────────────────────────────────────
class _ChapterTabWidget extends StatelessWidget {
  final bool isDark;
  final Map<String, dynamic> book;
  final String bookName;
  final int? selectedChapter;
  final int? recentChapter;   // 이 권에서 읽던 장
  final ValueChanged<int> onSelect;
  const _ChapterTabWidget({required this.isDark, required this.book,
      required this.bookName, required this.selectedChapter,
      required this.recentChapter, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final chapters = book['chapters'] as int;
    final primary  = Theme.of(context).colorScheme.primary;
    final text     = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    return FutureBuilder(
      future: loadChapterMarks(),
      builder: (_, snap) {
        final withCommentary = snap.data?.commentary[book['key']] ?? const <int>{};
        // 모든 장에 주석이 있으면 점은 소음일 뿐 — 안내 줄에만 쓴다
        final allCommentary = withCommentary.length >= chapters;
        final read = snap.data == null
            ? const <int>{}
            : readChaptersOf(snap.data!.read, book['key'] as String);
        return Column(children: [
          _GridTitle(
            title: bookName,
            trailing: '$chapters장',
            text: text,
          ),
          CommentaryLegend(
              count: withCommentary.length, total: chapters, readCount: read.length),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 5,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.0),
              itemCount: chapters,
              itemBuilder: (_, i) {
                final ch = i + 1;
                return _GridCell(
                  isDark: isDark,
                  selected: ch == selectedChapter,
                  current: ch == recentChapter,
                  read: read.contains(ch),
                  onTap: () => onSelect(ch),
                  child: ChapterCellLabel(
                    chapter: ch,
                    fontSize: 18,
                    hasCommentary: !allCommentary && withCommentary.contains(ch),
                    read: read.contains(ch),
                    color: ch == selectedChapter
                        ? (isDark ? const Color(0xFF0D1B2A) : Colors.white)
                        : (ch == recentChapter ? primary : text),
                    bold: ch == selectedChapter || ch == recentChapter,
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

// ── 절 격자 ──────────────────────────────────────────────────
class _VerseTabWidget extends StatelessWidget {
  final bool isDark;
  final String title;
  final int verseCount;
  final ValueChanged<int> onSelect;
  const _VerseTabWidget({required this.isDark, required this.title,
      required this.verseCount, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    return Column(children: [
      _GridTitle(title: title, trailing: '$verseCount절', text: text),
      const Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text('절을 누르면 그 자리로 바로 열려요',
              style: TextStyle(fontSize: 12, color: Color(0xFF8E8E93))),
        ),
      ),
      Expanded(
        child: GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 6,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.0),
          itemCount: verseCount,
          itemBuilder: (_, i) {
            final v = i + 1;
            return _GridCell(
              isDark: isDark,
              onTap: () => onSelect(v),
              child: Center(child: Text('$v',
                  style: TextStyle(fontSize: 16, color: text))),
            );
          },
        ),
      ),
    ]);
  }
}

/// 격자 위 제목 줄: "창세기            50장"
class _GridTitle extends StatelessWidget {
  final String title, trailing;
  final Color text;
  const _GridTitle({required this.title, required this.trailing, required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
        child: Row(children: [
          Expanded(
            child: Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w800, color: text)),
          ),
          Text(trailing,
              style: const TextStyle(fontSize: 13, color: Color(0xFF8E8E93))),
        ]),
      );
}

/// 장·절 칸 — 둥근 카드. 고른 칸은 채움, 읽던 칸은 테두리, 읽은 칸은 옅은 바탕.
class _GridCell extends StatelessWidget {
  final bool isDark;
  final bool selected, current, read;
  final VoidCallback onTap;
  final Widget child;
  const _GridCell({required this.isDark, required this.onTap, required this.child,
      this.selected = false, this.current = false, this.read = false});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final cardBg  = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final border  = isDark ? const Color(0xFF2C3E50) : const Color(0xFFE5E5EA);
    final readBg  = isDark ? const Color(0xFF1E3330) : const Color(0xFFF1F7F2);
    return Material(
      color: selected ? primary : (read ? readBg : cardBg),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected || current ? primary : border,
              width: current && !selected ? 1.6 : 0.6,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

// ── 빈 힌트 ───────────────────────────────────────────────────
class _EmptyHintWidget extends StatelessWidget {
  final IconData icon;
  final String   message;
  final bool     isDark;
  const _EmptyHintWidget({required this.icon, required this.message,
      required this.isDark});

  @override
  Widget build(BuildContext context) => Center(
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, size: 56,
          color: isDark ? Colors.grey.shade700 : Colors.grey.shade300),
      const SizedBox(height: 16),
      Text(message, style: TextStyle(fontSize: 14,
          color: isDark ? Colors.grey.shade500 : Colors.grey.shade400)),
    ]),
  );
}
