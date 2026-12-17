import 'package:flutter/material.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/widgets/glass_surface.dart';
import 'package:lome/widgets/liquid_press.dart';

/// 页头统一毛玻璃返回按钮（Apple 液态玻璃手感）。
///
/// - 按下即时进入按压态，松手用 [LiquidPress] 内置的果冻弹簧回弹；
/// - 按住拖动时按钮跟着手指挤压 / 拉伸 / 微倾斜，玻璃底色随之变透明；
/// - 按压瞬间小箭头闪白一下；
/// - 系统「移除动画」开启时松手直接归位、不做回弹；跟手形变属于直接操纵，
///   不视为动画而保留。
///
/// 形变只动 transform，不影响 48×48 的触控热区与页面布局。
class GlassBackButton extends StatelessWidget {
  const GlassBackButton({
    super.key,
    required this.onTap,
    this.size = 48,
    this.iconSize = 20,
    this.iconColor = AppColors.textSecondary,
  });

  final VoidCallback onTap;
  final double size;
  final double iconSize;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '返回',
      child: LiquidPress(
        builder: (context, progress) {
          final double active = progress.clamp(0.0, 1.0);

          // 按住越实，玻璃越通透；箭头闪白并微微放大。
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: GlassSurface(
              width: size,
              height: size,
              borderRadius: size / 2,
              blur: 11,
              saturation: 1,
              veilOpacity: 0.09 - 0.075 * active,
              tint: AppColors.babyBlue.withValues(alpha: 0.30 - 0.15 * active),
              // 小圆件白边收细收柔：3px 白锁边在 48px 圆上太生硬。
              rimWidth: 1.5,
              rimStrength: 0.45,
              grain: 0.05,
              contentPadding: EdgeInsets.zero,
              child: Icon(
                Icons.arrow_back_ios_new,
                size: iconSize + 1.5 * active,
                color: Color.lerp(iconColor, Colors.white, active * 0.85),
                shadows:
                    active <= 0.01
                        ? null
                        : [
                          Shadow(
                            color: Colors.white.withValues(
                              alpha: 0.85 * active,
                            ),
                            blurRadius: 8,
                          ),
                        ],
              ),
            ),
          );
        },
      ),
    );
  }
}
