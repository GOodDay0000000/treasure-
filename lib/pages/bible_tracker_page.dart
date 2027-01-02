// lib/pages/bible_tracker_page.dart
//
// 바이블 트래커 — 읽기 플랜 · 오늘 분량 · 연속 읽기 · 달력 · 통계 · 퀘스트
//
// 읽기 기록은 본문에서 장을 펼칠 때 자동으로 쌓인다 (ReadingLogService).
// 플랜 일정·진행 계산: services/reading_plan_service.dart
// SharedPreferences:
//   tracker_plan / tracker_start / tracker_custom / tracker_manual_done  (플랜)
//   tracker_read_dates        손으로 '읽음' 표시한 날 (예전 기록 포함, 연속 읽기에 합침)
//   tracker_quests_completed  퀘스트 id
//   tracker_plans_finished    끝낸 플랜 이름 목록

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_strings.dart';
import '../models/verse_ref.dart';
import '../services/experience_service.dart';
import '../services/reading_log_service.dart';
import '../services/reading_plan_service.dart';
import 'bible_read_page.dart';
import 'book_select_page.dart';
import 'sheets/treasure_icons.dart';

const _gold = Color(0xFFC9A84C);
const _flame = Color(0xFFFF6B35);

// ── 퀘스트 ───────────────────────────────────────────────────
class TrackerQuest {
  final String id;
  final TG icon;
  final String title;
  final bool Function(TrackerSnapshot s) done;
  const TrackerQuest({
    required this.id,
    required this.icon,
    required this.title,
    required this.done,
  });

  static bool _allRead(TrackerSnapshot s, List<String> books) => books.every((b) {
        final n = PlanBooks.chapters[b] ?? 0;
        for (var c = 1; c <= n; c++) {
          if (!s.readChapters.contains('$b:$c')) return false;
        }
        return true;
      });

  static final List<TrackerQuest> all = [
    TrackerQuest(id: 'first_chapter', icon: TG.anchor, title: '첫 장 읽기',
        done: (s) => s.readChapters.isNotEmpty),
    TrackerQuest(id: 'streak_7', icon: TG.flame, title: '7일 연속 읽기',
        done: (s) => s.longest >= 7),
    TrackerQuest(id: 'streak_30', icon: TG.flame, title: '30일 연속 읽기',
        done: (s) => s.longest >= 30),
    TrackerQuest(id: 'plan_done', icon: TG.flag, title: '읽기 플랜 하나 끝내기',
        done: (s) => s.plansFinished > 0),
    TrackerQuest(id: 'gospels_complete', icon: TG.dove, title: '사복음서 완독',
        done: (s) => _allRead(s, PlanBooks.gospels)),
    TrackerQuest(id: 'psalms_complete', icon: TG.hymn, title: '시편 150편 완독',
        done: (s) => _allRead(s, ['psalms'])),
    TrackerQuest(id: 'nt_complete', icon: TG.cross, title: '신약 완독',
        done: (s) => _allRead(s, PlanBooks.nt)),
    TrackerQuest(id: 'ot_complete', icon: TG.scroll, title: '구약 완독',
        done: (s) => _allRead(s, PlanBooks.ot)),
    TrackerQuest(id: 'bible_complete', icon: TG.crown, title: '66권 완독',
        done: (s) => _allRead(s, [...PlanBooks.ot, ...PlanBooks.nt])),
  ];
}

class TrackerSnapshot {
  final Set<String> readChapters; // 지금까지 펼친 장 "book:ch"
  final int streak;
  final int longest;
  final int plansFinished;
  TrackerSnapshot({
    required this.readChapters,
    required this.streak,
    required this.longest,
    required this.plansFinished,
  });
}

// ── 페이지 ───────────────────────────────────────────────────
class BibleTrackerPage extends StatefulWidget {
  const BibleTrackerPage({super.key});

  @override
  State<BibleTrackerPage> createState() => _BibleTrackerPageState();
}

class _BibleTrackerPageState extends State<BibleTrackerPage> {
  ReadingPlan? _plan;
  PlanProgress? _progress;
  Map<String, List<String>> _log = {};
  Set<String> _readDays = {};
  Set<String> _completedQuests = {};
  TrackerSnapshot? _snap;
  String _version = kDefaultVersion;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final readCh = await ExperienceService.getReadChapters();
    final log = await ReadingLogService.load();
    final manualDays = (prefs.getStringList('tracker_read_dates') ?? <String>[]).toSet();
    final readDays = {...log.keys.where((k) => log[k]!.isNotEmpty), ...manualDays};

