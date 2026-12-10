// lib/pages/activity_page.dart

import 'package:flutter/material.dart';
import '../services/bookmark_service.dart';
import '../services/highlight_service.dart';
import '../services/memo_service.dart';
import 'verse_memo_page.dart';
import 'dictionary_page.dart';
import 'my_page.dart';
import 'bible_tracker_page.dart';
import 'kids_bible_page.dart';
import '../services/reading_log_service.dart';

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  int _verseMemoCount = 0;   // 표시 + 형광펜 + 글 메모

  @override
  void initState() {
    super.initState();
    _loadCounts();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadCounts();
  }

  void _loadCounts() {
    setState(() {
      _verseMemoCount = BookmarkService.getAll().length +
          HighlightService.getAll().length +
          MemoService.getAll().length;
    });
  }

  void _push(Widget page) {
    Navigator.push(context,
            MaterialPageRoute(builder: (_) => page))
        .then((_) => _loadCounts());
  }

  @override
  Widget build(BuildContext context) {
    final isDark   = Theme.of(context).brightness == Brightness.dark;
    final primary  = Theme.of(context).colorScheme.primary;
    final bg       = isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF2F2F7);
    final cardBg   = isDark ? const Color(0xFF16213E) : Colors.white;
    final sub      = const Color(0xFF8E8E93);
    final div      = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const Text('활동',
            style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: false,
        actions: [
          // 마이페이지
          GestureDetector(
            onTap: () => _push(const MyPage()),
            child: Container(
              width: 32, height: 32,
              margin: const EdgeInsets.only(right: 16),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: primary.withOpacity(0.15),
              ),
              child: Icon(Icons.person_rounded, size: 18, color: primary),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [

          // ── 내 기록 ────────────────────────────────────────
          _sectionLabel('내 기록', sub),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                _RecordTile(
                  icon: Icons.edit_note_rounded,
                  iconColor: primary,
                  title: '말씀메모',
                  count: _verseMemoCount,
                  isDark: isDark,
                  divColor: div,
                  showDivider: false,
                  onTap: () => _push(const VerseMemoPage()),
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          // ── 연구 도구 ──────────────────────────────────────
          _sectionLabel('연구 도구', sub),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                _ToolTile(
                  icon: Icons.chrome_reader_mode_rounded,
                  iconColor: const Color(0xFF5C7FA3),
                  title: '원어 사전',
                  subtitle: '히브리어 8,274 · 헬라어 5,689',
                  isDark: isDark,
                  divColor: div,
                  showDivider: false,
                  badge: null,
                  onTap: () => _push(const DictionaryPage()),
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          // ── 콘텐츠 ─────────────────────────────────────────
          _sectionLabel('콘텐츠', sub),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: ValueListenableBuilder<bool>(
              valueListenable: TrackerSettings.enabled,
              builder: (_, trackerOn, _) => Column(
              children: [
                if (trackerOn)
                _ToolTile(
                  icon: Icons.track_changes_rounded,
                  iconColor: const Color(0xFF00BCD4),
                  title: '바이블 트래커',
                  subtitle: '읽기 플랜 · 연속 읽기 · 달력 · 퀘스트',
                  isDark: isDark,
                  divColor: div,
                  showDivider: true,
                  badge: null,
                  onTap: () => _push(const BibleTrackerPage()),
                ),
                _ToolTile(
                  icon: Icons.child_care_rounded,
                  iconColor: const Color(0xFFF4A64C),
                  title: '어린이 성경',
                  subtitle: '성경 이야기 48편 · 들려주기 · 외울 말씀',
                  isDark: isDark,
                  divColor: div,
                  showDivider: false,
                  badge: null,
                  onTap: () => _push(const KidsBiblePage()),
                ),
              ],
            ),
            ),
          ),

          const SizedBox(height: 28),

          // ── 설정 ───────────────────────────────────────────
          _sectionLabel('설정', sub),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: TrackerSettings.enabled,
                  builder: (_, on, _) => _SettingRow(
                    icon: Icons.track_changes_rounded,
                    iconColor: const Color(0xFF00BCD4),
                    title: '바이블 트래커 사용',
                    isDark: isDark,
                    divColor: div,
                    showDivider: true,
                    trailing: Switch(
                      value: on,
                      onChanged: (v) => TrackerSettings.set(v),
                    ),
                    onTap: () => TrackerSettings.set(!on),
                  ),
                ),
                _SettingRow(
                  icon: Icons.person_rounded,
                  iconColor: primary,
                  title: '마이페이지',
                  isDark: isDark,
                  divColor: div,
                  showDivider: false,
                  trailing: Icon(Icons.chevron_right_rounded,
                      size: 20, color: sub),
                  onTap: () => _push(const MyPage()),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ── 앱 버전 ────────────────────────────────────────
          Center(
            child: Text('성경 앱 v1.0.0',
                style: TextStyle(fontSize: 12, color: sub)),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String title, Color sub) => Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Text(title,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: sub)),
      );
}

class _RecordTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final int count;
  final bool isDark;
  final Color divColor;
  final bool showDivider;
  final VoidCallback onTap;

  const _RecordTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.count,
    required this.isDark,
    required this.divColor,
    required this.showDivider,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final text = isDark ? Colors.white : Colors.black;
    final sub  = const Color(0xFF8E8E93);

    return Column(
      children: [
        GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 32, height: 32,
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 18, color: iconColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(title,
                      style: TextStyle(fontSize: 15, color: text)),
                ),
                // 개수 뱃지
                if (count > 0)
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: iconColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('$count',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: iconColor)),
                  ),
                Icon(Icons.chevron_right_rounded,
                    size: 20, color: sub),
              ],
            ),
          ),
        ),
        if (showDivider)
          Divider(height: 1, color: divColor, indent: 60),
      ],
    );
  }
}

