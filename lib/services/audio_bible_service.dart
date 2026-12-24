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
  AudioBible._({
    Future<void> Function(String text)? speak,
    Future<void> Function()? stop,
    bool? waitForCancel,
    DateTime Function()? now,
  })  : _testSpeak = speak,
        _testStop = stop,
        _waitCancel = waitForCancel ?? kIsWeb,
        _now = now ?? DateTime.now;
  static final AudioBible instance = AudioBible._();

  /// 시험용: 진짜 음성 엔진 없이 읽는 차례만 본다. [speak]·[stop]이 엔진 노릇을 하고,
  /// 절이 끝난 신호는 [debugEngineEvent]로 준다. [waitForCancel]은 웹처럼 멈춘 신호를 기다리게 한다.
  @visibleForTesting
  factory AudioBible.forTest({
    required Future<void> Function(String text) speak,
    required Future<void> Function() stop,
    bool waitForCancel = false,
    DateTime Function()? now,
  }) =>
      AudioBible._(speak: speak, stop: stop, waitForCancel: waitForCancel, now: now);

  final Future<void> Function(String text)? _testSpeak;
  final Future<void> Function()? _testStop;
  final DateTime Function() _now;

  /// 웹 음성 엔진은 멈춘 신호(end/error)가 오기 전에 한 speak를 버린다 → 멈춘 뒤 그 신호를 기다렸다가 읽는다
  final bool _waitCancel;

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
  int _uttGen = -1;       // 엔진에 넘긴 글을 읽기 시작할 때의 _gen (완료 신호는 이것과 견준다)
  bool _uttering = false; // 엔진에 넘긴 글의 완료·오류 신호가 아직 안 옴
  Completer<void>? _cancelWait;
  bool _turning = false;  // 장 끝에서 다음 장으로 넘기는 중

  /// 장 끝에 닿으면 부른다. true를 돌려주면 다음 장으로 넘어간 것(호출한 쪽이 start를 다시 부름)
  Future<bool> Function(int chapter)? onChapterEnd;

  int get verseCount => _verses.length;
  bool isEmptyVerse(int v) => v < 1 || v > _verses.length || _clean(_verses[v - 1]).isEmpty;

  /// [from]부터(뒤로 가는 중이면 거꾸로) 읽을 글이 있는 첫 절. 없으면 null.
  /// 빈 절(앞뒤 절에 합쳐진 절)은 읽지도 기다리지도 않는다.
  int? _speakable(int from, {bool back = false}) {
    for (var v = from; v >= 1 && v <= _verses.length; v += back ? -1 : 1) {
      if (!isEmptyVerse(v)) return v;
    }
    return null;
  }

  /// 듣기 전에 지난번에 고른 빠르기·목소리를 불러 둔다 (재생목록 아래 설정 줄)
  Future<void> prepare(String version) async {
    if (active) return;
    await _init(version);
    notifyListeners();
  }

  Future<void> _init(String version) async {
    if (_testSpeak != null) {
      this.version = version;
      return;
    }
    final tts = _tts ??= FlutterTts();
    if (!_ready) {
      final prefs = await SharedPreferences.getInstance();
      rate = prefs.getDouble('audio_rate') ?? 1.0;
      source = prefs.getString('audio_source') ?? 'M5';
      if (!kIsWeb) {
        await tts.awaitSpeakCompletion(false);
      }
      tts.setCompletionHandler(() => _onEngineEvent());
      tts.setErrorHandler((_) => _onEngineEvent(failed: true));
      _ready = true;
    }
    this.version = version;
    await tts.setLanguage(langOf(version));
    await _applyVoice();
    await _applyRate();
  }

  // ── 음성 엔진 ────────────────────────────────────

  /// 엔진이 '다 읽음'(또는 오류)을 알려 옴. 그 글을 읽기 시작할 때의 세대로 견준다 —
  /// 멈추거나 건너뛴 뒤에 늦게 온 신호가 지금 절의 완료로 잘못 읽히지 않게.
  void _onEngineEvent({bool failed = false}) {
    final g = _uttGen;
    _uttGen = -1;
    _uttering = false;
    _cancelWait?.complete();
    _cancelWait = null;
    _onDone(g, failed: failed);
  }

  @visibleForTesting
  void debugEngineEvent({bool failed = false}) => _onEngineEvent(failed: failed);

  Future<void> _engineStop() async {
    final t = _testStop;
    if (t != null) {
      await t();
    } else {
      await _tts?.stop();
    }
  }

  /// 읽던 것을 멈춘다. 웹에서는 멈춘 신호가 올 때까지 잠깐 기다린다 (안 그러면 바로 다음 speak가 버려진다)
  Future<void> _stopEngine() async {
    await _engineStop();
    if (!_waitCancel) {
      _uttering = false;
      return;
    }
    for (var i = 0; i < 3 && _uttering; i++) {
      final c = _cancelWait ??= Completer<void>();
      await c.future.timeout(const Duration(milliseconds: 350), onTimeout: () {});
      if (_uttering) await _engineStop(); // 아직 읽기 시작 전이라 멈춤이 안 먹었을 수 있음
    }
    _uttering = false;
    _cancelWait = null;
  }

  /// [text]를 읽게 한다. [g] = 이 글을 읽기 시작할 때의 세대 (-1이면 완료 신호를 쓰지 않음)
  Future<void> _utter(String text, int g) async {
    if (text.trim().isEmpty) return; // 빈 글은 엔진에 넘기지 않는다 (웹은 아무 신호도 안 줌)
    _uttering = true;
    _uttGen = g;
    _spokeAt = _now();
    final t = _testSpeak;
    if (t != null) {
      await t(text);
    } else {
      await _tts?.speak(text);
    }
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
      final g = ++_gen;
      await _stopEngine();
      if (g != _gen) return;
      await tts.setLanguage(langOf(version));
      await tts.setVoice(v);
      await _applyRate();
      if (g != _gen) return;
      await _utter(_samples[langOf(version)] ?? '', -1);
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
    // 세대는 맨 먼저 잡는다 — 준비(_init)하는 사이에 stop()이 불리면 읽기를 시작하지 않게
    final g = ++_gen;
    // 어느 장인지는 바로 적어 둔다 — 준비하는 사이에 '잠깐 멈춤'을 눌러도, 다시 재생하면 화면에 펼쳐진 이 장을 읽게
    if (!usingRecorded) {
      this.bookKey = bookKey;
      this.chapter = chapter;
      _bookName = bookName;
      _verses = verses;
      final first = fromVerse.clamp(1, verses.isEmpty ? 1 : verses.length);
      verse = _speakable(first) ?? _speakable(first, back: true) ?? first;
      _heading = '';
    }
    await _init(version);
    if (g != _gen) return;
    if (!playing && !_turning) _dropExpiredSleep();
    // 기기 목소리가 읽던 절을 멈춘다 (녹음 목소리로 넘어갈 때 두 목소리가 겹치지 않게)
    await _stopEngine();
    if (g != _gen) return;
    await _stopRecorded();
    if (g != _gen) return;
    this.bookKey = bookKey;
    this.chapter = chapter;
    _bookName = bookName;
    _verses = verses;
    if (await _tryRecorded(g, fromVerse)) return;
    if (g != _gen) return;
    final want = fromVerse.clamp(1, verses.isEmpty ? 1 : verses.length);
    // 빈 절에서 시작하면 그 뒤(없으면 앞)의 글 있는 절부터
    verse = _speakable(want) ?? _speakable(want, back: true) ?? want;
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
        // 끝까지 재생한 그 순간에만 (끝난 뒤 멈춤으로 돌려 둘 때 또 불리면 잠들기 타이머가 무시되고 다음 장으로 넘어간다)
        if (s.playing && s.processingState == ProcessingState.completed) _onRecordedEnd(g);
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
      if (sleepAt != null && _now().isAfter(sleepAt!)) {
        _clearSleep();
        _player?.pause();
      }
      notifyListeners();
    }
  }

  Future<void> _onRecordedEnd(int g) async {
    if (g != _gen || !usingRecorded) return;
    playing = false;
    if (sleepAtChapterEnd || (sleepAt != null && _now().isAfter(sleepAt!))) {
      _clearSleep();
      await _parkRecorded(g);
      notifyListeners();
      return;
    }
    var moved = false;
    _turning = true;
    try {
      moved = await onChapterEnd?.call(chapter) ?? false;
    } finally {
      _turning = false;
    }
    if (!moved) {
      await _parkRecorded(g);
      notifyListeners();
    }
  }

  /// 끝까지 재생한 플레이어는 '재생 중'으로 남아 있어 play()가 먹지 않는다 → 멈춤으로 돌려 둔다
  Future<void> _parkRecorded(int g) async {
    if (g != _gen || !usingRecorded) return;
    try {
      await _player?.pause();
    } catch (_) {}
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

  Future<void> _speakCurrent() async {
    if (usingRecorded || _verses.isEmpty || verse < 1 || verse > _verses.length) return;
    final g = ++_gen;
    // 빈 절은 읽지 않고 다음 글 있는 절로. 끝까지 비었으면 장 끝으로 친다
    final v = _speakable(verse);
    if (v != null) verse = v;
    playing = true;
    voiceFailed = false;
    notifyListeners();
    await _stopEngine();
    if (g != _gen) return;
    if (v == null) {
      await _chapterEnd();
      return;
    }
    final text = _clean(_verses[verse - 1]);
    final say = _heading.isEmpty ? text : '$_heading $text';
    _heading = '';
    await _utter(say, g);
  }

  static String _clean(String s) => s
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll(RegExp(r'[\[\]{}]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  Future<void> _onDone(int g, {bool failed = false}) async {
    // 녹음으로 재생 중이면 기기 목소리의 완료 신호는 쓰지 않는다
    if (g != _gen || !playing || usingRecorded) return;
    if (verse < 1 || verse > _verses.length) return;
    // 소리가 안 나는데 절과 장이 계속 넘어가지 않게, 세 절 이어지면 멈춘다
    if (failed || wasSilent(_verses[verse - 1], _now().difference(_spokeAt))) {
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
    if (sleepAt != null && _now().isAfter(sleepAt!)) {
      await pause();
      _clearSleep();
      return;
    }
    // 다음 글 있는 절 (빈 절은 건너뜀)
    final n = _speakable(verse + 1);
    if (n != null) {
      verse = n;
      await _speakCurrent();
      return;
    }
    await _chapterEnd();
  }

  Future<void> _chapterEnd() async {
    if (sleepAtChapterEnd) {
      _clearSleep();
      playing = false;
      notifyListeners();
      return;
    }
    final g = _gen;
    var moved = false;
    _turning = true;
    try {
      moved = await onChapterEnd?.call(chapter) ?? false;
    } finally {
      _turning = false;
    }
    if (!moved && g == _gen) {
      playing = false;
      notifyListeners();
    }
  }

  /// 멈춰 둔 사이에 잠들기 시간이 지났으면 타이머를 지운다 (다시 틀었을 때 한 절만 읽고 멈추지 않게)
  void _dropExpiredSleep() {
    if (sleepAt != null && _now().isAfter(sleepAt!)) _clearSleep();
  }

  Future<void> pause() async {
    _dropExpiredSleep();
    if (usingRecorded) {
      await _player?.pause();
      playing = false;
      notifyListeners();
      return;
    }
    _gen++;
    playing = false;
    await _engineStop();
    notifyListeners();
  }

  Future<void> resume() async {
    if (!active) return;
    if (!playing) _dropExpiredSleep();
    if (usingRecorded) {
      final p = _player;
      // 끝까지 재생한 뒤에는 자리가 끝에 있다 → 지금 절로 되돌린 다음 재생
      if (p != null && p.processingState == ProcessingState.completed) {
        await p.pause();
        await p.seek(_startOf(verse));
      }
      unawaited(p?.play());
      return;
    }
    await _speakCurrent();
  }

  /// [v]절로. 빈 절이면 그 뒤([back]이면 그 앞)의 글 있는 절로 간다
  Future<void> jumpTo(int v, {bool back = false}) async {
    if (_verses.isEmpty) return;
    final want = v.clamp(1, _verses.length);
    verse = _speakable(want, back: back) ?? _speakable(want, back: !back) ?? want;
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

  /// 이 장에 더 읽을 절이 남았는가 (남은 절이 모두 빈 절이면 없다)
  bool get hasNextVerse => verse < _verses.length && _speakable(verse + 1) != null;

  Future<void> next() async {
    if (hasNextVerse) await jumpTo(verse + 1);
  }
  Future<void> previous() => jumpTo(verse - 1, back: true);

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
      sleepAt = _now().add(Duration(minutes: minutes));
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
    await _engineStop();
    notifyListeners();
  }
}
