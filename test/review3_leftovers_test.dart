// 3차 검토에서 남은 것:
// 옛 안내 글(빈 절 자리에 저장되던 앱 글)은 저장된 것을 읽을 때 걸러 말씀처럼 보이지 않게 ·
// 장을 못 불러오면 본문 자리에 가짜 절을 넣지 않고 '다시 시도' · 말씀 카드의 구절 찾기는 없는 절을 없다고 알림
import 'dart:convert';
import 'dart:io';

import 'package:bible_app/models/bookmark.dart';
import 'package:bible_app/models/verse_ref.dart';
import 'package:bible_app/pages/bible_read_page.dart' as read;
import 'package:bible_app/pages/verse_card_page.dart';
import 'package:bible_app/services/bookmark_service.dart';
import 'package:bible_app/services/highlight_service.dart';
import 'package:bible_app/services/memo_service.dart';
import 'package:bible_app/services/paragraph_service.dart';
import 'package:bible_app/services/verse_card_service.dart';
import 'package:bible_app/services/verse_search_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _notice = '(이 번역본에는 본문이 없거나 앞뒤 절에 포함되어 있습니다)';

final _plain = ThemeData(splashFactory: NoSplash.splashFactory);

Map<String, dynamic> _refJson(String text) => {
      'version': 'korv', 'bookKey': 'acts', 'bookName': '사도행전',
      'chapter': 8, 'verse': 37, 'verseText': text,
    };

Map<String, dynamic> _card(String text, {int v1 = 37, int v2 = 37, int at = 1, String book = 'acts'}) => {
      'book': book, 'ch': book.isEmpty ? 0 : 8, 'v1': book.isEmpty ? 0 : v1, 'v2': book.isEmpty ? 0 : v2,
      'text': text, 'bg': 'paper', 'tall': false, 'serif': true, 'scale': 1, 'at': at,
    };