    // 플랜
    final planId = prefs.getString('tracker_plan') ?? '';
    ReadingPlan? plan;
    if (planId == 'custom') {
      try {
        final m = jsonDecode(prefs.getString('tracker_custom') ?? '') as Map<String, dynamic>;
        plan = ReadingPlan.custom((m['books'] as List).cast<String>(), m['days'] as int,
            name: m['name'] as String?);
      } catch (_) {}
    } else {
      plan = ReadingPlan.preset(planId);
    }
    final start = DateTime.tryParse(prefs.getString('tracker_start') ?? '');
    PlanProgress? progress;
    if (plan != null && start != null) {
      final startKey = isoDate(start);
      final done = <String>{
        for (final e in log.entries)
          if (e.key.compareTo(startKey) >= 0) ...e.value,
        ...?prefs.getStringList('tracker_manual_done'),
      };
      progress = PlanProgress.of(plan, start, done);
    }

    final finished = prefs.getStringList('tracker_plans_finished') ?? <String>[];
    if (progress != null && progress.finished) {
      final tag = '${progress.plan.name}@${isoDate(progress.start)}';
      if (!finished.contains(tag)) {
        finished.add(tag);
        await prefs.setStringList('tracker_plans_finished', finished);
      }
    }

    if (!mounted) return;
    setState(() {
      _plan = plan;
      _progress = progress;
      _log = log;
      _readDays = readDays;
      _version = prefs.getString('last_version') ?? kDefaultVersion;
      _completedQuests =
          (prefs.getStringList('tracker_quests_completed') ?? <String>[]).toSet();
      _snap = TrackerSnapshot(
        readChapters: readCh,
        streak: ReadingLogService.currentStreak(readDays),
        longest: ReadingLogService.longestStreak(readDays),
        plansFinished: finished.length,
      );
    });
    await _checkQuests();
  }

  Future<void> _checkQuests() async {
    final snap = _snap;
    if (snap == null) return;
    final prefs = await SharedPreferences.getInstance();
    final completed = Set<String>.from(_completedQuests);
    var changed = false;
    for (final q in TrackerQuest.all) {
      if (!completed.contains(q.id) && q.done(snap)) {
        completed.add(q.id);
        changed = true;
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: _snackLine(q.icon, '${q.title} 달성'),
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ));
        }
      }
    }
    if (changed) {
      await prefs.setStringList('tracker_quests_completed', completed.toList());
      if (mounted) setState(() => _completedQuests = completed);
    }
  }

  // ── 플랜 시작·바꾸기 ─────────────────────────────────────
  Future<void> _startPlan(ReadingPlan plan, {Map<String, dynamic>? custom}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('tracker_plan', plan.id);
    await prefs.setString('tracker_start', isoDate(DateTime.now()));
    await prefs.remove('tracker_manual_done');
    if (custom != null) await prefs.setString('tracker_custom', jsonEncode(custom));
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: _snackLine(
          plan.icon, '${plan.name} 시작! 오늘 분량은 ${plan.schedule().first.length}장이에요'),
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<void> _stopPlan() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('플랜을 그만둘까요?'),
        content: const Text('읽은 기록과 연속 읽기는 그대로 남아요. 플랜 진행만 지워져요.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('그만두기')),
        ],
      ),
    );
    if (ok != true) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('tracker_plan');
    await prefs.remove('tracker_start');
    await prefs.remove('tracker_manual_done');
    await _load();
  }

  void _openPlanPicker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PlanPickerSheet(
        currentId: _plan?.id,
        onPick: (p, custom) {
          Navigator.pop(context);
          _startPlan(p, custom: custom);
        },
      ),
    );
  }

  // 손으로 '읽음' 표시 (종이 성경으로 읽은 날 등)
  Future<void> _toggleManual(Chapter c) async {
    final prefs = await SharedPreferences.getInstance();
    final set = (prefs.getStringList('tracker_manual_done') ?? <String>[]).toSet();
    final k = PlanProgress.key(c);
    if (set.contains(k)) {
      set.remove(k);
    } else {
      set.add(k);
      final days = (prefs.getStringList('tracker_read_dates') ?? <String>[]).toSet()
        ..add(isoDate(DateTime.now()));
      await prefs.setStringList('tracker_read_dates', days.toList());
    }
    await prefs.setStringList('tracker_manual_done', set.toList());
    await _load();
  }

  Future<void> _markTodayAll() async {
    final p = _progress;
    if (p == null) return;
    final prefs = await SharedPreferences.getInstance();
    final set = (prefs.getStringList('tracker_manual_done') ?? <String>[]).toSet()
      ..addAll([...p.behind, ...p.today].map(PlanProgress.key));
    await prefs.setStringList('tracker_manual_done', set.toList());
    final days = (prefs.getStringList('tracker_read_dates') ?? <String>[]).toSet()
      ..add(isoDate(DateTime.now()));
    await prefs.setStringList('tracker_read_dates', days.toList());
    await _load();
  }

  void _openChapter(Chapter c) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BibleReadPage(
          version: _version,
          bookKey: c.$1,
          bookName: BibleBookNames.get(c.$1, AppLocale.current),
          chapter: c.$2,
          totalChapters: BookSelectPage.getChapterCount(c.$1),
        ),
      ),
    ).then((_) => _load());
  }

  String _label(Chapter c) => '${BibleBookNames.get(c.$1, AppLocale.current)} ${c.$2}장';

  // ── 화면 ────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : const Color(0xFFF7F9FC);
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: primary, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('바이블 트래커', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        actions: [
          if (_plan != null)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (v) {
                if (v == 'change') _openPlanPicker();
                if (v == 'stop') _stopPlan();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'change', child: Text('다른 플랜으로 바꾸기')),
                PopupMenuItem(value: 'stop', child: Text('플랜 그만두기')),
              ],
            ),
        ],
      ),
      body: _snap == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  if (_progress == null)
                    _noPlanCard(isDark, primary)
                  else ...[
                    _planCard(_progress!, isDark),
                    const SizedBox(height: 12),
                    _todayCard(_progress!, isDark, primary),
                  ],
                  const SizedBox(height: 22),
                  _label2('나의 읽기', isDark),
                  const SizedBox(height: 10),
                  _statsRow(isDark),
                  const SizedBox(height: 12),
                  _calendar(isDark),
                  const SizedBox(height: 22),
                  _label2('퀘스트', isDark),
                  const SizedBox(height: 10),
                  ...TrackerQuest.all.map((q) => _QuestTile(
                        quest: q,
                        completed: _completedQuests.contains(q.id),
                        isDark: isDark,
                      )),
                ],
              ),
            ),
    );
  }

  Widget _label2(String t, bool isDark) => Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Text(t,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600)),
      );

  BoxDecoration _card(bool isDark, {Color? border}) => BoxDecoration(
        color: isDark ? const Color(0xFF1B2D3F) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: border == null ? null : Border.all(color: border),
      );

  Widget _noPlanCard(bool isDark, Color primary) {
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _card(isDark, border: _gold.withValues(alpha: 0.35)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('읽기 플랜을 시작해 보세요',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: text)),
        const SizedBox(height: 6),
        Text('날마다 읽을 분량을 나눠 드려요. 본문을 펼치면 저절로 체크돼요.',
            style: TextStyle(fontSize: 13, color: sub, height: 1.5)),
        const SizedBox(height: 14),
        for (final p in ReadingPlan.presets.take(3))
          _PlanRow(plan: p, isDark: isDark, onTap: () => _startPlan(p)),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _openPlanPicker,
            child: Text('플랜 모두 보기 · 직접 만들기',
                style: TextStyle(color: primary, fontWeight: FontWeight.w700)),
          ),
        ),
      ]),
    );
  }

  Widget _planCard(PlanProgress p, bool isDark) {
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    final lead = p.lead;
    final status = p.finished
        ? '플랜을 끝까지 읽었어요!'
        : lead >= 0
            ? (lead == 0 ? '일정대로 읽고 있어요' : '$lead장 앞서 있어요')
            : '${-lead}장 밀렸어요 · 천천히 따라잡아요';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _card(isDark, border: _gold.withValues(alpha: 0.3)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _gold.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: TIcon(p.plan.icon, size: 24, color: text),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.plan.name,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: text)),
              const SizedBox(height: 2),
              Text('${p.dayIndex + 1}일째 / ${p.plan.days}일 · $status',
                  style: TextStyle(
                      fontSize: 12,
                      color: lead < 0 && !p.finished ? _flame : sub)),
            ]),
          ),
          _StreakChip(streak: _snap!.streak),
        ]),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: p.ratio,
            minHeight: 7,
            backgroundColor: isDark ? const Color(0xFF2C3E50) : const Color(0xFFE5E5EA),
            valueColor: const AlwaysStoppedAnimation(_gold),
          ),
        ),
        const SizedBox(height: 6),
        Row(children: [
          Text('${p.doneCount} / ${p.total}장 · ${(p.ratio * 100).toStringAsFixed(p.ratio < 0.1 ? 1 : 0)}%',
              style: TextStyle(fontSize: 11.5, color: sub)),
          const Spacer(),
          GestureDetector(
            onTap: () => _openSchedule(p),
            child: Text(p.daysLeft == 0 ? '마지막 날 · 일정 보기' : '${p.daysLeft}일 남음 · 일정 보기',
                style: const TextStyle(
                    fontSize: 11.5, color: _gold, fontWeight: FontWeight.w700)),
          ),
        ]),
      ]),
    );
  }

  Widget _todayCard(PlanProgress p, bool isDark, Color primary) {
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    final next = p.next;
    final behind = p.behind;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _card(isDark),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('오늘 읽을 분량',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: text)),
          const SizedBox(width: 8),
          if (p.todayDone)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: _gold.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text('완료',
                  style: TextStyle(fontSize: 11, color: _gold, fontWeight: FontWeight.w800)),
            ),
          const Spacer(),
          Text('${p.today.where(p.isDone).length}/${p.today.length}',
              style: TextStyle(fontSize: 12, color: sub)),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final c in p.today) _chapterChip(c, p.isDone(c), isDark, primary),
        ]),
        if (behind.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text('지난 분량 ${behind.length}장이 남았어요',
              style: const TextStyle(fontSize: 12.5, color: _flame, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in behind.take(8)) _chapterChip(c, false, isDark, primary),
            if (behind.length > 8)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('외 ${behind.length - 8}장', style: TextStyle(fontSize: 12, color: sub)),
              ),
          ]),
        ],
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: next == null ? null : () => _openChapter(next),
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(next == null ? '모두 읽었어요' : '${_label(next)}부터 읽기'),
              style: FilledButton.styleFrom(
                backgroundColor: _gold,
                foregroundColor: const Color(0xFF0D1B2A),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: '종이 성경으로 읽었어요 (오늘 분량 모두 읽음 표시)',
            child: OutlinedButton(
              onPressed: p.todayDone && behind.isEmpty ? null : _markTodayAll,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
              ),
              child: const Icon(Icons.done_all_rounded, size: 20),
            ),
          ),
        ]),
        const SizedBox(height: 6),
        Text('장을 누르면 본문이 열리고 저절로 체크돼요 · 꾹 누르면 읽음 표시만',
            style: TextStyle(fontSize: 11, color: sub)),
      ]),
    );
  }

  Widget _chapterChip(Chapter c, bool done, bool isDark, Color primary) {
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    return GestureDetector(
      onTap: () => _openChapter(c),
      onLongPress: () => _toggleManual(c),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: done ? _gold.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: done ? _gold : (isDark ? const Color(0xFF2C3E50) : const Color(0xFFDADDE3))),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (done) ...[
            const Icon(Icons.check_rounded, size: 15, color: _gold),
            const SizedBox(width: 4),
          ],
          Text(_label(c),
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: done ? _gold : text)),
        ]),
      ),
    );
  }

  void _openSchedule(PlanProgress p) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ScheduleSheet(
        progress: p,
        label: _label,
        onOpen: (c) {
          Navigator.pop(context);
          _openChapter(c);
        },
      ),
    );
  }

  Widget _statsRow(bool isDark) {
    final s = _snap!;
    final now = DateTime.now();
    // 이번 주 월요일 (달력 날짜로 뺀다)
    final weekStart = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    var week = 0;
    for (final e in _log.entries) {
      final d = DateTime.tryParse(e.key);
      if (d != null && !d.isBefore(weekStart)) week += e.value.length;
    }
    final pct = s.readChapters.length / 1189 * 100;
    Widget stat(TG icon, String value, String label) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: _card(isDark),
            child: Column(children: [
              TIcon(icon,
                  size: 22,
                  color: isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A)),
              const SizedBox(height: 4),
              Text(value,
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A))),
              const SizedBox(height: 2),
              Text(label,
                  style: TextStyle(
                      fontSize: 11, color: isDark ? Colors.grey.shade500 : Colors.grey.shade600)),
            ]),
          ),
        );
    return Row(children: [
      stat(TG.flame, '${s.streak}일', '연속 읽기'),
      const SizedBox(width: 8),
      stat(TG.medal, '${s.longest}일', '최장 연속'),
      const SizedBox(width: 8),
      stat(TG.calendar, '$week장', '이번 주'),
      const SizedBox(width: 8),
      stat(TG.bible, '${pct.toStringAsFixed(pct < 10 ? 1 : 0)}%', '성경 전체'),
    ]);
  }

  // 한 달 달력: 읽은 장 수만큼 진하게
  Widget _calendar(bool isDark) {
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final empty = isDark ? const Color(0xFF243447) : const Color(0xFFEEF0F3);
    final first = DateTime(_month.year, _month.month);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final lead = first.weekday % 7; // 일요일 시작
    final today = isoDate(DateTime.now());
    var readDaysInMonth = 0;

    final cells = <Widget>[
      for (final w in const ['일', '월', '화', '수', '목', '금', '토'])
        Center(child: Text(w, style: TextStyle(fontSize: 11, color: sub))),
      for (var i = 0; i < lead; i++) const SizedBox.shrink(),
      for (var d = 1; d <= daysInMonth; d++)
        () {
          final key = isoDate(DateTime(_month.year, _month.month, d));
          final n = _log[key]?.length ?? 0;
          final manual = n == 0 && _readDays.contains(key);
          if (n > 0 || manual) readDaysInMonth++;
          final a = n == 0 ? (manual ? 0.45 : 0.0) : n <= 2 ? 0.45 : n <= 5 ? 0.7 : 1.0;
          return Tooltip(
            message: n > 0 ? '$d일 · $n장' : (manual ? '$d일 · 읽음 표시' : '$d일'),
            child: Container(
              decoration: BoxDecoration(
                color: a == 0 ? empty : _gold.withValues(alpha: a),
                borderRadius: BorderRadius.circular(8),
                border: key == today ? Border.all(color: _flame, width: 1.6) : null,
              ),
              alignment: Alignment.center,
              child: Text('$d',
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: a >= 0.7 ? FontWeight.w700 : FontWeight.w500,
                      color: a >= 0.7 ? const Color(0xFF0D1B2A) : text)),
            ),
          );
        }(),
    ];

    final isThisMonth =
        _month.year == DateTime.now().year && _month.month == DateTime.now().month;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 14),
      decoration: _card(isDark),
      child: Column(children: [
        Row(children: [
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded),
            onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
          ),
          Expanded(
            child: Column(children: [
              Text('${_month.year}년 ${_month.month}월',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: text)),
              Text('읽은 날 $readDaysInMonth일', style: TextStyle(fontSize: 11, color: sub)),
            ]),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right_rounded),
            onPressed: isThisMonth
                ? null
                : () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
          ),
        ]),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 5,
          crossAxisSpacing: 5,
          children: cells,
        ),
      ]),
    );
  }
}

