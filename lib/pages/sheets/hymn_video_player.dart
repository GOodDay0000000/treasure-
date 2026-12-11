// lib/pages/sheets/hymn_video_player.dart
//
// 찬송을 앱 안에서 듣기 — 유튜브 공식 임베드 플레이어 (youtube_player_iframe).
// 영상은 유튜브에 있는 그대로 틀기만 하고 앱에 내려받지 않는다 (저작권은 영상 주인·유튜브 약관).
// 유튜브 약관상 화면을 끄면 멈춘다(백그라운드 재생 없음). 영상 고르기: tools/hymns/

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

class HymnVideoView extends StatefulWidget {
  final String videoId;
  final int number;
  final String title;
  final bool isDark;
  final Color accent;
  final VoidCallback onBack;

  const HymnVideoView({
    super.key,
    required this.videoId,
    required this.number,
    required this.title,
    required this.isDark,
    required this.accent,
    required this.onBack,
  });

  @override
  State<HymnVideoView> createState() => _HymnVideoViewState();
}

class _HymnVideoViewState extends State<HymnVideoView> {
  late final YoutubePlayerController _c = YoutubePlayerController.fromVideoId(
    videoId: widget.videoId,
    autoPlay: true,
    params: const YoutubePlayerParams(
      showFullscreenButton: true,
      strictRelatedVideos: true,
      interfaceLanguage: 'ko',
      enableCaption: false,
    ),
  );

  @override
  void dispose() {
    _c.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fg = widget.isDark ? const Color(0xFFE8E3D8) : const Color(0xFF1A1A1A);
    final sub = widget.isDark ? const Color(0xFF9AAABB) : const Color(0xFF6B6B70);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: YoutubePlayer(controller: _c, aspectRatio: 16 / 9, backgroundColor: Colors.black),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 8, 8),
        child: Row(children: [
          IconButton(
            tooltip: '목록으로',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.arrow_back_rounded, size: 20, color: sub),
            onPressed: widget.onBack,
          ),
          Expanded(
            child: Text('${widget.number}장 ${widget.title}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: fg)),
          ),
          IconButton(
            tooltip: '유튜브에서 열기',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.open_in_new_rounded, size: 18, color: sub),
            onPressed: () => launchUrl(
                Uri.https('www.youtube.com', '/watch', {'v': widget.videoId}),
                mode: LaunchMode.externalApplication),
          ),
        ]),
      ),
    ]);
  }
}
