// 성경 지도 — 성경에 나오는 곳을 직접 그린 지도 위에. 곳을 누르면 그 곳이 나오는 절을 본문 그대로 보여 준다.
// 지도 그림은 바깥 지도(타일)를 쓰지 않고 앱에 든 땅 모양으로 그려서 인터넷이 없어도 된다.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/map_service.dart';
import 'search_page.dart';
import 'sheets/study_style.dart';

class BibleMapPage extends StatefulWidget {
  /// 처음부터 이 곳을 가운데에 두고 연다 (개역한글 이름)
  final String? focus;
  const BibleMapPage({super.key, this.focus});

  @override
  State<BibleMapPage> createState() => _BibleMapPageState();
}

// 보는 범위 (서, 동, 남, 북)
const _views = <(String, double, double, double, double)>[
  ('이스라엘 땅', 34.0, 36.6, 30.9, 33.5),
  ('성경의 세계', 9.0, 49.0, 25.0, 45.0),
  ('애굽과 광야', 29.5, 36.0, 27.5, 32.0),
];

/// 가장 가까이 당길 수 있는 배율 — 손으로 당길 때와 앱이 곳으로 옮길 때가 같아야 한다
const _maxScale = 60.0;

/// 이름으로 본문을 찾아도 되는 곳인가 — 한두 글자 이름(단·아이·가나·실로·수가)은 다른 낱말이 더 많이 걸린다
bool _searchable(String name) => name.replaceAll(' ', '').runes.length >= 3;

class _BibleMapPageState extends State<BibleMapPage> with SingleTickerProviderStateMixin {
  final _ctrl = TransformationController();
  late final _anim =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  Animation<Matrix4>? _move;
  MapData? _data;
  Size _viewport = Size.zero;
  String _view = _views.first.$1;
  MapPlace? _selected;
  MapRoute? _route; // 지금 그려 둔 길
  bool _placed = false;

  @override
  void initState() {
    super.initState();
    _anim.addListener(() {
      if (_move != null) _ctrl.value = _move!.value;
    });
    MapData.load().then((d) {
      if (mounted) setState(() => _data = d);
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  double get _scale => _scaleOf(_ctrl.value);

  /// 지도가 화면을 다 덮는 가장 작은 배율 (이보다 멀어지면 지도 밖 빈 곳이 보인다)
  double get _minScale => math.max(
      _viewport.width / MapData.sceneWidth, _viewport.height / MapData.sceneHeight);

  Matrix4 _fit(Rect r) {
    // 손으로 당길 수 있는 배율 안에서만 (넓은 화면에서 가까운 곳을 열 때 _maxScale을 넘지 않게)
    final s = math.max(
        _minScale,
        math.min(_maxScale, math.min(_viewport.width / r.width, _viewport.height / r.height)));
    // 지도 밖이 보이지 않게 가장자리에서 멈춘다.
    // 아래 끝은 0을 넘지 않게 — 배율이 _minScale일 때 소수 계산 끝자리 때문에 아주 작은 양수가 되면 clamp가 터진다
    final minX = math.min(0.0, _viewport.width - MapData.sceneWidth * s);
    final minY = math.min(0.0, _viewport.height - MapData.sceneHeight * s);
    final tx = (_viewport.width / 2 - r.center.dx * s).clamp(minX, 0.0);
    final ty = (_viewport.height / 2 - r.center.dy * s).clamp(minY, 0.0);
    return Matrix4(s, 0, 0, 0, 0, s, 0, 0, 0, 0, 1, 0, tx, ty, 0, 1);
  }

  void _go(Matrix4 to) {
    _move = Matrix4Tween(begin: _ctrl.value, end: to)
        .animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic));
    _anim.forward(from: 0);
  }

  void _showView(String name) {
    final v = _views.firstWhere((e) => e.$1 == name);
    setState(() => _view = name);
    _go(_fit(MapData.box(v.$2, v.$3, v.$4, v.$5)));
  }

  /// 그 곳을 가운데에 두고 가까이
  void _focus(MapPlace p) {
    _go(_fit(_near(p)));
    setState(() => _view = '');
  }

  Rect _near(MapPlace p) {
    final near = switch (p.kind) { 'region' => 2.2, 'island' => 2.0, _ => p.tier == 3 ? 0.45 : 0.9 };
    final w = near * 27.0; // 지도 그림 위의 폭
    final h = w * _viewport.height / math.max(1, _viewport.width);
    // 아래에서 올라오는 창에 가리지 않게 그 곳을 화면 위쪽 1/4 자리에 둔다
    return Rect.fromCenter(center: p.scene.translate(0, h * 0.25), width: w, height: h);
  }

  void _open(MapPlace p) {
    setState(() => _selected = p);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PlaceSheet(place: p),
    ).whenComplete(() {
      if (mounted) setState(() => _selected = null);
    });
  }

