import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../models/memo.dart';
import '../../services/page_ink_service.dart';

/// 본문 필기 도구
enum InkTool { pen, highlighter, eraser }

/// 형광펜 색 (라이트/다크 공통, 반투명으로 칠함)
const List<int> kHighlighterColors = [0xFFF2D04B, 0xFF8FD18B, 0xFFF4A3B5, 0xFF8EC5F0];

/// 필기 그리기. 형광펜은 글자 아래 비치도록 라이트에선 곱하기로 칠한다.
class PageInkPainter extends CustomPainter {
  final List<InkStroke> strokes;
  final InkStroke? live;
  final bool isDark;
  PageInkPainter({required this.strokes, this.live, required this.isDark});

  static Path pathOf(List<Offset> pts) {
    final path = Path();
    if (pts.isEmpty) return path;
    path.moveTo(pts.first.dx, pts.first.dy);
    if (pts.length == 1) {
      path.lineTo(pts.first.dx + 0.1, pts.first.dy);
      return path;
    }
    // 점 사이 중점으로 부드럽게
    for (var i = 1; i < pts.length - 1; i++) {
      final mid = Offset((pts[i].dx + pts[i + 1].dx) / 2, (pts[i].dy + pts[i + 1].dy) / 2);
      path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(pts.last.dx, pts.last.dy);
    return path;
  }

  void _draw(Canvas canvas, InkStroke s) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    if (s.highlighter) {
      paint
        ..color = Color(s.color).withValues(alpha: isDark ? 0.32 : 0.45)
        ..strokeWidth = s.width
        ..strokeCap = StrokeCap.butt
        ..blendMode = isDark ? BlendMode.srcOver : BlendMode.multiply;
    } else {
      paint
        ..color = inkFor(Color(s.color), isDark)
        ..strokeWidth = s.width
        ..strokeCap = StrokeCap.round;
    }
    canvas.drawPath(pathOf(s.points), paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      _draw(canvas, s);
    }
    if (live != null) _draw(canvas, live!);
  }

  @override
  bool shouldRepaint(PageInkPainter old) =>
      old.strokes != strokes || old.live != live || old.isDark != isDark ||
      (live != null && old.live?.points.length != live!.points.length);
}

/// 본문 위 필기 입력.
/// 한 손가락(또는 펜·마우스)으로 쓰고, 두 손가락으로 밀면 위아래로 넘긴다.
class PageInkInput extends StatefulWidget {
  final InkTool tool;
  final int color;
  final String layout;
  final bool isDark;
  final List<InkStroke> strokes;   // 지금 보기에서 보이는 획 (지우개 판정용)
  final void Function(InkStroke) onStroke;
  final void Function(InkStroke) onErase;
  final void Function(double dy) onScrollBy;

  const PageInkInput({
    super.key,
    required this.tool,
    required this.color,
    required this.layout,
    required this.isDark,
    required this.strokes,
    required this.onStroke,
    required this.onErase,
    required this.onScrollBy,
  });

  @override
  State<PageInkInput> createState() => _PageInkInputState();
}

class _PageInkInputState extends State<PageInkInput> {
  final Map<int, Offset> _pointers = {};
  List<Offset>? _points;   // 쓰는 중인 획
  bool _scrolling = false;

  InkStroke? get _live => _points == null || widget.tool == InkTool.eraser
      ? null
      : InkStroke(
          points: _points!,
          color: widget.color,
          width: widget.tool == InkTool.highlighter ? 16 : 2.4,
          highlighter: widget.tool == InkTool.highlighter,
          layout: widget.layout,
        );

