// 보물 아이콘 — 둥근 선 + 금빛 한 획. 로고(남색 닻 + 금빛 별)와 같은 두 색 원칙.
// 24칸 격자에 직접 그린 것이라 밖에서 가져온 그림이 없다.
//   l 선 · k 채움 · a 금빛 선 · d 금빛 채움 · s 골랐을 때 옅게 채울 모양
import 'package:flutter/material.dart';

enum TG {
  bible, find, sail, compass, listen, commentary, ribbon, more, memo, alpha, books,
  kids, person, pen, text, margin, meditate, help, verses, speed, voice, moon, sun,
  copy, link, hymn, share, card, gear,
  // 어린이 성경
  star, starOn, heart, talk, pray, pause, play, textUp, textDown, check,
  // 이모지를 대신하는 그림 (트래커 · 도움말 · 배경 백과)
  photo, tap, anchor, flame, flag, dove, cross, scroll, crown, medal, calendar, bolt,
  menorah, column, temple, mountain, wave,
}

const _star5 = 'M12 3.8 L14.4 9 L20.1 9.7 L15.9 13.6 L17 19.3 L12 16.5 L7 19.3 L8.1 13.6 L3.9 9.7 L9.6 9 Z';

const _star4 = 'M12 6.2 Q12 9 14.8 9 Q12 9 12 11.8 Q12 9 9.2 9 Q12 9 12 6.2 Z';
const _star = 'M{x} {t} Q{x} {y} {r} {y} Q{x} {y} {x} {b} Q{x} {y} {l} {y} Q{x} {y} {x} {t} Z';
String _s(double x, double y, double r) => _star
    .replaceAll('{x}', '$x').replaceAll('{y}', '$y')
    .replaceAll('{t}', '${y - r}').replaceAll('{b}', '${y + r}')
    .replaceAll('{l}', '${x - r}').replaceAll('{r}', '${x + r}');

