// lib/services/verse_card_service.dart
//
// 말씀 카드: 마음에 와닿은 말씀을 예쁜 바탕에 적어 그림으로 간직하고 보내는 것.
// 만든 카드의 모양(구절·바탕·글꼴)만 SharedPreferences 'verse_cards'에 적어 두고, 그림은 볼 때마다 다시 그린다.
// 내 사진을 바탕으로 쓴 카드는 사진을 앱에 남기지 않으므로 목록에는 넣지 않는다.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/verse_ref.dart';

class VerseCardSpec {
  final String book;
  final int chapter, v1, v2;
  final String text;
  final String bg; // kCardBackgrounds의 id
  final bool tall; // false = 정사각(프로필·피드), true = 세로(배경 화면·스토리)
  final bool serif;
  final double scale; // 글자 크기 배율
  final int created; // 만든 때 (ms)

  const VerseCardSpec({
    required this.book, required this.chapter, required this.v1, required this.v2,
    required this.text, this.bg = 'paper', this.tall = false, this.serif = true,
    this.scale = 1, this.created = 0,
  });

  String get verses => v1 == v2 ? '$v1' : '$v1–$v2';

  /// 성경 구절이 아니라 내가 적은 글 (book이 비어 있다). 카드에 구절 표시를 달지 않는다 — 말씀과 헷갈리지 않게.
  bool get isOwn => book.isEmpty;
  static const maxOwn = 200;
  const VerseCardSpec.own(this.text, {this.bg = 'paper', this.tall = false, this.serif = true, this.scale = 1, this.created = 0})
      : book = '', chapter = 0, v1 = 0, v2 = 0;

  VerseCardSpec copyWith({String? text, String? bg, bool? tall, bool? serif, double? scale, int? created}) =>
      VerseCardSpec(
        book: book, chapter: chapter, v1: v1, v2: v2, text: text ?? this.text,
        bg: bg ?? this.bg, tall: tall ?? this.tall, serif: serif ?? this.serif,
        scale: scale ?? this.scale, created: created ?? this.created,
      );

  Map<String, dynamic> toJson() => {
        'book': book, 'ch': chapter, 'v1': v1, 'v2': v2, 'text': text,
        'bg': bg, 'tall': tall, 'serif': serif, 'scale': scale, 'at': created,
      };

  /// 말씀 카드는 옛 안내 글(빈 절 자리에 들어가던 앱 글)을 걷어 내고 읽는다.
  /// 안내 글뿐이던 카드는 말씀이 없으므로 FormatException — 목록에는 안 나오고 저장값은 그대로 남는다 (VerseCards._read의 kept).
  /// '내 글' 카드는 내가 적은 그대로 둔다.
  factory VerseCardSpec.fromJson(Map<String, dynamic> j) {
    final book = j['book'] as String;
    var text = j['text'] as String;
    if (book.isNotEmpty) {
      text = stripVerseNotice(text);
      if (text.trim().isEmpty) throw const FormatException('말씀이 없는 카드');
    }
    return VerseCardSpec(
      book: book, chapter: j['ch'] as int,
      v1: j['v1'] as int, v2: j['v2'] as int, text: text,
      bg: j['bg'] as String? ?? 'paper', tall: j['tall'] as bool? ?? false,
      serif: j['serif'] as bool? ?? true,
      scale: (j['scale'] as num?)?.toDouble() ?? 1, created: j['at'] as int? ?? 0,
    );
  }
}

class VerseCards {
  static const _key = 'verse_cards';
  static const maxCards = 60;

  /// 카드가 늘거나 줄면 마이 탭이 다시 그리도록
  static final ValueNotifier<int> changes = ValueNotifier(0);

  /// 새 카드가 앞에
  static Future<List<VerseCardSpec>> load() async => (await _read()).cards;

  /// 한 장씩 읽는다. 못 읽는 카드 하나 때문에 나머지를 버리지 않는다.
  /// kept = 못 읽은 카드(적힌 그대로 다시 써 둔다), broken = 통째로 못 읽은 원래 글(덮어쓰기 전에 따로 남긴다)
  static Future<({List<VerseCardSpec> cards, List<dynamic> kept, String? broken})> _read() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    final cards = <VerseCardSpec>[];
    final kept = <dynamic>[];
    if (raw == null) return (cards: cards, kept: kept, broken: null);
    List<dynamic> list;
    try {
      list = jsonDecode(raw) as List;
    } catch (_) {
      return (cards: cards, kept: kept, broken: raw);
    }
    for (final e in list) {
      try {
        cards.add(VerseCardSpec.fromJson(e as Map<String, dynamic>));
      } catch (_) {
        kept.add(e);
      }
    }
    return (cards: cards, kept: kept, broken: null);
  }

  static Future<void> _save(List<VerseCardSpec> list, {List<dynamic> kept = const [], String? broken}) async {
    final p = await SharedPreferences.getInstance();
    // 읽지 못한 옛 글은 지우지 않고 다른 이름으로 남겨 둔다
    if (broken != null) await p.setString('${_key}_unreadable_${DateTime.now().millisecondsSinceEpoch}', broken);
    await p.setString(_key, jsonEncode([for (final c in list.take(maxCards)) c.toJson(), ...kept]));
    changes.value++;
  }

  static Future<void> add(VerseCardSpec c) async {
    final r = await _read();
    // 같은 말씀·같은 모양을 다시 저장하면 하나만. '내 글' 카드는 글이 다르면 다른 카드다
    r.cards.removeWhere((e) =>
        e.book == c.book && e.chapter == c.chapter && e.v1 == c.v1 && e.v2 == c.v2 &&
        e.bg == c.bg && e.tall == c.tall && e.serif == c.serif &&
        (!c.isOwn || e.text == c.text));
    await _save([c, ...r.cards], kept: r.kept, broken: r.broken);
  }

  static Future<void> remove(VerseCardSpec c) async {
    final r = await _read();
    r.cards.removeWhere((e) =>
        e.created == c.created && e.book == c.book && e.v1 == c.v1 && (!c.isOwn || e.text == c.text));
    await _save(r.cards, kept: r.kept, broken: r.broken);
  }
}
