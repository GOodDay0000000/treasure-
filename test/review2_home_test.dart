// 검토에서 고친 것: 구절 이름(없는 절·이어진 절·한 장뿐인 책), 지우기 단추, 홈이 읽던 자리·번역본을 다시 읽기
import 'package:bible_app/pages/book_select_page.dart';
import 'package:bible_app/pages/search_page.dart';
import 'package:bible_app/services/home_style.dart';
import 'package:bible_app/services/verse_search_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // (적은 말, 번역본, 여는 자리 또는 null, 이어진 절의 끝)
  const table = <(String, String, String?, int?)>[
    // 한 절
    ('요 3:16', 'korv', 'john:3:16', null),
    ('요3:16', 'korv', 'john:3:16', null),
    ('요한복음 3장 16절', 'korv', 'john:3:16', null),
    ('요 3:36', 'korv', 'john:3:36', null), // 끝 절
    ('시 23 1', 'korv', 'psalms:23:1', null),
    ('John 3:16', 'kjv', 'john:3:16', null),
    ('1 John 4:8', 'kjv', '1john:4:8', null),
    ('요한1서 4:8', 'korv', '1john:4:8', null),
    // 장만
    ('시편 23편', 'korv', 'psalms:23', null),
    ('시편 150', 'korv', 'psalms:150', null),
    ('롬8', 'korv', 'romans:8', null),
    ('창세기', 'korv', 'genesis:1', null),
    ('Psalm 23', 'kjv', 'psalms:23', null),
    ('Psalm 23:1', 'kjv', 'psalms:23:1', null),
    ('Psalms 23', 'kjv', 'psalms:23', null),
    ('유 1', 'korv', 'jude:1', null),
    // 이어진 절 · 여러 절
    ('요 3:16-18', 'korv', 'john:3:16', 18),
    ('요 3:16~18', 'korv', 'john:3:16', 18),
    ('요 3:16–18', 'korv', 'john:3:16', 18),
    ('요 3:16 - 18', 'korv', 'john:3:16', 18),
    ('요한복음 3장 16절-18절', 'korv', 'john:3:16', 18),
    ('창 1:1-3', 'korv', 'genesis:1:1', 3),
    ('시 23:1,2', 'korv', 'psalms:23:1', 2),
    ('시 23:1, 3, 5', 'korv', 'psalms:23:1', null), // 떨어진 절은 첫 절로만
    ('John 3:16-17', 'kjv', 'john:3:16', 17),
    // 한 장뿐인 책은 절만 적어도
    ('유 5', 'korv', 'jude:1:5', null),
    ('유 1:5', 'korv', 'jude:1:5', null),
    ('유다서 5절', 'korv', 'jude:1:5', null),
    ('유 5-7', 'korv', 'jude:1:5', 7),
    ('몬 10', 'korv', 'philemon:1:10', null),
    ('옵 3', 'korv', 'obadiah:1:3', null),
    ('요이 5', 'korv', '2john:1:5', null),
    ('Jude 5', 'kjv', 'jude:1:5', null),
    ('요삼 15', 'korv', '3john:1:15', null), // 개역한글은 15절까지
    // 없는 장 · 없는 절
    ('요삼 15', 'kjv', null, null), // KJV는 14절까지
    ('창세기 99장', 'korv', null, null),
    ('창 0:1', 'korv', null, null),
    ('요 22:1', 'korv', null, null),
    ('요 3:99', 'korv', null, null),
    ('요 3:37', 'korv', null, null),
    ('창 1:0', 'korv', null, null),
    ('시 23:7', 'korv', null, null),
    ('시편 151', 'korv', null, null),
    ('요 3:16-99', 'korv', null, null), // 끝 절이 없는 절
    ('요 3:18-16', 'korv', null, null), // 거꾸로
    ('시 23:5,9', 'korv', null, null),
    ('유 26', 'korv', null, null),
    ('유 2:1', 'korv', null, null),
    ('몬 30', 'korv', null, null),
    ('Jude 26', 'kjv', null, null),
    ('요 3절', 'korv', null, null), // 어느 장인지 알 수 없다
    ('창 1-3', 'korv', null, null), // 장 묶음은 알아듣지 않는다
    // 구절 이름이 아닌 말
    ('사랑', 'korv', null, null),
    ('시', 'korv', null, null),
    ('유', 'korv', null, null),
    ('두려워 말라', 'korv', null, null),
    ('Psalm', 'kjv', 'psalms:1', null),
  ];

  testWidgets('구절 이름: 있는 장·절만 알아듣는다', (t) async {
    await t.runAsync(() async {
      for (final (q, version, want, end) in table) {
        final r = await VerseSearch.resolve(version, q);
        expect(r?.ref, want, reason: '$q ($version)');
        expect(r?.endVerse, end, reason: '$q ($version) 끝 절');
      }
    });
  });

  test('한 절짜리는 예전처럼 읽힌다 (끝 절 없음)', () {
    final r = VerseSearch.parse('요 3:16')!;
    expect((r.bookKey, r.chapter, r.verse, r.endVerse, r.lastVerse), ('john', 3, 16, null, 16));
    final c = VerseSearch.parse('시편 23')!;
    expect((c.verse, c.endVerse, c.lastVerse), (null, null, null));
    expect(VerseSearch.parse('시 23:1,3,5')!.lastVerse, 5);
    // 빠진 절이 있으면 첫 절부터 이어진 데까지만 끝 절로 ('16-18, 20' → 16–18)
    final mixed = VerseSearch.parse('요 3:16-18, 20')!;
    expect((mixed.verse, mixed.endVerse, mixed.lastVerse), (16, 18, 20));
    expect(VerseSearch.parse('시 23:1,3,5')!.endVerse, isNull);
  });

  Future<void> settle(WidgetTester t, [int n = 16]) async {
    for (var i = 0; i < n; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 250)));
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('검색: 없는 절은 바로 가기 카드가 없고, 이어진 절은 그 절들을 보여 준다', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 2400);
    addTearDown(t.view.reset);
    await t.runAsync(() => VerseSearch.load('korv'));
    await t.pumpWidget(const MaterialApp(home: SearchPage(initialQuery: '요 3:99')));
    await settle(t, 30);
    expect(find.byKey(const ValueKey('search-ref')), findsNothing);
    expect(find.text('요한복음 3:99'), findsNothing);

    await t.enterText(find.byKey(const ValueKey('search-field')), '요 3:16-18');
    await t.pump(const Duration(milliseconds: 500));
    await settle(t);
    final card = find.byKey(const ValueKey('search-ref'));
    expect(card, findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('요한복음 3:16–18')), findsOneWidget);
    // 16·17·18절 본문이 그대로
    for (final part in ['독생자를 주셨으니', '세상을 심판하려 하심이 아니요', '믿는 자는 심판을 받지 아니하는 것이요']) {
      expect(find.descendant(of: card, matching: find.textContaining(part, findRichText: true)),
          findsOneWidget, reason: part);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('검색: 지우기를 누르면 지운 말을 뒤늦게 찾지 않는다', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() => VerseSearch.load('korv'));
    await t.pumpWidget(const MaterialApp(home: SearchPage()));
    await settle(t, 4);
    await t.enterText(find.byKey(const ValueKey('search-field')), '사랑');
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byTooltip('지우기'));
    await t.pump(const Duration(milliseconds: 600)); // 예전에는 여기서 '사랑'을 찾았다
    await settle(t, 8);
    expect(find.byKey(const ValueKey('search-tab-verse')), findsNothing);
    expect(find.text('찾고 있어요…'), findsNothing);
    expect(find.textContaining('찾지 못했어요'), findsNothing);
    expect(t.takeException(), isNull);
  });

  group('홈', () {
    Future<void> pumpTabs(WidgetTester t, Map<String, Object> prefs, ValueNotifier<int> tab) async {
      SharedPreferences.setMockInitialValues(prefs);
      HomeStyle.current.value = HomeStyle.open;
      await t.binding.setSurfaceSize(const Size(375, 760));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(MaterialApp(
        home: ValueListenableBuilder<int>(
          valueListenable: tab,
          builder: (_, i, _) => IndexedStack(index: i, children: const [
            BookSelectPage(),
            Scaffold(body: Text('다른 탭')),
          ]),
        ),
      ));
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
      await t.pumpAndSettle();
    }

    testWidgets('다른 탭에서 읽고 번역본을 바꾼 뒤 돌아오면 그 자리·번역본을 보여 준다', (t) async {
      final tab = ValueNotifier(0);
      await pumpTabs(t, {
        'last_book_key': 'psalms', 'last_book_name': '시편',
        'last_chapter': 23, 'last_read_verse': 2,
      }, tab);
      expect(find.text('23'), findsOneWidget);
      expect(find.text('개역성경'), findsOneWidget);

      tab.value = 1;
      await t.pumpAndSettle();
      // 다른 탭에서 요한복음 3장을 읽고, 설정에서 KJV를 골랐다
      await t.runAsync(() async {
        final p = await SharedPreferences.getInstance();
        await p.setString('last_book_key', 'john');
        await p.setString('last_book_name', '요한복음');
        await p.setInt('last_chapter', 3);
        await p.setInt('last_read_verse', 16);
        await p.setString('last_version', 'kjv');
      });
      tab.value = 0;
      await t.pump();
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
      await t.pumpAndSettle();
      expect(find.text('요한복음'), findsOneWidget);
      expect(find.text('KJV'), findsOneWidget);
      expect(find.text('개역성경'), findsNothing);
      expect(find.text('16절부터 이어서 읽기'), findsOneWidget);
      expect(find.textContaining('For God so loved the world', findRichText: true), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('이 장에 없는 절이 저장돼 있어도 그 번호를 적지 않는다', (t) async {
      await pumpTabs(t, {
        'last_book_key': 'john', 'last_book_name': '요한복음',
        'last_chapter': 3, 'last_read_verse': 99,
      }, ValueNotifier(0));
      expect(find.textContaining('99절'), findsNothing);
      expect(find.text('이어서 읽기'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });
}