// 'o x y r' = 동그라미, 'b x y w h r' = 둥근 네모
final Map<TG, List<(String, String)>> _glyphs = {
  TG.bible: [
    ('sl', 'M12 6.6 C10 5 7 4.4 3.6 4.7 V18 C7 17.7 10 18.3 12 19.9 C14 18.3 17 17.7 20.4 18 V4.7 C17 4.4 14 5 12 6.6 Z'),
    ('l', 'M12 6.6 V19.9'),
    ('a', 'M15.2 5.4 V11.6 L16.8 10.2 L18.4 11.6 V4.8'),
  ],
  TG.find: [
    ('sl', 'o 10.6 10.6 6.8'),
    ('l', 'M15.7 15.7 L20.4 20.4'),
    ('d', _s(10.6, 10.6, 3.6)),
  ],
  TG.sail: [
    ('sl', 'M3.4 15.4 H20.6 C19.8 18.2 17.8 20 15.2 20 H8.8 C6.2 20 4.2 18.2 3.4 15.4 Z'),
    ('sl', 'M12.4 3.8 C16.4 5.8 18.6 8.8 19 12.2 H12.4 Z'),
    ('a', 'M9.2 7 L5.4 12.2 H9.2 Z'),
  ],
  TG.share: [
    ('sl', 'M4.4 9.2 C4.4 6.6 6.4 4.8 9 4.8 H15 C17.6 4.8 19.6 6.6 19.6 9.2 V12 C19.6 14.6 17.6 16.4 15 16.4 H11.6 L7.2 20 V16.2 C5.4 15.6 4.4 14 4.4 12 Z'),
    ('a', 'M12 8 V13.2 M10 9.9 H14'),
  ],
  TG.card: [
    ('sl', 'b 4.2 4.2 15.6 15.6 3.2'),
    ('l', 'M8.2 13.6 H15.8 M9.8 16.4 H14.2'),
    ('d', _star4),
  ],
  TG.gear: [
    ('l', 'M12 2.8 V5.2 M12 18.8 V21.2 M2.8 12 H5.2 M18.8 12 H21.2 M5.5 5.5 L7.2 7.2 M16.8 16.8 L18.5 18.5 M5.5 18.5 L7.2 16.8 M16.8 7.2 L18.5 5.5'),
    ('sl', 'o 12 12 5.4'),
    ('d', 'o 12 12 1.9'),
  ],
  TG.compass: [
    ('sl', 'o 12 12 8.6'),
    ('d', 'M16 8 L13.5 13.5 L8 16 L10.5 10.5 Z'),
  ],
  TG.listen: [
    ('l', 'M4.6 14.6 V12.4 C4.6 8 7.8 4.4 12 4.4 C16.2 4.4 19.4 8 19.4 12.4 V14.6'),
    ('sl', 'b 3.6 13.4 4 6.4 1.9'),
    ('sl', 'b 16.4 13.4 4 6.4 1.9'),
    ('a', 'M10.2 13.2 V15.8 M12 11.6 V17.4 M13.8 13.2 V15.8'),
  ],
  TG.commentary: [
    ('sl', 'b 4.4 3.8 15.2 16.4 3'),
    ('l', 'M8.2 8.4 H15.8 M8.2 12 H15.8'),
    ('a', 'M8.2 15.6 H12.4'),
  ],
  TG.ribbon: [
    ('sl', 'M8.4 3.8 H15.6 C16.8 3.8 17.8 4.8 17.8 6 V20.2 L12 15.8 L6.2 20.2 V6 C6.2 4.8 7.2 3.8 8.4 3.8 Z'),
    ('a', 'M12 6.8 V12.2 M10 8.6 H14'),
  ],
  TG.more: [('k', 'o 5.6 12 1.6'), ('d', 'o 12 12 1.6'), ('k', 'o 18.4 12 1.6')],
  TG.memo: [
    ('sl', 'M12.4 4.6 H7.2 C5.6 4.6 4.4 5.8 4.4 7.4 V16.8 C4.4 18.4 5.6 19.6 7.2 19.6 H16.6 C18.2 19.6 19.4 18.4 19.4 16.8 V11.6'),
    ('a', 'M9.8 14.2 L10.4 11.2 L17.6 4 C18.3 3.3 19.3 3.3 20 4 C20.7 4.7 20.7 5.7 20 6.4 L12.8 13.6 Z'),
  ],
  TG.alpha: [
    ('l', 'M18.4 5.6 C16.8 10.6 13.6 16.4 9 16.4 C6 16.4 4.2 14 4.2 11 C4.2 8 6 5.6 9 5.6 C13.6 5.6 15 12 19.4 16.4'),
    ('a', 'M6.6 20 H17.4'),
  ],
  TG.books: [
    ('sl', 'b 3.6 4.6 4.8 15 1.3'),
    ('sl', 'b 8.4 4.6 4.8 15 1.3'),
    ('a', 'M14.8 6.4 L18 5.6 L21 18.6 L17.8 19.4 Z'),
  ],
  TG.kids: [
    ('sl', 'o 12 12.8 7.8'),
    ('l', 'M12 5 C11.8 3.4 13 2.6 14.2 3.2'),
    ('k', 'o 9.2 11.6 1.1'), ('k', 'o 14.8 11.6 1.1'),
    ('a', 'M8.8 15 C10.2 17.2 13.8 17.2 15.2 15'),
  ],
  TG.person: [
    ('sl', 'o 12 8 3.9'),
    ('sl', 'M4.6 20 C5 16.2 8 14.4 12 14.4 C16 14.4 19 16.2 19.4 20'),
  ],
  TG.pen: [
    ('sl', 'M4.2 19.8 L5.2 15.4 L15.6 5 C16.6 4 18 4 19 5 C20 6 20 7.4 19 8.4 L8.6 18.8 Z'),
    ('a', 'M13.4 7.2 L16.8 10.6'),
  ],
  TG.text: [
    ('l', 'M3.2 18.4 L8 5.6 L12.8 18.4 M4.9 14 H11.1'),
    ('a', 'o 17.2 15.2 3.1'), ('a', 'M20.3 11.8 V18.4'),
  ],
  TG.margin: [
    ('sl', 'M14.6 4 H7 C5.6 4 4.4 5.2 4.4 6.6 V17.4 C4.4 18.8 5.6 20 7 20 H14.6 Z'),
    ('a', 'M18.4 4.8 C20.4 7 17 9 18.8 11.6 C20.4 14 17.2 15.6 18.8 19'),
  ],
  TG.meditate: [
    ('sl', 'b 4.6 7.6 14.8 8.8 2.8'),
    ('a', 'M9.4 4.8 L12 2.8 L14.6 4.8'),
    ('l', 'M9.4 19.2 L12 21.2 L14.6 19.2'),
  ],
  TG.help: [
    ('sl', 'o 12 12 8.6'),
    ('l', 'M9.5 9.8 C9.5 8.2 10.6 7.3 12 7.3 C13.4 7.3 14.5 8.2 14.5 9.6 C14.5 11.4 12 11.5 12 13.4'),
    ('d', 'o 12 16.5 1.25'),
  ],
  TG.verses: [
    ('l', 'M9.8 6.4 H19.8 M9.8 12 H19.8 M9.8 17.6 H19.8'),
    ('d', 'o 5.2 6.4 1.5'), ('d', 'o 5.2 12 1.5'), ('d', 'o 5.2 17.6 1.5'),
  ],
  TG.speed: [
    ('l', 'M5 18 C2.6 13.6 3.8 8.6 7.6 6.2 C11 4.1 15.4 4.5 18.2 7.4 C20.9 10.2 21.1 14.5 19 18'),
    ('a', 'M12 14 L16.2 9.4'), ('k', 'o 12 14 1.6'),
  ],
  TG.voice: [
    ('sl', 'b 8.7 3.2 6.6 11 3.3'),
    ('l', 'M5.2 11.4 C5.2 15.4 8.2 17.6 12 17.6 C15.8 17.6 18.8 15.4 18.8 11.4'),
    ('a', 'M12 17.6 V20.8 M9.2 20.8 H14.8'),
  ],
  TG.moon: [
    ('sl', 'M19.4 14.4 C18.4 14.9 17.3 15.1 16.1 15.1 C12 15.1 8.8 11.9 8.8 7.9 C8.8 6.5 9.2 5.2 9.9 4.1 C6.4 5 3.9 8.1 3.9 11.8 C3.9 16.3 7.6 20 12.1 20 C15.5 20 18.3 17.7 19.4 14.4 Z'),
    ('d', _s(4.6, 4.6, 2.2)),
  ],
  TG.sun: [
    ('sl', 'o 12 12 4.2'),
    ('a', 'M12 3 V4.8 M12 19.2 V21 M3 12 H4.8 M19.2 12 H21 M5.6 5.6 L6.9 6.9 M17.1 17.1 L18.4 18.4 M18.4 5.6 L17.1 6.9 M6.9 17.1 L5.6 18.4'),
  ],
  TG.copy: [
    ('sl', 'b 8.2 8.2 11.6 11.6 2.8'),
    ('a', 'M15.4 4.2 H7 C5.4 4.2 4.2 5.4 4.2 7 V15.4'),
  ],
  TG.link: [
    ('sl', 'b 3.6 9.2 6 5.8 1.8'),
    ('l', 'M9.6 12.1 H12 M12 6.9 V17.3 M12 6.9 H14.4 M12 17.3 H14.4'),
    ('a', 'b 14.4 4.2 6 5.4 1.8'), ('a', 'b 14.4 14.6 6 5.4 1.8'),
  ],
  TG.hymn: [
    ('l', 'M9.6 17.2 V6 L19 4 V15.2'),
    ('sl', 'o 7 17.2 2.6'),
    ('d', 'o 16.4 15.2 2.6'),
  ],
  TG.star: [('sl', _star5), ('d', 'o 12 12.2 1.7')],
  TG.starOn: [('d', _star5), ('a', _star5)],
  TG.heart: [
    ('sl', 'M12 19.6 C6 15.4 3.6 12.2 3.6 8.8 C3.6 6.2 5.6 4.4 8 4.4 C9.6 4.4 11.1 5.2 12 6.6 C12.9 5.2 14.4 4.4 16 4.4 C18.4 4.4 20.4 6.2 20.4 8.8 C20.4 12.2 18 15.4 12 19.6 Z'),
    ('a', 'M8.4 7.4 C7.2 7.6 6.5 8.6 6.6 9.8'),
  ],
  TG.talk: [
    ('sl', 'M4.4 9.2 C4.4 6.6 6.4 4.8 9 4.8 H15 C17.6 4.8 19.6 6.6 19.6 9.2 V12 C19.6 14.6 17.6 16.4 15 16.4 H11.6 L7.2 20 V16.2 C5.4 15.6 4.4 14 4.4 12 Z'),
    ('d', 'o 8.6 10.6 1.15'), ('d', 'o 12 10.6 1.15'), ('d', 'o 15.4 10.6 1.15'),
  ],
  // 모은 두 손: 손끝이 둘로 보이게 가운데를 띄우고, 아래로 벌어지는 금빛 소매
  TG.pray: [
    ('sl', 'M11.4 4.4 C10.5 3.2 9 3.7 8.8 5.1 L7.7 11.9 C7.5 13.2 8.2 14.2 9.4 14.6 L11.4 15.2 Z'),
    ('sl', 'M12.6 4.4 C13.5 3.2 15 3.7 15.2 5.1 L16.3 11.9 C16.5 13.2 15.8 14.2 14.6 14.6 L12.6 15.2 Z'),
    ('a', 'M9.4 17.4 L5.6 20.8 M7 16 L3.8 18.8 M14.6 17.4 L18.4 20.8 M17 16 L20.2 18.8'),
  ],
  TG.pause: [('k', 'b 6.4 5 4 14 1.7'), ('d', 'b 13.6 5 4 14 1.7')],
  TG.play: [
    ('sl', 'M9 5.6 C9 4.8 9.9 4.3 10.6 4.8 L19.4 11 C20.1 11.5 20.1 12.5 19.4 13 L10.6 19.2 C9.9 19.7 9 19.2 9 18.4 Z'),
    ('a', 'M4.6 8 V16'),
  ],
  TG.textUp: [
    ('l', 'M3.4 18.8 L8.8 5 L14.2 18.8 M5.3 14 H12.3'),
    ('a', 'M18.6 6 V12 M15.6 9 H21.6'),
  ],
  TG.textDown: [
    ('l', 'M4.6 18.8 L8.8 8.4 L13 18.8 M6.1 15 H11.5'),
    ('a', 'M15.6 9 H21.6'),
  ],
  TG.check: [
    ('sl', 'o 12 12 8.6'),
    ('a', 'M8 12.4 L11 15.2 L16.2 9.2'),
  ],
  // ── 이모지를 대신하는 그림 ──
  TG.photo: [
    ('sl', 'b 3.4 7 17.2 12.6 3'),
    ('l', 'M8.6 7 L9.8 4.6 H14.2 L15.4 7'),
    ('a', 'o 12 13.2 3.3'),
  ],
  // 누르는 손가락 + 금빛 물결
  TG.tap: [
    ('sl', 'M10 12.5 V6.6 C10 5.7 10.7 5 11.6 5 C12.5 5 13.2 5.7 13.2 6.6 V11 L17.2 11.8 C18.3 12 19 13 18.8 14.1 L18.2 18 C18 19.4 16.8 20.4 15.4 20.4 H12.4 C11.4 20.4 10.5 19.9 9.9 19.1 L6.6 14.6 C6.1 13.9 6.3 13 7 12.6 C7.6 12.2 8.4 12.3 8.9 12.9 L10 14.2 Z'),
    ('a', 'M7.4 7.6 C6.8 4.8 8.9 2.4 11.6 2.4 C14.3 2.4 16.4 4.8 15.8 7.6'),
  ],
  TG.anchor: [
    ('sl', 'o 12 5.4 2'),
    ('l', 'M12 7.4 V20 M4.6 13.4 C5 17.4 8 20 12 20 C16 20 19 17.4 19.4 13.4'),
    ('a', 'M8.6 10.8 H15.4'),
  ],
  TG.flame: [
    ('sl', 'M12 3.2 C12.6 6.4 17.8 9 17.8 14.2 C17.8 17.6 15.2 20.4 12 20.4 C8.8 20.4 6.2 17.6 6.2 14.2 C6.2 11.8 7.4 10 8.8 8.8 C9 10.4 9.8 11.2 10.6 11.4 C10.2 8.4 10.8 5.4 12 3.2 Z'),
    ('d', 'M12 12.6 C13.4 14 14 15 14 16 C14 17.2 13.1 18 12 18 C10.9 18 10 17.2 10 16 C10 15 10.6 14 12 12.6 Z'),
  ],
  TG.flag: [
    ('sl', 'M6 5 C9 3.6 11 6.4 14 5.4 C15.6 4.9 17 4.6 18.6 5 V13.4 C17 13 15.6 13.3 14 13.8 C11 14.8 9 12 6 13.4 Z'),
    ('a', 'M6 3.6 V20.6'),
  ],
  // 날아가는 비둘기 (부리 오른쪽) + 금빛 감람 잎
  TG.dove: [
    ('sl', 'M20.8 10.9 L18.7 9.6 C17.7 8.3 15.8 8.3 14.7 9.5 L13.4 11 C13 8 11.4 5.2 8.6 3.8 C8.4 6.6 8.2 9.4 8.8 11.8 L3.4 12.6 L5.4 15 L3.8 17.6 C8 19.8 14 19.4 16.8 15.8 C17.8 14.5 18.5 12.9 18.8 11.7 Z'),
    ('a', 'M11 13 C12.2 14.6 14 15 15.6 14'),
  ],
  TG.cross: [
    ('sl', 'M10 3.6 H14 V8 H18.6 V12 H14 V20.4 H10 V12 H5.4 V8 H10 Z'),
    ('a', 'M6 3.8 L7.4 5.2 M18 3.8 L16.6 5.2'),
  ],
  // 두루마리: 양쪽 막대 + 펼친 종이
  TG.scroll: [
    ('sl', 'b 3.2 3.4 3.4 17.2 1.7'),
    ('sl', 'b 17.4 3.4 3.4 17.2 1.7'),
    ('l', 'M6.6 6.2 H17.4 M6.6 17.8 H17.4'),
    ('a', 'M9.6 9.6 H14.4 M9.6 12 H14.4 M9.6 14.4 H12.6'),
  ],
  TG.crown: [
    ('sl', 'M4.6 16.8 L3.6 7.8 L8.2 11.4 L12 5.2 L15.8 11.4 L20.4 7.8 L19.4 16.8 Z'),
    ('a', 'M5.2 20 H18.8'),
  ],
  TG.medal: [
    ('l', 'M8.2 3.4 L10.2 8.8 M15.8 3.4 L13.8 8.8'),
    ('sl', 'o 12 14.4 5.8'),
    ('d', _s(12, 14.4, 4.6)),
  ],
  TG.calendar: [
    ('sl', 'b 4 5.4 16 14.8 3'),
    ('l', 'M4 10.2 H20 M8.4 3.4 V6.8 M15.6 3.4 V6.8'),
    ('d', 'o 12 15.2 1.7'),
  ],
  TG.bolt: [
    ('sl', 'M13.6 3.2 L6 13.2 H11.2 L10.2 20.8 L18.4 10.4 H13 Z'),
    ('a', 'M3 7.4 H6.4 M17.6 17 H21'),
  ],
  // 등잔대 (히브리 문화)
  TG.menorah: [
    ('l', 'M12 7 V19.6 M8 19.8 H16'),
    // 등잔 일곱 (출 25:37)
    ('l', 'M3.6 7 V9 C3.6 13.4 7.4 16.4 12 16.4 C16.6 16.4 20.4 13.4 20.4 9 V7'),
    ('l', 'M6.4 7 V8.8 C6.4 11.8 8.9 13.8 12 13.8 C15.1 13.8 17.6 11.8 17.6 8.8 V7'),
    ('l', 'M9.2 7 V8.4 C9.2 10.1 10.4 11.2 12 11.2 C13.6 11.2 14.8 10.1 14.8 8.4 V7'),
    ('d', 'o 3.6 4.3 0.95'), ('d', 'o 6.4 4.3 0.95'), ('d', 'o 9.2 4.3 0.95'), ('d', 'o 12 4.3 0.95'),
    ('d', 'o 14.8 4.3 0.95'), ('d', 'o 17.6 4.3 0.95'), ('d', 'o 20.4 4.3 0.95'),
  ],
  // 돌기둥 (헬라·로마 문화)
  TG.column: [
    ('sl', 'b 5 3.8 14 3 1.4'),
    ('sl', 'b 5 17.2 14 3 1.4'),
    ('l', 'M8.2 6.8 V17.2 M15.8 6.8 V17.2'),
    ('a', 'M12 9 V15'),
  ],
  // 성전: 박공 지붕 + 기둥 + 금빛 문
  TG.temple: [
    ('sl', 'M3.6 9 L12 3.8 L20.4 9 Z'),
    ('l', 'M6.4 9 V17.4 M17.6 9 V17.4 M4.6 17.4 H19.4 M3.4 20.2 H20.6'),
    ('a', 'M10 17.4 V13.6 C10 12.4 10.9 11.6 12 11.6 C13.1 11.6 14 12.4 14 13.6 V17.4'),
  ],
  TG.mountain: [
    ('sl', 'M2.8 19.4 L9.4 6.8 C9.8 6 10.8 6 11.2 6.8 L14.4 12.8 L16 10.4 C16.4 9.8 17.2 9.8 17.6 10.5 L21.4 19.4 Z'),
    ('d', 'o 18.2 5.2 1.8'),
  ],
  TG.wave: [
    ('l', 'M3 7.8 C5 5.6 7 5.6 9 7.8 C11 10 13 10 15 7.8 C17 5.6 19 5.6 21 7.8'),
    ('l', 'M3 12.6 C5 10.4 7 10.4 9 12.6 C11 14.8 13 14.8 15 12.6 C17 10.4 19 10.4 21 12.6'),
    ('a', 'M3 17.4 C5 15.2 7 15.2 9 17.4 C11 19.6 13 19.6 15 17.4 C17 15.2 19 15.2 21 17.4'),
  ],
};

