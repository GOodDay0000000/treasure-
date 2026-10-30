// lib/pages/treasure_map_page.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/map_regions.dart';
import '../data/map/eras.dart';
import '../data/map/main_map_regions.dart';
import '../l10n/app_strings.dart';
import '../services/experience_service.dart';
import '../widgets/era_selector.dart';
import '../widgets/interactive_treasure_map.dart';
import '../widgets/main_map_overlay.dart';
import '../widgets/parchment_base_map.dart';
import '../widgets/stable_label_layer.dart';
import 'bible_read_page.dart';
import 'book_select_page.dart';
import 'canaan_detail_page.dart';
import 'region_detail_page.dart';

// 지역 데이터는 lib/data/map_regions.dart 에서 공용으로 제공
final List<MapRegion> _regions = bibleMapRegions;


// ── TreasureMapPage ───────────────────────────────────────────
class TreasureMapPage extends StatefulWidget {
  const TreasureMapPage({super.key});

  @override
  State<TreasureMapPage> createState() => _TreasureMapPageState();
}

class _TreasureMapPageState extends State<TreasureMapPage>
    with TickerProviderStateMixin {

  final GlobalKey<InteractiveTreasureMapState> _mapKey = GlobalKey();
  MapRegion? _selectedRegion;
  double _currentScale = 1.0;
  late AnimationController _fogCtrl;
  late AnimationController _pulseCtrl;

  // 읽은 장 집합 — "bookKey:chapter" 형식
  Set<String> _readChapters = {};
  // 읽은 책 (한 장이라도 읽은 책)
  Set<String> _readBooks = {};

  // ── 메인 지도 시대 강조 ─────────────────────────────────
  // null이면 강조 없음 (모든 영역 동일 밝기). 특정 시대면 그 시대에
  // 의미 있는 영역만 밝고 나머지는 어두운 마스크.
  BiblicalEra? _highlightedEra;

  // ── 탭 직후 짧은 펄스용 선택 영역 ID ───────────────────
  String? _selectedMainRegionId;

  // ── UI 자동 숨김 ───────────────────────────────────────
  // 빈 영역 탭 → 줌 컨트롤/미니맵/시대 선택기/진행률 카드 모두 fade out.
  bool _isUIVisible = true;
  void _toggleUI() {
    setState(() => _isUIVisible = !_isUIVisible);
  }

  @override
  void initState() {
    super.initState();
    _fogCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _loadReadBooks();
    _autoHighlightEraFromLastBook();
  }

  /// 마지막으로 읽은 책에 해당하는 시대로 강조 (영역 필터).
  Future<void> _autoHighlightEraFromLastBook() async {
    final prefs = await SharedPreferences.getInstance();
    final book = prefs.getString('last_read_book') ??
        prefs.getString('last_book_key');
    if (book == null) return;
    final matched = EraInfo.matchBookKey(book);
    if (matched == null || !mounted) return;
    setState(() => _highlightedEra = matched);
  }

  /// 시대 탭 토글 — 이미 강조된 시대면 해제, 아니면 강조.
  void _toggleEraHighlight(BiblicalEra era) {
    HapticFeedback.selectionClick();
    setState(() {
      _highlightedEra = (_highlightedEra == era) ? null : era;
    });
  }

  /// 메인 지도 영역 탭 → 짧은 골드 펄스 후 상세 페이지로 이동.
  Future<void> _onMainRegionTap(MainMapRegion region) async {
    HapticFeedback.mediumImpact();
    // 영역 탭 시에는 UI 토글이 같이 실행되어도 아래 setState로 복구.
    setState(() {
      _selectedMainRegionId = region.id;
      _isUIVisible = true;
    });
    // 펄스 애니메이션(420ms) 대부분이 보일 때까지 대기
    await Future.delayed(const Duration(milliseconds: 280));
    if (!mounted) return;
    if (!region.detailImplemented) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(
          content: Text('${region.nameKo} 상세 지도는 준비 중이에요'),
          duration: const Duration(seconds: 1),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ));
    }
    // 가나안은 전용 상세 페이지(CanaanDetailPage)로 분기.
    // 다른 영역은 공용 RegionDetailPage.
    final route = MaterialPageRoute(
      builder: (_) => region.id == 'canaan'
          ? CanaanDetailPage(initialBiblicalEra: _highlightedEra)
          : RegionDetailPage(
              region: region,
              initialEra: _highlightedEra,
            ),
    );
    await Navigator.push(context, route);
    if (mounted) setState(() => _selectedMainRegionId = null);
  }

  Future<void> _loadReadBooks() async {
    final chapters = await ExperienceService.getReadChapters();
    final books = chapters.map((e) => e.split(':').first).toSet();
    if (!mounted) return;
    setState(() {
      _readChapters = chapters;
      _readBooks = books;
    });
  }

  // ── 지역별 진행 상태 ────────────────────────────────────
  // 해당 지역에서 완독된 책의 개수 / 전체 책 개수
  int _regionBooksCompleted(MapRegion r) {
    int count = 0;
    for (final k in r.bookKeys) {
      final total = BookSelectPage.getChapterCount(k);
      if (total <= 0) continue;
      int read = 0;
      for (int c = 1; c <= total; c++) {
        if (_readChapters.contains('$k:$c')) read++;
      }
      if (read >= total) count++;
    }
    return count;
  }

  // 지역 상태: 0=미시작, 1=진행중, 2=점령(책 하나 이상 완독)
  int _regionStatus(MapRegion r) {
    final completed = _regionBooksCompleted(r);
    if (completed > 0) return 2;
    final hasAny = r.bookKeys.any(_readBooks.contains);
    return hasAny ? 1 : 0;
  }

  @override
  void dispose() {
    _fogCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  // 지역 점령 여부 — "책 하나 이상 완독" 으로 상향 (기존: 한 장이라도 읽음)
  bool _isUnlocked(MapRegion r) => _regionStatus(r) >= 2;

  String _bookName(String key) =>
      BookSelectPage.allBooks.firstWhere(
        (b) => b['key'] == key,
        orElse: () => {'name': key},
      )['name'] as String;

  int get _totalBooks => 66;
  int get _readBooksCount => _readBooks.length;

  void _onRegionTap(MapRegion region) {
    HapticFeedback.mediumImpact();
    setState(() => _selectedRegion = region);
    _fogCtrl.forward(from: 0);
  }

  Future<void> _goReadFirst(MapRegion region) async {
    if (region.bookKeys.isEmpty) return;
    final bookKey = region.bookKeys.first;
    final bookName = BibleBookNames.get(bookKey, AppLocale.current);
    setState(() => _selectedRegion = null);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BibleReadPage(
          version: 'krv',
          bookKey: bookKey,
          bookName: bookName,
          chapter: 1,
          totalChapters: BookSelectPage.getChapterCount(bookKey),
        ),
      ),
    );
    // 돌아오면 읽은 책 갱신 (장을 읽었을 수 있음)
    await _loadReadBooks();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // ignore: unused_local_variable
    final primary = Theme.of(context).colorScheme.primary;
    final scaffoldBg =
        isDark ? const Color(0xFF0D1B2A) : const Color(0xFFF7F9FC);
    final topInset = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: Stack(
        children: [
          // ── 지도 메인 (InteractiveTreasureMap: 줌/팬 + LOD) ──
          // 빈 영역 탭 토글은 MainMapOverlay.onEmptyTap으로 처리.
          // (overlay GestureDetector가 arena를 독점하므로 외부 감지 불가)
          Positioned.fill(
            child: ColoredBox(
              color: isDark
                  ? const Color(0xFF1A0F08) // 가죽 톤
                  : const Color(0xFFC9A876), // 어두운 양피지 톤
              child: InteractiveTreasureMap(
                key: _mapKey,
                minScale: 1.0,
                maxScale: 8.0,
                onScaleChanged: (s) {
                  if ((s - _currentScale).abs() > 0.02) {
                    setState(() => _currentScale = s);
                  }
                },
                // 양피지 베이스맵 — bible_map.png 대체 (CustomPaint)
                baseMap: ParchmentBaseMap(
                  brightness:
                      isDark ? Brightness.dark : Brightness.light,
                ),
                // 메인 지도 = 일러스트 + 시대 강조 마스크 + 선택 펄스만
                overlayBuilder: (_) => MainMapOverlay(
                  isDark: isDark,
                  highlightedEra: _highlightedEra,
                  selectedRegionId: _selectedMainRegionId,
                  onRegionTap: _onMainRegionTap,
                  // 빈 영역 탭: 선택 해제 + UI 토글
                  onEmptyTap: () {
                    if (_selectedRegion != null) {
                      setState(() => _selectedRegion = null);
                    }
                    _toggleUI();
                  },
                ),
                // 퀘스트 마커(파란 점·잔재 라벨)는 메인에서 제거.
                // bibleMapRegions 데이터는 보존 — 상세 페이지에서 재활용 가능.
                // 스케일 영향 없는 라벨 레이어 — 7개 영역명만, 글자 크기 고정
                // 양피지 일러스트에 잘 보이는 진한 갈색 + 흰 외곽선
                // topSafeArea로 AppBar + 시대 선택기 영역 침범 방지
                stableOverlayBuilder: (size, transform) => StableLabelLayer(
                  size: size,
                  transform: transform,
                  isDark: isDark,
                  topSafeArea: topInset + 128,
                  bottomSafeArea: 80,
                  labels: MainMapRegion.all.map((r) {
                    // 시대 선택 없을 때(_highlightedEra=null)는 모든 영역 활성 취급.
                    // 시대 선택 시 relevantEras에 포함된 영역만 크림 카드 + 골드,
                    // 나머지는 반투명 크림 카드 + 흐린 회색 텍스트.
                    // 양피지 배경에서 골드 텍스트가 묻히지 않도록 카드 배경 복원.
                    final active = _highlightedEra == null ||
                        r.relevantEras.contains(_highlightedEra);
                    if (active) {
                      return StableLabel(
                        position: r.center,
                        text: r.nameKo,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFB8933C), // 진한 골드 (대비 강화)
                        boxed: true,
                        boxColor: const Color(0xFFFFF5DC), // 크림색
                        boxOpacity: 1.0,
                        boxBorderColor: const Color(0xFFC9A84C), // 골드 테두리
                        boxBorderWidth: 1.5,
                        boxRadius: 6,
                        boxPadding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        boxShadows: [
                          BoxShadow(
                            color: const Color(0xFFC9A84C).withOpacity(0.3),
                            blurRadius: 8,
                          ),
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 3,
                            offset: const Offset(0, 1),
                          ),
                        ],
                        useOutline: false,
                      );
                    }
                    return StableLabel(
                      position: r.center,
                      text: r.nameKo,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: (isDark
                              ? const Color(0xFFE8E3D8)
                              : const Color(0xFF4A4A4A))
                          .withOpacity(0.6),
                      boxed: true,
                      boxColor: const Color(0xFFFFF5DC),
                      boxOpacity: 0.5, // 반투명
                      boxBorderColor: Colors.transparent,
                      boxBorderWidth: 0,
                      boxRadius: 6,
                      boxPadding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      useOutline: false,
                    );
                  }).toList(),
                ),
              ),
            ),
          ),

          // ── 상단 헤더 ─────────────────────────────────────
          Positioned(
            top: 0, left: 0, right: 0,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    (isDark ? Colors.black : Colors.white)
                        .withOpacity(isDark ? 0.8 : 0.7),
                    Colors.transparent,
                  ],
                ),
              ),
              padding: EdgeInsets.fromLTRB(
                  0, MediaQuery.of(context).padding.top + 12, 0, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        const Icon(Icons.anchor_rounded,
                            color: Color(0xFFC9A84C), size: 20),
                        const SizedBox(width: 8),
                        const Text('보물지도',
                            style: TextStyle(
                                color: Color(0xFFC9A84C),
                                fontSize: 18,
                                fontWeight: FontWeight.w700)),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: (isDark ? Colors.black : Colors.white)
                                .withOpacity(0.5),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color:
                                    const Color(0xFFC9A84C).withOpacity(0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.auto_awesome_rounded,
                                  color: Color(0xFFC9A84C), size: 14),
                              const SizedBox(width: 4),
                              Text(
                                '$_readBooksCount / $_totalBooks권',
                                style: const TextStyle(
                                    color: Color(0xFFC9A84C),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  // 시대 선택기 — UI 토글 대상
                  AnimatedOpacity(
                    opacity: _isUIVisible ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 250),
                    child: IgnorePointer(
                      ignoring: !_isUIVisible,
                      child: EraSelector(
                        current: _highlightedEra,
                        onEraChanged: _toggleEraHighlight,
                        isDark: isDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── 우측 줌 컨트롤 (시대 선택기 아래) — UI 토글 대상 ──
          // Positioned는 Stack의 직접 자식이어야 하므로 외부로 뺀다.
          // 내부에서 IgnorePointer/AnimatedOpacity로 페이드만 적용.
          Positioned(
            top: topInset + 140,
            right: 14,
            child: IgnorePointer(
              ignoring: !_isUIVisible,
              child: AnimatedOpacity(
                opacity: _isUIVisible ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 250),
                child: _buildZoomControls(isDark),
              ),
            ),
          ),

          // ── 지역 퀘스트 상세 패널 (기존 MapRegion 마커) ───
          if (_selectedRegion != null)
            Positioned(
              bottom: 0, left: 0, right: 0,
              child: _buildDetailPanel(_selectedRegion!),
            ),

          // ── 미니맵 (우측 하단) — UI 토글 대상 ──────────────
          if (_selectedRegion == null)
            Positioned(
              bottom: 20, right: 16,
              child: IgnorePointer(
                ignoring: !_isUIVisible,
                child: AnimatedOpacity(
                  opacity: _isUIVisible ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 250),
                  child: _buildMiniMap(),
                ),
              ),
            ),

          // ── 진행률 (하단 좌측) — UI 토글 대상 ──────────
          // Positioned는 Stack 직계 자식 유지, 래퍼는 안쪽.
          if (_selectedRegion == null)
            Positioned(
              bottom: 20, left: 16,
              child: IgnorePointer(
                ignoring: !_isUIVisible,
                child: AnimatedOpacity(
                  opacity: _isUIVisible ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 250),
                  child: _buildProgressBadge(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDetailPanel(MapRegion region) {
    final unlocked = _isUnlocked(region);
    final isDark   = Theme.of(context).brightness == Brightness.dark;
    final gold     = const Color(0xFFC9A84C);
    final panelBg  = (isDark ? const Color(0xFF0D1B2A) : Colors.white).withOpacity(0.97);
    final panelBorder = isDark ? const Color(0xFF2C3E50) : const Color(0xFFE0E6ED);
    final textColor   = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final subColor    = isDark ? const Color(0xFF7A90A4) : Colors.grey.shade600;
    final chipBg      = isDark ? const Color(0xFF1B2D3F) : const Color(0xFFF2F4F7);
    final lockedTextColor = isDark ? const Color(0xFF3A5068) : Colors.grey.shade500;

    return AnimatedBuilder(
      animation: _fogCtrl,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, 200 * (1 - _fogCtrl.value)),
        child: child,
      ),
      child: Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: panelBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: unlocked ? gold.withOpacity(0.4) : panelBorder,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.4 : 0.12),
              blurRadius: 16, offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              Container(
                width: 40, height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: unlocked ? gold.withOpacity(0.15) : chipBg,
                  border: Border.all(
                    color: unlocked ? gold.withOpacity(0.4) : panelBorder,
                  ),
                ),
                child: unlocked && region.emoji.isNotEmpty
                    ? Center(child: Text(region.emoji,
                        style: const TextStyle(fontSize: 20)))
                    : Icon(
                        unlocked ? Icons.location_on_rounded : Icons.lock_rounded,
                        color: unlocked ? gold : lockedTextColor,
                        size: 20,
                      ),
              ),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(region.name,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: unlocked ? gold : textColor)),
                Text(region.period,
                    style: TextStyle(fontSize: 12, color: subColor)),
              ]),
              const Spacer(),
              if (unlocked)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: gold.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: gold.withOpacity(0.3)),
                  ),
                  child: Text('점령 ✓',
                      style: TextStyle(fontSize: 11, color: gold)),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: chipBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: panelBorder),
                  ),
                  child: Text('미탐험',
                      style: TextStyle(fontSize: 11, color: lockedTextColor)),
                ),
            ]),
            const SizedBox(height: 12),
            Text(region.desc,
                style: TextStyle(
                    fontSize: 13, color: textColor, height: 1.5)),
            // 퀘스트 스토리
            if (region.story.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? gold.withOpacity(0.08)
                      : Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: gold.withOpacity(0.2)),
                ),
                child: Text(
                  region.story,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? textColor : Colors.brown.shade700,
                    height: 1.6,
                  ),
                ),
              ),
            ],
            // 완독 보상
            if (unlocked && region.reward.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: gold.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(children: [
                  const Text('✨ ', style: TextStyle(fontSize: 14)),
                  Expanded(child: Text(
                    region.reward,
                    style: TextStyle(
                      fontSize: 11,
                      color: gold,
                      fontWeight: FontWeight.w600,
                    ),
                  )),
                ]),
              ),
            ],
            const SizedBox(height: 12),
            // 지역 퀘스트 (책별 완독 진행률)
            _buildRegionQuests(
              region: region,
              isDark: isDark,
              textColor: textColor,
              subColor: subColor,
              gold: gold,
              panelBorder: panelBorder,
              chipBg: chipBg,
              lockedTextColor: lockedTextColor,
            ),
            const SizedBox(height: 12),
            // 관련 성경책
            Wrap(spacing: 6, runSpacing: 6,
              children: region.bookKeys.map((key) {
                final bookName = _bookName(key);
                final read = _readBooks.contains(key);
                return GestureDetector(
                  onTap: () {
                    setState(() => _selectedRegion = null);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: read ? gold.withOpacity(0.15) : chipBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: read ? gold.withOpacity(0.4) : panelBorder,
                      ),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(
                        read ? Icons.check_rounded : Icons.book_rounded,
                        size: 11,
                        color: read ? gold : lockedTextColor,
                      ),
                      const SizedBox(width: 4),
                      Text(bookName,
                          style: TextStyle(
                              fontSize: 11,
                              color: read ? gold : lockedTextColor)),
                    ]),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            // 이 지역 주석 보기 (준비중)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('주석 기능 준비 중이에요'),
                    duration: Duration(seconds: 1),
                    behavior: SnackBarBehavior.floating,
                  ),
                ),
                icon: Icon(Icons.menu_book_rounded, size: 14, color: subColor),
                label: Text('이 지역 주석 보기',
                    style: TextStyle(fontSize: 12, color: subColor)),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
            if (!unlocked) ...[
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _goReadFirst(region),
                  icon: const Icon(Icons.menu_book_rounded, size: 16),
                  label: Text('${_bookName(region.bookKeys.first)} 읽으러 가기'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: gold,
                    foregroundColor: const Color(0xFF0D1B2A),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMiniMap() {
    const w = 120.0, h = 84.0;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // 현재 viewport 영역 (정규화)
    final viewport = _mapKey.currentState?.normalizedViewport ??
        const Rect.fromLTRB(0, 0, 1, 1);
    return Container(
      width: w, height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
            color: const Color(0xFFC9A84C).withOpacity(0.3)),
        boxShadow: [BoxShadow(
          color: Colors.black.withOpacity(0.5),
          blurRadius: 8,
        )],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          children: [
            SizedBox(
              width: w, height: h,
              child: ParchmentBaseMap(
                size: const Size(w, h),
                brightness:
                    isDark ? Brightness.dark : Brightness.light,
                // 작은 미니맵이 페이드 때문에 더 작아 보이지 않도록
                edgeFade: false,
              ),
            ),
            Container(color: Colors.black.withOpacity(0.15)),
            // 현재 viewport 사각형 표시
            Positioned(
              left: viewport.left * w,
              top: viewport.top * h,
              width: viewport.width * w,
              height: viewport.height * h,
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: const Color(0xFFC9A84C),
                    width: 1.5,
                  ),
                  color: const Color(0xFFC9A84C).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// InteractiveTreasureMap markersBuilder 콜백.
  /// 지역 퀘스트 마커(기존) — 오버레이 위에 떠 있지만 EraOverlayLayer의
  /// GestureDetector보다 뒤에 배치되므로 탭 이벤트 공존.
  Widget _buildMarkers(Size size, bool isDark) {
    final w = size.width;
    final h = size.height;
    const goldCol = Color(0xFFC9A84C);
    const blueCol = Color(0xFF4A90E2);

    return Stack(
      children: _regions.map((r) {
        final status = _regionStatus(r);
        final selected = _selectedRegion?.id == r.id;
        final x = r.position.dx * w;
        final y = r.position.dy * h;

        return Positioned(
          left: x - 24,
          top: y - 24,
          child: GestureDetector(
            onTap: () => _onRegionTap(r),
            behavior: HitTestBehavior.opaque,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (status == 2)
                    AnimatedBuilder(
                      animation: _pulseCtrl,
                      builder: (_, __) => Container(
                        width: 32 + _pulseCtrl.value * 8,
                        height: 32 + _pulseCtrl.value * 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: goldCol
                              .withOpacity(0.15 * (1 - _pulseCtrl.value)),
                        ),
                      ),
                    ),
                  if (status == 2)
                    Container(
                      width: selected ? 22 : 16,
                      height: selected ? 22 : 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: goldCol,
                        border: Border.all(
                          color: const Color(0xFFE8C85A),
                          width: selected ? 2.5 : 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: goldCol.withOpacity(0.5),
                            blurRadius: selected ? 12 : 6,
                          ),
                        ],
                      ),
                    )
                  else if (status == 1)
                    Container(
                      width: selected ? 20 : 14,
                      height: selected ? 20 : 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: blueCol,
                        border: Border.all(
                          color: Colors.white70,
                          width: selected ? 2 : 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: blueCol.withOpacity(0.45),
                            blurRadius: selected ? 10 : 5,
                          ),
                        ],
                      ),
                    )
                  else
                    Opacity(
                      opacity: 0.3,
                      child: Icon(
                        Icons.anchor_rounded,
                        size: selected ? 22 : 18,
                        color: isDark
                            ? const Color(0xFFE8E3D8)
                            : const Color(0xFF1A1A1A),
                      ),
                    ),
                  Positioned(
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: (isDark ? Colors.black : Colors.white)
                            .withOpacity(0.65),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        r.name,
                        style: TextStyle(
                          fontSize: 8,
                          color: status == 2
                              ? goldCol
                              : (status == 1
                                  ? blueCol
                                  : (isDark
                                      ? const Color(0xFF7A90A4)
                                      : const Color(0xFF5B6B7A))),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  /// 우측 줌 컨트롤 (줌인/줌아웃/리셋) — Positioned 없이 Column만 반환.
  /// 호출 측에서 Positioned로 감쌀 것.
  Widget _buildZoomControls(bool isDark) {
    const gold = Color(0xFFC9A84C);
    final bg = isDark ? const Color(0xFF1B2D3F) : Colors.white;
    final iconColor = isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);

    Widget btn(IconData icon, VoidCallback onTap, String tip) {
      return Tooltip(
        message: tip,
        child: Material(
          color: bg,
          shape: const CircleBorder(),
          elevation: 3,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 40,
              height: 40,
              child: Icon(icon, size: 18, color: iconColor),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        btn(Icons.add_rounded,
            () => _mapKey.currentState?.zoomIn(), '확대'),
        const SizedBox(height: 8),
        btn(Icons.remove_rounded,
            () => _mapKey.currentState?.zoomOut(), '축소'),
        const SizedBox(height: 8),
        btn(Icons.home_rounded, () {
          _mapKey.currentState?.resetZoom();
          setState(() => _selectedRegion = null);
        }, '전체 보기'),
        const SizedBox(height: 8),
        // 현재 배율 표시 (작은 골드 칩)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: gold.withOpacity(0.15),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: gold.withOpacity(0.4)),
          ),
          child: Text(
            '×${_currentScale.toStringAsFixed(1)}',
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: gold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProgressBadge() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold   = const Color(0xFFC9A84C);
    final badgeBg = (isDark ? const Color(0xFF0D1B2A) : Colors.white).withOpacity(0.92);
    final subColor = isDark ? const Color(0xFF7A90A4) : Colors.grey.shade600;
    final trackBg  = isDark ? const Color(0xFF1B2D3F) : const Color(0xFFE5E5EA);

    final otKeys = BookSelectPage.oldTestament.map((b) => b['key'] as String).toSet();
    final ntKeys = BookSelectPage.newTestament.map((b) => b['key'] as String).toSet();
    final otRead = _readBooks.where(otKeys.contains).length;
    final ntRead = _readBooks.where(ntKeys.contains).length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: badgeBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: gold.withOpacity(0.3)),
        boxShadow: [BoxShadow(
          color: Colors.black.withOpacity(isDark ? 0.4 : 0.1),
          blurRadius: 6,
        )],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.local_fire_department_rounded, color: gold, size: 14),
            const SizedBox(width: 4),
            Text('항해 진행률',
                style: TextStyle(fontSize: 11, color: subColor)),
          ]),
          const SizedBox(height: 6),
          _MiniProgress(
            label: '구약', read: otRead, total: 39,
            gold: gold, trackBg: trackBg, subColor: subColor,
          ),
          const SizedBox(height: 5),
          _MiniProgress(
            label: '신약', read: ntRead, total: 27,
            gold: gold, trackBg: trackBg, subColor: subColor,
          ),
          const SizedBox(height: 5),
          Text('총 $_readBooksCount / $_totalBooks권 '
              '(${(_readBooksCount / _totalBooks * 100).toInt()}%)',
              style: TextStyle(
                  fontSize: 10, color: gold, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  // ── 지역 퀘스트 (책별 완독 진행률) ─────────────────────────
  Widget _buildRegionQuests({
    required MapRegion region,
    required bool isDark,
    required Color textColor,
    required Color subColor,
    required Color gold,
    required Color panelBorder,
    required Color chipBg,
    required Color lockedTextColor,
  }) {
    final trackBg = isDark
        ? const Color(0xFF2C3E50)
        : const Color(0xFFE5E5EA);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: chipBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: panelBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.flag_rounded, size: 14, color: gold),
            const SizedBox(width: 6),
            Text('지역 퀘스트',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: textColor)),
          ]),
          const SizedBox(height: 4),
          Text('해당 책을 완독하면 지역을 점령합니다',
              style: TextStyle(fontSize: 10, color: subColor)),
          const SizedBox(height: 10),
          ...region.bookKeys.map((k) {
            final name = _bookName(k);
            final total = BookSelectPage.getChapterCount(k);
            int read = 0;
            for (int c = 1; c <= total; c++) {
              if (_readChapters.contains('$k:$c')) read++;
            }
            final done = total > 0 && read >= total;
            final pct = total == 0 ? 0.0 : (read / total).clamp(0.0, 1.0);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(
                      done
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 14,
                      color: done ? gold : lockedTextColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        done ? '$name 완독!' : '$name 완독',
                        style: TextStyle(
                            fontSize: 12,
                            color: done ? gold : textColor,
                            fontWeight: done
                                ? FontWeight.w700
                                : FontWeight.w600),
                      ),
                    ),
                    Text('$read / $total장',
                        style: TextStyle(
                            fontSize: 11,
                            color: done ? gold : subColor,
                            fontWeight: FontWeight.w600)),
                  ]),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: pct,
                      minHeight: 4,
                      backgroundColor: trackBg,
                      valueColor: AlwaysStoppedAnimation(
                          done ? gold : const Color(0xFF4A90E2)),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

// ── 구약/신약 미니 프로그레스 ───────────────────────────────
class _MiniProgress extends StatelessWidget {
  final String label;
  final int read;
  final int total;
  final Color gold, trackBg, subColor;

  const _MiniProgress({
    required this.label,
    required this.read,
    required this.total,
    required this.gold,
    required this.trackBg,
    required this.subColor,
  });

  @override
  Widget build(BuildContext context) {
    final pct = total == 0 ? 0.0 : read / total;
    return SizedBox(
      width: 130,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            Text(label,
                style: TextStyle(
                    fontSize: 10,
                    color: subColor,
                    fontWeight: FontWeight.w600)),
            const Spacer(),
            Text('$read/$total',
                style: TextStyle(fontSize: 10, color: gold)),
          ]),
          const SizedBox(height: 2),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 5,
              backgroundColor: trackBg,
              valueColor: AlwaysStoppedAnimation(gold),
            ),
          ),
        ],
      ),
    );
  }
}

// (안개 페인터 제거됨 — 2026-04-18 개편)
