// lib/pages/sheets/audio_player_bar.dart
//
// 음성 성경 플레이어 막대 — 본문 아래에 붙는다.
// 이전 절 · 재생/멈춤 · 다음 절 · 빠르기 · 잠들기 타이머 · 닫기

import 'package:flutter/material.dart';

import '../../services/audio_bible_service.dart';

class AudioPlayerBar extends StatelessWidget {
  final AudioBible audio;
  final bool isDark;
  final String label; // '1:3'
  final String book;  // '창세기'

  const AudioPlayerBar({
    super.key,
    required this.audio,
    required this.isDark,
    required this.label,
    this.book = '',
  });

  static const _gold = Color(0xFFC9A84C);

  String _rateText(double r) => r == 1.0 ? '1×' : '${r.toString().replaceAll(RegExp(r'0$'), '')}×';

  void _pickSleep(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ListTile(
            title: Text('잠들기 타이머', style: TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('정한 때가 되면 읽던 절을 마치고 멈춰요'),
          ),
          for (final m in const [0, 15, 30, 60])
            ListTile(
              leading: Icon(m == 0 ? Icons.last_page_rounded : Icons.bedtime_outlined),
              title: Text(m == 0 ? '이 장 끝에서' : '$m분 뒤'),
              onTap: () {
                audio.setSleep(m);
                Navigator.pop(ctx);
              },
            ),
          if (audio.sleepOn)
            ListTile(
              leading: const Icon(Icons.timer_off_outlined),
              title: const Text('타이머 끄기'),
              onTap: () {
                audio.setSleep(null);
                Navigator.pop(ctx);
              },
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final text = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? const Color(0xFF7A90A4) : Colors.grey.shade600;
    final sleepText = audio.sleepAtChapterEnd
        ? '장 끝'
        : audio.sleepAt != null
            ? '${audio.sleepAt!.difference(DateTime.now()).inMinutes.clamp(0, 999) + 1}분'
            : null;

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        padding: const EdgeInsets.fromLTRB(12, 6, 2, 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _gold.withValues(alpha: 0.35)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.1),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(children: [
          const Icon(Icons.headphones_rounded, size: 18, color: _gold),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: text)),
                Text('$book · ${audio.playing ? '읽는 중' : '멈춤'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: sub)),
              ],
            ),
          ),
          IconButton(
            tooltip: '앞 절',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.skip_previous_rounded),
            onPressed: audio.verse > 1 ? audio.previous : null,
          ),
          IconButton.filled(
            tooltip: audio.playing ? '멈춤' : '읽기',
            style: IconButton.styleFrom(
              backgroundColor: _gold,
              foregroundColor: const Color(0xFF0D1B2A),
            ),
            icon: Icon(audio.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
            onPressed: audio.playing ? audio.pause : audio.resume,
          ),
          IconButton(
            tooltip: '다음 절',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.skip_next_rounded),
            onPressed: audio.next,
          ),
          // 빠르기: 누를 때마다 다음 값
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(40, 36),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              foregroundColor: text,
            ),
            onPressed: () {
              final i = AudioBible.rates.indexOf(audio.rate);
              audio.setRate(AudioBible.rates[(i + 1) % AudioBible.rates.length]);
            },
            child: Text(_rateText(audio.rate),
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          ),
          IconButton(
            tooltip: '잠들기 타이머',
            visualDensity: VisualDensity.compact,
            icon: sleepText == null
                ? Icon(Icons.bedtime_outlined, color: sub)
                : Badge(
                    backgroundColor: _gold,
                    textColor: const Color(0xFF0D1B2A),
                    label: Text(sleepText, style: const TextStyle(fontSize: 9)),
                    child: const Icon(Icons.bedtime_rounded, color: _gold),
                  ),
            onPressed: () => _pickSleep(context),
          ),
          IconButton(
            tooltip: '닫기',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.close_rounded, color: sub, size: 20),
            onPressed: audio.stop,
          ),
        ]),
      ),
    );
  }
}