Future<void> _settle(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('옛 안내 글은 저장된 말씀이 아니다', () {
    test('안내 글은 한 곳에만 있고, 본문 화면이 쓰는 것과 같다', () {
      expect(kEmptyVerseNotice, _notice);
      expect(read.kEmptyVerseNotice, same(kEmptyVerseNotice));
    });

    test('저장된 절 글이 안내 글이면 빈 글로 읽는다 — 말씀은 그대로', () {
      expect(storedVerseText(_notice), '');
      expect(storedVerseText(' $_notice '), '');
      expect(storedVerseText(null), '');
      expect(storedVerseText(3), '');
      expect(storedVerseText('태초에 하나님이 천지를 창조하시니라'), '태초에 하나님이 천지를 창조하시니라');
      expect(stripVerseNotice('앞 절 $_notice 뒤 절'), '앞 절 뒤 절');
      expect(stripVerseNotice('말씀 그대로  두 칸'), '말씀 그대로  두 칸'); // 안내 글이 없으면 손대지 않는다
    });

    test('VerseRef · 표시(Bookmark)는 읽을 때 걸러진다 (저장값은 건드리지 않는다)', () {
      final stored = _refJson(_notice);
      final ref = VerseRef.fromJson(stored);
      expect(ref.verseText, '');
      expect(ref.label, '사도행전 8:37');
      expect(stored['verseText'], _notice);
      expect(VerseRef.fromJson(_refJson('빌립이 가로되')).verseText, '빌립이 가로되');
      expect(VerseRef.fromJson(_refJson('')).verseText, '');
      final mark = Bookmark.fromJson({
        ...Bookmark(id: 'a', verseRef: VerseRef.fromJson(_refJson('x')), createdAt: DateTime(2026)).toJson(),
        'verseRef': stored,
      });
      expect(mark.verseRef.verseText, '');
    });

    test('말씀 카드: 안내 글뿐인 카드는 목록에 없고, 섞인 카드는 말씀만, 내 글은 그대로 — 저장값은 남는다', () async {
      final only = _card(_notice, at: 1);
      final mixed = _card('물이 있으니 $_notice 이에 명하여', v1: 36, v2: 38, at: 2);
      final own = _card(_notice, at: 3, book: ''); // 내가 적은 글은 내 글 그대로
      final good = _card('빌립이 입을 열어', v1: 35, v2: 35, at: 4);
      SharedPreferences.setMockInitialValues({
        'verse_cards': jsonEncode([only, mixed, own, good]),
      });
      final cards = await VerseCards.load();
      expect(cards.map((c) => c.created), [2, 3, 4]);
      expect(cards[0].text, '물이 있으니 이에 명하여');
      expect(cards[1].isOwn, isTrue);
      expect(cards[1].text, _notice);
      for (final c in cards.where((c) => !c.isOwn)) {
        expect(c.text, isNot(contains('번역본')));
        expect(c.text.trim(), isNotEmpty);
      }
      // 다른 카드를 저장해도 안내 글뿐이던 카드의 저장값은 지워지지 않는다 (화면에만 안 나온다)
      await VerseCards.add(const VerseCardSpec(
          book: 'psalms', chapter: 23, v1: 1, v2: 1, text: '여호와는 나의 목자시니', created: 9));
      final stored = jsonDecode((await SharedPreferences.getInstance()).getString('verse_cards')!) as List;
      expect(stored.length, 5);
      expect(stored.last, only);
      expect((await VerseCards.load()).map((c) => c.created), [9, 2, 3, 4]);
      expect(() => VerseCardSpec.fromJson(only), throwsFormatException);
    });
  });

  group('말씀 카드의 구절 찾기', () {
    // 본문은 시험 밖(진짜 시계)에서 한 번 읽어 둔다 — 가짜 시계 안에서 읽기 시작한 것을 다음 시험이 기다리면 끝나지 않는다
    setUpAll(() => VerseSearch.load('korv'));

    for (final (q, shown) in [('요 3:99', false), ('요 3:16-99', false), ('요 3:16', true), ('요 3:35-36', true)]) {
      testWidgets('‘$q’ — ${shown ? '있는 절은 보여 준다' : '없는 절은 없다고 알린다'}', (t) async {
        SharedPreferences.setMockInitialValues({});
        await t.pumpWidget(MaterialApp(theme: _plain, home: const Scaffold(body: VersePickerSheet(version: 'korv'))));
        await t.pump();
        await t.enterText(find.byType(TextField), q);
        await t.pump(const Duration(milliseconds: 450));
        for (var i = 0; i < 100; i++) {
          if (find.text('찾고 있어요…').evaluate().isEmpty) break;
          await _settle(t, 2);
        }
        Finder hits() => find.byWidgetPredicate(
            (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('card-hit-'));
        if (shown) {
          expect(hits(), findsWidgets);
          expect(find.textContaining('절까지 있어요'), findsNothing);
        } else {
          expect(hits(), findsNothing); // 다른 절을 대신 내놓지 않는다
          expect(find.text('이 장은 36절까지 있어요'), findsOneWidget);
        }
        expect(t.takeException(), isNull);
      });
    }
  });

  group('장을 불러오지 못했을 때', () {
    var fail = true;

    setUpAll(() async {
      Hive.init(Directory.systemTemp.createTempSync('review3_leftovers').path);
      SharedPreferences.setMockInitialValues({});
      await BookmarkService.init();
      await HighlightService.init();
      await MemoService.init();
      await ParagraphService.load();
    });
    setUp(rootBundle.clear);

    testWidgets('가짜 절이 없고, 고를 것도 없고, 읽던 자리는 그대로 — 다시 시도하면 본문이 펴진다', (t) async {
      t.view.physicalSize = const Size(400, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      fail = true;
      t.binding.defaultBinaryMessenger.setMockMessageHandler('flutter/assets', (message) async {
        final key = Uri.decodeFull(utf8.decode(message!.buffer.asUint8List()));
        if (fail && key.startsWith('assets/bible/korv/genesis/')) return null; // 못 읽음
        final built = File('build/unit_test_assets/$key');
        final f = built.existsSync() ? built : File(key);
        if (!f.existsSync()) return null;
        return ByteData.sublistView(f.readAsBytesSync());
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMessageHandler('flutter/assets', null));
      SharedPreferences.setMockInitialValues({
        'reading_chrome_hint': true,
        'last_book_key': 'exodus', 'last_chapter': 3, 'last_read_verse': 7,
      });
      await t.pumpWidget(MaterialApp(
        theme: _plain,
        home: const read.BibleReadPage(
            version: 'korv', bookKey: 'genesis', bookName: '창세기', chapter: 1, totalChapters: 50),
      ));
      for (var i = 0; i < 100; i++) {
        if (find.text('다시 시도').evaluate().isNotEmpty) break;
        await _settle(t, 2);
      }
      expect(find.text('이 장을 불러오지 못했어요'), findsOneWidget);
      expect(find.text('다시 시도'), findsOneWidget);
      // 본문 자리에 절로 그려진 것이 없다
      expect(find.byKey(const ValueKey('ready-1')), findsNothing);
      expect(find.textContaining('불러올 수 없어요', findRichText: true), findsNothing);
      // 안내를 눌러도 절이 골라지지 않는다 (복사·카드·말씀메모 막대가 없다)
      await t.tap(find.text('이 장을 불러오지 못했어요'));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('복사'), findsNothing);
      expect(find.text('말씀메모'), findsNothing);
      // 읽던 자리는 그대로
      var p = await SharedPreferences.getInstance();
      expect(p.getString('last_book_key'), 'exodus');
      expect(p.getInt('last_chapter'), 3);
      expect(p.getInt('last_read_verse'), 7);
      expect(t.takeException(), isNull);

      // 다시 시도해도 못 읽으면 그대로 안내
      await t.tap(find.text('다시 시도'));
      await _settle(t);
      expect(find.text('다시 시도'), findsOneWidget);
      expect(p.getInt('last_read_verse'), 7);

      // 읽을 수 있게 되면 본문이 펴지고, 그때 읽던 자리를 적는다
      fail = false;
      await t.tap(find.text('다시 시도'));
      for (var i = 0; i < 300; i++) {
        if (find.byKey(const ValueKey('ready-1')).evaluate().isNotEmpty) break;
        await _settle(t, 1);
      }
      await _settle(t);
      expect(find.byKey(const ValueKey('ready-1')), findsOneWidget);
      expect(find.text('다시 시도'), findsNothing);
      expect(find.textContaining('태초에 하나님이', findRichText: true), findsWidgets);
      p = await SharedPreferences.getInstance();
      expect(p.getString('last_book_key'), 'genesis');
      expect(p.getInt('last_chapter'), 1);
      expect(t.takeException(), isNull);
    });
  });
}
