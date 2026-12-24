// lib/pages/sheets/margin_note_panel.dart
//
// 여백 노트 — 본문 오른쪽에서 열리는 필기 패널 (종이 성경 여백에 적듯이).
// 글 또는 손글씨로 적고, 저장하면 말씀메모(MemoService)에 절과 함께 남는다.
// 아래에는 이 장에 적어 둔 필기를 절 순서로 보여 준다.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../../models/memo.dart';
import '../../models/verse_ref.dart';
import '../../services/memo_service.dart';
import '../memo_detail_page.dart';

class MarginNotePanel extends StatefulWidget {
  final String bookName;
  final String bookKey;
  final int chapter;
  final int verseCount;
  final List<int> initialVerses;          // 적을 절 (선택한 절, 없으면 읽던 절)
  final VerseRef Function(int verse) makeRef;
  final ValueChanged<int> onGoToVerse;    // 목록에서 절 누르면 본문 그 절로
  final VoidCallback onChanged;           // 저장·삭제 뒤 본문 표시 새로고침

  const MarginNotePanel({
    super.key,
    required this.bookName,
    required this.bookKey,
    required this.chapter,
    required this.verseCount,
    required this.initialVerses,
    required this.makeRef,
    required this.onGoToVerse,
    required this.onChanged,
  });

  @override
  State<MarginNotePanel> createState() => _MarginNotePanelState();
}

enum _Mode { text, pen }

class _MarginNotePanelState extends State<MarginNotePanel> {
  late List<int> _target;
  _Mode _mode = _Mode.text;
  final _textCtrl = TextEditingController();
  final List<DrawStroke> _strokes = [];
  List<Offset> _current = [];
  bool _penDown = false;
  int _inkIndex = 0;
  List<Memo> _notes = [];

  static final _inksLight = [for (final (l, _) in kInkPairs) Color(l)];
  static final _inksDark  = [for (final (_, d) in kInkPairs) Color(d)];

