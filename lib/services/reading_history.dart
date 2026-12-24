// lib/services/reading_history.dart
//
// 본문 '뒤로 가기' 기록 — 브라우저처럼 건너뛰기 직전에 보던 자리를 쌓는다.
// 참조·성경 전체·책갈피·주석 장 이동으로 건너뛸 때만 쌓고,
// 좌우로 넘기며 읽는 건 쌓지 않는다.
// 앱 메모리에만 둔다. 기록은 본문 화면 한 줄기마다 따로 —
// 건너뛰어 열린 본문(BibleReadPage.keepHistory)은 앞 화면의 기록을 물려받고,
// 홈·검색 등 바깥에서 새로 연 본문은 빈 기록으로 시작한다.
// (예전엔 앱 전체가 하나를 같이 써서, 본문 위에 다른 본문이 열리면 아래 본문의 기록이 지워졌다)

class ReadingSpot {
  final String bookKey;
  final int chapter;
  final int verse;
  const ReadingSpot({
    required this.bookKey,
    required this.chapter,
    required this.verse,
  });

  bool sameAs(ReadingSpot o) =>
      o.bookKey == bookKey && o.chapter == chapter && o.verse == verse;
}

class ReadingHistory {
  static const _max = 30;
  final List<ReadingSpot> _stack = [];

  bool get isEmpty => _stack.isEmpty;
  ReadingSpot? get last => _stack.isEmpty ? null : _stack.last;

  void push(ReadingSpot s) {
    // 같은 자리를 연달아 쌓지 않는다
    if (_stack.isNotEmpty && _stack.last.sameAs(s)) return;
    _stack.add(s);
    if (_stack.length > _max) _stack.removeAt(0);
  }

  ReadingSpot? pop() => _stack.isEmpty ? null : _stack.removeLast();

  void clear() => _stack.clear();
}
