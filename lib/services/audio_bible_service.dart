// lib/services/audio_bible_service.dart
//
// 음성 성경 — 기기에 들어 있는 음성 합성(TTS)으로 본문을 한 절씩 읽어 준다.
// 녹음 파일을 쓰지 않으므로 낭독 저작권 문제가 없고(본문은 공개 도메인 번역본),
// 인터넷 없이도 된다. 목소리는 기기(안드로이드·iOS·브라우저)가 가진 것을 쓴다.
//
// 설정 (SharedPreferences): 'audio_rate' 읽기 빠르기 (1.0 = 보통)

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AudioBible extends ChangeNotifier {
  AudioBible._();
  static final AudioBible instance = AudioBible._();

  static const rates = [0.8, 1.0, 1.2, 1.5];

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
  DateTime? sleepAt;    // 이때 멈춤
  bool sleepAtChapterEnd = false;
  Timer? _sleepTimer;

  int _gen = 0; // 멈춤·건너뛰기마다 올려서 이전 완료 신호를 무시

  /// 장 끝에 닿으면 부른다. true를 돌려주면 다음 장으로 넘어간 것(호출한 쪽이 start를 다시 부름)
  Future<bool> Function(int chapter)? onChapterEnd;

  Future<void> _init(String version) async {
    final tts = _tts ??= FlutterTts();
    if (!_ready) {
      final prefs = await SharedPreferences.getInstance();
      rate = prefs.getDouble('audio_rate') ?? 1.0;
      if (!kIsWeb) {
        await tts.awaitSpeakCompletion(false);
      }
      tts.setCompletionHandler(() => _onDone(_gen));
      tts.setErrorHandler((_) => _onDone(_gen));
      _ready = true;
    }
    await tts.setLanguage(switch (version) {
      'kjv' => 'en-US',
      'chiun' => 'zh-CN',
      _ => 'ko-KR',
    });
    await _applyRate();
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
    this.bookKey = bookKey;
    this.chapter = chapter;
    _verses = verses;
    verse = fromVerse.clamp(1, verses.isEmpty ? 1 : verses.length);
    _heading = fromVerse <= 1 ? (heading ?? '$bookName $chapter장.') : '';
    active = true;
    await _speakCurrent();
  }

  Future<void> _speakCurrent() async {
    if (_verses.isEmpty || verse < 1 || verse > _verses.length) return;
    final g = ++_gen;
    playing = true;
    notifyListeners();
    await _tts?.stop();
    if (g != _gen) return;
    final text = _clean(_verses[verse - 1]);
    final say = _heading.isEmpty ? text : '$_heading $text';
    _heading = '';
    await _tts?.speak(say);
  }

  static String _clean(String s) => s
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll(RegExp(r'[\[\]{}]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  Future<void> _onDone(int g) async {
    if (g != _gen || !playing) return;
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
    _gen++;
    playing = false;
    await _tts?.stop();
    notifyListeners();
  }

  Future<void> resume() async {
    if (!active) return;
    await _speakCurrent();
  }

  Future<void> jumpTo(int v) async {
    if (_verses.isEmpty) return;
    verse = v.clamp(1, _verses.length);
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
    await _applyRate();
    if (playing) await _speakCurrent(); // 새 빠르기로 이 절부터 다시
    notifyListeners();
  }

  /// 잠들기 타이머: [minutes]분 뒤 지금 절을 마치고 멈춤. 0 = 이 장 끝에서, null = 끄기
  void setSleep(int? minutes) {
    _clearSleep();
    if (minutes == 0) {
      sleepAtChapterEnd = true;
    } else if (minutes != null) {
      sleepAt = DateTime.now().add(Duration(minutes: minutes));
      _sleepTimer = Timer(Duration(minutes: minutes), notifyListeners);
    }
    notifyListeners();
  }

  void _clearSleep() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    sleepAt = null;
    sleepAtChapterEnd = false;
  }

  bool get sleepOn => sleepAt != null || sleepAtChapterEnd;

  Future<void> stop() async {
    _gen++;
    _clearSleep();
    playing = false;
    active = false;
    verse = 0;
    await _tts?.stop();
    notifyListeners();
  }
}
