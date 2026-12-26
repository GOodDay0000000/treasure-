// lib/pages/verse_card_page.dart
//
// 말씀 카드 만들기 (2026-12-18, 사용자 요청): 마음에 와닿은 말씀을 예쁜 바탕에 적어
// 그림으로 저장하거나 카톡 등으로 보낸다. 본문은 고치지 못하게 하고(성경 그대로), 바탕·모양·글꼴·크기만 고른다.
// 들어오는 길: 나눔 탭 · 오늘의 말씀 · 본문에서 절을 고른 뒤 '카드' · 마이 탭.

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_strings.dart';
import '../models/verse_ref.dart';
import '../services/news_service.dart';
import '../services/verse_card_service.dart';
import '../services/verse_search_service.dart';
import 'sheets/treasure_icons.dart';
import 'sheets/card_scene.dart';
import 'sheets/verse_card_view.dart';

/// 말씀 없이 열면 오늘의 말씀으로 시작한다.
Future<void> openVerseCardMaker(BuildContext context, {VerseCardSpec? start}) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => VerseCardPage(start: start)));

class VerseCardPage extends StatefulWidget {
  final VerseCardSpec? start;
  const VerseCardPage({super.key, this.start});

  @override
  State<VerseCardPage> createState() => _VerseCardPageState();
}

