// lib/pages/sheets/lang_badge.dart
//
// 언어 표시 딱지. 언어는 나라가 아니므로 국기를 쓰지 않고,
// 둥근 칸 안에 언어 약자(KO, EN, 简, 繁 …)를 글자로 적는다.
// 기기마다 다르게 보이는 그림 글자가 없어서 어디서나 같은 모양이다.

import 'package:flutter/material.dart';
import '../../l10n/app_strings.dart';

class LangBadge extends StatelessWidget {
  final AppLanguage lang;

  /// 딱지 높이. 글자 크기와 너비는 여기에 맞춰진다.
  final double size;

  /// 고른 언어인지 — 고르면 [color]로 채운 듯 진하게 보인다.
  final bool selected;

  /// 글자·테두리 색. 비워 두면 화면의 포인트 색.
  final Color? color;

  const LangBadge(
    this.lang, {
    super.key,
    this.size = 28,
    this.selected = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Semantics(
      label: lang.label,
      excludeSemantics: true,
      child: Container(
        height: size,
        constraints: BoxConstraints(minWidth: size * 1.4),
        padding: EdgeInsets.symmetric(horizontal: size * 0.22),
        decoration: BoxDecoration(
          color: c.withValues(alpha: selected ? 0.22 : 0.10),
          borderRadius: BorderRadius.circular(size * 0.32),
          border: Border.all(
            color: c.withValues(alpha: selected ? 0.9 : 0.35),
            width: 1,
          ),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(
          lang.code,
          maxLines: 1,
          softWrap: false,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: size * 0.43,
            height: 1.0,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
            color: c,
          ),
        )),
      ),
    );
  }
}
