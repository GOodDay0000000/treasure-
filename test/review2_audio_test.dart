// 음성 성경: 읽는 차례(건너뛰기·빈 절·멈춤·잠들기 타이머)를 진짜 음성 엔진 없이 본다.
// 엔진 노릇은 _Engine이 한다 — web: true면 flutter_tts 웹 구현처럼
//   · 읽는 중에 온 speak는 버리고  · stop()의 멈춘 신호(오류)는 조금 뒤에 온다.

import 'dart:async';

import 'package:bible_app/services/audio_bible_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _Engine {
  _Engine({this.web = false});
  final bool web;
  late AudioBible audio;
  final said = <String>[];
  final dropped = <String>[];
  int stops = 0;
  bool busy = false;
  bool _cancelling = false;
  DateTime now = DateTime(2026, 1, 1, 12);

  Future<void> speak(String text) async {
    if (web && busy) {
      dropped.add(text);
      return;
    }
    busy = true;
    said.add(text);
  }

  Future<void> stop() async {
    stops++;
    if (!busy) return;
    if (!web) {
      busy = false; // 기기 엔진: 바로 멈추고 완료 신호는 보내지 않음
      return;
    }
    if (_cancelling) return;
    _cancelling = true;
    Timer(const Duration(milliseconds: 5), () {
      _cancelling = false;
      busy = false;
      audio.debugEngineEvent(failed: true);
    });
  }

  /// 지금 절을 다 읽음 (3초 걸렸다고 친다)
  Future<void> finish() async {
    now = now.add(const Duration(seconds: 3));
    busy = false;
    audio.debugEngineEvent();
    await settle();
  }
}

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 150)); // 여러 시험이 함께 돌 때도 넉넉하게

(AudioBible, _Engine) make({bool web = false}) {
  final e = _Engine(web: web);
  final a = AudioBible.forTest(
      speak: e.speak, stop: e.stop, waitForCancel: web, now: () => e.now);
  e.audio = a;
  addTearDown(a.stop);
  return (a, e);
}

List<String> verses(int n) => [for (var i = 1; i <= n; i++) '$i절 말씀입니다 길게 적은 글'];

Future<void> start(AudioBible a, List<String> vs, {int from = 1, int chapter = 1}) => a.start(
      version: 'korv',
      bookKey: 'genesis',
      bookName: '창세기',
      chapter: chapter,
      verses: vs,
      fromVerse: from,
    );