Path _parse(String src) {
  final t = RegExp(r'[A-Za-z]|-?\d*\.?\d+').allMatches(src).map((m) => m[0]!).toList();
  final p = Path();
  var i = 0;
  double n() => double.parse(t[i++]);
  if (t[0] == 'o') {
    i = 1;
    return p..addOval(Rect.fromCircle(center: Offset(n(), n()), radius: n()));
  }
  if (t[0] == 'b') {
    i = 1;
    final r = Rect.fromLTWH(n(), n(), n(), n());
    return p..addRRect(RRect.fromRectAndRadius(r, Radius.circular(n())));
  }
  var x = 0.0, y = 0.0, c = '';
  while (i < t.length) {
    if (RegExp('[A-Za-z]').hasMatch(t[i])) c = t[i++];
    switch (c) {
      case 'M': x = n(); y = n(); p.moveTo(x, y);
      case 'L': x = n(); y = n(); p.lineTo(x, y);
      case 'H': x = n(); p.lineTo(x, y);
      case 'V': y = n(); p.lineTo(x, y);
      case 'Q':
        final a = n(), b = n(); x = n(); y = n();
        p.quadraticBezierTo(a, b, x, y);
      case 'C':
        final a = n(), b = n(), d = n(), e = n(); x = n(); y = n();
        p.cubicTo(a, b, d, e, x, y);
      case 'Z': p.close();
      default: throw FormatException(src);
    }
  }
  return p;
}

