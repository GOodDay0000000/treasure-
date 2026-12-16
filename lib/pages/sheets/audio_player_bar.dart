// lib/pages/sheets/audio_player_bar.dart
//
// 음성 성경 플레이어 — 본문 아래에 붙는다.
// 윗줄: 지금 읽는 곳 · 앞 절 · 재생/멈춤 · 다음 절 · 닫기
// 아랫줄(AudioOptionsRow): 절 고르기 · 빠르기 · 목소리 · 타이머 — 이름과 지금 값을 글자로 보여 주고,
//   누르면 그것만 고르는 작은 시트가 열린다. 듣기 재생목록 아래에도 같은 줄이 있다.

import 'dart:async';
import 'package:flutter/material.dart';

import '../../services/audio_bible_service.dart';

const _gold = Color(0xFFC9A84C);
const _navy = Color(0xFF0D1B2A);

Color _ink(bool d) => d ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
Color _sub(bool d) => d ? const Color(0xFF9AAABB) : const Color(0xFF6B6B70);
Color _hair(bool d) => d ? const Color(0xFF34485B) : const Color(0xFFE2DED6);
Color _accent(bool d) => d ? _gold : const Color(0xFF1B4F72);

String rateText(double r) =>
    '${r == r.roundToDouble() ? r.toStringAsFixed(1) : '$r'}배';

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

  @override
  Widget build(BuildContext context) {
    final ink = _ink(isDark), sub = _sub(isDark);
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        padding: const EdgeInsets.fromLTRB(16, 8, 6, 6),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1B2D3F) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _hair(isDark), width: 0.8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.12),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$book $label'.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700, color: ink)),
                  Text(audio.playing ? '읽는 중' : '멈춤',
                      style: TextStyle(fontSize: 12.5, color: sub)),
                ]),
              ),
              IconButton(
                tooltip: '앞 절',
                color: ink,
                icon: const Icon(Icons.skip_previous_rounded, size: 28),
                onPressed: audio.verse > 1 ? audio.previous : null,
              ),
              IconButton.filled(
                tooltip: audio.playing ? '멈춤' : '읽기',
                style: IconButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: _navy,
                  minimumSize: const Size(48, 48),
                ),
                icon: Icon(audio.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 28),
                onPressed: audio.playing ? audio.pause : audio.resume,
              ),
              IconButton(
                tooltip: '다음 절',
                color: ink,
                icon: const Icon(Icons.skip_next_rounded, size: 28),
                onPressed: audio.verse < audio.verseCount ? audio.next : null,
              ),
              IconButton(
                tooltip: '듣기 끝내기',
                icon: Icon(Icons.close_rounded, color: sub, size: 22),
                onPressed: audio.stop,
              ),
            ]),
            if (audio.voiceFailed)
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 4, 10, 2),
                child: Text('이 기기에서 목소리가 나오지 않아 멈췄어요. 아래 목소리에서 바꿔 보세요.',
                    style: TextStyle(fontSize: 14, height: 1.4, color: ink)),
              ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: AudioOptionsRow(
                audio: audio,
                isDark: isDark,
                onPickVerse: () => showVersePicker(
                  context,
                  title: book.isEmpty ? '몇 번째부터 들을까요?' : '$book ${audio.chapter}장, 몇 절부터 들을까요?',
                  count: audio.verseCount,
                  current: audio.verse,
                  isEmpty: audio.isEmptyVerse,
                  onPick: (v) {
                    audio.jumpTo(v);
                    if (!audio.playing) audio.resume();
                  },
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// 절 고르기 · 빠르기 · 목소리 · 타이머. 지금 값을 글자로 보여 준다.
class AudioOptionsRow extends StatelessWidget {
  final AudioBible audio;
  final bool isDark;
  final VoidCallback onPickVerse;
  const AudioOptionsRow({super.key, required this.audio, required this.isDark,
      required this.onPickVerse});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: audio,
        builder: (context, _) => Row(children: [
          _cell('audio-verse', Icons.format_list_numbered_rounded, '절 고르기', false, onPickVerse),
          _cell('audio-rate', Icons.speed_rounded, rateText(audio.rate), audio.rate != 1.0,
              () => _showRates(context, audio, isDark)),
          _cell('audio-voice', Icons.record_voice_over_outlined, '목소리', false,
              () => _showVoices(context, audio, isDark)),
          _cell('audio-sleep', audio.sleepOn ? Icons.bedtime_rounded : Icons.bedtime_outlined,
              _sleepText(audio), audio.sleepOn, () => _showSleep(context, audio, isDark)),
        ]),
      );

  Widget _cell(String key, IconData icon, String label, bool on, VoidCallback onTap) {
    final color = on ? _accent(isDark) : _ink(isDark);
    return Expanded(
      child: InkWell(
        key: ValueKey(key),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 21, color: color),
            const SizedBox(height: 3),
            FittedBox(
              child: Text(label,
                  maxLines: 1,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                      color: color)),
            ),
          ]),
        ),
      ),
    );
  }
}

