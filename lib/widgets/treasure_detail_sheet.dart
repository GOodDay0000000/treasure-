// lib/widgets/treasure_detail_sheet.dart
//
// 보물지도 공용 디테일 시트 — 메인 지도 영역 패널과 가나안 도시 패널에서
// 모두 사용. showModalBottomSheet(context, ...)로 띄워야 하단이 흰 배경
// 대신 barrier로 덮이고 지도가 비쳐 보임.

import 'package:flutter/material.dart';

class TreasureDetailSheet extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? leadingIcon;
  final Color? accentColor; // 헤더 아이콘/보더 포인트 색
  final Widget content;
  final VoidCallback onClose;

  const TreasureDetailSheet({
    super.key,
    required this.title,
    this.subtitle,
    this.leadingIcon,
    this.accentColor,
    required this.content,
    required this.onClose,
  });

  /// 공용 진입점 — 기존 탭 핸들러에서 이 한 줄만 호출하면 된다.
  static Future<void> show(
    BuildContext context, {
    required String title,
    String? subtitle,
    IconData? leadingIcon,
    Color? accentColor,
    required Widget content,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.35),
      builder: (ctx) => TreasureDetailSheet(
        title: title,
        subtitle: subtitle,
        leadingIcon: leadingIcon,
        accentColor: accentColor,
        content: content,
        onClose: () => Navigator.pop(ctx),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg =
        isDark ? const Color(0xFF1B2D3F) : const Color(0xFFF5E9D0);
    final textColor =
        isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    const gold = Color(0xFFC9A84C);
    final accent = accentColor ?? gold;

    return DraggableScrollableSheet(
      initialChildSize: 0.4,
      minChildSize: 0.2,
      maxChildSize: 0.85,
      snap: true,
      snapSizes: const [0.4, 0.85],
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: sheetBg,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(18)),
            border: Border(
              top: BorderSide(color: accent.withOpacity(0.35), width: 1.2),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.45 : 0.18),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                // 드래그 핸들
                Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 6),
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: textColor.withOpacity(0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                // 헤더
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 6, 4),
                  child: Row(
                    children: [
                      if (leadingIcon != null) ...[
                        Icon(leadingIcon, color: accent, size: 22),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: textColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (subtitle != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitle!,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: textColor.withOpacity(0.7),
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded,
                            color: textColor.withOpacity(0.7)),
                        onPressed: onClose,
                        tooltip: '닫기',
                      ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  color: textColor.withOpacity(0.12),
                ),
                // 스크롤 콘텐츠
                Expanded(
                  child: SingleChildScrollView(
                    controller: scrollController,
                    padding:
                        const EdgeInsets.fromLTRB(20, 16, 20, 28),
                    child: content,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