void main() {
  test('차례대로 읽고 장 끝에서 다음 장을 부른다', () async {
    final (a, e) = make();
    final ends = <int>[];
    a.onChapterEnd = (c) async {
      ends.add(c);
      return false;
    };
    await start(a, verses(3));
    expect(e.said, ['창세기 1장. 1절 말씀입니다 길게 적은 글']);
    await e.finish();
    await e.finish();
    expect(a.verse, 3);
    expect(ends, isEmpty);
    await e.finish();
    expect(ends, [1]);
    expect(a.playing, isFalse);
    expect(e.said.length, 3);
  });

  test('웹: 읽는 중에 다음 절·앞 절·절 고르기를 눌러도 바로 그 절을 읽는다', () async {
    final (a, e) = make(web: true);
    final vs = verses(10);
    await start(a, vs, from: 3);
    expect(e.said.last, vs[2]);

    await a.next();
    await settle();
    expect(a.verse, 4);
    expect(e.said.last, vs[3]); // 4절을 건너뛰지 않는다
    expect(e.dropped, isEmpty);

    await a.previous();
    await settle();
    expect(a.verse, 3);
    expect(e.said.last, vs[2]);

    await a.jumpTo(8);
    await settle();
    expect(a.verse, 8);
    expect(e.said.last, vs[7]);

    // 한 절이 끝나기 전에 여러 번 눌러도 '목소리가 안 나온다'고 하지 않는다
    unawaited(a.next());
    unawaited(a.next());
    await settle();
    expect(a.verse, 10);
    expect(e.said.last, vs[9]);
    expect(a.voiceFailed, isFalse);
    expect(a.playing, isTrue);
    expect(e.dropped, isEmpty);

    // 그 절이 끝나면 다음으로 (멈춘 신호가 완료로 세어지지 않았음)
    await a.jumpTo(5);
    await settle();
    await e.finish();
    expect(a.verse, 6);
    expect(e.said.last, vs[5]);
  });

  test('웹: 멈춘 뒤 늦게 온 신호는 다음 절로 넘기지 않는다', () async {
    final (a, e) = make(web: true);
    final vs = verses(5);
    await start(a, vs, from: 2);
    await a.pause();
    await settle(); // 멈춘 신호가 이때 온다
    expect(a.verse, 2);
    expect(a.playing, isFalse);
    expect(e.said.length, 1);
    await a.resume();
    await settle();
    expect(a.verse, 2);
    expect(e.said.last, vs[1]);
    expect(e.said.length, 2);
  });

  test('읽는 중에 다른 장을 시작하면 앞 장의 완료 신호는 버린다', () async {
    final (a, e) = make();
    await start(a, verses(5), from: 2);
    final before = e.stops;
    await start(a, verses(4), chapter: 2);
    expect(e.stops, greaterThan(before)); // 읽던 것을 멈추고 시작
    expect(a.chapter, 2);
    expect(a.verse, 1);
    expect(e.said.last, startsWith('창세기 2장.'));
    await e.finish();
    expect(a.verse, 2);
  });

  test('빈 절(합쳐진 절)은 읽지도 기다리지도 않는다', () async {
    final (a, e) = make();
    final ends = <int>[];
    a.onChapterEnd = (c) async {
      ends.add(c);
      return false;
    };
    final vs = ['첫째 절 말씀입니다 길게', '', '   ', '넷째 절 말씀입니다 길게', ''];
    expect(() => a.isEmptyVerse(0), returnsNormally);
    await start(a, vs);
    expect(a.isEmptyVerse(2), isTrue);
    expect(a.isEmptyVerse(3), isTrue);
    expect(a.isEmptyVerse(4), isFalse);
    expect(a.isEmptyVerse(5), isTrue);
    await e.finish();
    expect(a.verse, 4); // 2·3절을 건너뜀
    expect(e.said.last, vs[3]);
    await e.finish(); // 마지막 5절이 빈 절 → 장 끝
    expect(ends, [1]);
    expect(a.playing, isFalse);
    expect(e.said.every((t) => t.trim().isNotEmpty), isTrue);
    expect(e.said.length, 2);
  });

  test('남은 절이 모두 빈 절이면 다음 절은 없다 (읽던 절을 처음부터 다시 읽지 않는다)', () async {
    final (a, e) = make();
    await start(a, ['첫째 절 말씀입니다 길게', '둘째 절 말씀입니다 길게', '']);
    expect(a.hasNextVerse, isTrue);
    await a.next();
    await settle();
    expect(a.verse, 2);
    expect(a.hasNextVerse, isFalse);
    final said = e.said.length;
    await a.next();
    await settle();
    expect(a.verse, 2);
    expect(e.said.length, said);
  });

  test('준비하는 사이에 잠깐 멈춤을 눌러도 펼쳐진 장을 읽는다', () async {
    final (a, e) = make();
    await start(a, verses(3), chapter: 1);
    final f = start(a, ['둘째 장 첫 절 말씀입니다 길게', '둘째 장 둘째 절 말씀입니다'], chapter: 2);
    await a.pause();
    await f;
    expect(a.chapter, 2);
    expect(a.verse, 1);
    await a.resume();
    await settle();
    expect(e.said.last, contains('둘째 장 첫 절'));
  });

  test('빈 절에서 시작하거나 빈 절로 가면 글 있는 절로 옮긴다', () async {
    final (a, e) = make();
    final vs = ['첫째 절 말씀입니다 길게', '', '셋째 절 말씀입니다 길게', ''];
    await start(a, vs, from: 2);
    expect(a.verse, 3);
    expect(e.said.last, vs[2]);

    // 마지막 절이 빈 절: 거기서 듣기를 누르면 그 앞 절부터
    await start(a, vs, from: 4);
    expect(a.verse, 3);
    expect(e.said.last, vs[2]);

    await a.previous(); // 2절은 비었으니 1절로
    expect(a.verse, 1);
    expect(e.said.last, vs[0]);
    await a.next(); // 2절은 비었으니 3절로
    expect(a.verse, 3);
    await a.jumpTo(2);
    expect(a.verse, 3);
    expect(e.said.every((t) => t.trim().isNotEmpty), isTrue);
  });

  test("'이 장이 끝나면' 타이머는 마지막 절이 빈 절이어도 풀린다", () async {
    final (a, e) = make();
    var called = 0;
    a.onChapterEnd = (c) async {
      called++;
      return false;
    };
    await start(a, ['첫째 절 말씀입니다 길게', '']);
    a.setSleep(0);
    await e.finish();
    expect(called, 0);
    expect(a.playing, isFalse);
    expect(a.sleepOn, isFalse);
  });

  test('준비하는 사이에 stop()이 불리면 읽기를 시작하지 않는다', () async {
    final (a, e) = make();
    final f = start(a, verses(3));
    await a.stop();
    await f;
    await settle();
    expect(e.said, isEmpty);
    expect(a.active, isFalse);
    expect(a.playing, isFalse);
    expect(a.verse, 0);
  });

  test('먼저 부른 start는 나중에 부른 start에 밀린다', () async {
    final (a, e) = make();
    final f1 = start(a, verses(3), chapter: 1);
    final f2 = start(a, verses(3), chapter: 2);
    await Future.wait([f1, f2]);
    expect(a.chapter, 2);
    expect(e.said.length, 1);
    expect(e.said.single, startsWith('창세기 2장.'));
  });

  test('녹음으로 재생 중이면 기기 목소리의 완료 신호로 다음 절을 읽지 않는다', () async {
    final (a, e) = make();
    await start(a, verses(5));
    a.usingRecorded = true; // 녹음이 재생을 맡은 뒤 남아 있던 절이 끝남
    await e.finish();
    expect(e.said.length, 1);
    expect(a.verse, 1);
    a.usingRecorded = false;
  });

  test('잠들기 타이머: 시간이 지나면 읽던 절을 마치고 멈춘다', () async {
    final (a, e) = make();
    await start(a, verses(5));
    a.setSleep(15);
    await e.finish();
    expect(a.verse, 2);
    e.now = e.now.add(const Duration(minutes: 16));
    await e.finish();
    expect(a.playing, isFalse);
    expect(a.sleepOn, isFalse);
    expect(a.verse, 2);
  });

  test('잠들기 타이머: 멈춰 둔 사이에 시간이 지났으면 지우고, 다시 틀면 계속 읽는다', () async {
    final (a, e) = make();
    await start(a, verses(5));
    a.setSleep(15);
    e.now = e.now.add(const Duration(minutes: 10));
    await a.pause();
    expect(a.sleepOn, isTrue); // 아직 안 지남
    e.now = e.now.add(const Duration(minutes: 20));
    await a.resume();
    expect(a.sleepOn, isFalse);
    expect(a.sleepAt, isNull);
    await e.finish();
    expect(a.playing, isTrue); // 한 절만 읽고 멈추지 않는다
    expect(a.verse, 2);
    await e.finish();
    expect(a.verse, 3);
  });

  test('소리가 안 나는 기기: 세 절이 이어서 바로 끝나면 멈추고 알린다', () async {
    final (a, e) = make();
    await start(a, verses(6));
    for (var i = 0; i < 3; i++) {
      e.busy = false;
      a.debugEngineEvent(); // 시간이 흐르지 않고 끝남
      await settle();
    }
    expect(a.voiceFailed, isTrue);
    expect(a.playing, isFalse);
    expect(a.verse, 1);
  });
}
