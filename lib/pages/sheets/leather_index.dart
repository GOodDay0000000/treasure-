// 성경 색인 색 — 실물 성경 옆면 색인처럼 구약은 검정, 신약은 빨강 가죽에 금박 글씨.
// 성경 전체(권 고르기)와 홈 '펼친 성경'이 함께 쓴다.
import 'package:flutter/material.dart';

const kOtLeather = Color(0xFF17130F);
const kNtLeather = Color(0xFF8A1A1E);
const kGoldLeaf = Color(0xFFE6CB82);

Color leatherOf(bool isNew) => isNew ? kNtLeather : kOtLeather;

TextStyle goldLeafStyle(double size) => TextStyle(
    fontFamily: 'NanumMyeongjo', fontSize: size, height: 1.2,
    fontWeight: FontWeight.w700, color: kGoldLeaf);

/// 갈래 (이름, 색인 글자, 권 수) — 권 목록 순서 그대로
const kOtGroups = [
  ('율법서', '율', 5),
  ('역사서', '역', 12),
  ('시가서', '시', 5),
  ('대선지서', '대', 5),
  ('소선지서', '소', 12),
];
const kNtGroups = [
  ('복음서', '복', 4),
  ('역사서', '역', 1),
  ('바울 서신', '바', 13),
  ('일반 서신', '일', 8),
  ('예언서', '예', 1),
];
