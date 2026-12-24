// 검토에서 고친 것(말씀메모·마이 탭·어린이 성경)이 다시 틀어지지 않게.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' show FlutterQuillLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_app/models/memo.dart';
import 'package:bible_app/models/verse_ref.dart';
import 'package:bible_app/pages/activity_page.dart';
import 'package:bible_app/pages/kids_bible_page.dart';
import 'package:bible_app/pages/memo_detail_page.dart';
import 'package:bible_app/pages/profile_page.dart';
import 'package:bible_app/pages/verse_memo_page.dart';
import 'package:bible_app/services/bookmark_service.dart';
import 'package:bible_app/services/highlight_service.dart';
import 'package:bible_app/services/memo_service.dart';

// 이 PC의 시험 환경에서는 물결 효과 셰이더를 읽지 못한다 → 물결 없이
ThemeData _theme(bool dark) => ThemeData(
    brightness: dark ? Brightness.dark : Brightness.light,
    splashFactory: NoSplash.splashFactory);

Widget _app(Widget home, {bool dark = false, Key? key}) => MaterialApp(
      key: key,
      theme: _theme(dark),
      localizationsDelegates: FlutterQuillLocalizations.localizationsDelegates,
      supportedLocales: FlutterQuillLocalizations.supportedLocales,
      home: home,
    );

/// 목록에서 들어가듯 편집기를 한 장 위에 연다 (닫으면 아래 화면으로 돌아옴).
Future<void> _openEditor(WidgetTester tester, Memo? memo) async {
  await tester.pumpWidget(_app(
    Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => MemoDetailPage(existingMemo: memo))),
          child: const Text('열기'),
        ),
      ),
    ),
    key: UniqueKey(),
  ));
  await tester.tap(find.text('열기'));
  await tester.pumpAndSettle();
}

VerseRef _ref(int verse, String text) => VerseRef(
    version: 'korv', bookKey: 'genesis', bookName: '창세기', chapter: 1, verse: verse, verseText: text);

Memo _memo(String id, {String title = '', String body = '', List<VerseRef> verses = const [], DateTime? at}) {
  final t = at ?? DateTime(2026, 11, 1, 9);
  return Memo(
    id: id,
    title: title,
    blocks: [
      for (final (i, r) in verses.indexed)
        MemoBlock(id: '$id-v$i', type: MemoBlockType.verse, verseRef: r),
    ],
    quillDelta: body.isEmpty ? null : jsonEncode([{'insert': '$body\n'}]),
    createdAt: t,
    updatedAt: t,
  );
}