class _VerseCardPageState extends State<VerseCardPage> {
  final _shot = GlobalKey();
  VerseCardSpec? _spec;
  VerseCardSpec? _verseSpec; // '내 글'로 갔다가 돌아올 때 되살릴 말씀
  final _own = TextEditingController();
  Uint8List? _photo;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _spec = widget.start;
    if (_spec?.isOwn ?? false) _own.text = _spec!.text;
    if (_spec == null) _startWithToday();
  }

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  /// 말씀 ↔ 내 글. 바탕·모양·글씨는 그대로 가져간다.
  Future<void> _setMode(bool own) async {
    final s = _spec;
    if (s == null || s.isOwn == own) return;
    if (own) {
      _verseSpec = s;
      _set(VerseCardSpec.own(_own.text.trim(), bg: s.bg, tall: s.tall, serif: s.serif, scale: s.scale));
    } else {
      var v = _verseSpec;
      if (v == null) {
        final d = await DailyVerse.forDay(DateTime.now(), await _version()) ??
            await DailyVerse.forDay(DateTime.now(), kDefaultVersion);
        if (d == null || !mounted) return;
        v = VerseCardSpec(book: d.book, chapter: d.chapter, v1: d.v1, v2: d.v2, text: d.text);
      }
      _set(v.copyWith(bg: s.bg, tall: s.tall, serif: s.serif, scale: s.scale));
    }
  }

  Future<String> _version() async =>
      (await SharedPreferences.getInstance()).getString('last_version') ?? kDefaultVersion;

  Future<void> _startWithToday() async {
    final v = await DailyVerse.forDay(DateTime.now(), await _version()) ??
        await DailyVerse.forDay(DateTime.now(), kDefaultVersion);
    if (!mounted || v == null) return;
    setState(() => _spec = VerseCardSpec(book: v.book, chapter: v.chapter, v1: v.v1, v2: v.v2, text: v.text));
  }

  void _set(VerseCardSpec s) => setState(() => _spec = s);

  /// 내 사진: 지금 찍거나 사진첩에서 고른다
  Future<void> _choosePhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            key: const ValueKey('card-photo-camera'),
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('사진 찍기'),
            onTap: () => Navigator.pop(sheet, ImageSource.camera),
          ),
          ListTile(
            key: const ValueKey('card-photo-gallery'),
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('사진첩에서 고르기'),
            onTap: () => Navigator.pop(sheet, ImageSource.gallery),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (source != null) await _pickPhoto(source);
  }

  /// 말로 바탕 만들기 (card_scene.dart)
  Future<void> _makeBackground() async {
    final s = _spec;
    if (s == null) return;
    final id = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _SceneSheet(spec: s),
    );
    if (id != null && mounted) _set(_spec!.copyWith(bg: id));
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final f = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 90);
      if (f == null) return;
      final bytes = await f.readAsBytes();
      if (!mounted) return;
      setState(() {
        _photo = bytes;
        _spec = _spec!.copyWith(bg: 'photo');
      });
    } catch (_) {
      _snack('사진을 불러오지 못했어요');
    }
  }

  Future<void> _pickVerse() async {
    final version = await _version();
    if (!mounted) return;
    final hit = await pickVerse(context, version);
    if (hit != null && mounted) {
      final s = _spec;
      _set(s == null ? hit : hit.copyWith(bg: s.bg, tall: s.tall, serif: s.serif, scale: s.scale));
    }
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
  }

  Future<Uint8List?> _render() async {
    final box = _shot.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (box == null) return null;
    // 긴 변 기준 또렷하게 (정사각 1080, 세로 1080×1920)
    final image = await box.toImage(pixelRatio: 1080 / box.size.width);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data?.buffer.asUint8List();
  }

  bool get _ready => _spec != null && _spec!.text.trim().isNotEmpty;

  /// 마이 탭에 모아 두기 (모양만 저장 — 볼 때 다시 그린다)
  Future<void> _save() async {
    final spec = _spec;
    if (spec == null || !_ready) return;
    if (spec.bg == 'photo') {
      _snack('내 사진 카드는 모아 둘 수 없어요. 보내기로 사진첩에 저장해 주세요');
      return;
    }
    await VerseCards.add(spec.copyWith(created: DateTime.now().millisecondsSinceEpoch));
    _snack('마이 탭에 모아 뒀어요');
  }

  /// 그림으로 내보내기 (폰은 공유 창 — 카톡·사진첩, 웹은 내려받기). 저장과는 따로다.
  Future<void> _share() async {
    final spec = _spec;
    if (spec == null || !_ready || _busy) return;
    setState(() => _busy = true);
    try {
      final png = await _render();
      if (png == null) throw StateError('no image');
      final name = spec.isOwn ? '보물_내글.png' : '보물_${spec.book}_${spec.chapter}_${spec.v1}.png';
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png', name: name)],
        fileNameOverrides: [name],
      ));
    } catch (_) {
      _snack('카드를 내보내지 못했어요. 다시 해 볼까요?');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    final bgColor = isDark ? const Color(0xFF0D1B2A) : const Color(0xFFF7F9FC);
    final ink = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? const Color(0xFF9DACBA) : const Color(0xFF666660);
    final line = isDark ? const Color(0xFF2C3E50) : const Color(0xFFDDD8CC);
    final spec = _spec;

    Widget label(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Text(t, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: sub)),
        );

    Widget choice(String t, bool on, VoidCallback f, {Key? key}) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: InkWell(
            key: key,
            onTap: f,
            borderRadius: BorderRadius.circular(99),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(
                color: on ? primary.withValues(alpha: 0.14) : null,
                border: Border.all(color: on ? primary : line, width: on ? 1.4 : 1),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(t,
                  style: TextStyle(
                      fontSize: 15, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: on ? primary : ink)),
            ),
          ),
        );

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text('말씀 카드',
            style: TextStyle(fontFamily: 'NanumMyeongjo', fontSize: 19, fontWeight: FontWeight.w700, color: ink)),
      ),
      body: spec == null
          ? Center(child: Text('말씀을 불러오고 있어요…', style: TextStyle(color: sub)))
          : Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.only(bottom: 16), children: [
                  // ── 무엇을 적을지 ──
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      choice('말씀', !spec.isOwn, () => _setMode(false), key: const ValueKey('card-mode-verse')),
                      choice('내 글', spec.isOwn, () => _setMode(true), key: const ValueKey('card-mode-own')),
                    ]),
                  ),
                  // ── 미리 보기 ──
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: spec.tall ? 230 : 340),
                        child: DecoratedBox(
                          decoration: BoxDecoration(boxShadow: [
                            BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 16, offset: const Offset(0, 6))
                          ]),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: RepaintBoundary(
                              key: _shot,
                              child: VerseCardView(key: const ValueKey('card-preview'), spec: spec, photo: _photo),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (!spec.isOwn)
                    Center(
                      child: TextButton.icon(
                        key: const ValueKey('card-change-verse'),
                        onPressed: _pickVerse,
                        icon: TIcon(TG.find, size: 20, color: primary),
                        label: Text('다른 말씀 고르기',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: primary)),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: TextField(
                        key: const ValueKey('card-own-text'),
                        controller: _own,
                        maxLength: VerseCardSpec.maxOwn,
                        minLines: 2,
                        maxLines: 5,
                        onChanged: (t) => _set(spec.copyWith(text: t.trim())),
                        style: TextStyle(fontSize: 16, height: 1.5, color: ink),
                        decoration: InputDecoration(
                          hintText: '기도, 감사, 다짐… 적고 싶은 글을 적어 보세요',
                          hintStyle: TextStyle(color: sub),
                          helperText: '내 글에는 성경 구절 표시가 붙지 않아요',
                          helperStyle: TextStyle(fontSize: 12.5, color: sub),
                          counterStyle: TextStyle(fontSize: 12.5, color: sub),
                          filled: true,
                          fillColor: isDark ? const Color(0xFF1B2D3F) : Colors.white,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                      ),
                    ),

                  // ── 바탕 ──
                  label('바탕'),
                  SizedBox(
                    height: 92,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        _BgSwatch(
                          key: const ValueKey('card-bg-photo'),
                          name: '내 사진', selected: spec.bg == 'photo', ink: ink, primary: primary,
                          onTap: _choosePhoto,
                          child: _photo != null
                              ? Image.memory(_photo!, fit: BoxFit.cover)
                              : Container(
                                  decoration: BoxDecoration(border: Border.all(color: line), borderRadius: BorderRadius.circular(10)),
                                  child: Icon(Icons.add_photo_alternate_outlined, color: sub, size: 26)),
                        ),
                        _BgSwatch(
                          key: const ValueKey('card-bg-made'),
                          name: '말로 만들기', selected: CardScene.isScene(spec.bg), ink: ink, primary: primary,
                          onTap: _makeBackground,
                          child: CardScene.isScene(spec.bg)
                              ? CustomPaint(
                                  painter: CardScenePainter(CardScene.fromId(spec.bg)!),
                                  child: const SizedBox.expand(),
                                )
                              : Container(
                                  decoration: BoxDecoration(border: Border.all(color: line), borderRadius: BorderRadius.circular(10)),
                                  child: Icon(Icons.auto_awesome_outlined, color: sub, size: 24)),
                        ),
                        for (final b in kCardBackgrounds)
                          _BgSwatch(
                            key: ValueKey('card-bg-${b.id}'),
                            name: b.name, selected: spec.bg == b.id, ink: ink, primary: primary,
                            onTap: () => _set(spec.copyWith(bg: b.id)),
                            child: Stack(fit: StackFit.expand, children: [
                              DecoratedBox(
                                  decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                          begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: b.colors))),
                              if (b.asset != null)
                                Image.asset(b.asset!, fit: BoxFit.cover, alignment: const Alignment(0, -0.55),
                                    cacheWidth: 160, errorBuilder: (_, _, _) => const SizedBox.shrink()),
                              Center(
                                  child: Text('가',
                                      style: TextStyle(
                                          fontFamily: 'NanumMyeongjo', fontSize: 20, fontWeight: FontWeight.w700, color: b.ink))),
                            ]),
                          ),
                      ],
                    ),
                  ),

                  // ── 모양 · 글꼴 · 크기 ──
                  label('모양'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Wrap(runSpacing: 8, children: [
                      choice('정사각 (프로필)', !spec.tall, () => _set(spec.copyWith(tall: false)), key: const ValueKey('card-square')),
                      choice('세로 (배경 화면)', spec.tall, () => _set(spec.copyWith(tall: true)), key: const ValueKey('card-tall')),
                    ]),
                  ),
                  label('글씨'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Wrap(runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      choice('명조', spec.serif, () => _set(spec.copyWith(serif: true))),
                      choice('고딕', !spec.serif, () => _set(spec.copyWith(serif: false))),
                      const SizedBox(width: 12),
                      IconButton(
                        tooltip: '글씨 작게',
                        onPressed: spec.scale <= 0.75 ? null : () => _set(spec.copyWith(scale: spec.scale - 0.1)),
                        icon: Text('가', style: TextStyle(fontSize: 15, color: ink)),
                      ),
                      IconButton(
                        tooltip: '글씨 크게',
                        onPressed: spec.scale >= 1.35 ? null : () => _set(spec.copyWith(scale: spec.scale + 0.1)),
                        icon: Text('가', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700, color: ink)),
                      ),
                    ]),
                  ),
                ]),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                  child: Row(children: [
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: OutlinedButton(
                          key: const ValueKey('card-save'),
                          onPressed: _ready ? _save : null,
                          style: OutlinedButton.styleFrom(
                              foregroundColor: primary, side: BorderSide(color: _ready ? primary : line), shape: const StadiumBorder()),
                          child: const Text('마이에 저장', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: FilledButton(
                          key: const ValueKey('card-share'),
                          onPressed: _busy || !_ready ? null : _share,
                          style: FilledButton.styleFrom(backgroundColor: primary, foregroundColor: onPrimary, shape: const StadiumBorder()),
                          child: Text(_busy ? '만드는 중…' : '보내기',
                              style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ]),
    );
  }
}

class _BgSwatch extends StatelessWidget {
  final String name;
  final bool selected;
  final Color ink, primary;
  final VoidCallback onTap;
  final Widget child;
  const _BgSwatch({super.key, required this.name, required this.selected, required this.ink,
      required this.primary, required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: '바탕 $name',
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Column(children: [
              Container(
                width: 60, height: 60,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: selected ? primary : Colors.transparent, width: 2.2)),
                child: ClipRRect(borderRadius: BorderRadius.circular(10), child: child),
              ),
              const SizedBox(height: 4),
              Text(name,
                  style: TextStyle(
                      fontSize: 12.5, fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                      color: selected ? primary : ink)),
            ]),
          ),
        ),
      );
}

