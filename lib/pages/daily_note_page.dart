// lib/pages/daily_note_page.dart
//
// '나의 오늘' (2026-12-18): 하루에 말씀 한 절 + 한 줄 느낌을 색종이 한 장으로 남기고(DailyNoteEditPage),
// 달력으로 돌아본다(DailyNotesPage). 지금은 혼자 쓰는 기록 — 서버가 생기면 같은 한 장을 '우리 방'에도 올린다.
// 본문은 고치지 못한다(성경 그대로). 새로 적는 것은 오늘 것만, 지난 날 것은 느낌·종이 색만 고치거나 지운다.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_strings.dart';
import '../models/verse_ref.dart';
import '../services/daily_note_service.dart';
import '../services/news_service.dart';
import '../services/verse_card_service.dart';
import 'bible_read_page.dart';
import 'book_select_page.dart';
import 'sheets/daily_leaf.dart';
import 'verse_card_page.dart';

class _Tone {
  final bool isDark;
  const _Tone(this.isDark);
  Color get bg => isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF8F6F2);
  Color get card => isDark ? const Color(0xFF16213E) : Colors.white;
  Color get ink => isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
  Color get sub => isDark ? const Color(0xFFA9B8C6) : const Color(0xFF55606B);
  Color get primary => isDark ? const Color(0xFFC9A84C) : const Color(0xFF1B4F72);
  Color get onPrimary => isDark ? const Color(0xFF0D1B2A) : Colors.white;
  Color get line => isDark ? const Color(0xFF2C3E55) : const Color(0xFFDDD8CE);
}

String _bookName(String key) => BibleBookNames.get(key, AppLocale.current);

void _openBible(BuildContext context, String book, int chapter, int verse) {
  final b = BookSelectPage.allBooks.where((e) => e['key'] == book).firstOrNull;
  if (b == null) return;
  SharedPreferences.getInstance().then((p) {
    if (!context.mounted) return;
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => BibleReadPage(
                  version: p.getString('last_version') ?? kDefaultVersion,
                  bookKey: book,
                  bookName: _bookName(book),
                  chapter: chapter,
                  totalChapters: b['chapters'] as int,
                  highlightVerse: verse,
                )));
  });
}

/// 지금 시각 (시험에서 날이 바뀌는 것을 흉내 내려고 바꿔 끼울 수 있다)
@visibleForTesting
DateTime Function() todayClock = DateTime.now;

/// '오늘'을 늘 새로 아는 화면.
/// 탭은 앱이 켜져 있는 동안 계속 살아 있어서, 처음 연 날짜를 붙들고 있으면 자정이 지나도 어제를 오늘로 안다.
/// 앱으로 돌아올 때 · 자정이 지날 때 · 오늘에 기대는 일을 하기 직전(refreshToday)에 날짜를 다시 본다.
mixin FreshToday<T extends StatefulWidget> on State<T>, WidgetsBindingObserver {
  /// 시험에서 고정한 날 (있으면 늘 이 날)
  DateTime? get fixedToday;

  DateTime _now = todayClock();
  Timer? _midnight;

  /// 늘 지금 날짜 — 같은 화면의 여러 칸이 서로 다른 '오늘'을 보지 않게 (_now는 바뀐 것을 알아채는 데만)
  DateTime get today => fixedToday ?? todayClock();

  /// 날이 바뀌었으면 다시 그린다. 바뀌었으면 true.
  bool refreshToday() {
    final now = todayClock();
    if (DailyNotes.keyOf(now) == DailyNotes.keyOf(_now)) return false;
    _now = now;
    if (mounted) setState(() {});
    return true;
  }

  void _waitForMidnight() {
    _midnight?.cancel();
    final now = todayClock();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now) + const Duration(seconds: 1), () {
      if (!mounted) return;
      refreshToday();
      _waitForMidnight();
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _waitForMidnight();
  }

  @override
  void dispose() {
    _midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      refreshToday();
      _waitForMidnight();
    }
  }
}

/// 오늘 한 장 적기 (또는 적어 둔 것 고치기). 남기거나 지웠으면 true.
/// today는 시험에서 날짜를 고정할 때만 준다 — 앱에서는 비워 두어 여는 그때의 날짜를 쓴다.
Future<bool?> openDailyNoteEditor(BuildContext context, {DateTime? today, DailyNote? note, VerseCardSpec? start}) =>
    Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => DailyNoteEditPage(today: today, note: note, start: start)));

