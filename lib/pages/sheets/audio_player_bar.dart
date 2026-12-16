// lib/pages/sheets/audio_player_bar.dart
//
// 음성 성경 플레이어 막대 — 본문 아래에 붙는다.
// 이전 절 · 재생/멈춤 · 다음 절 · 빠르기 · 설정(목소리·잠들기 타이머) · 닫기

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

  // 듣기 설정: 목소리 고르기 + 잠들기 타이머
  void _openSettings(BuildContext context) {
    final voicesFuture = audio.voices();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.75),
          child: ListenableBuilder(
            listenable: audio,
            builder: (ctx, _) {
              final recorded = AudioBible.recordedAvailable && audio.version == 'korv' && !audio.bookKey.startsWith('kids:');
              final deviceOn = !recorded || audio.source == 'device';
              return ListView(shrinkWrap: true, children: [
              if (recorded) ...[
                const ListTile(
                  title: Text('AI 낭독', style: TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text('AI가 만든 목소리예요. 사람이 읽은 녹음이 아니에요 (인터넷 필요)'),
                ),
                for (final e in AudioBible.recordedVoices.entries)
                  ListTile(
                    dense: true,
                    leading: Icon(
                      audio.source == e.key ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                      color: audio.source == e.key ? _gold : null,
                    ),
                    title: Text('✨ ${e.value}'),
                    subtitle: Text(audio.source == e.key && audio.active && !audio.usingRecorded
                        ? '이 장은 아직 녹음이 없어 기기 목소리로 읽어요'
                        : 'Supertonic ${e.key}'),
                    onTap: () => audio.chooseSource(e.key),
                  ),
                const Divider(),
              ],
              ListTile(
                title: Text(recorded ? '기기 목소리' : '목소리', style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: const Text('누르면 그 목소리로 바로 들려줘요. ✨는 사람 목소리에 가까운 것'),
              ),
              FutureBuilder<List<Map<String, String>>>(
                future: voicesFuture,
                builder: (ctx, snap) {
                  if (!snap.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                    );
                  }
                  final list = snap.data!;
                  if (list.isEmpty) {
                    return const ListTile(
                      leading: Icon(Icons.info_outline_rounded),
                      title: Text('이 기기에서 고를 수 있는 목소리가 없어요'),
                      subtitle: Text('기본 목소리로 읽어요'),
                    );
                  }
                  return Column(children: [
                    for (final v in list)
                      ListTile(
                        dense: true,
                        leading: Icon(
                          deviceOn && v['name'] == audio.voiceName
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          color: deviceOn && v['name'] == audio.voiceName ? _gold : null,
                        ),
                        title: Text(
                          '${AudioBible.voiceScore(v['name']!) >= 40 ? '✨ ' : ''}${_voiceLabel(v['name']!)}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(v['locale']!, style: const TextStyle(fontSize: 11)),
                        onTap: () => audio.chooseVoice(v),
                      ),
                  ]);
                },
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  '더 자연스러운 목소리는 기기에서 받을 수 있어요.\n'
                  '· 안드로이드: 설정 › 텍스트 음성 변환 › Google 음성 데이터\n'
                  '· 아이폰: 설정 › 손쉬운 사용 › 읽기 및 말하기 › 음성 › 한국어 (향상됨·프리미엄)\n'
                  '· PC: 엣지 브라우저의 \'Natural\' 목소리',
                  style: TextStyle(fontSize: 12, height: 1.5),
                ),
              ),
              const Divider(),
              const ListTile(
                title: Text('잠들기 타이머', style: TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text('정한 때가 되면 읽던 절을 마치고 멈춰요'),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final m in const [0, 15, 30, 60])
                    ChoiceChip(
                      label: Text(m == 0 ? '이 장 끝에서' : '$m분 뒤'),
                      selected: m == 0 ? audio.sleepAtChapterEnd : false,
                      onSelected: (_) {
                        audio.setSleep(m);
                        Navigator.pop(ctx);
                      },
                    ),
                  if (audio.sleepOn)
                    ActionChip(
                      avatar: const Icon(Icons.timer_off_outlined, size: 18),
                      label: const Text('타이머 끄기'),
                      onPressed: () {
                        audio.setSleep(null);
                        Navigator.pop(ctx);
                      },
                    ),
                ]),
              ),
            ]);
            },
          ),
        ),
      ),
    );
  }

  // 'Microsoft SunHi Online (Natural) - Korean (Korea)' → 'SunHi (Natural)'
  static String _voiceLabel(String name) {
    var s = name.replaceAll(RegExp(r'^Microsoft\s+'), '').replaceAll(RegExp(r'\s+-\s+.*$'), '');
    s = s.replaceAll(' Online', '');
    return s.isEmpty ? name : s;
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
                Text(audio.usingRecorded ? 'AI 낭독 · $book' : '$book · ${audio.playing ? '읽는 중' : '멈춤'}',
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
            tooltip: '목소리 · 잠들기 타이머',
            visualDensity: VisualDensity.compact,
            icon: sleepText == null
                ? Icon(Icons.tune_rounded, color: sub)
                : Badge(
                    backgroundColor: _gold,
                    textColor: const Color(0xFF0D1B2A),
                    label: Text(sleepText, style: const TextStyle(fontSize: 9)),
                    child: const Icon(Icons.bedtime_rounded, color: _gold),
                  ),
            onPressed: () => _openSettings(context),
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