  void _tap(Offset scene) {
    final d = _data;
    if (d == null) return;
    final s = _scale;
    MapPlace? best;
    var bestD = 26.0; // 화면에서 26픽셀 안
    final onRoute = _stopsOf(_route);
    for (final p in d.places) {
      if (!_shown(p, s) && !onRoute.contains(p)) continue;
      final dist = (p.scene - scene).distance * s;
      if (dist < bestD) {
        bestD = dist;
        best = p;
      }
    }
    if (best != null) _open(best);
  }

  Future<void> _list() async {
    final d = _data;
    if (d == null) return;
    final p = await showModalBottomSheet<MapPlace>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PlaceList(places: d.places),
    );
    if (p == null || !mounted) return;
    _focus(p);
    _open(p);
  }

  /// 길 고르기 — 고르면 그 길을 그리고 길이 다 보이게 옮긴다
  Future<void> _pickRoute() async {
    final d = _data;
    if (d == null) return;
    final r = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RouteList(routes: d.routes, current: _route),
    );
    if (r == null || !mounted) return;
    if (r is! MapRoute) {
      setState(() => _route = null); // 길 지우기
      return;
    }
    var box = Rect.fromPoints(r.stops.first.place.scene, r.stops.first.place.scene);
    for (final s in r.stops) {
      box = box.expandToInclude(Rect.fromCircle(center: s.place.scene, radius: 1));
    }
    setState(() {
      _route = r;
      _view = '';
    });
    _go(_fit(box.inflate(math.max(box.width, box.height) * 0.2 + 4))); // 가장자리 이름이 잘리지 않게 넉넉히
  }

  /// 들른 곳을 차례로 — 곳을 고르면 그 곳으로
  Future<void> _showStops() async {
    final r = _route;
    if (r == null) return;
    final p = await showModalBottomSheet<MapPlace>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RouteSheet(route: r),
    );
    if (p == null || !mounted) return;
    _focus(p);
    _open(p);
  }

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    final d = _data;
    final route = _route;
    return StudyScaffold(
      title: '성경 지도',
      child: Column(children: [
        SizedBox(
          height: 58,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: StudyTag('곳 찾기', key: const ValueKey('map-list'), onTap: _list),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: StudyTag('성경 속 길',
                    key: const ValueKey('map-routes'), selected: route != null, onTap: _pickRoute),
              ),
              for (final v in _views)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: StudyTag(v.$1,
                      key: ValueKey('map-view-${v.$1}'),
                      selected: _view == v.$1,
                      onTap: () => _showView(v.$1)),
                ),
            ],
          ),
        ),
        Expanded(
          child: d == null
              ? const Center(child: CircularProgressIndicator())
              : LayoutBuilder(builder: (context, box) {
                  _viewport = box.biggest;
                  if (!_placed) {
                    _placed = true;
                    final f = widget.focus == null
                        ? null
                        : d.places.where((p) => p.name == widget.focus).firstOrNull;
                    // 그리는 중이라 setState 없이 자리만 잡는다
                    if (f != null) {
                      _view = '';
                      _ctrl.value = _fit(_near(f));
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) _open(f);
                      });
                    } else {
                      final v = _views.firstWhere((e) => e.$1 == _view);
                      _ctrl.value = _fit(MapData.box(v.$2, v.$3, v.$4, v.$5));
                    }
                  }
                  final palette = _Palette(c);
                  return Stack(children: [
                    Positioned.fill(child: ClipRect(
                    child: ColoredBox(
                      color: palette.sea,
                      child: InteractiveViewer(
                        key: const ValueKey('map-viewer'),
                        transformationController: _ctrl,
                        constrained: false,
                        minScale: _minScale,
                        maxScale: _maxScale,
                        onInteractionStart: (_) {
                          _anim.stop();
                          if (_view.isNotEmpty) setState(() => _view = '');
                        },
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapUp: (e) => _tap(e.localPosition),
                          child: CustomPaint(
                            size: Size(MapData.sceneWidth, MapData.sceneHeight),
                            painter: _MapPainter(d, _ctrl, palette, _selected, route),
                          ),
                        ),
                      ),
                    ),
                    )),
                    if (route != null)
                      Positioned(
                        left: 12, right: 12, top: 10,
                        child: _RouteBar(
                          route: route,
                          onStops: _showStops,
                          onClose: () => setState(() => _route = null),
                        ),
                      ),
                  ]);
                }),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line, width: 0.8))),
          child: Text(
            '${route != null ? '점선은 ${route.basis} · 실제 길 모양은 아니에요' : '곳을 누르면 말씀이 보여요 · 빈 동그라미는 추정 위치'}\n'
            '자리 OpenBible.info (CC BY 4.0) · 땅 모양 Natural Earth',
            textAlign: TextAlign.center,
            style: c.small.copyWith(fontSize: 12),
          ),
        ),
      ]),
    );
  }
}

