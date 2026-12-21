// lib/pages/lab_page.dart
//
// 찾기 탭 — 가운데 물음 칸 + 최근 물은 말 + 아래 책장(사전 분류별 전체 목록)
// 물음 칸은 보물 도우미(helper_page.dart)를 연다. 홈·본문의 돋보기는 통합 검색(search_page.dart) 그대로.

import 'package:flutter/material.dart';
import 'bible_map_page.dart';
import 'book_info_page.dart';
import 'dictionary_catalog.dart';
import 'dictionary_page.dart';
import 'search_page.dart';
import 'helper_page.dart';
import '../services/helper_service.dart';
import 'sheets/leather_index.dart';
import 'sheets/study_style.dart';
import 'sheets/treasure_icons.dart';

class LabPage extends StatefulWidget {
  const LabPage({super.key});

  @override
  State<LabPage> createState() => _LabPageState();
}

class _LabPageState extends State<LabPage> {
  List<String> _recent = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await SearchHistory.load();
    if (mounted) setState(() => _recent = r.take(5).toList());
  }

  Future<void> _search([String q = '']) async {
    await openHelper(context, q);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    return Scaffold(
      backgroundColor: c.isDark ? const Color(0xFF0D1B2A) : const Color(0xFFF7F9FC),
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(
                child: Column(children: [
                  const Spacer(flex: 5),
                  const SizedBox(height: 24),
                  Text('무엇이 궁금하세요?', style: c.serif(29, height: 1.3)),
                  const SizedBox(height: 8),
                  Text('보물 도우미가 앱에 든 자료에서 찾아 답해요', style: c.small.copyWith(fontSize: 15)),
                  const SizedBox(height: 24),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _field(c),
                  ),
                  const SizedBox(height: 18),
                  if (_recent.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text('최근 물은 말', style: c.small),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final q in _recent.isEmpty ? kHelperStarters.take(4) : _recent)
                          StudyTag(q, onTap: () => _search(q)),
                      ],
                    ),
                  ),
                  const Spacer(flex: 6),
                  const SizedBox(height: 28),
                  _shelf(c),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 누르면 도우미가 열린다
  Widget _field(StudyColors c) => Semantics(
        button: true,
        label: '도우미에게 물어보기',
        child: Material(
          color: c.isDark ? const Color(0xFF1B2D3F) : Colors.white,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: c.sub, width: 1.2)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const ValueKey('dictionary-search'),
            onTap: _search,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 17, 16, 17),
              child: Row(children: [
                Expanded(
                  child: Text('은혜가 뭐예요? · 요 3:16',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 17, color: c.sub)),
                ),
                TIcon(TG.find, size: 26, color: c.primary, accent: c.gold),
              ]),
            ),
          ),
        ),
      );

  /// 책장 — 책등을 누르면 그 책(분류 전체 목록)이 열린다
  Widget _shelf(StudyColors c) {
    const brown = Color(0xFF5A3A22), navy = Color(0xFF1F3A52);
    final cat = DictionaryCatalog(context);
    void push(Widget page) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    final books = <(String, double, Color, VoidCallback)>[
      ('성경사전', 156, kOtLeather, cat.openAllArticles),
      ('원어사전', 146, kNtLeather, () => push(const DictionaryPage())),
      ('주제탐구', 152, navy, cat.openAllTopics),
      ('책소개', 138, brown, () => push(const BookInfoPage())),
      ('배경백과', 150, kOtLeather, cat.openAllBackground),
      ('연대기', 136, kNtLeather, cat.openAllTimeline),
      ('통계', 142, navy, () => cat.openAllStats()),
      ('성경지도', 150, brown, () => push(const BibleMapPage())),
    ];
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final (name, h, color, onTap) in books)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1.5),
                  child: Semantics(
                    button: true,
                    label: name,
                    excludeSemantics: true,
                    child: Material(
                      color: color,
                      shape: RoundedRectangleBorder(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                        side: BorderSide(color: kGoldLeaf.withValues(alpha: 0.35), width: 0.6),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: ValueKey('shelf-$name'),
                        onTap: onTap,
                        child: SizedBox(
                          height: h,
                          child: Column(children: [
                            const SizedBox(height: 12),
                            Container(height: 1, color: kGoldLeaf.withValues(alpha: 0.7)),
                            const SizedBox(height: 2),
                            Container(height: 1, color: kGoldLeaf.withValues(alpha: 0.7)),
                            Expanded(
                              child: Center(
                                child: Text(name.split('').join('\n'),
                                    textAlign: TextAlign.center,
                                    textScaler: TextScaler.noScaling,
                                    style: goldLeafStyle(17).copyWith(height: 1.3)),
                              ),
                            ),
                            Container(height: 1, color: kGoldLeaf.withValues(alpha: 0.7)),
                            const SizedBox(height: 12),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
      // 선반
      Container(
        height: 9,
        decoration: BoxDecoration(
          color: c.isDark ? const Color(0xFF2A3C4E) : const Color(0xFFD8CBB3),
          border: Border(top: BorderSide(color: c.line)),
        ),
      ),
    ]);
  }
}