final _paths = <TG, List<(String, Path)>>{};

/// [on] 이면 모양 안을 옅게 채우고 선을 조금 굵게 (고른 탭).
/// [accent] 를 [color] 와 같게 주면 한 색으로만 그린다.
class TIcon extends StatelessWidget {
  final TG glyph;
  final double? size;
  final Color? color, accent;
  final bool on;
  const TIcon(this.glyph, {super.key, this.size, this.color, this.accent, this.on = false});

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = color ?? theme.color ?? (dark ? Colors.white : Colors.black);
    // Center: 크기가 정해진 동그라미 안에 넣어도 늘어나지 않게
    return ExcludeSemantics(
      child: Center(widthFactor: 1, heightFactor: 1, child: CustomPaint(
        size: Size.square(size ?? theme.size ?? 24),
        painter: _TPainter(glyph, ink,
            (accent ?? (dark ? const Color(0xFFDDB95A) : const Color(0xFFB88A2A)))
                .withValues(alpha: ink.a), on),
      )),
    );
  }
}

class _TPainter extends CustomPainter {
  final TG g;
  final Color ink, gold;
  final bool on;
  const _TPainter(this.g, this.ink, this.gold, this.on);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final parts = _paths[g] ??= [for (final (k, s) in _glyphs[g]!) (k, _parse(s))];
    Paint line(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = on ? 2.1 : 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final (k, p) in parts) {
      if (on && k.contains('s')) canvas.drawPath(p, Paint()..color = ink.withValues(alpha: 0.2 * ink.a));
      if (k.contains('l')) canvas.drawPath(p, line(ink));
      if (k == 'k') canvas.drawPath(p, Paint()..color = ink);
      if (k == 'a') canvas.drawPath(p, line(gold));
      if (k == 'd') canvas.drawPath(p, Paint()..color = gold);
    }
  }

  @override
  bool shouldRepaint(_TPainter o) => o.g != g || o.ink != ink || o.gold != gold || o.on != on;
}