/// 가로 배율 (getMaxScaleOnAxis는 깊이 축 1까지 세어서 멀리 볼 때 틀린다)
double _scaleOf(Matrix4 m) => m.storage[0];

/// 얼마나 당겼는지에 따라 보이는 곳
bool _shown(MapPlace p, double scale) =>
    p.tier == 1 || (p.tier == 2 && scale >= 0.8) || scale >= 4.2;

Set<MapPlace> _stopsOf(MapRoute? r) => {if (r != null) for (final s in r.stops) s.place};

class _Palette {
  final StudyColors c;
  const _Palette(this.c);
  Color get sea => c.isDark ? const Color(0xFF0F2233) : const Color(0xFFD9E6EC);
  Color get land => c.isDark ? const Color(0xFF24364A) : const Color(0xFFF7F2E6);
  Color get coast => c.isDark ? const Color(0xFF4A6078) : const Color(0xFFB4A88F);
  Color get water => c.isDark ? const Color(0xFF2F5A77) : const Color(0xFF9DBFD1);
  Color get waterInk => c.isDark ? const Color(0xFF8FB8D2) : const Color(0xFF3F6E88);
  Color get route => c.isDark ? const Color(0xFFE5937A) : const Color(0xFFA5402F);
}

class _MapPainter extends CustomPainter {
  final MapData data;
  final TransformationController ctrl;
  final _Palette pal;
  final MapPlace? selected;
  final MapRoute? route;
  _MapPainter(this.data, this.ctrl, this.pal, this.selected, this.route) : super(repaint: ctrl);

  static final _labels = <String, TextPainter>{};