String _sleepText(AudioBible a) {
  if (a.sleepAtChapterEnd) return '장 끝까지';
  final at = a.sleepAt;
  if (at == null) return '타이머';
  final m = (at.difference(DateTime.now()).inSeconds / 60).ceil().clamp(0, 999);
  return '$m분 남음';
}

// ── 시트 틀 ──────────────────────────────────────────────────
Future<void> _sheet(BuildContext context, {
  required String title,
  String? note,
  required Widget Function(BuildContext ctx) body,
}) {
  final d = Theme.of(context).brightness == Brightness.dark;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: d ? const Color(0xFF1B2D3F) : Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.75),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 10, 4),
              child: Row(children: [
                Expanded(
                  child: Text(title,
                      style: TextStyle(
                          fontSize: 19, fontWeight: FontWeight.w700, color: _ink(d))),
                ),
                IconButton(
                  tooltip: '닫기',
                  icon: Icon(Icons.close_rounded, color: _sub(d)),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ]),
            ),
            if (note != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(note, style: TextStyle(fontSize: 14, height: 1.5, color: _sub(d))),
              ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                child: body(ctx),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _choice(bool d, String label, bool on, VoidCallback onTap, {String? note, Key? key}) =>
    InkWell(
      key: key,
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label,
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                      color: on ? _accent(d) : _ink(d))),
              if (note != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(note, style: TextStyle(fontSize: 13, color: _sub(d))),
                ),
            ]),
          ),
          if (on) Icon(Icons.check_rounded, color: _accent(d), size: 22),
        ]),
      ),
    );

/// 숫자 칸 격자 (절 · 빠르기)
Widget _grid(List<Widget> cells, {int? columns}) => LayoutBuilder(builder: (_, box) {
      final n = columns ?? (box.maxWidth / 66).floor().clamp(4, 10);
      final w = (box.maxWidth - (n - 1) * 8) / n;
      return Wrap(spacing: 8, runSpacing: 8, children: [
        for (final c in cells) SizedBox(width: w, height: 48, child: c),
      ]);
    });

Widget _cellButton(bool d, String label, bool on, VoidCallback? onTap, {Key? key}) => Material(
      key: key,
      color: on ? _accent(d) : Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: on ? _accent(d) : _hair(d))),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Center(
          child: Text(label,
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                  color: on
                      ? (d ? _navy : Colors.white)
                      : _ink(d).withValues(alpha: onTap == null ? 0.3 : 1))),
        ),
      ),
    );

/// 몇 절부터 들을지 고르는 시트
Future<void> showVersePicker(BuildContext context, {
  required String title,
  required int count,
  required int current,
  required ValueChanged<int> onPick,
  bool Function(int verse)? isEmpty,
}) {
  final d = Theme.of(context).brightness == Brightness.dark;
  return _sheet(context,
      title: title,
      body: (ctx) => _grid([
            for (var v = 1; v <= count; v++)
              _cellButton(d, '$v', v == current,
                  (isEmpty?.call(v) ?? false)
                      ? null
                      : () {
                          Navigator.pop(ctx);
                          onPick(v);
                        },
                  key: ValueKey('listen-verse-$v')),
          ]));
}

void _showRates(BuildContext context, AudioBible audio, bool d) =>
    _sheet(context,
        title: '읽는 빠르기',
        body: (ctx) => ListenableBuilder(
              listenable: audio,
              builder: (_, _) => _grid(columns: 4, [
                for (final r in AudioBible.rates)
                  _cellButton(d, rateText(r), audio.rate == r, () => audio.setRate(r),
                      key: ValueKey('rate-$r')),
              ]),
            ));

void _showSleep(BuildContext context, AudioBible audio, bool d) =>
    _sheet(context,
        title: '잠들기 타이머',
        note: '정한 때가 되면 읽던 절을 마치고 저절로 멈춰요',
        body: (ctx) {
          void pick(int? m) {
            audio.setSleep(m);
            Navigator.pop(ctx);
          }

          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _choice(d, '끄기', !audio.sleepOn, () => pick(null)),
            _choice(d, '이 장이 끝나면', audio.sleepAtChapterEnd, () => pick(0)),
            for (final m in const [15, 30, 60])
              _choice(d, '$m분 뒤', audio.sleepMinutes == m, () => pick(m),
                  key: ValueKey('sleep-$m')),
          ]);
        });