/// 파일 없이 메모리에만 있는 저장소 (위젯 시험 안에서는 실제 파일 쓰기가 끝나지 않는다).
Future<void> _openStores() async {
  SharedPreferences.setMockInitialValues({'bookmark_migrated_v1': true});
  for (final name in ['bible_memos_v2', 'bible_bookmarks_v1', 'bible_highlights_v1']) {
    if (Hive.isBoxOpen(name)) {
      await Hive.box<String>(name).clear();
    } else {
      await Hive.openBox<String>(name, bytes: Uint8List(0));
    }
  }
  await MemoService.init();
  await BookmarkService.init();
  await HighlightService.init();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('말씀메모 찾기', () {
    test('제목이 있어도 글 뒤쪽 낱말·둘째 절·대소문자 다른 말을 찾는다', () {
      final long = '${'가' * 80} 감사 Grace';
      final m = _memo('a', title: '주일 설교', body: long, verses: [
        _ref(2, '땅이 혼돈하고 공허하며'),
        _ref(3, '하나님이 가라사대 빛이 있으라 하시매 빛이 있었고'),
      ]);
      // 미리보기로는 못 찾는 말이다
      expect('${m.previewTitle} ${m.previewContent} ${m.versesLabel}'.contains('감사'), isFalse);
      expect(m.searchText.contains('감사'), isTrue);
      expect(m.searchText.contains('grace'), isTrue);
      expect(m.searchText.contains('1:3'), isTrue);
      expect(m.searchText.contains('빛이 있으라'), isTrue);
      expect(m.searchText.contains('주일 설교'), isTrue);
    });

    testWidgets('목록에서 뒤쪽 낱말과 소문자로 찾는다', (tester) async {
      await _openStores();
      await MemoService.save(_memo('a', title: '첫째', body: '${'나' * 70} 감사 Grace'));
      await MemoService.save(_memo('b', title: '둘째', body: '다른 글'));
      await tester.pumpWidget(_app(const VerseMemoPage()));
      await tester.pumpAndSettle();
      expect(find.text('첫째'), findsOneWidget);
      expect(find.text('둘째'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'grace');
      await tester.pumpAndSettle();
      expect(find.text('첫째'), findsOneWidget);
      expect(find.text('둘째'), findsNothing);

      await tester.enterText(find.byType(TextField), '감사');
      await tester.pumpAndSettle();
      expect(find.text('첫째'), findsOneWidget);
      expect(find.text('둘째'), findsNothing);
    });
  });

  group('글 메모 닫을 때', () {
    test('무엇을 할지', () {
      expect(memoCloseAction(isNew: true, changed: false, empty: true), MemoCloseAction.skip);
      expect(memoCloseAction(isNew: true, changed: true, empty: false), MemoCloseAction.save);
      // 절만 달고 연 새 메모는 그대로 저장 (바뀐 것이 없어도)
      expect(memoCloseAction(isNew: true, changed: false, empty: false), MemoCloseAction.save);
      expect(memoCloseAction(isNew: false, changed: false, empty: false), MemoCloseAction.skip);
      expect(memoCloseAction(isNew: false, changed: false, empty: true), MemoCloseAction.skip);
      expect(memoCloseAction(isNew: false, changed: true, empty: false), MemoCloseAction.save);
      expect(memoCloseAction(isNew: false, changed: true, empty: true), MemoCloseAction.delete);
    });

    test('사진만 든 글은 빈 글이 아니다', () {
      expect(deltaHasEmbed([{'insert': '\n'}]), isFalse);
      expect(deltaHasEmbed([{'insert': {'image': 'id'}}, {'insert': '\n'}]), isTrue);
    });

    testWidgets('열어만 보고 닫으면 고친 날짜가 그대로다', (tester) async {
      await _openStores();
      final old = DateTime(2026, 11, 1, 9);
      // 글이 quillDelta에 든 메모와, 옛 방식(글 블록)으로 든 메모 둘 다
      final a = _memo('a', title: '지난달 메모', body: '적어 둔 글', at: old);
      final b = Memo(
          id: 'b', title: '', createdAt: old, updatedAt: old,
          blocks: [MemoBlock(id: 't', type: MemoBlockType.text, textContent: '여백에 적은 글')]);
      for (final m in [a, b]) {
        await MemoService.save(m);
        final before = MemoService.changes.value;
        // 완료 단추로도, 뒤로 가기로도
        await _openEditor(tester, m);
        await tester.tap(find.text('완료'));
        await tester.pumpAndSettle();
        expect(find.text('열기'), findsOneWidget);
        await _openEditor(tester, m);
        await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
        await tester.pumpAndSettle();
        expect(find.text('열기'), findsOneWidget);
        expect(MemoService.getById(m.id)!.updatedAt, old, reason: m.id);
        expect(MemoService.changes.value, before, reason: '저장하지 않음');
      }
    });

    testWidgets('고치면 저장하고, 모두 지우면 메모도 지운다', (tester) async {
      await _openStores();
      final old = DateTime(2026, 11, 1, 9);
      final m = _memo('a', title: '제목만 있는 메모', at: old);
      await MemoService.save(m);

      await _openEditor(tester, m);
      await tester.enterText(find.byType(TextField).first, '고친 제목');
      await tester.tap(find.text('완료'));
      await tester.pumpAndSettle();
      final saved = MemoService.getById('a')!;
      expect(saved.title, '고친 제목');
      expect(saved.updatedAt.isAfter(old), isTrue);

      await _openEditor(tester, saved);
      await tester.enterText(find.byType(TextField).first, '');
      await tester.tap(find.text('완료'));
      await tester.pumpAndSettle();
      expect(MemoService.getById('a'), isNull, reason: '지운 글이 되살아나지 않게');
    });

    testWidgets('빈 새 메모는 저장하지 않는다', (tester) async {
      await _openStores();
      await _openEditor(tester, null);
      await tester.tap(find.text('완료'));
      await tester.pumpAndSettle();
      expect(MemoService.getAll(), isEmpty);

      // 글을 적으면 저장한다
      await _openEditor(tester, null);
      await tester.enterText(find.byType(TextField).first, '새 제목');
      await tester.tap(find.text('완료'));
      await tester.pumpAndSettle();
      expect(MemoService.getAll().single.title, '새 제목');
    });
  });

  group('손글씨 잉크', () {
    test('먹·검정·흰색은 화면 밝기에 맞는 짝 색으로, 다른 색은 그대로', () {
      for (final (light, dark) in kInkPairs) {
        expect(inkFor(Color(light), true).toARGB32(), dark);
        expect(inkFor(Color(dark), false).toARGB32(), light);
      }
      // 말씀메모 편집기의 첫 펜
      expect(inkFor(Colors.black, true).toARGB32(), 0xFFFFFFFF);
      expect(inkFor(Colors.white, false).toARGB32(), 0xFF000000);
      expect(inkFor(Colors.black, false).toARGB32(), 0xFF000000);
      expect(inkFor(Colors.white, true).toARGB32(), 0xFFFFFFFF);
      expect(inkFor(const Color(0xFF12AB34), true).toARGB32(), 0xFF12AB34);
    });

    for (final dark in [false, true]) {
      testWidgets('다른 밝기에서 쓴 손글씨도 편집기에서 보이는 색으로 그린다 (${dark ? 'dark' : 'light'})', (tester) async {
        await _openStores();
        // 지금 화면과 반대 밝기에서 쓴 잉크 (라이트 화면이면 다크에서 쓴 밝은 먹)
        final stored = dark ? 0xFF2B2B2B : 0xFFE8E3D8;
        final m = Memo(
            id: 'ink', title: '손글씨', createdAt: DateTime(2026, 11, 1), updatedAt: DateTime(2026, 11, 1),
            blocks: [
              MemoBlock(id: 'd', type: MemoBlockType.drawing, strokes: [
                DrawStroke(points: const [Offset(20, 20), Offset(200, 20)], colorValue: stored, width: 6),
              ]),
            ]);
        await tester.pumpWidget(_app(MemoDetailPage(existingMemo: m), dark: dark));
        await tester.pumpAndSettle();
        final want = Color(dark ? 0xFFE8E3D8 : 0xFF2B2B2B);
        expect(
          find.byWidgetPredicate((w) => w is CustomPaint && w.painter != null &&
              w.painter.runtimeType.toString() == '_CanvasPainter'),
          paints..path(color: want),
        );
      });
    }
  });

  group('마이 탭 숫자', () {
    test('글 메모가 바뀌면 알린다', () async {
      await _openStores();
      var n = 0;
      void bump() => n++;
      MemoService.changes.addListener(bump);
      final m = await MemoService.create(content: '새 글');
      await MemoService.save(m);
      await MemoService.addVerse(m.id, _ref(1, '태초에 하나님이 천지를 창조하시니라'));
      await MemoService.delete(m.id);
      MemoService.changes.removeListener(bump);
      expect(n, 4);
    });

    testWidgets('다른 탭에서 남긴 표시·메모가 탭으로 돌아오면 들어가 있다', (tester) async {
      await _openStores();
      await tester.binding.setSurfaceSize(const Size(400, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final tab = ValueNotifier<int>(1);
      await tester.pumpWidget(_app(ValueListenableBuilder<int>(
        valueListenable: tab,
        builder: (_, i, __) => IndexedStack(index: i, children: const [
          SizedBox.shrink(),
          ProfilePage(),
          Material(child: SingleChildScrollView(child: MyRecordsSection())),
        ]),
      )));
      await tester.pumpAndSettle();
      Text memos() => tester.widget<Text>(find.descendant(
          of: find.byKey(const ValueKey('profile-memos'), skipOffstage: false),
          matching: find.text('0', skipOffstage: false)).first);
      expect(memos().data, '0');

      // 성경 탭에 가서 표시 하나(알림 없는 저장소)와 읽은 장 둘을 남김
      tab.value = 0;
      await tester.pumpAndSettle();
      await BookmarkService.save(_ref(1, '태초에 하나님이 천지를 창조하시니라'));
      (await SharedPreferences.getInstance())
          .setStringList('voyager_read_chapters', ['genesis_1', 'genesis_2']);

      tab.value = 1;
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byKey(const ValueKey('profile-memos')), matching: find.text('1')),
          findsOneWidget);
      expect(find.text('2'), findsWidgets); // 읽은 장

      // 글 메모는 탭이 보이는 채로도 바로 들어감
      await MemoService.create(content: '새 글');
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byKey(const ValueKey('profile-memos')), matching: find.text('2')),
          findsOneWidget);
    });
  });

  group('어린이 성경', () {
    testWidgets('늦게 온 앞 이야기의 말씀이 지금 이야기에 놓이지 않는다', (tester) async {
      SharedPreferences.setMockInitialValues({});
      KidsStory story(String id, String book) => KidsStory.fromJson({
            'id': id, 'order': 1, 'testament': 'ot', 'title': '이야기 $id', 'emoji': '',
            'ref': {'book': book, 'chapter': 1, 'verse': 1, 'chapterEnd': 1, 'verseEnd': 2},
            'story': ['한 줄'],
            'memory': {'book': book, 'chapter': 1, 'verse': 1},
            'think': ['하나', '둘'], 'prayer': '아멘.', 'verses': [],
          });
      // 장 본문을 우리가 정한 차례로 돌려준다: 둘째 이야기 것이 먼저, 첫째 것이 나중
      final pending = <String, Completer<ByteData?>>{};
      tester.binding.defaultBinaryMessenger.setMockMessageHandler('flutter/assets', (msg) {
        final key = utf8.decode(msg!.buffer.asUint8List(msg.offsetInBytes, msg.lengthInBytes));
        return (pending[Uri.decodeFull(key)] ??= Completer<ByteData?>()).future;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMessageHandler('flutter/assets', null));
      ByteData chapter(String first) =>
          ByteData.sublistView(Uint8List.fromList(utf8.encode(jsonEncode([first, '둘째 절']))));
      Completer<ByteData?> of(String book) =>
          pending.entries.firstWhere((e) => e.key.contains('/$book/1.json')).value;

      await tester.binding.setSurfaceSize(const Size(400, 3000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
          theme: _theme(false),
          home: KidsStoryPage(stories: [story('a', 'genesis'), story('b', 'exodus')], index: 0)));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.textContaining('이야기 b →'));
      await tester.pump();
      await tester.pump();

      of('exodus').complete(chapter('출애굽기의 말씀'));
      await tester.pump();
      await tester.pump();
      expect(find.text('출애굽기의 말씀'), findsOneWidget);

      of('genesis').complete(chapter('창세기의 말씀'));
      await tester.pump();
      await tester.pump();
      expect(find.text('창세기의 말씀'), findsNothing);
      expect(find.text('출애굽기의 말씀'), findsOneWidget);
    });
  });
}