/// 말씀 하나 고르기 (말씀 카드·나의 오늘이 함께 쓴다). 고르면 구절과 본문이 든 VerseCardSpec.
Future<VerseCardSpec?> pickVerse(BuildContext context, String version) => showModalBottomSheet<VerseCardSpec>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => VersePickerSheet(version: version),
    );

/// 카드에 적을 말씀 고르기: '요 3:16'처럼 적거나 낱말로 찾는다.
class VersePickerSheet extends StatefulWidget {
  final String version;
  const VersePickerSheet({super.key, required this.version});

  @override
  State<VersePickerSheet> createState() => VersePickerSheetState();
}

class VersePickerSheetState extends State<VersePickerSheet> {
  final _field = TextEditingController();
  Timer? _wait;
  List<VerseHit> _hits = const [];
  bool _searching = false;
  String? _noVerse; // 적은 구절이 그 장에 없는 절일 때의 안내 ('요 3:99')

  @override
  void initState() {
    super.initState();
    VerseSearch.load(widget.version);
  }

  @override
  void dispose() {
    _wait?.cancel();
    _field.dispose();
    super.dispose();
  }

  void _changed(String q) {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 400), () => _run(q.trim()));
  }

  Future<void> _run(String q) async {
    if (q.isEmpty) {
      setState(() {
        _hits = const [];
        _noVerse = null;
        _searching = false; // 찾는 중에 칸을 비우면 '찾고 있어요'가 남던 것
      });
      return;
    }
    setState(() => _searching = true);
    final text = await VerseSearch.load(widget.version);
    var hits = <VerseHit>[];
    final ref = VerseSearch.parse(q);
    String? noVerse;
    if (ref != null) {
      final ch = text[ref.bookKey]?[ref.chapter - 1] ?? const <String>[];
      final from = ref.verse ?? 1;
      // 그 장에 없는 절을 적었으면 ('요 3:99', '요 3:16-99') 다른 절을 대신 보여 주지 않고 없다고 알린다
      final last = ref.lastVerse ?? ref.endVerse ?? from;
      if (ref.verse != null && ch.isNotEmpty && (from > ch.length || last > ch.length)) {
        noVerse = '이 장은 ${ch.length}절까지 있어요';
      } else {
        for (var v = from; v <= ch.length && v < from + (ref.verse == null ? ch.length : 6); v++) {
          if (ch[v - 1].trim().isNotEmpty) hits.add(VerseHit(ref.bookKey, ref.chapter, v, ch[v - 1]));
        }
      }
    }
    if (hits.isEmpty && noVerse == null) hits = (await VerseSearch.search(widget.version, q)).take(60).toList();
    if (!mounted) return;
    final now = _field.text.trim();
    if (now != q) {
      // 그사이 칸이 비었으면 더 찾을 것이 없다 (다른 말이 적혔으면 그 찾기가 끝나며 끈다)
      if (now.isEmpty && _searching) setState(() => _searching = false);
      return;
    }
    setState(() {
      _hits = hits;
      _noVerse = noVerse;
      _searching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? const Color(0xFF9DACBA) : const Color(0xFF666660);
    final gold = isDark ? const Color(0xFFD9B95E) : const Color(0xFF8A6A1C);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              key: const ValueKey('card-verse-field'),
              controller: _field,
              autofocus: true,
              onChanged: _changed,
              textInputAction: TextInputAction.search,
              onSubmitted: (q) => _run(q.trim()),
              decoration: InputDecoration(
                hintText: '요 3:16, 시편 23편, 또는 낱말',
                prefixIcon: const Padding(padding: EdgeInsets.all(12), child: TIcon(TG.find, size: 22)),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          Expanded(
            child: _hits.isEmpty
                ? Center(
                    child: Text(
                        _searching
                            ? '찾고 있어요…'
                            : _field.text.trim().isEmpty
                                ? '적을 말씀을 찾아보세요'
                                : _noVerse ?? '찾은 말씀이 없어요',
                        style: TextStyle(fontSize: 15, color: sub)))
                : ListView.separated(
                    itemCount: _hits.length,
                    separatorBuilder: (_, _) => Divider(height: 1, color: sub.withValues(alpha: 0.2)),
                    itemBuilder: (_, i) {
                      final h = _hits[i];
                      return InkWell(
                        key: ValueKey('card-hit-${h.ref}'),
                        onTap: () => Navigator.pop(
                            context,
                            VerseCardSpec(
                                book: h.bookKey, chapter: h.chapter, v1: h.verse, v2: h.verse, text: h.text.trim())),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${BibleBookNames.get(h.bookKey, AppLocale.current)} ${h.chapter}:${h.verse}',
                                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: gold)),
                            const SizedBox(height: 3),
                            Text(h.text,
                                style: TextStyle(fontFamily: 'NanumMyeongjo', fontSize: 16, height: 1.6, color: ink)),
                          ]),
                        ),
                      );
                    }),
          ),
        ]),
      ),
    );
  }
}