  @override
  void initState() {
    super.initState();
    _target = widget.initialVerses.isEmpty ? [1] : (List.of(widget.initialVerses)..sort());
    _loadNotes();
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  void _loadNotes() => setState(() => _notes = MemoService.getByChapter(widget.bookKey, widget.chapter));

  String get _targetLabel {
    final c = widget.chapter;
    if (_target.length == 1) return '$c:${_target.first}';
    final contiguous = _target.last - _target.first + 1 == _target.length;
    return contiguous
        ? '$c:${_target.first}-${_target.last}'
        : '$c:${_target.first} 외 ${_target.length - 1}절';
  }

  bool get _canSave => _textCtrl.text.trim().isNotEmpty || _strokes.isNotEmpty;

  Future<void> _save() async {
    if (!_canSave) return;
    // 본문이 없는 절(앞뒤 절에 합쳐진 절)에는 적어 둘 말씀이 없다
    final refs = _target.map(widget.makeRef).where((r) => r.verseText.trim().isNotEmpty).toList();
    if (refs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('이 번역본에 본문이 없는 절이에요. 다른 절을 골라 주세요'), duration: Duration(seconds: 2)),
      );
      return;
    }
    await MemoService.create(
      content: _textCtrl.text.trim(),
      initialVerses: refs,
      strokes: _strokes.isEmpty ? null : List.of(_strokes),
    );
    _textCtrl.clear();
    _strokes.clear();
    FocusScope.of(context).unfocus();
    _loadNotes();
    widget.onChanged();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$_targetLabel에 적어 두었어요'), duration: const Duration(seconds: 2)),
      );
    }
  }

  Future<void> _pickVerse() async {
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('어느 절에 적을까요?'),
        content: SizedBox(
          width: 300,
          height: 320,
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 6),
            itemCount: widget.verseCount,
            itemBuilder: (_, i) => InkWell(
              onTap: () => Navigator.pop(ctx, i + 1),
              child: Center(child: Text('${i + 1}', style: const TextStyle(fontSize: 16))),
            ),
          ),
        ),
      ),
    );
    if (picked != null) setState(() => _target = [picked]);
  }

  Future<void> _openNote(Memo m) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => MemoDetailPage(existingMemo: m)));
    _loadNotes();
    widget.onChanged();
  }

  Future<void> _deleteNote(Memo m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('이 필기를 지울까요?'),
        content: const Text('말씀메모에서도 사라져요.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('지우기')),
        ],
      ),
    );
    if (ok != true) return;
    await MemoService.delete(m.id);
    _loadNotes();
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final isDark  = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final paper   = isDark ? const Color(0xFF1B2D3F) : const Color(0xFFFBF7EE);
    final text    = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub     = isDark ? const Color(0xFF7A90A4) : const Color(0xFF8E8E93);
    final line    = isDark ? const Color(0xFF2A3F52) : const Color(0xFFE6DCC8);
    final inks    = isDark ? _inksDark : _inksLight;
    final width   = MediaQuery.of(context).size.width;

    return Drawer(
      width: width * 0.88 > 420 ? 420 : width * 0.88,
      backgroundColor: paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(left: Radius.circular(20)),
      ),
      child: SafeArea(
        child: ListView(
          physics: _penDown ? const NeverScrollableScrollPhysics() : null,
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
          children: [
            // ── 머리 ─────────────────────────────────────
            Row(children: [
              Icon(Icons.draw_rounded, color: primary, size: 22),
              const SizedBox(width: 8),
              Text('여백 노트',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: text)),
              const Spacer(),
              Text('${widget.bookName} ${widget.chapter}장', style: TextStyle(fontSize: 13, color: sub)),
            ]),
            const SizedBox(height: 14),

            // ── 적을 곳 + 글/손글씨 ──────────────────────
            Row(children: [
              Text('적을 곳', style: TextStyle(fontSize: 13, color: sub)),
              const SizedBox(width: 8),
              ActionChip(
                avatar: Icon(Icons.bookmark_outline_rounded, size: 16, color: primary),
                label: Text(_targetLabel),
                labelStyle: TextStyle(color: primary, fontWeight: FontWeight.w700),
                onPressed: _pickVerse,
                tooltip: '다른 절 고르기',
              ),
              const Spacer(),
              SegmentedButton<_Mode>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: const [
                  ButtonSegment(value: _Mode.text, icon: Icon(Icons.notes_rounded, size: 18), tooltip: '글'),
                  ButtonSegment(value: _Mode.pen, icon: Icon(Icons.gesture_rounded, size: 18), tooltip: '손글씨'),
                ],
                selected: {_mode},
                onSelectionChanged: (s) {
                  FocusScope.of(context).unfocus();
                  setState(() => _mode = s.first);
                },
              ),
            ]),
            const SizedBox(height: 10),

            // ── 쓰는 곳 ─────────────────────────────────
            if (_mode == _Mode.text)
              TextField(
                controller: _textCtrl,
                minLines: 4,
                maxLines: 10,
                onChanged: (_) => setState(() {}),
                style: TextStyle(fontSize: 16, height: 1.7, color: text, fontFamily: 'NanumMyeongjo'),
                decoration: InputDecoration(
                  hintText: '말씀을 읽으며 떠오른 생각을 여백에 적어 보세요',
                  hintStyle: TextStyle(color: sub, fontSize: 14),
                  filled: true,
                  fillColor: isDark ? const Color(0xFF16263A) : Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: line),
                  ),
                ),
              )
            else ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 260,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF16263A) : Colors.white,
                    border: Border.all(color: line),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  // 캔버스에 닿은 손가락은 바로 이 캔버스 것으로 → 그리는 동안
                  // 패널이 닫히거나(가로로 밀기) 목록이 스크롤되지 않는다.
                  child: RawGestureDetector(
                    gestures: {
                      EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                        () => EagerGestureRecognizer(),
                        (_) {},
                      ),
                    },
                    child: Listener(
                    onPointerDown: (e) => setState(() {
                      _penDown = true;
                      _current = [e.localPosition];
                    }),
                    onPointerMove: (e) => setState(() => _current.add(e.localPosition)),
                    onPointerUp: (_) => setState(() {
                      if (_current.length > 1) {
                        _strokes.add(DrawStroke(
                          points: List.of(_current),
                          colorValue: inks[_inkIndex].toARGB32(),
                          width: 2.6,
                        ));
                      }
                      _current = [];
                      _penDown = false;
                    }),
                    onPointerCancel: (_) => setState(() {
                      _current = [];
                      _penDown = false;
                    }),
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: InkPainter(
                        strokes: _strokes,
                        current: _current,
                        currentColor: inks[_inkIndex],
                        ruleColor: line,
                        isDark: isDark,
                      ),
                    ),
                  ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(children: [
                for (var i = 0; i < inks.length; i++)
                  GestureDetector(
                    onTap: () => setState(() => _inkIndex = i),
                    child: Container(
                      width: 26, height: 26,
                      margin: const EdgeInsets.only(right: 10),
                      decoration: BoxDecoration(
                        color: inks[i],
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: i == _inkIndex ? primary : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
                IconButton(
                  tooltip: '되돌리기',
                  onPressed: _strokes.isEmpty ? null : () => setState(() => _strokes.removeLast()),
                  icon: const Icon(Icons.undo_rounded),
                ),
                IconButton(
                  tooltip: '모두 지우기',
                  onPressed: _strokes.isEmpty ? null : () => setState(_strokes.clear),
                  icon: const Icon(Icons.layers_clear_rounded),
                ),
              ]),
            ],
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: _canSave ? _save : null,
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('여백에 적기'),
              ),
            ),

            // ── 이 장의 필기 ─────────────────────────────
            const SizedBox(height: 22),
            Row(children: [
              Text('이 장에 적은 필기', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: text)),
              const SizedBox(width: 6),
              Text('${_notes.length}', style: TextStyle(fontSize: 14, color: sub)),
            ]),
            const SizedBox(height: 8),
            if (_notes.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Text('아직 적은 필기가 없어요.\n본문 오른쪽 끝을 왼쪽으로 밀어도 이 여백이 열려요.',
                    style: TextStyle(fontSize: 13, color: sub, height: 1.6)),
              )
            else
              for (final m in _notes) _noteCard(m, isDark, primary, text, sub, line),
          ],
        ),
      ),
    );
  }

  Widget _noteCard(Memo m, bool isDark, Color primary, Color text, Color sub, Color line) {
    final nums = m.verses
        .map((b) => b.verseRef)
        .where((r) => r != null && r.bookKey == widget.bookKey && r.chapter == widget.chapter)
        .map((r) => r!.verse)
        .toList()
      ..sort();
    final label = nums.length == 1 ? '${nums.first}절' : '${nums.first}-${nums.last}절';
    final strokes = m.blocks.where((b) => b.type == MemoBlockType.drawing).expand((b) => b.strokes).toList();
    final rich = m.quillDelta == null ? '' : Memo.extractPlainText(m.quillDelta!);
    final body = [m.title.trim(), rich.isNotEmpty ? rich : m.content]
        .where((s) => s.isNotEmpty)
        .join('\n');
    final hasText = body.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF16263A) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: primary.withValues(alpha: 0.6), width: 3)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openNote(m),
        onLongPress: () => _deleteNote(m),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                InkWell(
                  onTap: () {
                    Navigator.pop(context);
                    widget.onGoToVerse(nums.first);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(label,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: primary)),
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: '지우기',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.delete_outline_rounded, size: 18, color: sub),
                  onPressed: () => _deleteNote(m),
                ),
              ]),
              if (hasText)
                Text(body,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14.5, height: 1.6, color: text, fontFamily: 'NanumMyeongjo')),
              if (strokes.isNotEmpty) ...[
                if (hasText) const SizedBox(height: 6),
                SizedBox(
                  height: 90,
                  width: double.infinity,
                  child: CustomPaint(painter: InkPainter.fit(strokes, isDark: isDark)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 손글씨 그리기. [fit]은 저장된 획을 상자 크기에 맞춰 축소해 보여 준다 (목록 미리보기).
class InkPainter extends CustomPainter {
  final List<DrawStroke> strokes;
  final List<Offset> current;
  final Color currentColor;
  final Color? ruleColor;     // 공책 줄
  final bool fitToBox;
  final bool isDark;          // 저장된 잉크를 지금 화면 밝기에 맞춰 그림

  InkPainter({
    required this.strokes,
    this.isDark = false,
    this.current = const [],
    this.currentColor = Colors.black,
    this.ruleColor,
    this.fitToBox = false,
  });

  InkPainter.fit(this.strokes, {this.isDark = false})
      : current = const [],
        currentColor = Colors.black,
        ruleColor = null,
        fitToBox = true;

  @override
  void paint(Canvas canvas, Size size) {
    if (ruleColor != null) {
      final rule = Paint()..color = ruleColor!..strokeWidth = 1;
      for (double y = 34; y < size.height; y += 34) {
        canvas.drawLine(Offset(12, y), Offset(size.width - 12, y), rule);
      }
    }
    if (fitToBox && strokes.isNotEmpty) {
      final all = strokes.expand((s) => s.points);
      final minX = all.map((p) => p.dx).reduce((a, b) => a < b ? a : b);
      final minY = all.map((p) => p.dy).reduce((a, b) => a < b ? a : b);
      final maxX = all.map((p) => p.dx).reduce((a, b) => a > b ? a : b);
      final maxY = all.map((p) => p.dy).reduce((a, b) => a > b ? a : b);
      final w = (maxX - minX).clamp(1, double.infinity);
      final h = (maxY - minY).clamp(1, double.infinity);
      final scale = [size.width / w, size.height / h, 1.0].reduce((a, b) => a < b ? a : b);
      canvas.save();
      canvas.scale(scale);
      canvas.translate(-minX, -minY);
    }
    for (final s in strokes) {
      _path(canvas, s.points, s.colorFor(isDark), s.width);
    }
    if (current.length > 1) _path(canvas, current, currentColor, 2.6);
    if (fitToBox && strokes.isNotEmpty) canvas.restore();
  }

  void _path(Canvas canvas, List<Offset> pts, Color color, double width) {
    if (pts.length < 2) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant InkPainter old) => true;
}