  TextPainter _label(MapPlace p) {
    final c = pal.c;
    final key = '${p.name}|${c.isDark}';
    return _labels[key] ??= () {
      final style = switch (p.kind) {
        'region' => TextStyle(
            fontSize: p.tier == 1 ? 15 : 13, letterSpacing: 3, color: c.sub,
            fontWeight: FontWeight.w700, fontFamily: 'NanumMyeongjo'),
        // 앱에 든 명조 글꼴만 쓴다 — 웹에서 드문 글자(벧·욥·밧)가 네모로 보이지 않게
        'water' => TextStyle(
            fontSize: 12.5, color: pal.waterInk, fontFamily: 'NanumMyeongjo',
            fontWeight: FontWeight.w700),
        _ => TextStyle(
            fontSize: p.tier == 1 ? 14.5 : 13, color: c.ink, fontFamily: 'NanumMyeongjo',
            fontWeight: p.tier == 1 ? FontWeight.w800 : FontWeight.w700),
      };
      return TextPainter(
        text: TextSpan(text: p.name, style: style),
        textDirection: TextDirection.ltr,
      )..layout();
    }();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = _scaleOf(ctrl.value);
    final c = pal.c;
    canvas.drawPath(data.land, Paint()..color = pal.land);
    canvas.drawPath(
        data.land,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1 / s
          ..color = pal.coast);
    canvas.drawPath(
        data.rivers,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 / s
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = pal.water);
    canvas.drawPath(data.lakes, Paint()..color = pal.sea);
    canvas.drawPath(
        data.lakes,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0 / s
          ..color = pal.water);

    final onRoute = _stopsOf(route);
    if (route != null) _paintRoute(canvas, route!, s);

    // 이름표 — 중요한 곳부터 놓고, 겹치면 이름은 빼고 점만 남긴다 (길 위의 곳은 늘, 맨 먼저)
    final list = [for (final p in data.places) if (_shown(p, s) || onRoute.contains(p)) p]
      ..sort((a, b) => onRoute.contains(a) != onRoute.contains(b)
          ? (onRoute.contains(a) ? -1 : 1)
          : a.tier != b.tier
          ? a.tier - b.tier
          : (a.kind == 'water') != (b.kind == 'water')
              ? (a.kind == 'water' ? -1 : 1) // 물 이름은 물 위에 먼저
              : b.count - a.count);
    final taken = <Rect>[];
    final dot = Paint()..color = c.gold;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = c.gold;
    for (final p in list) {
      final o = p.scene;
      final at = o * s; // 화면 크기로 잰 자리 (겹침 계산용)
      final tp = _label(p);
      final point = p.kind == 'region' || p.kind == 'water';
      canvas.save();
      canvas.translate(o.dx, o.dy);
      canvas.scale(1 / s);
      if (!point) {
        final r = p.tier == 1 ? 4.2 : 3.4;
        if (p.kind == 'mount') {
          final tri = Path()
            ..moveTo(0, -r - 1.5)
            ..lineTo(r + 1.2, r)
            ..lineTo(-r - 1.2, r)
            ..close();
          canvas.drawPath(tri, p.guess ? ring : dot);
        } else if (p.guess) {
          canvas.drawCircle(Offset.zero, r - 0.6, Paint()..color = pal.land);
          canvas.drawCircle(Offset.zero, r - 0.6, ring);
        } else {
          canvas.drawCircle(Offset.zero, r, dot);
        }
        if (identical(p, selected)) {
          canvas.drawCircle(Offset.zero, r + 5, ring);
        }
      }
      // 이름 자리: 오른쪽 → 왼쪽 → 위 → 아래 (땅·바다 이름은 가운데)
      final w = tp.width, h = tp.height;
      final tries = p.kind == 'water'
          ? [Offset(12, -h / 2), Offset(-12 - w, -h / 2), Offset(-w / 2, -h / 2)] // 물을 가리지 않게 옆에
          : point
          ? [Offset(-w / 2, -h / 2)]
          : [Offset(7, -h / 2), Offset(-7 - w, -h / 2), Offset(-w / 2, -h - 6), Offset(-w / 2, 6)];
      for (final t in tries) {
        final rect = (at + t & Size(w, h)).inflate(1.5);
        if (taken.any(rect.overlaps)) continue;
        taken.add(rect);
        tp.paint(canvas, t);
        break;
      }
      if (!point) taken.add(Rect.fromCircle(center: at, radius: 5));
      canvas.restore();
    }
  }

  /// 길 — 들른 곳을 차례로 이은 점선과, 가는 쪽을 알리는 작은 화살
  void _paintRoute(Canvas canvas, MapRoute r, double s) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 / s
      ..strokeCap = StrokeCap.round
      ..color = pal.route;
    final fill = Paint()..color = pal.route;
    final dash = 6.0 / s, gap = 5.0 / s;
    final drawn = <String>{};
    for (var i = 0; i + 1 < r.stops.length; i++) {
      final a = r.stops[i].place, b = r.stops[i + 1].place;
      // 갔던 길을 되짚어 올 때는 다시 그리지 않는다 (차례는 '들른 곳'에서)
      if (!drawn.add(a.name.compareTo(b.name) < 0 ? '${a.name}>${b.name}' : '${b.name}>${a.name}')) {
        continue;
      }
      final from = a.scene, d = b.scene - from;
      final len = d.distance;
      if (len == 0) continue;
      final u = d / len;
      for (var t = 0.0; t < len; t += dash + gap) {
        canvas.drawLine(from + u * t, from + u * math.min(len, t + dash), line);
      }
      if (len * s < 34) continue; // 너무 짧으면 화살은 뺀다
      final m = from + u * (len / 2), n = Offset(-u.dy, u.dx), h = 5.5 / s;
      canvas.drawPath(
          Path()
            ..moveTo(m.dx + u.dx * h, m.dy + u.dy * h)
            ..lineTo(m.dx - u.dx * h + n.dx * h * 0.8, m.dy - u.dy * h + n.dy * h * 0.8)
            ..lineTo(m.dx - u.dx * h - n.dx * h * 0.8, m.dy - u.dy * h - n.dy * h * 0.8)
            ..close(),
          fill);
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) =>
      old.route != route ||
      old.selected != selected || old.pal.c.isDark != pal.c.isDark || old.data != data;
}

