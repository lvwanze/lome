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
/// 视觉与手感：极淡婴儿蓝液态玻璃（真 BackdropFilter 模糊 + 高光边），
/// 按压叠加 MD 水波纹，并带液态玻璃式「按住挤压 / 跟手倾斜 / 松手果冻回弹」。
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

  /// 按钮底色浓度：全变体统一 20% 婴儿蓝（ghost 也保留同一底色）。
  static const double _tintAlpha = 0.20;

  Color get _foreground => switch (widget.variant) {
    AppButtonVariant.primary => AppColors.textPrimary,
    AppButtonVariant.secondary => AppColors.textPrimary,
    AppButtonVariant.ghost => AppColors.textSecondary,
    AppButtonVariant.danger => AppColors.error,
  };

  Color get _splashColor =>
      widget.variant == AppButtonVariant.danger
          ? AppColors.error.withValues(alpha: 0.20)
          : AppColors.babyBlue.withValues(alpha: 0.45);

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
        veilOpacity: 0.13 - 0.09 * active,
        tint: AppColors.babyBlue.withValues(
          alpha: (_tintAlpha - 0.08 * active).clamp(0.0, 1.0),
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
