// lib/pages/sheets/daily_leaf.dart
//
// '나의 오늘' 색종이 한 장. 밝은 화면·어두운 화면 모두 종이는 옅은 색, 글씨는 먹색 (실물 쪽지처럼).

import 'package:flutter/material.dart';

import '../../l10n/app_strings.dart';
import '../../services/daily_note_service.dart';
import 'verse_card_view.dart' show keepWords;

const kLeafColors = [Color(0xFFF6EFDD), Color(0xFFE3ECF0), Color(0xFFF3E2DC), Color(0xFFE4EBDD)];
const kLeafColorNames = ['미색', '하늘', '살구', '연두'];
const kLeafInk = Color(0xFF2A2520);
const kLeafRef = Color(0xFF6E5312);
const kLeafSub = Color(0xFF5C5347);

String leafDateLabel(DateTime d) => '${d.month}월 ${d.day}일';

class DailyLeaf extends StatelessWidget {
  final DailyNote note;
  final bool big; // 크게: 적는 화면·달력 아래 / 작게: 격자
  final VoidCallback? onTap;
  const DailyLeaf({super.key, required this.note, this.big = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final ref = '${BibleBookNames.get(note.book, AppLocale.current)} ${note.chapter}:${note.verses}';
    return Material(
      color: kLeafColors[note.color],
      borderRadius: BorderRadius.circular(5),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: big ? const EdgeInsets.fromLTRB(20, 18, 20, 16) : const EdgeInsets.fromLTRB(13, 12, 13, 11),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(
                child: Text(ref,
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: big ? 14 : 12.5, fontWeight: FontWeight.w700, color: kLeafRef)),
              ),
              Text(leafDateLabel(note.day), style: TextStyle(fontSize: big ? 13 : 12, color: kLeafSub)),
            ]),
            SizedBox(height: big ? 9 : 6),
            Text(keepWords(note.text),
                maxLines: big ? null : 5,
                overflow: big ? null : TextOverflow.ellipsis,
                style: TextStyle(
                    fontFamily: 'NanumMyeongjo', fontSize: big ? 18.5 : 14.5, height: big ? 1.7 : 1.58, color: kLeafInk)),
            if (note.say.isNotEmpty) ...[
              SizedBox(height: big ? 10 : 7),
              Text(note.say,
                  maxLines: big ? null : 2,
                  overflow: big ? null : TextOverflow.ellipsis,
                  style: TextStyle(fontSize: big ? 15.5 : 13.5, height: 1.5, color: kLeafInk)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// 아직 안 적은 자리 (점선 테두리)
class EmptyLeaf extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;
  const EmptyLeaf({super.key, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label.replaceAll('\n', ' '),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(5),
          child: CustomPaint(
            painter: _Dashed(color),
            child: Container(
              constraints: const BoxConstraints(minHeight: 108),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(14),
              child: ExcludeSemantics(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.add_rounded, size: 26, color: color),
                  const SizedBox(height: 4),
                  Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.45, color: color)),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _Dashed extends CustomPainter {
  final Color color;
  _Dashed(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(5)));
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashed old) => old.color != color;
}
