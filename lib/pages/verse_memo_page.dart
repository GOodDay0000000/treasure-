// lib/pages/verse_memo_page.dart
//
// 말씀메모 — 예전의 북마크·형광펜·묵상 노트를 한 목록으로 보여 준다.
// 저장소는 그대로 셋(BookmarkService / HighlightService / MemoService)이고
// 화면에서만 하나로 묶는다.
//   - 표시: 의미를 고른 표시(형광펜) 또는 표시만 한 구절(북마크)
//   - 글 메모: 생각을 적은 메모 (MemoDetailPage에서 편집)

import 'package:flutter/material.dart';
import '../models/highlight.dart';
import '../models/memo.dart';
import '../models/verse_ref.dart';
import '../services/bookmark_service.dart';
import '../services/highlight_service.dart';
import '../services/memo_service.dart';
import 'bible_read_page.dart';
import 'book_select_page.dart';
import 'memo_detail_page.dart';

class VerseMemoPage extends StatefulWidget {
  const VerseMemoPage({super.key});

  @override
  State<VerseMemoPage> createState() => _VerseMemoPageState();
}

/// 목록 한 줄 — 구절 표시 또는 글 메모.
class _Entry {
  final DateTime date;
  final VerseRef? ref;        // 표시 (형광펜·북마크)
  final String? meaningKey;   // 형광펜 색 키. null이면 표시만
  final String? markId;
  final Memo? memo;           // 글 메모
  const _Entry({required this.date, this.ref, this.meaningKey, this.markId, this.memo});

  bool get isMemo => memo != null;
}

class _VerseMemoPageState extends State<VerseMemoPage> {
  final _searchCtrl = TextEditingController();
  List<_Entry> _entries = [];
  String _filter = 'all';     // all | memo | mark | 형광펜 색 키

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _load() {
    final entries = <_Entry>[
      for (final h in HighlightService.getAll())
        _Entry(date: h.updatedAt, ref: h.verseRef, meaningKey: h.colorKey, markId: h.id),
      for (final b in BookmarkService.getAll())
        _Entry(date: b.createdAt, ref: b.verseRef, markId: b.id),
      for (final m in MemoService.getAll())
        _Entry(date: m.updatedAt, memo: m),
    ]..sort((a, b) => b.date.compareTo(a.date));
    setState(() => _entries = entries);
  }

  List<_Entry> get _visible {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _entries.where((e) {
      final passFilter = switch (_filter) {
        'all'  => true,
        'memo' => e.isMemo,
        'mark' => !e.isMemo && e.meaningKey == null,
        _      => e.meaningKey == _filter,
      };
      if (!passFilter) return false;
      if (q.isEmpty) return true;
      // 글 메모는 적은 글 전체와 달린 절 모두에서 찾는다 (미리보기 60자만 보지 않게), 대소문자 가리지 않음
      final haystack = e.isMemo
          ? e.memo!.searchText
          : '${e.ref!.label} ${e.ref!.verseText}'.toLowerCase();
      return haystack.contains(q);
    }).toList();
  }