/// 곳 하나 — 이름과 그 곳이 나오는 절 (본문 그대로)
class _PlaceSheet extends StatelessWidget {
  final MapPlace place;
  const _PlaceSheet({required this.place});

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    final p = place;
    return DraggableScrollableSheet(
      initialChildSize: 0.55,
      minChildSize: 0.3,
      maxChildSize: 0.92,
      expand: false,
      builder: (_, scroll) => Container(
        key: const ValueKey('map-place-sheet'),
        decoration: BoxDecoration(
          color: c.paper,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
          children: [
            Center(
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                    color: c.sub.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 18),
            Text(p.name, style: c.serif(24)),
            const SizedBox(height: 4),
            Text('${p.kindLabel} · ${p.en} · 성경에 ${p.count}절', style: c.small),
            if (p.note != null)
              Padding(
                key: const ValueKey('map-place-note'),
                padding: const EdgeInsets.only(top: 6),
                child: Text(p.note!, style: c.small.copyWith(color: c.ink)),
              ),
            if (p.guess)
              Container(
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: c.line),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '추정 위치 — 이 곳이 정확히 어디인지는 학자들 사이에 견해가 갈려요. '
                  '지도에는 가장 많이 꼽히는 자리를 찍었어요.',
                  style: c.small,
                ),
              ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(width: 28, height: 2, color: c.gold)),
            const SizedBox(height: 4),
            for (final r in p.refs) VerseQuote(r),
            // 짧은 이름은 찾기 결과가 거의 다른 낱말이라 단추를 두지 않는다
            if (_searchable(p.name)) ...[
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: StudyTag("'${p.name}' 더 찾아보기",
                    key: const ValueKey('map-place-search'),
                    onTap: () => openSearch(context, p.name)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 곳 모두 — 가나다 순, 적어서 좁히기
class _PlaceList extends StatefulWidget {
  final List<MapPlace> places;
  const _PlaceList({required this.places});
  @override
  State<_PlaceList> createState() => _PlaceListState();
}

class _PlaceListState extends State<_PlaceList> {
  String _q = '';
  late final _sorted = [...widget.places]..sort((a, b) => a.name.compareTo(b.name));

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    final q = _q.trim().toLowerCase();
    final list = q.isEmpty
        ? _sorted
        : [for (final p in _sorted) if (p.name.contains(q) || p.en.toLowerCase().contains(q)) p];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        expand: false,
        builder: (_, scroll) => Container(
          decoration: BoxDecoration(
            color: c.paper,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              child: TextField(
                key: const ValueKey('map-list-field'),
                onChanged: (v) => setState(() => _q = v),
                style: TextStyle(fontSize: 17, color: c.ink),
                decoration: InputDecoration(
                  hintText: '곳 이름 (예: 베들레헴)',
                  hintStyle: TextStyle(color: c.sub),
                  isDense: true,
                  enabledBorder:
                      UnderlineInputBorder(borderSide: BorderSide(color: c.line)),
                  focusedBorder:
                      UnderlineInputBorder(borderSide: BorderSide(color: c.gold, width: 1.6)),
                ),
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? Center(child: Text('지도에 없는 곳이에요', style: c.small))
                  : ListView.builder(
                      controller: scroll,
                      padding: const EdgeInsets.only(bottom: 24),
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final p = list[i];
                        return InkWell(
                          key: ValueKey('map-list-${p.name}'),
                          onTap: () => Navigator.pop(context, p),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                            child: Row(children: [
                              Expanded(child: Text(p.name, style: c.serif(17))),
                              Text('${p.kindLabel} · ${p.count}절${p.guess ? ' · 추정' : ''}',
                                  style: c.small),
                            ]),
                          ),
                        );
                      },
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// 지도 위에 뜨는 길 이름 줄
class _RouteBar extends StatelessWidget {
  final MapRoute route;
  final VoidCallback onStops, onClose;
  const _RouteBar({required this.route, required this.onStops, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    return Material(
      key: const ValueKey('map-route-bar'),
      color: c.paper,
      elevation: 3,
      shadowColor: Colors.black38,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(route.name, style: c.serif(15.5), maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text(route.range, style: c.small.copyWith(fontSize: 12)),
            ]),
          ),
          StudyTag('들른 곳', key: const ValueKey('map-route-stops'), onTap: onStops),
          IconButton(
            key: const ValueKey('map-route-close'),
            tooltip: '길 지우기',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.close_rounded, size: 20, color: c.sub),
            onPressed: onClose,
          ),
        ]),
      ),
    );
  }
}

Widget _sheetBox(StudyColors c, ScrollController scroll, List<Widget> children, {Key? key}) =>
    Container(
      key: key,
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
        children: [
          Center(
            child: Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                  color: c.sub.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 18),
          ...children,
        ],
      ),
    );

/// 길 고르기
class _RouteList extends StatelessWidget {
  final List<MapRoute> routes;
  final MapRoute? current;
  const _RouteList({required this.routes, this.current});

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.3,
      maxChildSize: 0.9,
      expand: false,
      builder: (_, scroll) => _sheetBox(c, scroll, [
        Text('성경 속 길', style: c.serif(22)),
        const SizedBox(height: 6),
        Text(
          '본문에 이름이 나오는 순서대로 곳을 이었어요. 지도에 있는 곳만 이었고, '
          '선은 실제로 다닌 길의 모양이 아니에요.',
          style: c.small,
        ),
        const SizedBox(height: 8),
        for (final r in routes)
          InkWell(
            key: ValueKey('map-route-${r.id}'),
            onTap: () => Navigator.pop(context, r),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration:
                  BoxDecoration(border: Border(bottom: BorderSide(color: c.line, width: 0.7))),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(r.name, style: c.serif(17)),
                    const SizedBox(height: 3),
                    Text('${r.range} · 들른 곳 ${r.stops.length}', style: c.small),
                  ]),
                ),
                Icon(identical(r, current) ? Icons.check_rounded : Icons.chevron_right_rounded,
                    size: 20, color: identical(r, current) ? c.gold : c.sub),
              ]),
            ),
          ),
        if (current != null) ...[
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: StudyTag('길 지우기',
                key: const ValueKey('map-route-clear'), onTap: () => Navigator.pop(context, false)),
          ),
        ],
      ]),
    );
  }
}