  void _down(PointerDownEvent e) {
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length >= 2) {
      // 두 손가락 → 넘기기. 쓰던 획은 버린다.
      setState(() {
        _points = null;
        _scrolling = true;
      });
      return;
    }
    _scrolling = false;
    setState(() => _points = [e.localPosition]);
    if (widget.tool == InkTool.eraser) _eraseAt(e.localPosition);
  }

  void _move(PointerMoveEvent e) {
    _pointers[e.pointer] = e.localPosition;
    if (_scrolling) {
      widget.onScrollBy(-e.delta.dy / _pointers.length);
      return;
    }
    if (_points == null) return;
    if (widget.tool == InkTool.eraser) {
      _eraseAt(e.localPosition);
      return;
    }
    // 너무 촘촘한 점은 건너뛴다
    if ((_points!.last - e.localPosition).distance < 1.2) return;
    setState(() => _points = [..._points!, e.localPosition]);
  }

  void _up(PointerEvent e) {
    _pointers.remove(e.pointer);
    if (_pointers.isEmpty) {
      final live = _live;
      if (!_scrolling && live != null && live.points.isNotEmpty) {
        // 형광펜은 가로로 곧게 — 종이에 자 대고 긋는 느낌
        widget.onStroke(widget.tool == InkTool.highlighter ? _straighten(live) : live);
      }
      setState(() {
        _points = null;
        _scrolling = false;
      });
    }
  }

  // 형광펜이 거의 수평이면 평균 높이로 곧게 편다
  InkStroke _straighten(InkStroke s) {
    final pts = s.points;
    if (pts.length < 2) return s;
    final dx = (pts.last.dx - pts.first.dx).abs();
    final ys = pts.map((p) => p.dy);
    final spread = ys.reduce((a, b) => a > b ? a : b) - ys.reduce((a, b) => a < b ? a : b);
    if (dx < 24 || spread > 18) return s;
    final y = ys.reduce((a, b) => a + b) / pts.length;
    final xs = pts.map((p) => p.dx);
    return InkStroke(
      points: [
        Offset(xs.reduce((a, b) => a < b ? a : b), y),
        Offset(xs.reduce((a, b) => a > b ? a : b), y),
      ],
      color: s.color,
      width: s.width,
      highlighter: true,
      layout: s.layout,
    );
  }

  void _eraseAt(Offset p) {
    for (final s in widget.strokes) {
      final r = s.highlighter ? s.width / 2 + 6 : 12.0;
      for (var i = 0; i < s.points.length; i++) {
        final a = s.points[i];
        final b = i + 1 < s.points.length ? s.points[i + 1] : a;
        if (_distToSegment(p, a, b) <= r) {
          widget.onErase(s);
          return;
        }
      }
    }
  }

  static double _distToSegment(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
    if (len2 == 0) return (p - a).distance;
    final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len2).clamp(0.0, 1.0);
    return (p - (a + ab * t)).distance;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _up,
      onPointerCancel: _up,
      // 마우스 휠로도 넘기기
      onPointerSignal: (e) {
        if (e is PointerScrollEvent) widget.onScrollBy(e.scrollDelta.dy);
      },
      child: CustomPaint(
        painter: PageInkPainter(strokes: const [], live: _live, isDark: widget.isDark),
        child: const SizedBox.expand(),
      ),
    );
  }
}

/// 필기 모드 아래 도구 막대: 펜(잉크 4색) · 형광펜(4색) · 지우개 · 되돌리기 · 완료
class PageInkToolbar extends StatelessWidget {
  final InkTool tool;
  final int penColor;
  final int highlightColor;
  final bool isDark;
  final bool canUndo;
  final ValueChanged<InkTool> onTool;
  final ValueChanged<int> onPenColor;
  final ValueChanged<int> onHighlightColor;
  final VoidCallback onUndo;
  final VoidCallback onDone;

  const PageInkToolbar({
    super.key,
    required this.tool,
    required this.penColor,
    required this.highlightColor,
    required this.isDark,
    required this.canUndo,
    required this.onTool,
    required this.onPenColor,
    required this.onHighlightColor,
    required this.onUndo,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final sub = isDark ? const Color(0xFF7A90A4) : Colors.grey.shade600;
    final primary = Theme.of(context).colorScheme.primary;
    final colors = tool == InkTool.highlighter
        ? kHighlighterColors
        : [for (final (l, _) in kInkPairs) l];
    final current = tool == InkTool.highlighter ? highlightColor : penColor;

    Widget toolBtn(InkTool t, IconData icon, String label) {
      final on = tool == t;
      return Tooltip(
        message: label,
        child: InkResponse(
          radius: 24,
          onTap: () => onTool(t),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: on ? primary.withValues(alpha: 0.14) : null,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 21, color: on ? primary : sub),
          ),
        ),
      );
    }

    return Material(
      color: bg,
      elevation: 10,
      shadowColor: Colors.black26,
      child: SafeArea(
        top: false,
        // 색은 윗줄, 도구는 아랫줄 — 좁은 폰에서 색과 '되돌리기'가 겹치지 않게
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 6, 4),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              height: 44,
              child: tool == InkTool.eraser
                  ? Center(
                      child: Text('지울 획을 문지르세요',
                          style: TextStyle(fontSize: 14, color: sub)))
                  : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (final c in colors)
                        GestureDetector(
                          key: ValueKey('ink-color-$c'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => tool == InkTool.highlighter
                              ? onHighlightColor(c)
                              : onPenColor(c),
                          child: SizedBox(
                            width: 52,
                            height: 44,
                            child: Center(
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: tool == InkTool.highlighter
                                      ? Color(c).withValues(alpha: 0.7)
                                      : inkFor(Color(c), isDark),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: c == current ? primary : Colors.transparent,
                                    width: 2.6,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ]),
            ),
            SizedBox(
              height: 50,
              child: Row(children: [
                toolBtn(InkTool.pen, Icons.edit_rounded, '펜'),
                const SizedBox(width: 6),
                toolBtn(InkTool.highlighter, Icons.border_color_rounded, '형광펜'),
                const SizedBox(width: 6),
                toolBtn(InkTool.eraser, Icons.auto_fix_normal_rounded, '지우개 (획 단위)'),
                const Spacer(),
                IconButton(
                  key: const ValueKey('ink-undo'),
                  tooltip: '되돌리기',
                  onPressed: canUndo ? onUndo : null,
                  icon: const Icon(Icons.undo_rounded, size: 22),
                ),
                TextButton(
                  onPressed: onDone,
                  child: Text('완료',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700, color: primary)),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