  void _openVerse(VerseRef ref) {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => BibleReadPage(
        version: ref.version,
        bookKey: ref.bookKey,
        bookName: ref.bookName,
        chapter: ref.chapter,
        totalChapters: BookSelectPage.getChapterCount(ref.bookKey),
        highlightVerse: ref.verse,
      ),
    )).then((_) => _load());
  }

  void _openMemo(Memo? memo) {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => MemoDetailPage(existingMemo: memo),
    )).then((_) => _load());
  }

  Future<bool> _confirmDelete(_Entry e) async {
    if (!e.isMemo) return true;   // 표시는 바로 지움, 글 메모만 확인
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('메모를 지울까요?'),
        content: const Text('적어 둔 글이 사라져요.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('지우기')),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _delete(_Entry e) async {
    if (e.isMemo) {
      await MemoService.delete(e.memo!.id);
    } else if (e.meaningKey != null) {
      await HighlightService.delete(e.markId!);
    } else {
      await BookmarkService.delete(e.markId!);
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final isDark  = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final bg      = isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF8F6F2);
    final cardBg  = isDark ? const Color(0xFF16213E) : Colors.white;
    final text    = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    const sub     = Color(0xFF8E8E93);
    final visible = _visible;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        title: Text('말씀메모 ${_entries.length}',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openMemo(null),
        icon: const Icon(Icons.edit_note_rounded),
        label: const Text('새 메모'),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            style: TextStyle(fontSize: 16, color: text),
            decoration: InputDecoration(
              hintText: '구절이나 메모 찾기',
              hintStyle: const TextStyle(color: sub),
              prefixIcon: const Icon(Icons.search_rounded, color: sub),
              filled: true,
              fillColor: cardBg,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _chip('all', '전체', null, primary, isDark),
              _chip('memo', '글 메모', null, primary, isDark),
              for (final c in HighlightColor.values)
                _chip(c.key, c.label, c.color, primary, isDark),
              _chip('mark', '표시만', null, primary, isDark),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: visible.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      _entries.isEmpty
                          ? '본문에서 절을 누르고 메모를 남겨 보세요.\n의미를 고르면 색으로 표시돼요.'
                          : '조건에 맞는 메모가 없어요',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 15, color: sub, height: 1.6),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                  itemCount: visible.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final e = visible[i];
                    return Dismissible(
                      key: ValueKey(e.isMemo ? 'm${e.memo!.id}' : 'v${e.markId}'),
                      direction: DismissDirection.endToStart,
                      confirmDismiss: (_) => _confirmDelete(e),
                      onDismissed: (_) => _delete(e),
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        decoration: BoxDecoration(
                          color: Colors.red.shade400,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.delete_rounded, color: Colors.white),
                      ),
                      child: Material(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => e.isMemo ? _openMemo(e.memo) : _openVerse(e.ref!),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: e.isMemo
                                ? _memoRow(e.memo!, text, primary)
                                : _markRow(e, text, isDark),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }

  Widget _chip(String key, String label, Color? color, Color primary, bool isDark) {
    final selected = _filter == key;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => setState(() => _filter = key),
        backgroundColor: color?.withValues(alpha: isDark ? 0.25 : 0.45),
        selectedColor: color ?? primary.withValues(alpha: 0.2),
        side: selected
            ? BorderSide(color: color != null ? Colors.black54 : primary, width: 1.2)
            : BorderSide.none,
        labelStyle: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: color == null
                ? null
                : (isDark && !selected ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A))),
      ),
    );
  }

  Widget _markRow(_Entry e, Color text, bool isDark) {
    const gold = Color(0xFFC9A84C);
    final meaning = e.meaningKey == null ? null : HighlightColor.fromKey(e.meaningKey!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          if (meaning != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: meaning.color,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(meaning.label,
                  style: const TextStyle(fontSize: 12,
                      fontWeight: FontWeight.w700, color: Color(0xFF1A1A1A))),
            )
          else
            const Icon(Icons.bookmark_rounded, size: 18, color: gold),
          const SizedBox(width: 8),
          Text(e.ref!.label,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: text)),
        ]),
        if (e.ref!.verseText.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(e.ref!.verseText,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, height: 1.5,
                  color: text.withValues(alpha: 0.75))),
        ],
      ],
    );
  }

  Widget _memoRow(Memo m, Color text, Color primary) {
    const sub = Color(0xFF8E8E93);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Icon(Icons.edit_note_rounded, size: 20, color: primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(m.previewTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: text)),
          ),
        ]),
        if (m.verses.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(m.versesLabel, style: const TextStyle(fontSize: 12, color: sub)),
        ],
        if (m.previewContent.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(m.previewContent,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, height: 1.5, color: text.withValues(alpha: 0.75))),
        ],
      ],
    );
  }
}