class DailyNoteEditPage extends StatefulWidget {
  final DateTime? today;
  final DailyNote? note; // 고칠 것 (없으면 오늘 것을 새로)
  final VerseCardSpec? start; // 미리 골라 온 말씀
  const DailyNoteEditPage({super.key, this.today, this.note, this.start});

  @override
  State<DailyNoteEditPage> createState() => _DailyNoteEditPageState();
}

class _DailyNoteEditPageState extends State<DailyNoteEditPage> {
  late final DateTime _today = widget.today ?? todayClock();
  late final String _date = widget.note?.date ?? DailyNotes.keyOf(_today);
  late final _say = TextEditingController(text: widget.note?.say ?? '');
  late int _color = widget.note?.color ?? 0;
  DailyVerse? _verse;
  DailyVerse? _reading, _daily; // 고를 수 있는 말씀: 읽던 자리 · 오늘의 말씀
  String _version = kDefaultVersion;
  bool _existing = false;

  bool get _isToday => _date == DailyNotes.keyOf(_today);

  @override
  void initState() {
    super.initState();
    final n = widget.note, s = widget.start;
    if (n != null) {
      _verse = DailyVerse(n.book, n.chapter, n.v1, n.v2, n.text);
      _existing = true;
    } else if (s != null) {
      _verse = DailyVerse(s.book, s.chapter, s.v1, s.v2, s.text);
    }
    _load();
  }

  @override
  void dispose() {
    _say.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    _version = p.getString('last_version') ?? kDefaultVersion;
    // 오늘 것을 이미 적었으면 그것을 고친다 (하루 한 장)
    if (widget.note == null) {
      final had = (await DailyNotes.load())[_date];
      if (had != null && mounted) {
        setState(() {
          _existing = true;
          if (widget.start == null) _verse = DailyVerse(had.book, had.chapter, had.v1, had.v2, had.text);
          _say.text = had.say;
          _color = had.color;
        });
      }
    }
    DailyVerse? reading;
    try {
      final book = p.getString('last_book_key'), ch = p.getInt('last_chapter');
      final v = p.getInt('last_read_verse') ?? 1;
      if (book != null && ch != null) {
        final vs = jsonDecode(await rootBundle.loadString('assets/bible/$_version/$book/$ch.json')) as List;
        final text = v >= 1 && v <= vs.length ? vs[v - 1].toString().trim() : '';
        if (text.isNotEmpty) reading = DailyVerse(book, ch, v, v, text);
      }
    } catch (_) {}
    final daily = await DailyVerse.forDay(_today, _version) ?? await DailyVerse.forDay(_today, kDefaultVersion);
    if (!mounted) return;
    setState(() {
      _reading = reading;
      _daily = daily;
    });
  }

  Future<void> _find() async {
    final hit = await pickVerse(context, _version);
    if (hit == null || !mounted) return;
    setState(() => _verse = DailyVerse(hit.book, hit.chapter, hit.v1, hit.v2, hit.text));
  }

  DailyNote? get _note {
    final v = _verse;
    if (v == null) return null;
    return DailyNote(
        date: _date, book: v.book, chapter: v.chapter, v1: v.v1, v2: v.v2, text: v.text,
        say: _say.text.trim(), color: _color);
  }

