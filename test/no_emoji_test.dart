// 화면에 이모지를 쓰지 않는다 — 웹에서 몇 초 동안 빈 네모로 보이고 폰마다 모양이 달라서.
// 그림이 필요하면 보물 아이콘 TIcon(TG.이름) (lib/pages/sheets/treasure_icons.dart) 을 쓴다.
// lib 아래 모든 .dart 파일에서 // 주석 밖의 이모지 글자를 찾아 파일:줄로 알려 준다.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 이모지 범위 안에 있지만 앱이 일부러 글자로 쓰는 기호 (까닭과 함께).
/// 여기에 더하기 전에 TIcon 으로 그릴 수 없는지 먼저 본다.
const allowed = <int, String>{};

bool isEmoji(int c) =>
    c == 0x25B6 || c == 0x25C0 || (c >= 0x2B05 && c <= 0x2B07) || c == 0x2B1B || c == 0x2B1C ||
    c == 0x203C || c == 0x2049 || c == 0x200D || c == 0x20E3 ||
    (c >= 0x1F000 && c <= 0x1FAFF) || // 그림 이모지 · 국기(0x1F1E6–0x1F1FF) 포함
    (c >= 0x2600 && c <= 0x27BF) || // 여러 기호 · 딩벳
    (c >= 0x231A && c <= 0x23FF) || // 시계 · 모래시계 · 재생 단추
    c == 0x2B50 || c == 0x2B55 || // 별 · 동그라미
    c == 0xFE0F; // 이모지 모양으로 바꾸는 꼬리표

/// 문자열 밖의 // 부터 줄 끝까지를 잘라 낸다 ('https://…' 같은 문자열 안의 // 는 남김).
String stripLineComment(String line) {
  String? quote;
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (quote != null) {
      if (ch == r'\') {
        i++;
      } else if (ch == quote) {
        quote = null;
      }
    } else if (ch == "'" || ch == '"') {
      quote = ch;
    } else if (ch == '/' && i + 1 < line.length && line[i + 1] == '/') {
      return line.substring(0, i);
    }
  }
  return line;
}

List<String> emojiIn(String line) => [
      for (final c in stripLineComment(line).runes)
        if (isEmoji(c) && !allowed.containsKey(c))
          'U+${c.toRadixString(16).toUpperCase().padLeft(4, '0')}',
    ];

void main() {
  test('찾는 규칙이 맞다', () {
    expect(emojiIn("Text('\u{1F4D6} 성경')"), ['U+1F4D6']);
    expect(emojiIn("Text('\u270F\uFE0F 직접 만들기')"), ['U+270F', 'U+FE0F']);
    expect(emojiIn("ko('한국어', '\u{1F1F0}\u{1F1F7}')"), ['U+1F1F0', 'U+1F1F7']);
    expect(emojiIn("Text('\u2B50')"), ['U+2B50']);
    expect(emojiIn("Text('\u23F0')"), ['U+23F0']);
    expect(emojiIn("Text('← 창세기 1:29 → · – 달성')"), isEmpty);
    expect(emojiIn("Text('\u2713 달성')"), ['U+2713']);
    expect(emojiIn("final a = 1; // \u{1F525} 주석은 괜찮음"), isEmpty);
    expect(emojiIn("open('https://a.b/\u{1F525}')"), ['U+1F525']);
  });

  test('lib 안에 이모지가 없다', () {
    final found = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    expect(files, isNotEmpty);
    for (final f in files) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final hit = emojiIn(lines[i]);
        if (hit.isNotEmpty) {
          found.add('${f.path.replaceAll(r'\', '/')}:${i + 1}  ${hit.join(' ')}');
        }
      }
    }
    expect(found, isEmpty,
        reason: '이모지 대신 TIcon(TG.이름)을 쓰세요 (${found.length}곳):\n${found.join('\n')}');
  });
}