// ── 작은 위젯들 ─────────────────────────────────────────────
/// 알림 줄: 아이콘 + 글. 알림 바탕은 화면과 반대 밝기라 글자색(onInverseSurface)을 따른다.
Widget _snackLine(TG icon, String text) => Builder(
      builder: (context) => Row(children: [
        TIcon(icon,
            size: 20,
            color: DefaultTextStyle.of(context).style.color ??
                Theme.of(context).colorScheme.onInverseSurface),
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
      ]),
    );

class _StreakChip extends StatelessWidget {
  final int streak;
  const _StreakChip({required this.streak});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: _flame.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(children: [
          const TIcon(TG.flame, size: 17, color: _flame, accent: _flame),
          const SizedBox(width: 3),
          Text('$streak',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _flame)),
        ]),
      );
}

class _PlanRow extends StatelessWidget {
  final ReadingPlan plan;
  final bool isDark;
  final bool selected;
  final VoidCallback onTap;
  const _PlanRow({
    required this.plan,
    required this.isDark,
    required this.onTap,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? _gold.withValues(alpha: 0.12) : null,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: selected
                  ? _gold
                  : (isDark ? const Color(0xFF2C3E50) : const Color(0xFFE5E5EA))),
        ),
        child: Row(children: [
          TIcon(plan.icon, size: 24, color: text),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(plan.name,
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: text)),
              const SizedBox(height: 2),
              Text(plan.desc, style: TextStyle(fontSize: 12, color: sub)),
            ]),
          ),
          if (selected) const Icon(Icons.check_circle_rounded, color: _gold, size: 20),
        ]),
      ),
    );
  }
}