  Future<void> _save() async {
    final n = _note;
    if (n == null) return;
    await DailyNotes.save(n);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(_existing ? '고쳐 적었어요' : '오늘의 한 장을 남겼어요')));
    Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('이 한 장을 지울까요?'),
        content: const Text('지우면 되돌릴 수 없어요.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('그대로 두기')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('지우기')),
        ],
      ),
    );
    if (ok != true) return;
    await DailyNotes.remove(_date);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final t = _Tone(Theme.of(context).brightness == Brightness.dark);
    final note = _note;

    Widget choice(String key, String label, DailyVerse? v, VoidCallback? onTap) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: t.card,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: ValueKey(key),
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(label, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: t.ink)),
                      if (v != null) ...[
                        const SizedBox(height: 3),
                        Text('${_bookName(v.book)} ${v.chapter}:${v.verses} · ${v.text}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13.5, color: t.sub)),
                      ],
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, color: t.sub),
                ]),
              ),
            ),
          ),
        );

    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: t.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: t.ink,
        title: Text('나의 오늘 · ${leafDateLabel(DateTime.parse(_date))}',
            style: TextStyle(fontFamily: 'NanumMyeongjo', fontSize: 19, fontWeight: FontWeight.w700, color: t.ink)),
        actions: [
          if (_existing)
            TextButton(
                key: const ValueKey('daily-delete'),
                onPressed: _delete,
                child: Text('지우기', style: TextStyle(fontSize: 14.5, color: t.sub))),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (note == null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
              child: Text('오늘 마음에 남은 말씀 한 절을 골라 보세요.',
                  style: TextStyle(fontSize: 15.5, height: 1.5, color: t.ink)),
            ),
            if (_reading != null)
              choice('daily-pick-reading', '읽던 말씀', _reading, () => setState(() => _verse = _reading)),
            if (_daily != null)
              choice('daily-pick-today', '오늘의 말씀', _daily, () => setState(() => _verse = _daily)),
            choice('daily-pick-find', '말씀 찾기', null, _find),
          ] else ...[
            DailyLeaf(key: const ValueKey('daily-preview'), note: note, big: true),
            if (_isToday || !_existing)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                    key: const ValueKey('daily-change-verse'),
                    onPressed: () => setState(() => _verse = null),
                    child: Text('다른 말씀 고르기', style: TextStyle(fontSize: 14, color: t.primary))),
              )
            else
              const SizedBox(height: 14),
            TextField(
              key: const ValueKey('daily-say'),
              controller: _say,
              maxLength: DailyNote.maxSay,
              maxLines: 2,
              minLines: 1,
              onChanged: (_) => setState(() {}),
              style: TextStyle(fontSize: 16, color: t.ink),
              decoration: InputDecoration(
                hintText: '한 줄 느낌 (안 적어도 돼요)',
                hintStyle: TextStyle(color: t.sub),
                filled: true,
                fillColor: t.card,
                counterStyle: TextStyle(fontSize: 12.5, color: t.sub),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 6),
            Text('종이 색', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: t.ink)),
            const SizedBox(height: 8),
            Row(children: [
              for (var i = 0; i < kLeafColors.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Semantics(
                    button: true,
                    selected: _color == i,
                    label: '종이 색 ${kLeafColorNames[i]}',
                    child: InkWell(
                      key: ValueKey('daily-color-$i'),
                      onTap: () => setState(() => _color = i),
                      borderRadius: BorderRadius.circular(8),
                      child: ExcludeSemantics(
                        child: Column(children: [
                          Container(
                            width: 44, height: 44,
                            decoration: BoxDecoration(
                              color: kLeafColors[i],
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: _color == i ? t.primary : t.line, width: _color == i ? 2.6 : 1),
                            ),
                            child: _color == i ? const Icon(Icons.check_rounded, size: 22, color: kLeafInk) : null,
                          ),
                          const SizedBox(height: 4),
                          Text(kLeafColorNames[i], style: TextStyle(fontSize: 12.5, color: t.sub)),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 22),
            FilledButton(
              key: const ValueKey('daily-save'),
              onPressed: _save,
              style: FilledButton.styleFrom(
                  backgroundColor: t.primary,
                  foregroundColor: t.onPrimary,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: Text(_existing ? '고쳐 적기' : '남기기',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text('내 폰에만 남아요. 말씀은 성경 그대로 적혀요.', style: TextStyle(fontSize: 13, color: t.sub)),
            ),
          ],
        ],
      ),
    );
  }
}

/// 한 장을 크게 보고, 본문 펴기 · 카드 만들기 · 고치기
Future<void> showDailyLeafSheet(BuildContext context, DailyNote n, {DateTime? today}) {
  final t = _Tone(Theme.of(context).brightness == Brightness.dark);
  Widget act(String key, String label, VoidCallback onTap) => Expanded(
        child: TextButton(
          key: ValueKey(key),
          onPressed: onTap,
          style: TextButton.styleFrom(minimumSize: const Size.fromHeight(46)),
          child: Text(label, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: t.primary)),
        ),
      );
  return showModalBottomSheet(
    context: context,
    backgroundColor: t.bg,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheet) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        DailyLeaf(note: n, big: true),
        const SizedBox(height: 6),
        Row(children: [
          act('leaf-open', '본문 펴기', () {
            Navigator.pop(sheet);
            _openBible(context, n.book, n.chapter, n.v1);
          }),
          act('leaf-card', '카드 만들기', () {
            Navigator.pop(sheet);
            openVerseCardMaker(context,
                start: VerseCardSpec(book: n.book, chapter: n.chapter, v1: n.v1, v2: n.v2, text: n.text));
          }),
          act('leaf-edit', '고치기', () {
            Navigator.pop(sheet);
            openDailyNoteEditor(context, today: today, note: n);
          }),
        ]),
      ]),
    ),
  );
}