/// 말로 바탕 만들기: 적은 말에서 아는 낱말을 찾아 그려 보여 주고, 마음에 들면 쓴다. (AI 그림이 아니다)
class _SceneSheet extends StatefulWidget {
  final VerseCardSpec spec;
  const _SceneSheet({required this.spec});

  @override
  State<_SceneSheet> createState() => _SceneSheetState();
}

class _SceneSheetState extends State<_SceneSheet> {
  final _c = TextEditingController();
  String? _asked; // 방금 물은 말
  CardScene? _scene;
  int _variant = 0;

  @override
  void initState() {
    super.initState();
    final now = CardScene.fromId(widget.spec.bg);
    if (now != null) {
      _asked = now.words;
      _scene = now;
      _variant = now.variant;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _ask(String words) {
    final w = words.trim();
    if (w.isEmpty) return;
    _c.clear();
    setState(() {
      _asked = w;
      _variant = 0;
      _scene = CardScene.fromWords(w);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    final ink = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = isDark ? const Color(0xFF9DACBA) : const Color(0xFF666660);
    final line = isDark ? const Color(0xFF2C3E50) : const Color(0xFFDDD8CC);
    final scene = _scene;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('어떤 바탕을 그려 드릴까요?',
              style: TextStyle(fontFamily: 'NanumMyeongjo', fontSize: 19, fontWeight: FontWeight.w700, color: ink)),
          const SizedBox(height: 4),
          Text('적은 말에서 아는 낱말을 찾아 앱이 직접 그려요.', style: TextStyle(fontSize: 13.5, color: sub)),
          const SizedBox(height: 12),
          if (_asked == null)
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in kSceneExamples)
                ActionChip(
                  key: ValueKey('scene-example-$e'),
                  label: Text(e, style: TextStyle(fontSize: 14, color: ink)),
                  side: BorderSide(color: line),
                  backgroundColor: Colors.transparent,
                  onPressed: () => _ask(e),
                ),
            ])
          else ...[
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(color: primary, borderRadius: BorderRadius.circular(16)),
                child: Text(_asked!, style: TextStyle(fontSize: 15, color: onPrimary)),
              ),
            ),
            const SizedBox(height: 10),
            if (scene == null)
              Text('아는 낱말을 찾지 못했어요. 이런 말을 알아들어요:\n노을 · 새벽 · 밤 · 맑은 하늘 · 금빛 · 봄 · 바다 · 산 · 언덕 · 숲 · 별 · 달 · 구름 · 해 · 눈 · 꽃 · 십자가',
                  key: const ValueKey('scene-none'),
                  style: TextStyle(fontSize: 14.5, height: 1.55, color: ink))
            else ...[
              Text('${scene.understood.join(' · ')} — 이렇게 그려 봤어요.',
                  key: const ValueKey('scene-reply'),
                  style: TextStyle(fontSize: 14.5, height: 1.5, color: ink)),
              const SizedBox(height: 10),
              Center(
                child: SizedBox(
                  width: widget.spec.tall ? 150 : 220,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: VerseCardView(
                        key: const ValueKey('scene-preview'),
                        spec: widget.spec.copyWith(bg: CardScene.idOf(scene.words, _variant))),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('scene-again'),
                    onPressed: () => setState(() {
                      _variant++;
                      _scene = CardScene.fromWords(scene.words, _variant);
                    }),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: ink, side: BorderSide(color: line), minimumSize: const Size.fromHeight(46)),
                    child: const Text('다르게 그리기', style: TextStyle(fontSize: 15)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    key: const ValueKey('scene-use'),
                    onPressed: () => Navigator.pop(context, CardScene.idOf(scene.words, _variant)),
                    style: FilledButton.styleFrom(
                        backgroundColor: primary, foregroundColor: onPrimary, minimumSize: const Size.fromHeight(46)),
                    child: const Text('이 바탕 쓰기', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  ),
                ),
              ]),
            ],
          ],
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: TextField(
                key: const ValueKey('scene-field'),
                controller: _c,
                textInputAction: TextInputAction.send,
                onSubmitted: _ask,
                style: TextStyle(fontSize: 16, color: ink),
                decoration: InputDecoration(
                  hintText: '예: 노을 지는 바다',
                  hintStyle: TextStyle(color: sub),
                  isDense: true,
                  filled: true,
                  fillColor: isDark ? const Color(0xFF1B2D3F) : const Color(0xFFF1EFEA),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const ValueKey('scene-send'),
              tooltip: '그려 달라고 하기',
              onPressed: () => _ask(_c.text),
              style: IconButton.styleFrom(backgroundColor: primary, foregroundColor: onPrimary),
              icon: const Icon(Icons.arrow_upward_rounded),
            ),
          ]),
        ]),
      ),
    );
  }
}
