// lib/utils/hangul.dart
//
// 한글 초성 검색 도우미. 'ㅅㅍ' → 시편, 'ㅁㅅ' → 모세

const _chosungTable = 'ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ';

/// 한글 음절을 초성으로 변환. 나머지 문자는 그대로 둔다.
String toChosung(String text) => text.runes.map((c) {
      if (c < 0xAC00 || c > 0xD7A3) return String.fromCharCode(c);
      return _chosungTable[(c - 0xAC00) ~/ 588];
    }).join();

/// 검색어가 초성(ㄱ~ㅎ)으로만 이루어졌는지.
bool isChosungQuery(String query) =>
    query.isNotEmpty && query.runes.every((c) => _chosungTable.runes.contains(c));
