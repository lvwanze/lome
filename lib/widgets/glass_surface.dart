import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

/// React Bits「GlassSurface」的 Flutter 移植版。
///
/// 参考：reactbits.dev 动画组件「GlassSurface」（GlassSurface.jsx + GlassSurface.css），
/// 构造参数与 React 版同名同默认值，视觉管线按官方 CSS 的分层结构逐层还原：
///
/// ```text
/// backdrop-filter(blur + saturate + brightness)   ← 背板磨砂
/// background(白霜 veil)                            ← --glass-frost
/// tint                                             ← Flutter 扩展：玻璃着色
/// sheen(135° 斜向高光)
/// rim(150° 渐变描边 3px) + 内阴影 + 上下发丝高光    ← box-shadow inset 组
/// content
/// ```
///
/// 平台差异说明：
/// - React 版在支持 `backdrop-filter: url(#…)` 的浏览器里通过 SVG 位移贴图做边缘折射，
///   视频/图片背板走 WebGL、DOM 镜像分支；Flutter 3.29 的 ImageFilter 不支持自定义
///   shader（仅 Impeller 提供且 Web 不可用），因此本移植按官方 CSS 的 fallback 分支
///   还原磨砂观感（纯色背板上折射本就不可见）。
/// - [blur] / [saturation] / [backgroundOpacity] 在 Flutter 端直接生效；
///   [borderWidth] / [brightness] / [opacity] / [displace] / [distortionScale] /
///   [redOffset] / [greenOffset] / [blueOffset] / [refraction] 为对齐 React API 保留，
///   供未来 Impeller 分支使用。
/// - [tint]、[contentPadding] 为 Flutter 端扩展参数（React 版无）。
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    this.width,
    this.height,
    this.borderRadius = 20,
    this.borderWidth = 0.07,
    this.brightness = 50,
    this.opacity = 0.93,
    this.blur = 11,
    this.displace = 0,
    this.backgroundOpacity = 0,
    this.saturation = 1,
    this.distortionScale = -180,
    this.redOffset = 0,
    this.greenOffset = 10,
    this.blueOffset = 20,
    this.refraction = true,
    this.tint,
    this.veilOpacity,
    this.grain = 0,
    this.rimWidth = 3,
    this.rimStrength = 1,
    this.contentPadding = const EdgeInsets.all(8),
    this.child,
  });

  /// 面板宽度；null 时按内容自适应（React 版默认 200）。
  final double? width;

  /// 面板高度；null 时按内容自适应（React 版默认 80）。
  final double? height;

  /// 圆角（px）。
  final double borderRadius;

  /// 折射边缘占比（0–1），对齐 React API 保留。
  final double borderWidth;

  /// 中央磨砂亮度（0–100），对齐 React API 保留。
  final double brightness;

  /// 中央磨砂不透明度（0–1），对齐 React API 保留。
  final double opacity;

  /// 背板高斯模糊 sigma（CSS blur 半径口径），默认 11。
  final double blur;

  /// 位移扩散（px），对齐 React API 保留。
  final double displace;

  /// 玻璃霜层不透明度（对应 CSS `--glass-frost`），会叠加官方 fallback 的 0.12 基础白。
  final double backgroundOpacity;

  /// 背板饱和度（官方 fallback 分支会再乘 1.4）。
  final double saturation;

  /// 通道位移幅度，对齐 React API 保留。
  final double distortionScale;

  /// 红通道偏移，对齐 React API 保留。
  final double redOffset;

  /// 绿通道偏移，对齐 React API 保留。
  final double greenOffset;

  /// 蓝通道偏移，对齐 React API 保留。
  final double blueOffset;

  /// 是否启用折射，对齐 React API 保留。
  final bool refraction;

  /// 玻璃着色（Flutter 扩展）；null 为官方无色玻璃。
  final Color? tint;

  /// 玻璃霜层不透明度的直接覆盖值（0–1）。
  /// 传入时优先于 [backgroundOpacity] 的换算，供按压时动态降低透明度
  /// （Apple 液态玻璃按住越久越通透）。
  final double? veilOpacity;

  /// 磨砂颗粒强度（0–1，0 关闭）。在霜层上叠一层静态细噪点，
  /// 让着色玻璃读出「磨砂」而非纯色塑料；绘制一次即被 RepaintBoundary 缓存。
  final double grain;

  /// 白色锁边（rim）描边宽度（px），默认 3；小尺寸玻璃件调细避免生硬白圈。
  final double rimWidth;

  /// 白色锁边 / 内白晕 / 发丝高光的整体强度（0–1），默认 1；
  /// 调低可让白边与白阴影更柔、更细，不改变玻璃底色。
  final double rimStrength;

  /// 内容内边距（官方 `__content` 为 0.5rem = 8）。
  final EdgeInsetsGeometry contentPadding;

  /// 面板内容。
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final Color veil = Colors.white.withValues(
      alpha: veilOpacity ?? (0.12 + backgroundOpacity * 0.5).clamp(0.0, 1.0),
    );

    Widget surface = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(child: _buildBackdrop()),
          Positioned.fill(child: ColoredBox(color: veil)),
          if (tint != null) Positioned.fill(child: ColoredBox(color: tint!)),
          Positioned.fill(
            child: CustomPaint(
              painter: _GlassLayersPainter(
                radius: borderRadius,
                grain: grain,
                rimWidth: rimWidth,
                rimStrength: rimStrength,
              ),
            ),
          ),
          Padding(
            padding: contentPadding,
            child: Center(widthFactor: 1, child: child),
          ),
        ],
      ),
    );

    if (width != null || height != null) {
      surface = SizedBox(width: width, height: height, child: surface);
    }

    // 官方 fallback 分支投影：0 4px 16px / 0 8px 24px / 0 16px 56px, rgba(17,17,26,.06)
    // RepaintBoundary：玻璃分层（多层模糊描边 + 渐变 shader）静态缓存为图层，
    // 列表滚动时只移动图层不再逐帧重绘，避免滚动掉帧。
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0F11111A),
              blurRadius: 16,
              offset: Offset(0, 4),
            ),
            BoxShadow(
              color: Color(0x0F11111A),
              blurRadius: 24,
              offset: Offset(0, 8),
            ),
            BoxShadow(
              color: Color(0x0F11111A),
              blurRadius: 56,
              offset: Offset(0, 16),
            ),
          ],
        ),
        child: surface,
      ),
    );
  }

  /// 背板处理：blur → saturate × 1.4 → brightness(1.04)，顺序与 CSS 过滤链一致。
  ///
  /// Web 例外：CanvasKit 上每个 BackdropFilter 都要每帧重新读屏并做高斯模糊，
  /// 页面上按钮一多帧率会断崖式下跌。按钮尺寸小、背后多是柔和壁纸，模糊本身
  /// 几乎看不出来，因此 Web 端跳过背板模糊，只保留 veil / tint / 高光分层，
  /// 观感基本一致但不再拖帧。移动端（Impeller/Skia）仍使用真模糊。
  Widget _buildBackdrop() {
    if (kIsWeb) return const SizedBox.expand();
    return BackdropFilter(
      filter: ui.ImageFilter.compose(
        outer: ColorFilter.matrix(_toneMatrix(saturation)),
        inner: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
      ),
      child: const SizedBox.expand(),
    );
  }

  /// 与 GLSL `tone` 矩阵 / CSS saturate 相同的亮度权重（0.213/0.715/0.072）。
  static List<double> _toneMatrix(double saturation) {
    final double s = saturation * 1.4;
    const double b = 1.04;
    return <double>[
      b * (0.213 + 0.787 * s),
      b * (0.715 - 0.715 * s),
      b * (0.072 - 0.072 * s),
      0,
      0, //
      b * (0.213 - 0.213 * s),
      b * (0.715 + 0.285 * s),
      b * (0.072 - 0.072 * s),
      0,
      0, //
      b * (0.213 - 0.213 * s),
      b * (0.715 - 0.715 * s),
      b * (0.072 + 0.928 * s),
      0,
      0, //
      0, 0, 0, 1, 0, //
    ];
  }
}