// ── 도구 타일 ──────────────────────────────────────────────────
class _ToolTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool isDark;
  final Color divColor;
  final bool showDivider;
  final String? badge;
  final VoidCallback? onTap;

  const _ToolTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.isDark,
    required this.divColor,
    required this.showDivider,
    required this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final text    = isDark ? Colors.white : Colors.black;
    final sub     = const Color(0xFF8E8E93);
    final enabled = onTap != null;

    return Column(
      children: [
        GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 32, height: 32,
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(enabled ? 0.15 : 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon,
                      size: 18,
                      color: enabled
                          ? iconColor
                          : iconColor.withOpacity(0.4)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: TextStyle(
                              fontSize: 15,
                              color: enabled ? text : sub)),
                      Text(subtitle,
                          style: TextStyle(
                              fontSize: 12, color: sub)),
                    ],
                  ),
                ),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: sub.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(badge!,
                        style: TextStyle(
                            fontSize: 11, color: sub)),
                  )
                else
                  Icon(Icons.chevron_right_rounded,
                      size: 20, color: sub),
              ],
            ),
          ),
        ),
        if (showDivider)
          Divider(height: 1, color: divColor, indent: 60),
      ],
    );
  }
}

// ── 설정 행 ────────────────────────────────────────────────────
class _SettingRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final bool isDark;
  final Color divColor;
  final bool showDivider;
  final Widget trailing;
  final VoidCallback onTap;

  const _SettingRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.isDark,
    required this.divColor,
    required this.showDivider,
    required this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final text = isDark ? Colors.white : Colors.black;

    return Column(
      children: [
        GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 32, height: 32,
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 18, color: iconColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(title,
                      style: TextStyle(fontSize: 15, color: text)),
                ),
                trailing,
              ],
            ),
          ),
        ),
        if (showDivider)
          Divider(height: 1, color: divColor, indent: 60),
      ],
    );
  }
}
