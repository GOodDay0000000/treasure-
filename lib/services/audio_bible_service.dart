// lib/services/audio_bible_service.dart
//
// 음성 성경 — 기기에 들어 있는 음성 합성(TTS)으로 본문을 한 절씩 읽어 준다.
// 녹음 파일을 쓰지 않으므로 낭독 저작권 문제가 없고(본문은 공개 도메인 번역본),
// 인터넷 없이도 된다. 목소리는 기기(안드로이드·iOS·브라우저)가 가진 것을 쓴다.
//
// 설정 (SharedPreferences): 'audio_rate' 읽기 빠르기 (1.0 = 보통)
//   'audio_voice_{ko-KR|en-US|zh-CN}' 고른 목소리 이름 (없으면 기기에서 가장 자연스러운 것을 자동으로)
//   'audio_source' 녹음 목소리 'M5'(차분한 남성) | 'F1'(여성) | 'device'(기기 목소리)
//
// 녹음 목소리: tools/audio_bible/generate.py 로 Supertonic 3(OpenRAIL-M)가 미리 읽어 둔 장별 mp3.
//   <AUDIO_BASE_URL>/<목소리>/<bookKey>/<장>.mp3 + .json({"v":[[절,시작초,끝초],...],"d":길이})
//   빌드할 때 --dart-define=AUDIO_BASE_URL=... 로 주소를 넣는다. 없거나 그 장 파일이 없으면 기기 목소리로 읽는다.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AudioBible extends ChangeNotifier {
  AudioBible._();
  static final AudioBible instance = AudioBible._();

  static const rates = [0.7, 0.8, 0.9, 1.0, 1.2, 1.5, 1.75, 2.0];

  /// 녹음 목소리 파일이 있는 곳 (빌드 때 --dart-define=AUDIO_BASE_URL=...)
  static const recordedBase = String.fromEnvironment('AUDIO_BASE_URL');
  static const recordedVoices = {'M5': '차분한 남성', 'F1': '여성'};
  static bool get recordedAvailable => recordedBase.isNotEmpty;

  /// 'M5' | 'F1' | 'device'
  String source = 'M5';
  bool usingRecorded = false; // 지금 녹음 파일로 재생 중
  AudioPlayer? _player;
  List<List<num>> _marks = const []; // [절, 시작초, 끝초]
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<PlayerState>? _stateSub;
  String _bookName = '';

  FlutterTts? _tts;
  bool _ready = false;

  // 지금 읽는 곳
  String bookKey = '';
  int chapter = 0;
  List<String> _verses = const [];
  int verse = 0; // 1부터, 0 = 없음
  String _heading = '';

  bool active = false;  // 플레이어가 열려 있음
  bool playing = false; // 소리가 나는 중
  double rate = 1.0;
  String version = 'korv';
  String? voiceName;  // 지금 쓰는 목소리
  DateTime? sleepAt;    // 이때 멈춤
  bool sleepAtChapterEnd = false;
  int? sleepMinutes;    // 고른 시간 (15·30·60)
  Timer? _sleepTimer;

  /// 기기 목소리가 소리를 못 냄 (한국어 음성이 없는 기기 등). 플레이어가 알려 준다.
  bool voiceFailed = false;
  int _silent = 0; // 소리 없이 지나간 절이 이어진 수
  DateTime _spokeAt = DateTime(2000);

  /// 여덟 글자 넘는 절이 0.25초도 안 걸렸으면 소리가 나지 않은 것
  static bool wasSilent(String text, Duration took) =>
      text.length > 8 && took < const Duration(milliseconds: 250);

  int _gen = 0; // 멈춤·건너뛰기마다 올려서 이전 완료 신호를 무시

  /// 장 끝에 닿으면 부른다. true를 돌려주면 다음 장으로 넘어간 것(호출한 쪽이 start를 다시 부름)
  Future<bool> Function(int chapter)? onChapterEnd;

  int get verseCount => _verses.length;
  bool isEmptyVerse(int v) => v > _verses.length || _verses[v - 1].trim().isEmpty;

  /// 듣기 전에 지난번에 고른 빠르기·목소리를 불러 둔다 (재생목록 아래 설정 줄)
  Future<void> prepare(String version) async {
    if (active) return;
    await _init(version);
    notifyListeners();
  }

  Future<void> _init(String version) async {
    final tts = _tts ??= FlutterTts();
    if (!_ready) {
      final prefs = await SharedPreferences.getInstance();
      rate = prefs.getDouble('audio_rate') ?? 1.0;
      source = prefs.getString('audio_source') ?? 'M5';
      if (!kIsWeb) {
        await tts.awaitSpeakCompletion(false);
      }
      tts.setCompletionHandler(() => _onDone(_gen));
      tts.setErrorHandler((_) => _onDone(_gen, failed: true));
      _ready = true;
    }
    this.version = version;
    await tts.setLanguage(langOf(version));
    await _applyVoice();
    await _applyRate();
  }

  static String langOf(String version) => switch (version) {
        'kjv' => 'en-US',
        'chiun' => 'zh-CN',
        _ => 'ko-KR',
      };

  static const _samples = {
    'ko-KR': '태초에 하나님이 천지를 창조하시니라',
    'en-US': 'In the beginning God created the heaven and the earth.',
    'zh-CN': '起初，神創造天地。',
  };

  /// 목소리 이름으로 자연스러움 점수 (높을수록 사람 목소리에 가까움)
  /// 엣지 'Online (Natural)', 아이폰 '향상됨/Premium', 안드로이드 '-network', 크롬 'Google'
  static int voiceScore(String name) {
    final n = name.toLowerCase();
    var s = 0;
    if (n.contains('natural') || n.contains('neural')) s += 50;
    if (n.contains('premium') || n.contains('enhanced') || name.contains('향상') || name.contains('고품질')) s += 40;
    if (n.contains('network')) s += 15;
    if (n.contains('google')) s += 20;
    if (n.contains('online')) s += 5;
    if (n.contains('compact')) s -= 10;
    return s;
  }

  /// 이 번역본 언어로 읽을 수 있는 기기 목소리 (자연스러운 순)
  Future<List<Map<String, String>>> voices([String? forVersion]) async {
    final tts = _tts ??= FlutterTts();
    final lang = langOf(forVersion ?? version).toLowerCase();
    final prefix = lang.substring(0, 2);
    List raw = const [];
    for (var i = 0; i < 3; i++) {
      // 브라우저는 목소리 목록을 늦게 채운다
      try {
        raw = (await tts.getVoices as List?) ?? const [];
      } catch (_) {
        raw = const [];
      }
      if (raw.isNotEmpty) break;
      await Future.delayed(const Duration(milliseconds: 300));
    }
    final list = <Map<String, String>>[];
    final seen = <String>{};
    for (final v in raw) {
      if (v is! Map) continue;
      final name = '${v['name'] ?? ''}';
      final locale = '${v['locale'] ?? ''}'.replaceAll('_', '-');
      if (name.isEmpty || !locale.toLowerCase().startsWith(prefix)) continue;
      if (!seen.add(name)) continue;
      list.add({'name': name, 'locale': locale});
    }
    // 점수 높은 순, 같으면 같은 지역(ko-KR) 먼저
    list.sort((a, b) {
      final d = voiceScore(b['name']!).compareTo(voiceScore(a['name']!));
      if (d != 0) return d;
      final ra = a['locale']!.toLowerCase() == lang ? 0 : 1;
      final rb = b['locale']!.toLowerCase() == lang ? 0 : 1;
      return ra.compareTo(rb);
    });
    return list;
  }

  Future<void> _applyVoice() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('audio_voice_${langOf(version)}');
    final list = await voices();
    if (list.isEmpty) {
      voiceName = null;
      return;
    }
    final pick = list.firstWhere((v) => v['name'] == saved, orElse: () => list.first);
    voiceName = pick['name'];
    try {
      await _tts?.setVoice(pick);
    } catch (_) {}
  }

  /// 목소리를 고르고 바로 들려준다 (읽는 중이면 지금 절을, 아니면 보기 문장을)
  Future<void> chooseVoice(Map<String, String> v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('audio_voice_${langOf(version)}', v['name']!);
    final tts = _tts ??= FlutterTts();
    voiceName = v['name'];
    try {
      await tts.setVoice(v);
    } catch (_) {}
    if (source != 'device') {
      // 기기 목소리를 고르면 녹음 목소리 대신 기기 목소리로
      if (usingRecorded) {
        await chooseSource('device');
        return;
      }
      source = 'device';
      await prefs.setString('audio_source', 'device');
    }
    notifyListeners();
    if (playing) {
      await _speakCurrent();
    } else {
      _gen++;
      await tts.stop();
      await tts.setLanguage(langOf(version));
      await tts.setVoice(v);
      await _applyRate();
      await tts.speak(_samples[langOf(version)] ?? '');
    }
  }

  /// 처음 상태(자동으로 가장 자연스러운 목소리)로
  Future<void> resetVoice() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('audio_voice_${langOf(version)}');
    final list = await voices();
    if (list.isNotEmpty) await chooseVoice(list.first);
    await prefs.remove('audio_voice_${langOf(version)}');
  }

  // flutter_tts 빠르기: 안드로이드·iOS는 0.5가 보통, 웹은 1.0이 보통
  Future<void> _applyRate() async {
    final base = kIsWeb ? 1.0 : 0.5;
    await _tts?.setSpeechRate((base * rate).clamp(0.1, kIsWeb ? 3.0 : 1.0));
  }

  /// 이 장을 [fromVerse]부터 읽는다
  Future<void> start({
    required String version,
    required String bookKey,
    required String bookName,
    required int chapter,
    required List<String> verses,
    int fromVerse = 1,
    String? heading, // 처음에 읽을 제목 (없으면 '창세기 1장.')
  }) async {
    await _init(version);
    final g = ++_gen;
    await _stopRecorded();
    this.bookKey = bookKey;
    this.chapter = chapter;
    _bookName = bookName;
    _verses = verses;
    if (await _tryRecorded(g, fromVerse)) return;
    if (g != _gen) return;    verse = fromVerse.clamp(1, verses.isEmpty ? 1 : verses.length);
    _heading = fromVerse <= 1 ? (heading ?? '$bookName $chapter장.') : '';
    active = true;
    await _speakCurrent();
  }

  // ── 녹음 파일 재생 ───────────────────────────────

  bool _recordedEligible() =>
      recordedAvailable && source != 'device' && version == 'korv' && !bookKey.startsWith('kids:');

  Future<bool> _tryRecorded(int g, int fromVerse) async {
    if (!_recordedEligible()) return false;
    final base = '$recordedBase/$source/$bookKey/$chapter';
    try {
      final res = await http.get(Uri.parse('$base.json')).timeout(const Duration(seconds: 8));
      if (g != _gen) return true; // 그 사이 다른 장을 열었음
      if (res.statusCode != 200) return false;
      final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      _marks = [for (final m in data['v'] as List) [for (final x in m as List) x as num]];
      if (_marks.isEmpty) return false;
      final player = _player ??= AudioPlayer();
      await player.setUrl('$base.mp3');
      if (g != _gen) return true;
      usingRecorded = true;
      voiceFailed = false;
      active = true;
      verse = fromVerse.clamp(1, _verses.isEmpty ? 1 : _verses.length);
      _posSub = player.positionStream.listen(_onPosition);
      _stateSub = player.playerStateStream.listen((s) {
        if (s.processingState == ProcessingState.completed) _onRecordedEnd(g);
        final p = s.playing && s.processingState != ProcessingState.completed;
        if (p != playing) {
          playing = p;
          notifyListeners();
        }
      });
      await player.setSpeed(rate);
      if (fromVerse > 1) await player.seek(_startOf(fromVerse));
      notifyListeners();
      unawaited(player.play());
      return true;
    } catch (e) {
      debugPrint('녹음 목소리를 못 불러옴 → 기기 목소리: $e');
      await _stopRecorded();
      return false;
    }
  }

  Duration _startOf(int v) {
    final m = _marks.firstWhere((m) => m[0] >= v, orElse: () => _marks.last);
    return Duration(milliseconds: (m[1] * 1000).round());
  }

  void _onPosition(Duration pos) {
    final s = pos.inMilliseconds / 1000 + 0.05;
    var v = verse;
    for (final m in _marks) {
      if (m[1] <= s) {
        v = m[0].toInt();
      } else {
        break;
      }
    }
    if (v != verse) {
      verse = v;
      if (sleepAt != null && DateTime.now().isAfter(sleepAt!)) {
        _clearSleep();
        _player?.pause();
      }
      notifyListeners();
    }
  }

  Future<void> _onRecordedEnd(int g) async {
    if (g != _gen || !usingRecorded) return;
    playing = false;
    if (sleepAtChapterEnd || (sleepAt != null && DateTime.now().isAfter(sleepAt!))) {
      _clearSleep();
      notifyListeners();
      return;
    }
    final moved = await onChapterEnd?.call(chapter) ?? false;
    if (!moved) notifyListeners();
  }

  Future<void> _stopRecorded() async {
    await _posSub?.cancel();
    await _stateSub?.cancel();
    _posSub = null;
    _stateSub = null;
    if (usingRecorded) await _player?.stop();
    usingRecorded = false;
    _marks = const [];
  }

  /// 녹음 목소리/기기 목소리 바꾸기. 듣는 중이면 지금 절부터 새 목소리로
  Future<void> chooseSource(String s) async {
    source = s;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('audio_source', s);
    notifyListeners();
    if (active && !bookKey.startsWith('kids:')) {
      final wasPlaying = playing;
      await start(
        version: version,
        bookKey: bookKey,
        bookName: _bookName,
        chapter: chapter,
        verses: _verses,
        fromVerse: verse < 1 ? 1 : verse,
      );
      if (!wasPlaying) await pause();
    }
  }

  // ── 기기 목소리(TTS) ─────────────────────────────

  Future<void> _speakCurrent() async {    if (_verses.isEmpty || verse < 1 || verse > _verses.length) return;
    final g = ++_gen;
    playing = true;
    voiceFailed = false;
    notifyListeners();
    await _tts?.stop();
    if (g != _gen) return;
    final text = _clean(_verses[verse - 1]);
    final say = _heading.isEmpty ? text : '$_heading $text';
    _heading = '';
    _spokeAt = DateTime.now();
    await _tts?.speak(say);
  }

  static String _clean(String s) => s
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll(RegExp(r'[\[\]{}]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  Future<void> _onDone(int g, {bool failed = false}) async {
    if (g != _gen || !playing) return;
    // 소리가 안 나는데 절과 장이 계속 넘어가지 않게, 세 절 이어지면 멈춘다
    if (failed || wasSilent(_verses[verse - 1], DateTime.now().difference(_spokeAt))) {
      if (++_silent >= 3) {
        verse = (verse - 2).clamp(1, _verses.length);
        _silent = 0;
        voiceFailed = true;
        await pause();
        return;
      }
    } else {
      _silent = 0;
    }
    if (sleepAt != null && DateTime.now().isAfter(sleepAt!)) {
      await pause();
      _clearSleep();
      return;
    }
    if (verse < _verses.length) {
      verse++;
      await _speakCurrent();
      return;
    }
    // 장 끝
    if (sleepAtChapterEnd) {
      _clearSleep();
      playing = false;
      notifyListeners();
      return;
    }
    final moved = await onChapterEnd?.call(chapter) ?? false;
    if (!moved) {
      playing = false;
      notifyListeners();
    }
  }

  Future<void> pause() async {
    if (usingRecorded) {
      await _player?.pause();
      playing = false;
      notifyListeners();
      return;
    }
    _gen++;
    playing = false;
    await _tts?.stop();
    notifyListeners();
  }

  Future<void> resume() async {
    if (!active) return;
    if (usingRecorded) {
      unawaited(_player?.play());
      return;
    }
    await _speakCurrent();
  }

  Future<void> jumpTo(int v) async {
    if (_verses.isEmpty) return;
    verse = v.clamp(1, _verses.length);
    if (usingRecorded) {
      await _player?.seek(_startOf(verse));
      notifyListeners();
      return;
    }
    if (playing) {
      await _speakCurrent();
    } else {
      notifyListeners();
    }
  }

  Future<void> next() => jumpTo(verse + 1);
  Future<void> previous() => jumpTo(verse - 1);

  Future<void> setRate(double r) async {
    rate = r;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('audio_rate', r);
    if (usingRecorded) {
      await _player?.setSpeed(r);
    } else {
      await _applyRate();
      if (playing) await _speakCurrent(); // 새 빠르기로 이 절부터 다시
    }
    notifyListeners();
  }

  /// 잠들기 타이머: [minutes]분 뒤 지금 절을 마치고 멈춤. 0 = 이 장 끝에서, null = 끄기
  void setSleep(int? minutes) {
    _clearSleep();
    if (minutes == 0) {
      sleepAtChapterEnd = true;
    } else if (minutes != null) {
      sleepMinutes = minutes;
      sleepAt = DateTime.now().add(Duration(minutes: minutes));
      // 남은 시간 글자를 바꿔 준다
      _sleepTimer = Timer.periodic(const Duration(seconds: 30), (_) => notifyListeners());
    }
    notifyListeners();
  }

  void _clearSleep() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    sleepAt = null;
    sleepMinutes = null;
    sleepAtChapterEnd = false;
  }

  bool get sleepOn => sleepAt != null || sleepAtChapterEnd;

  Future<void> stop() async {
    _gen++;
    await _stopRecorded();
    _clearSleep();
    playing = false;
    active = false;
    verse = 0;
    await _tts?.stop();
    notifyListeners();
  }
}