/// 길 하나 — 들른 곳을 차례로, 곳마다 그 이름이 나오는 절 (본문 그대로)
class _RouteSheet extends StatelessWidget {
  final MapRoute route;
  const _RouteSheet({required this.route});

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.3,
      maxChildSize: 0.94,
      expand: false,
      builder: (_, scroll) => _sheetBox(c, scroll, key: const ValueKey('map-route-sheet'), [
        Text(route.name, style: c.serif(22)),
        const SizedBox(height: 4),
        Text('${route.range} · 본문에 나오는 순서', style: c.small),
        if (route.note != null)
          Padding(
            key: const ValueKey('map-route-note'),
            padding: const EdgeInsets.only(top: 8),
            child: Text(route.note!, style: c.small.copyWith(color: c.ink)),
          ),
        const SizedBox(height: 14),
        Align(
              alignment: Alignment.centerLeft,
              child: Container(width: 28, height: 2, color: c.gold)),
        for (final (i, s) in route.stops.indexed)
          Column(
            key: ValueKey('map-stop-$i'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => Navigator.pop(context, s.place),
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Row(children: [
                    SizedBox(
                      width: 26,
                      child: Text('${i + 1}',
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w800, color: c.gold)),
                    ),
                    Expanded(child: Text(s.place.name, style: c.serif(17))),
                    Text(s.place.guess ? '추정 · 지도에서' : '지도에서',
                        key: s.place.guess ? ValueKey('map-stop-guess-$i') : null,
                        style: c.small.copyWith(fontSize: 12)),
                  ]),
                ),
              ),
              Padding(padding: const EdgeInsets.only(left: 26), child: VerseQuote(s.ref)),
            ],
          ),
      ]),
    );
  }
}
