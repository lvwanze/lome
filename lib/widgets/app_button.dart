import 'package:flutter/material.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_motion.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/glass_surface.dart';
import 'package:lome/widgets/liquid_press.dart';

enum AppButtonVariant { primary, secondary, ghost, danger }

enum AppButtonSize { large, medium, small }

/// 全 App 唯一按钮组件。新页面禁止再用 ElevatedButton / GestureDetector 自造按钮。
///
/// 视觉与手感：85% 婴儿蓝细磨砂液态玻璃（真 BackdropFilter 模糊 + 极细磨砂颗粒 + 高光边），
/// 按压叠加 MD 水波纹，并带加强版液态玻璃「按住挤压 / 跟手拉伸倾斜 / 松手果冻回弹」。
class AppButton extends StatefulWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.large,
    this.icon,
    this.loading = false,
    this.expand = false,
    this.haptic = false,
    this.foregroundColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;
  final bool loading;
  final bool expand;

  /// 按下时是否带轻震动（仅真机 iOS / Android 生效）。
  /// 页面 onPressed 里已手动触发触觉时保持 false，避免双重震动。
  final bool haptic;

  /// 文字 / 图标颜色覆盖。默认按变体取色；当按钮直接压在深夜色场景上
  /// （如主页背景上的标签页 / 状态视图）时传白色以保证对比度。
  final Color? foregroundColor;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool get _enabled => widget.onPressed != null && !widget.loading;

  double get _height => switch (widget.size) {
    AppButtonSize.large => 64,
    AppButtonSize.medium => 44,
    AppButtonSize.small => 36,
  };

  double get _horizontalPadding => switch (widget.size) {
    AppButtonSize.large => 32,
    AppButtonSize.medium => 20,
    AppButtonSize.small => 14,
  };

  double get _fontSize => switch (widget.size) {
    AppButtonSize.large => 20,
    AppButtonSize.medium => 16,
    AppButtonSize.small => 13,
  };

  double get _iconSize => switch (widget.size) {
    AppButtonSize.large => 20,
    AppButtonSize.medium => 18,
    AppButtonSize.small => 16,
  };

  /// 按钮底色浓度：全变体统一 85% 婴儿蓝（ghost 也保留同一底色）。
  static const double _tintAlpha = 0.85;

  Color get _foreground =>
      widget.foregroundColor ??
      switch (widget.variant) {
        AppButtonVariant.primary => AppColors.textPrimary,
        AppButtonVariant.secondary => AppColors.textPrimary,
        AppButtonVariant.ghost => AppColors.textSecondary,
        AppButtonVariant.danger => AppColors.error,
      };

  Color get _splashColor =>
      widget.variant == AppButtonVariant.danger
          ? AppColors.error.withValues(alpha: 0.20)
          : Colors.white.withValues(alpha: 0.40);

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    final button = MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: AnimatedOpacity(
        opacity: enabled ? 1 : 0.5,
        duration: AppMotion.base,
        curve: AppMotion.standard,
        child: LiquidPress(
          enabled: enabled,
          haptic: widget.haptic,
          // 主按钮手感加强档：压扁 / 拉伸 / 倾斜 / 跟手位移全部放大，
          // 松手用更欠阻尼的果冻弹簧，过冲比返回键更明显。
          maxDrag: 16,
          squashX: 0.10,
          squashY: 0.12,
          stretch: 0.009,
          tilt: 0.006,
          follow: 0.38,
          spring: AppMotion.pressSpringJelly,
          builder: _buildGlass,
        ),
      ),
    );
    return widget.expand
        ? SizedBox(width: double.infinity, child: button)
        : button;
  }

  /// 玻璃皮肤：颜色透明度随按压降低（按住越久越通透），水波纹在玻璃层内。
  ///
  /// 外层固定 [SizedBox] 高度：GlassSurface 内部的 Center 在「有界但松散」的
  /// 约束下（如 Scaffold.bottomNavigationBar）会撑满可用的最大高度，导致按钮
  /// 铺满整屏、正文被挤没；这里先给按钮一个确定高度，任何父级都不会再拉伸它。
  Widget _buildGlass(BuildContext context, double progress) {
    final double active = progress.clamp(0.0, 1.0);
    return SizedBox(
      height: _height,
      child: GlassSurface(
        borderRadius: 999,
        blur: 18,
        saturation: 1.2,
        veilOpacity: 0.28 - 0.16 * active,
        grain: 0.06,
        tint: AppColors.babyBlue.withValues(
          alpha: (_tintAlpha - 0.18 * active).clamp(0.0, 1.0),
        ),
        contentPadding: EdgeInsets.zero,
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            splashColor: _splashColor,
            highlightColor: Colors.white.withValues(alpha: 0.12),
            onTap: _enabled ? widget.onPressed : null,
            child: Container(
              width: widget.expand ? double.infinity : null,
              padding: EdgeInsets.symmetric(horizontal: _horizontalPadding),
              child: Center(
                widthFactor: widget.expand ? null : 1,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.loading)
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _foreground,
                        ),
                      )
                    else if (widget.icon != null)
                      Icon(widget.icon, size: _iconSize, color: _foreground),
                    if (widget.loading || widget.icon != null)
                      const SizedBox(width: AppTextStyles.spacingS),
                    Flexible(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body.copyWith(
                          color: _foreground,
                          fontSize: _fontSize,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
