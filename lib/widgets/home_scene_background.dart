import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lome/styles/app_colors.dart';

/// 主页新场景（Figma「主页面 9」）的背景层，供主页与所有功能页共用：
/// 深夜空底 + 三颗星星 + 远景山体 + 小岛 + 前后两棵松树（不含角色、dock 与顶部入口）。
///
/// 画布基准 680×1491（设计稿 1x × k = 0.525），与 `home_scene_page.dart` 同一套坐标：
/// 手机竖屏（宽高比 < 0.58）按 cover 铺满并裁切；更宽的视口**不再 contain 留蓝边**，
/// 而是把画布加宽到视口比例（岛面横向延展、星/山居中锚定、松树贴左），整幅铺满。
///
/// 用法：垫在 `Stack(fit: StackFit.expand, ...)` 或 `Positioned.fill` 的最底层，
/// 页面内容叠在它上面；背景自身不带任何模糊 / 动效，滚动时不参与重绘。
class HomeSceneBackground extends StatelessWidget {
  const HomeSceneBackground({super.key});

  /// 设计画布尺寸（与主页 `HomeScenePage` 的画布一致）。
  static const double canvasWidth = 680;
  static const double canvasHeight = 1491;

  /// 设计稿 1x SVG 尺寸 → 画布尺寸的换算系数。
  static const double kScale = 0.525;

  /// 宽视口下按视口比例加宽画布（≥ [canvasWidth]），保证两侧不留空边。
  static double widthForAspect(double aspect) =>
      aspect < 0.58
          ? canvasWidth
          : math.max(canvasWidth, aspect * canvasHeight);

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.homeNight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double maxW = constraints.maxWidth;
          final double maxH = constraints.maxHeight;
          final double w = widthForAspect(maxW / maxH);
          final Widget scene = SizedBox(
            width: w,
            height: canvasHeight,
            child: _HomeSceneLayers(width: w),
          );
          if (maxW / maxH < 0.58) {
            return ClipRect(
              child: SizedBox.expand(
                child: FittedBox(fit: BoxFit.cover, child: scene),
              ),
            );
          }
          // 画布比例 == 视口比例，cover 即整幅铺满（无裁切、无留边）。
          return SizedBox.expand(
            child: FittedBox(fit: BoxFit.cover, child: scene),
          );
        },
      ),
    );
  }
}

/// 背景层：680×1491 画布坐标下的绝对定位，数值与 `home_scene_page.dart` 一致。
/// [width] > 680 时：岛面拉宽铺满、星/山随中心偏移、松树保持贴左。
class _HomeSceneLayers extends StatelessWidget {
  const _HomeSceneLayers({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    final double dx = (width - HomeSceneBackground.canvasWidth) / 2;
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        _svg('assets/scene/home/star.svg', 558 + dx, 234, 54, 47),
        _svg('assets/scene/home/star.svg', 314 + dx, 278, 54, 47),
        _svg('assets/scene/home/star.svg', 514 + dx, 432, 54, 47),
        _svg('assets/scene/home/mountain.svg', 290.9 + dx, 460.8, 747, 1435),
        // 岛面（雪坡 + 暖沙）横向延展到整幅画布，宽视口两侧不再是空夜色。
        Positioned(
          left: 0,
          top: 878,
          width: width,
          height: 1173 * HomeSceneBackground.kScale,
          child: SvgPicture.asset(
            'assets/scene/home/island.svg',
            fit: BoxFit.fill,
          ),
        ),
        _svg('assets/scene/home/tree_back.svg', -0.66, 454.2, 379, 972),
        _svg('assets/scene/home/tree_front.svg', -2.98, 535.0, 509, 790),
      ],
    );
  }

  Widget _svg(String path, double left, double top, double svgW, double svgH) {
    final double w = svgW * HomeSceneBackground.kScale;
    final double h = svgH * HomeSceneBackground.kScale;
    return Positioned(
      left: left,
      top: top,
      width: w,
      height: h,
      child: SvgPicture.asset(path, width: w, height: h, fit: BoxFit.fill),
    );
  }
}
