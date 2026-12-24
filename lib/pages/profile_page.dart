// lib/pages/profile_page.dart
//
// '마이' 탭 (2026-12-18, 사용자 요청: 인스타 내 페이지처럼).
// 위: 내 이름 + 숫자 셋(읽은 장 · 말씀메모 · 말씀 카드) / 가운데: 내가 만든 말씀 카드 격자 / 아래: 내 기록·도구·설정.
// 설정(번역본·언어·화면 색)은 오른쪽 위 톱니 → MyPage.

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/bookmark_service.dart';
import '../services/experience_service.dart';
import '../services/highlight_service.dart';
import '../services/memo_service.dart';
import '../services/verse_card_service.dart';
import '../services/daily_note_service.dart';
import 'activity_page.dart';
import 'daily_note_page.dart';
import 'my_page.dart';
import 'verse_card_page.dart';
import 'verse_memo_page.dart';
import 'sheets/treasure_icons.dart';
import 'sheets/verse_card_view.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  static const _nameKey = 'profile_name';
  String _name = '나의 성경';
  int _read = 0, _memos = 0;
  List<VerseCardSpec> _cards = const [];
  int _leaves = 0, _streak = 0; // 나의 오늘: 남긴 장 수 · 이어 적은 날

  @override
  void initState() {
    super.initState();
    VerseCards.changes.addListener(_load);
    DailyNotes.changes.addListener(_load);
    MemoService.changes.addListener(_load);
    _load();
  }

  // 이 탭은 한 번 만들어진 뒤 계속 살아 있다(IndexedStack). 다른 탭에서 장을 읽거나
  // 말씀메모를 남기고 돌아오면 숫자가 옛것이라, 탭이 다시 보일 때마다 새로 센다.
  bool _shown = true;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = Visibility.of(context);
    if (shown && !_shown) _load();
    _shown = shown;
  }

  @override
  void dispose() {
    VerseCards.changes.removeListener(_load);
    DailyNotes.changes.removeListener(_load);
    MemoService.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final read = (await ExperienceService.getReadChapters()).length;
    final cards = await VerseCards.load();
    final leaves = await DailyNotes.load();
    var memos = 0;
    try {
      memos = BookmarkService.getAll().length + HighlightService.getAll().length + MemoService.getAll().length;
    } catch (_) {} // 저장소가 아직 안 열렸으면 0
    if (!mounted) return;
    setState(() {
      _name = prefs.getString(_nameKey) ?? '나의 성경';
      _read = read;
      _memos = memos;
      _cards = cards;
      _leaves = leaves.length;
      _streak = DailyNotes.streak(leaves, DateTime.now());
    });
  }

  Future<void> _push(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    _load();
  }

  Future<void> _editName() async {
    final c = TextEditingController(text: _name);
    final name = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('이름 바꾸기'),
        content: TextField(
          controller: c, autofocus: true, maxLength: 16,
          decoration: const InputDecoration(hintText: '이 성경의 주인 이름'),
          onSubmitted: (v) => Navigator.pop(d, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('취소')),
          FilledButton(onPressed: () => Navigator.pop(d, c.text), child: const Text('저장')),
        ],
      ),
    );
    final n = name?.trim();
    if (n == null || n.isEmpty) return;
    (await SharedPreferences.getInstance()).setString(_nameKey, n);
    if (mounted) setState(() => _name = n);
  }

  Future<void> _cardMenu(VerseCardSpec c) async {
    final act = await showModalBottomSheet<String>(
      context: context,
      builder: (s) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const TIcon(TG.card), title: const Text('이 카드 열기 · 다시 보내기'),
              onTap: () => Navigator.pop(s, 'open')),
          ListTile(
              leading: const Icon(Icons.delete_outline_rounded), title: const Text('목록에서 지우기'),
              onTap: () => Navigator.pop(s, 'delete')),
        ]),
      ),
    );
    if (!mounted) return;
    if (act == 'open') _push(VerseCardPage(start: c));
    if (act == 'delete') await VerseCards.remove(c);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    final bg = isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF2F2F7);
    final ink = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? const Color(0xFF9DACBA) : const Color(0xFF666660);
    final line = isDark ? const Color(0xFF2C3E50) : const Color(0xFFD9D5CB);

    Widget stat(String n, String label, {Key? key, VoidCallback? onTap}) => Expanded(
          child: InkWell(
            key: key,
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                Text(n, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink)),
                const SizedBox(height: 2),
                Text(label, style: TextStyle(fontSize: 13, color: sub)),
              ]),
            ),
          ),
        );

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: false,
        title: Text('마이',
            style: TextStyle(fontFamily: 'NanumMyeongjo', fontSize: 24, fontWeight: FontWeight.w700, color: ink)),
        actions: [
          IconButton(
            key: const ValueKey('profile-settings'),
            tooltip: '설정',
            onPressed: () => _push(const MyPage()),
            icon: TIcon(TG.gear, size: 25, color: ink),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 120),
        children: [
          // ── 머리: 얼굴 자리 + 숫자 셋 ──
          Row(children: [
            Container(
              width: 78, height: 78,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: primary.withValues(alpha: 0.13),
                border: Border.all(color: primary.withValues(alpha: 0.55), width: 1.6),
              ),
              child: Icon(Icons.anchor_rounded, size: 36, color: primary),
            ),
            const SizedBox(width: 10),
            stat('$_read', '읽은 장'),
            stat('$_memos', '말씀메모', key: const ValueKey('profile-memos'), onTap: () => _push(const VerseMemoPage())),
            stat('${_cards.length}', '말씀 카드'),
          ]),
          const SizedBox(height: 12),
          InkWell(
            key: const ValueKey('profile-name'),
            onTap: _editName,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(
                  child: Text(_name,
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'NanumMyeongjo', fontSize: 18, fontWeight: FontWeight.w700, color: ink)),
                ),
                const SizedBox(width: 6),
                TIcon(TG.pen, size: 17, color: sub),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text('읽고, 적고, 간직한 말씀이 여기에 쌓여요', style: TextStyle(fontSize: 13.5, color: sub)),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: FilledButton(
                key: const ValueKey('profile-make-card'),
                onPressed: () => _push(const VerseCardPage()),
                style: FilledButton.styleFrom(
                    backgroundColor: primary, foregroundColor: onPrimary,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: const Text('말씀 카드 만들기', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: () => _push(const VerseMemoPage()),
                style: OutlinedButton.styleFrom(
                    foregroundColor: ink, side: BorderSide(color: line),
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: const Text('말씀메모 보기', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            ),
          ]),
          const SizedBox(height: 12),

          // ── 나의 오늘 (하루 한 절씩 남긴 색종이) ──
          Material(
            color: isDark ? const Color(0xFF16213E) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: const ValueKey('profile-daily'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => _push(const DailyNotesPage()),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                child: Row(children: [
                  TIcon(TG.verses, size: 22, color: primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('나의 오늘', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: ink)),
                      const SizedBox(height: 2),
                      Text(
                          _leaves == 0
                              ? '하루에 말씀 한 절씩 남겨 보세요'
                              : _streak > 1
                                  ? '$_leaves장 · $_streak일째 이어 적는 중'
                                  : '$_leaves장을 남겼어요',
                          style: TextStyle(fontSize: 13.5, color: sub)),
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, color: sub),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // ── 내가 만든 말씀 카드 ──
          Container(
            padding: const EdgeInsets.only(bottom: 9),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: line))),
            child: Row(children: [
              TIcon(TG.card, size: 21, color: ink),
              const SizedBox(width: 7),
              Text('내 말씀 카드', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ink)),
            ]),
          ),
          const SizedBox(height: 3),
          if (_cards.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 30),
              child: Column(children: [
                TIcon(TG.card, size: 34, color: sub),
                const SizedBox(height: 10),
                Text('마음에 와닿은 말씀으로\n첫 카드를 만들어 보세요',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.5, color: sub)),
              ]),
            )
          else
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 3,
              crossAxisSpacing: 3,
              children: [
                for (final c in _cards)
                  Semantics(
                    button: true,
                    label: c.isOwn ? '내 글 카드' : '말씀 카드 ${c.book} ${c.chapter}:${c.verses}',
                    child: GestureDetector(
                      key: ValueKey('profile-card-${c.created}'),
                      onTap: () => _push(VerseCardPage(start: c)),
                      onLongPress: () => _cardMenu(c),
                      // 격자에서는 세로 카드도 가운데만 정사각으로
                      child: ClipRect(
                        child: FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                              width: VerseCardView.w,
                              child: ExcludeSemantics(child: VerseCardView(spec: c))),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          if (_cards.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('카드를 꾹 누르면 지울 수 있어요', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: sub)),
            ),
          const SizedBox(height: 28),
          const MyRecordsSection(),
        ],
      ),
    );
  }
}