/// 玻璃分层绘制：内阴影 → 发丝高光 → sheen → rim。
class _GlassLayersPainter extends CustomPainter {
  const _GlassLayersPainter({
    required this.radius,
    this.grain = 0,
    this.rimWidth = 3,
    this.rimStrength = 1,
  });

  final double radius;
  final double grain;
  final double rimWidth;
  final double rimStrength;

  /// 白色分层按强度缩放，供小尺寸玻璃件柔化白边 / 白阴影。
  Color _white(double alpha) =>
      Colors.white.withValues(alpha: (alpha * rimStrength).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final Rect rect = Offset.zero & size;
    final RRect rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    // box-shadow: 0 0 12px 3px white/28 inset —— 内侧白色柔光（柔化版）
    canvas.drawRRect(
      rrect.deflate(3),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = _white(0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    // box-shadow: 0 0 2px 1px black/12 inset —— 边缘细暗环
    canvas.drawRRect(
      rrect.deflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0x1F000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1),
    );

    // 磨砂颗粒：固定种子的极细噪点（白 / 深灰交替），密而淡，
    // 读出细腻磨砂纸感而不是可见斑点；静态绘制一次即被缓存。
    if (grain > 0) {
      final math.Random rnd = math.Random(0x5EED);
      final int count = (size.width * size.height / 6).round().clamp(0, 1600);
      final Paint speck = Paint();
      for (int i = 0; i < count; i++) {
        final double x = rnd.nextDouble() * size.width;
        final double y = rnd.nextDouble() * size.height;
        speck.color = (rnd.nextBool() ? Colors.white : const Color(0xFF20242E))
            .withValues(alpha: grain * (0.3 + 0.7 * rnd.nextDouble()));
        canvas.drawCircle(Offset(x, y), 0.25 + rnd.nextDouble() * 0.35, speck);
      }
    }

    // box-shadow: inset 0 1px white/85 + inset 0 -1px white/35 —— 上下发丝高光
    canvas.drawRRect(
      rrect.deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_white(0.85), _white(0), _white(0.35)],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(rect),
    );

    // __sheen: linear-gradient(135deg, white/42 0%, transparent 42%, transparent 64%, white/18 100%)
    canvas.drawRect(
      rect,
      Paint()
        ..shader = _cssGradientShader(
          rect: rect,
          degrees: 135,
          colors: const [
            Color(0x6BFFFFFF),
            Color(0x00FFFFFF),
            Color(0x00FFFFFF),
            Color(0x2EFFFFFF),
          ],
          stops: const [0.0, 0.42, 0.64, 1.0],
        ),
    );

    // __rim: padding 3px + linear-gradient(150deg, white/70, white/10 45%, white/08 60%, white/42)
    canvas.drawRRect(
      rrect.deflate(rimWidth / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = rimWidth
        ..shader = _cssGradientShader(
          rect: rect,
          degrees: 150,
          colors: [_white(0.70), _white(0.10), _white(0.08), _white(0.42)],
          stops: const [0.0, 0.45, 0.6, 1.0],
        ),
    );
  }

  /// 按 CSS 角度（0° 朝上、顺时针）计算渐变线端点，与浏览器渲染同款。
  static Shader _cssGradientShader({
    required Rect rect,
    required double degrees,
    required List<Color> colors,
    required List<double> stops,
  }) {
    final double radians = degrees * math.pi / 180;
    final double dx = math.sin(radians);
    final double dy = -math.cos(radians);
    final double length = (rect.width * dx).abs() + (rect.height * dy).abs();
    final double halfX = dx * length / 2;
    final double halfY = dy * length / 2;
    return LinearGradient(
      begin: Alignment(
        (rect.center.dx - halfX) / rect.width * 2 - 1,
        (rect.center.dy - halfY) / rect.height * 2 - 1,
      ),
      end: Alignment(
        (rect.center.dx + halfX) / rect.width * 2 - 1,
        (rect.center.dy + halfY) / rect.height * 2 - 1,
      ),
      colors: colors,
      stops: stops,
    ).createShader(rect);
  }

  @override
  bool shouldRepaint(_GlassLayersPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.grain != grain ||
      oldDelegate.rimWidth != rimWidth ||
      oldDelegate.rimStrength != rimStrength;
}