/// 나의 오늘 모아 보기: 달력 + 그 달의 종이들
class DailyNotesPage extends StatefulWidget {
  final DateTime? today;
  const DailyNotesPage({super.key, this.today});

  @override
  State<DailyNotesPage> createState() => _DailyNotesPageState();
}

class _DailyNotesPageState extends State<DailyNotesPage> with WidgetsBindingObserver, FreshToday<DailyNotesPage> {
  @override
  DateTime? get fixedToday => widget.today;
  DateTime get _today => today;
  late DateTime _month = DateTime(_today.year, _today.month);
  Map<String, DailyNote> _all = {};

  @override
  void initState() {
    super.initState();
    DailyNotes.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    DailyNotes.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final all = await DailyNotes.load();
    if (mounted) setState(() => _all = all);
  }

  bool get _atThisMonth => _month.year == _today.year && _month.month == _today.month;

  @override
  Widget build(BuildContext context) {
    final t = _Tone(Theme.of(context).brightness == Brightness.dark);
    final todayKey = DailyNotes.keyOf(_today);
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final lead = DateTime(_month.year, _month.month, 1).weekday % 7; // 일요일부터
    final prefix = '${_month.year}-${_month.month.toString().padLeft(2, '0')}-';
    final inMonth = DailyNotes.newestFirst(_all).where((n) => n.date.startsWith(prefix)).toList();
    final streak = DailyNotes.streak(_all, _today);

    Widget dayCell(int d) {
      final key = '$prefix${d.toString().padLeft(2, '0')}';
      final n = _all[key];
      final isToday = key == todayKey;
      final future = key.compareTo(todayKey) > 0;
      final label = '${_month.month}월 $d일${n != null ? ', 적은 날' : isToday ? ', 오늘' : ''}';
      return Semantics(
        button: n != null || isToday,
        label: label,
        child: InkWell(
          key: ValueKey('daily-day-$key'),
          customBorder: const CircleBorder(),
          onTap: n != null
              ? () => showDailyLeafSheet(context, n, today: widget.today)
              : isToday
                  ? () {
                      // 그사이 날이 바뀌었으면 이 칸은 이미 어제다 — 달력만 다시 그린다
                      if (!refreshToday()) openDailyNoteEditor(context, today: widget.today);
                    }
                  : null,
          child: Center(
            child: Container(
              width: 38, height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: n != null ? kLeafColors[n.color] : null,
                borderRadius: BorderRadius.circular(n != null ? 5 : 19),
                border: isToday ? Border.all(color: t.primary, width: 2) : null,
              ),
              child: ExcludeSemantics(
                child: Text('$d',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: n != null || isToday ? FontWeight.w700 : FontWeight.w400,
                        color: n != null
                            ? kLeafInk
                            : future
                                ? t.sub.withValues(alpha: 0.45)
                                : t.ink)),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: t.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: t.ink,
        title: Text('나의 오늘',
            style: TextStyle(fontFamily: 'NanumMyeongjo', fontSize: 20, fontWeight: FontWeight.w700, color: t.ink)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text(
                _all.isEmpty
                    ? '하루에 말씀 한 절씩, 색종이 한 장으로 남겨요.'
                    : streak > 1
                        ? '$streak일째 이어 적고 있어요 · 모두 ${_all.length}장'
                        : '모두 ${_all.length}장을 남겼어요',
                key: const ValueKey('daily-summary'),
                style: TextStyle(fontSize: 15, color: t.sub)),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
            decoration: BoxDecoration(color: t.card, borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              Row(children: [
                IconButton(
                    key: const ValueKey('daily-prev-month'),
                    tooltip: '앞 달',
                    onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
                    icon: Icon(Icons.chevron_left_rounded, color: t.ink)),
                Expanded(
                  child: Text('${_month.year}년 ${_month.month}월',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: t.ink)),
                ),
                IconButton(
                    key: const ValueKey('daily-next-month'),
                    tooltip: '다음 달',
                    onPressed:
                        _atThisMonth ? null : () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
                    icon: Icon(Icons.chevron_right_rounded,
                        color: _atThisMonth ? t.sub.withValues(alpha: 0.35) : t.ink)),
              ]),
              Row(children: [
                for (final w in const ['일', '월', '화', '수', '목', '금', '토'])
                  Expanded(
                      child: Center(
                          child: Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(w, style: TextStyle(fontSize: 13, color: t.sub)),
                  ))),
              ]),
              GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 1.05,
                children: [
                  for (var i = 0; i < lead; i++) const SizedBox(),
                  for (var d = 1; d <= days; d++) dayCell(d),
                ],
              ),
            ]),
          ),
          const SizedBox(height: 16),
          if (_atThisMonth && !_all.containsKey(todayKey)) ...[
            EmptyLeaf(
                key: const ValueKey('daily-write-today'),
                label: '오늘의 한 장 남기기',
                color: t.sub,
                onTap: () {
                  refreshToday();
                  openDailyNoteEditor(context, today: widget.today);
                }),
            const SizedBox(height: 10),
          ],
          for (final n in inMonth)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DailyLeaf(
                  key: ValueKey('daily-leaf-${n.date}'),
                  note: n,
                  onTap: () => showDailyLeafSheet(context, n, today: widget.today)),
            ),
          if (inMonth.isEmpty && !_atThisMonth)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Center(child: Text('이 달에 남긴 종이가 없어요', style: TextStyle(fontSize: 14.5, color: t.sub))),
            ),
        ],
      ),
    );
  }
}

