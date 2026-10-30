// lib/widgets/mixins/landscape_orientation_mixin.dart
//
// 보물지도 관련 페이지가 진입/탈출할 때 가로/세로 방향을 전환하는 믹스인.
// - initState: 가로 고정 (landscapeLeft + landscapeRight 허용 → 회전 가능)
// - dispose: 세로(portraitUp) 복귀
//
// 사용: `class _FooState extends State<Foo> with LandscapeOrientationMixin { ... }`

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

mixin LandscapeOrientationMixin<T extends StatefulWidget> on State<T> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  void dispose() {
    // 다른 탭(성경/연구소/활동)은 세로 전용이므로 원복.
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
    ]);
    super.dispose();
  }
}