/// 플랜 고르기 + 직접 만들기
class _PlanPickerSheet extends StatefulWidget {
  final String? currentId;
  final void Function(ReadingPlan plan, Map<String, dynamic>? custom) onPick;
  const _PlanPickerSheet({required this.currentId, required this.onPick});
  @override
  State<_PlanPickerSheet> createState() => _PlanPickerSheetState();
}

class _PlanPickerSheetState extends State<_PlanPickerSheet> {
  // 직접 만들기
  String _scope = 'nt';
  String _book = 'genesis';
  double _days = 60;

  static const _scopes = {
    'all': '성경 전체',
    'ot': '구약',
    'nt': '신약',
    'gospels': '사복음서',
    'book': '한 권',
  };

  List<String> get _books => switch (_scope) {
        'all' => [...PlanBooks.ot, ...PlanBooks.nt],
        'ot' => PlanBooks.ot,
        'gospels' => PlanBooks.gospels,
        'book' => [_book],
        _ => PlanBooks.nt,
      };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : Colors.white;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    final total = PlanBooks.expand(_books).length;
    final maxDays = total.clamp(1, 365).toDouble();
    final days = _days.clamp(1, maxDays).round();
    final perDay = (total / days);

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      expand: false,
      builder: (_, ctrl) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: ListView(
          controller: ctrl,
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: sub.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('읽기 플랜',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: text)),
            const SizedBox(height: 4),
            Text('새 플랜을 고르면 오늘부터 다시 시작해요. 읽은 기록은 그대로 남아요.',
                style: TextStyle(fontSize: 12.5, color: sub)),
            const SizedBox(height: 14),
            for (final p in ReadingPlan.presets)
              _PlanRow(
                plan: p,
                isDark: isDark,
                selected: p.id == widget.currentId,
                onTap: () => widget.onPick(p, null),
              ),
            const SizedBox(height: 16),
            Row(children: [
              TIcon(TG.pen, size: 20, color: text),
              const SizedBox(width: 6),
              Text('직접 만들기',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: text)),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in _scopes.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: _scope == e.key,
                  onSelected: (_) => setState(() => _scope = e.key),
                  showCheckmark: false,
                ),
            ]),
            if (_scope == 'book') ...[
              const SizedBox(height: 10),
              DropdownButton<String>(
                value: _book,
                isExpanded: true,
                items: [
                  for (final b in [...PlanBooks.ot, ...PlanBooks.nt])
                    DropdownMenuItem(
                      value: b,
                      child: Text(
                          '${BibleBookNames.get(b, AppLocale.current)} (${PlanBooks.chapters[b]}장)'),
                    ),
                ],
                onChanged: (v) => setState(() => _book = v ?? _book),
              ),
            ],
            const SizedBox(height: 12),
            Text('$days일 동안 · 하루 ${perDay < 1 ? '1장 이하' : '약 ${perDay.toStringAsFixed(perDay < 3 ? 1 : 0)}장'} (모두 $total장)',
                style: TextStyle(fontSize: 13.5, color: text, fontWeight: FontWeight.w600)),
            Slider(
              value: days.toDouble(),
              min: 1,
              max: maxDays,
              divisions: maxDays > 1 ? (maxDays - 1).round() : null,
              activeColor: _gold,
              onChanged: (v) => setState(() => _days = v),
            ),
            FilledButton(
              onPressed: () {
                final name = _scope == 'book'
                    ? '${BibleBookNames.get(_book, AppLocale.current)} $days일'
                    : '${_scopes[_scope]} $days일';
                widget.onPick(
                  ReadingPlan.custom(_books, days, name: name),
                  {'books': _books, 'days': days, 'name': name},
                );
              },
              style: FilledButton.styleFrom(
                backgroundColor: _gold,
                foregroundColor: const Color(0xFF0D1B2A),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              child: const Text('이 플랜으로 시작'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 전체 일정: 날마다 읽을 장과 진행
class _ScheduleSheet extends StatelessWidget {
  final PlanProgress progress;
  final String Function(Chapter) label;
  final void Function(Chapter) onOpen;
  const _ScheduleSheet({required this.progress, required this.label, required this.onOpen});

  String _range(List<Chapter> day) {
    if (day.isEmpty) return '쉬는 날';
    final parts = <String>[];
    var i = 0;
    while (i < day.length) {
      var j = i;
      while (j + 1 < day.length &&
          day[j + 1].$1 == day[i].$1 &&
          day[j + 1].$2 == day[j].$2 + 1) {
        j++;
      }
      final name = BibleBookNames.get(day[i].$1, AppLocale.current);
      parts.add(i == j ? '$name ${day[i].$2}' : '$name ${day[i].$2}–${day[j].$2}');
      i = j + 1;
    }
    return '${parts.join(', ')}장';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D1B2A) : Colors.white;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    final p = progress;
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      minChildSize: 0.4,
      expand: false,
      builder: (_, ctrl) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: sub.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
            child: Row(children: [
              TIcon(p.plan.icon, size: 22, color: text),
              const SizedBox(width: 8),
              Expanded(
                child: Text(p.plan.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: text)),
              ),
              const SizedBox(width: 8),
              Text('${p.doneCount}/${p.total}장', style: TextStyle(fontSize: 12.5, color: sub)),
            ]),
          ),
          Expanded(
            child: ListView.builder(
              controller: ctrl,
              // 오늘 근처부터 보이게
              itemCount: p.schedule.length,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              itemBuilder: (_, d) {
                final day = p.schedule[d];
                final done = day.isNotEmpty && day.every(p.isDone);
                final some = day.any(p.isDone);
                final isToday = d == p.dayIndex;
                final date = planDate(p.start, d);
                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: day.isEmpty
                      ? null
                      : () => onOpen(day.firstWhere((c) => !p.isDone(c), orElse: () => day.first)),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    decoration: BoxDecoration(
                      color: isToday ? _gold.withValues(alpha: 0.1) : null,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(children: [
                      Icon(
                        done
                            ? Icons.check_circle_rounded
                            : some
                                ? Icons.timelapse_rounded
                                : Icons.radio_button_unchecked_rounded,
                        size: 20,
                        color: done || some ? _gold : sub.withValues(alpha: 0.6),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 74,
                        child: Text('${d + 1}일 · ${date.month}/${date.day}',
                            style: TextStyle(
                                fontSize: 12,
                                color: isToday ? _gold : sub,
                                fontWeight: isToday ? FontWeight.w800 : FontWeight.w500)),
                      ),
                      Expanded(
                        child: Text(_range(day),
                            style: TextStyle(
                                fontSize: 13.5,
                                color: done ? sub : text,
                                decoration: done ? TextDecoration.lineThrough : null)),
                      ),
                    ]),
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

class _QuestTile extends StatelessWidget {
  final TrackerQuest quest;
  final bool completed;
  final bool isDark;
  const _QuestTile({required this.quest, required this.completed, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: completed ? _gold.withValues(alpha: 0.1) : cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        TIcon(quest.icon, size: 24, color: completed ? sub : text),
        const SizedBox(width: 10),
        Expanded(
          child: Text(quest.title,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: completed ? sub : text,
                  decoration: completed ? TextDecoration.lineThrough : null)),
        ),
        if (completed)
          const Row(mainAxisSize: MainAxisSize.min, children: [
            TIcon(TG.check, size: 15, color: _gold),
            SizedBox(width: 3),
            Text('달성',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _gold)),
          ]),
      ]),
    );
  }
}