/// 나눔 탭·마이 탭에 넣는 '나의 오늘' 칸: 오늘 한 장(없으면 빈 자리) + 지난 이레.
class DailyNoteSection extends StatefulWidget {
  final DateTime? today;
  const DailyNoteSection({super.key, this.today});

  @override
  State<DailyNoteSection> createState() => _DailyNoteSectionState();
}

class _DailyNoteSectionState extends State<DailyNoteSection> with WidgetsBindingObserver, FreshToday<DailyNoteSection> {
  @override
  DateTime? get fixedToday => widget.today;
  DateTime get _today => today;
  Map<String, DailyNote> _all = {};

  @override
  void initState() {
    super.initState();
    DailyNotes.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    DailyNotes.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final all = await DailyNotes.load();
    if (mounted) setState(() => _all = all);
  }

  void _openAll() =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => DailyNotesPage(today: widget.today)));

  @override
  Widget build(BuildContext context) {
    final t = _Tone(Theme.of(context).brightness == Brightness.dark);
    final mine = _all[DailyNotes.keyOf(_today)];
    const names = ['월', '화', '수', '목', '금', '토', '일'];
    final week = [for (var i = 6; i >= 0; i--) DateTime(_today.year, _today.month, _today.day - i)];

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 0, 6),
        child: Row(children: [
          Expanded(
            child: Text('나의 오늘',
                style: TextStyle(
                    fontFamily: 'NanumMyeongjo', fontSize: 19, fontWeight: FontWeight.w700, color: t.ink)),
          ),
          TextButton(
            key: const ValueKey('daily-all'),
            onPressed: _openAll,
            child: Text(_all.isEmpty ? '모아 보기' : '모아 보기 · ${_all.length}장',
                style: TextStyle(fontSize: 14, color: t.primary)),
          ),
        ]),
      ),
      if (mine != null)
        DailyLeaf(
            key: const ValueKey('daily-today-leaf'),
            note: mine,
            onTap: () {
              // 그사이 날이 바뀌었으면 이 장은 어제 것이다 — 오늘 칸을 다시 그리기만 한다
              if (!refreshToday()) showDailyLeafSheet(context, mine, today: widget.today);
            })
      else
        EmptyLeaf(
            key: const ValueKey('daily-today-empty'),
            label: '오늘 마음에 남은 말씀\n한 절 남기기',
            color: t.sub,
            onTap: () {
              refreshToday();
              openDailyNoteEditor(context, today: widget.today);
            }),
      const SizedBox(height: 10),
      // 지난 이레: 적은 날은 그날 종이 색, 안 적은 날은 빈 자리
      Semantics(
        label: '지난 이레 가운데 ${week.where((d) => _all.containsKey(DailyNotes.keyOf(d))).length}일 적음',
        child: ExcludeSemantics(
          child: Row(children: [
            for (final d in week)
              Expanded(
                child: Column(children: [
                  Container(
                    width: 26, height: 30,
                    decoration: BoxDecoration(
                      color: _all[DailyNotes.keyOf(d)] != null ? kLeafColors[_all[DailyNotes.keyOf(d)]!.color] : null,
                      borderRadius: BorderRadius.circular(4),
                      border: _all[DailyNotes.keyOf(d)] != null ? null : Border.all(color: t.line, width: 1.2),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(names[d.weekday - 1],
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: d.day == _today.day ? FontWeight.w700 : FontWeight.w400,
                          color: d.day == _today.day ? t.ink : t.sub)),
                ]),
              ),
          ]),
        ),
      ),
    ]);
  }
}