void _showVoices(BuildContext context, AudioBible audio, bool d) {
  final voices = audio.voices();
  _sheet(context,
      title: '목소리',
      body: (ctx) => ListenableBuilder(
            listenable: audio,
            builder: (ctx, _) {
              final recorded = AudioBible.recordedAvailable &&
                  audio.version == 'korv' &&
                  !audio.bookKey.startsWith('kids:');
              final deviceOn = !recorded || audio.source == 'device';
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (recorded) ...[
                  _label(d, 'AI 낭독', '사람이 읽은 녹음이 아니라 AI가 만든 목소리예요. 인터넷이 필요해요.'),
                  for (final e in AudioBible.recordedVoices.entries)
                    _choice(d, e.value, audio.source == e.key, () => audio.chooseSource(e.key),
                        note: audio.source == e.key && audio.active && !audio.usingRecorded
                            ? '이 장은 아직 준비되지 않아 기기 목소리로 읽어요'
                            : null),
                  const SizedBox(height: 14),
                ],
                _label(d, '기기 목소리', '누르면 바로 들려줘요. 인터넷 없이도 들을 수 있어요.'),
                FutureBuilder<List<Map<String, String>>>(
                  future: voices,
                  builder: (_, snap) {
                    final list = snap.data;
                    if (list == null) {
                      return const Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                      );
                    }
                    if (list.isEmpty) {
                      return _label(d, '', '이 기기에는 고를 수 있는 목소리가 없어요. 기본 목소리로 읽어요.');
                    }
                    Widget row((int, Map<String, String>) v) => _choice(
                        d, voiceLabel(v.$2['name']!, v.$1),
                        deviceOn && v.$2['name'] == audio.voiceName,
                        () => audio.chooseVoice(v.$2),
                        note: AudioBible.voiceScore(v.$2['name']!) >= 40 ? '자연스러운 목소리' : null);
                    final rows = [for (final (i, v) in list.indexed) (i + 1, v)];
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      for (final v in rows.take(4)) row(v),
                      if (rows.length > 4)
                        _Folded(title: '목소리 ${rows.length - 4}개 더 보기', isDark: d,
                            children: [for (final v in rows.skip(4)) row(v)]),
                    ]);
                  },
                ),
                _Folded(title: '더 자연스러운 목소리를 받으려면', isDark: d, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                    child: Text(
                      '안드로이드: 설정 › 텍스트 음성 변환 › Google 음성 데이터\n'
                      '아이폰: 설정 › 손쉬운 사용 › 읽기 및 말하기 › 음성 › 한국어\n'
                      'PC: 엣지 브라우저의 Natural 목소리',
                      style: TextStyle(fontSize: 14, height: 1.7, color: _sub(d)),
                    ),
                  ),
                ]),
              ]);
            },
          ));
}

Widget _label(bool d, String title, String note) => Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (title.isNotEmpty)
          Text(title,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _ink(d))),
        Text(note, style: TextStyle(fontSize: 13, height: 1.5, color: _sub(d))),
      ]),
    );

/// 기기 목소리 이름. 'ko-kr-x-kod-network' 같은 암호 이름은 '목소리 3'으로 보여 준다.
/// 'Microsoft SunHi Online (Natural) - Korean (Korea)' → 'SunHi'
String voiceLabel(String name, int number) {
  if (RegExp(r'^[a-z]{2}[-_][a-z]{2}([-_]|$)', caseSensitive: false).hasMatch(name)) {
    return '목소리 $number';
  }
  final s = name
      .replaceAll(RegExp(r'^Microsoft\s+'), '')
      .replaceAll(RegExp(r'\s+-\s+.*$'), '')
      .replaceAll(' Online', '')
      .replaceAll(RegExp(r'\s*\(Natural\)'), '');
  return s.isEmpty ? name : s;
}

class _Folded extends StatefulWidget {
  final String title;
  final bool isDark;
  final List<Widget> children;
  const _Folded({required this.title, required this.isDark, required this.children});
  @override
  State<_Folded> createState() => _FoldedState();
}

class _FoldedState extends State<_Folded> {
  bool _open = false;
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
              child: Row(children: [
                Expanded(
                  child: Text(widget.title,
                      style: TextStyle(fontSize: 15, color: _sub(widget.isDark))),
                ),
                Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    color: _sub(widget.isDark)),
              ]),
            ),
          ),
          if (_open) ...widget.children,
        ],
      );
}
