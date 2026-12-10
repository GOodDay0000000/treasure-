// lib/services/reading_history.dart
//
// 본문 '뒤로 가기' 기록 — 브라우저처럼 건너뛰기 직전에 보던 자리를 쌓는다.
// 참조·성경 전체·책갈피·주석 장 이동으로 건너뛸 때만 쌓고,
// 좌우로 넘기며 읽는 건 쌓지 않는다.
// 앱 메모리에만 두고, 홈에서 새로 본문을 열면 비운다 (BibleReadPage.keepHistory).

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
  ReadingHistory._();

  static const _max = 30;
  static final List<ReadingSpot> _stack = [];

  static bool get isEmpty => _stack.isEmpty;
  static ReadingSpot? get last => _stack.isEmpty ? null : _stack.last;

  static void push(ReadingSpot s) {
    // 같은 자리를 연달아 쌓지 않는다
    if (_stack.isNotEmpty && _stack.last.sameAs(s)) return;
    _stack.add(s);
    if (_stack.length > _max) _stack.removeAt(0);
  }

  static ReadingSpot? pop() => _stack.isEmpty ? null : _stack.removeLast();

  static void clear() => _stack.clear();
}
