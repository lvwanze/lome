import 'package:flutter/material.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_motion.dart';
import 'package:lome/styles/app_text_styles.dart';

enum AppButtonVariant { primary, secondary, ghost, danger }

enum AppButtonSize { large, medium, small }

/// 全 App 唯一按钮组件。新页面禁止再用 ElevatedButton / GestureDetector 自造按钮。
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
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;
  final bool loading;
  final bool expand;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _pressed = false;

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

  Color get _background => switch (widget.variant) {
    AppButtonVariant.primary => AppColors.primary,
    AppButtonVariant.secondary => AppColors.primarySoft,
    AppButtonVariant.ghost => Colors.transparent,
    AppButtonVariant.danger => AppColors.errorSoft,
  };

  Color get _foreground => switch (widget.variant) {
    AppButtonVariant.primary => AppColors.textPrimary,
    AppButtonVariant.secondary => AppColors.textPrimary,
    AppButtonVariant.ghost => AppColors.textSecondary,
    AppButtonVariant.danger => AppColors.error,
  };

  Border? get _border => switch (widget.variant) {
    AppButtonVariant.ghost => Border.all(color: AppColors.border),
    AppButtonVariant.danger => Border.all(
      color: AppColors.error.withValues(alpha: 0.35),
    ),
    _ => null,
  };

  List<BoxShadow>? get _shadow =>
      widget.variant == AppButtonVariant.primary
          ? const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 4,
              offset: Offset(0, 2),
            ),
          ]
          : null;

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    final button = MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? widget.onPressed : null,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        child: AnimatedScale(
          scale: _pressed ? 0.95 : 1.0,
          duration: AppMotion.press,
          curve: AppMotion.emphasized,
          child: AnimatedOpacity(
            opacity: enabled ? 1 : 0.5,
            duration: AppMotion.base,
            child: _buildContent(),
          ),
        ),
      ),
    );
    return widget.expand
        ? SizedBox(width: double.infinity, child: button)
        : button;
  }

  Widget _buildContent() {
    return Container(
      height: _height,
      padding: EdgeInsets.symmetric(horizontal: _horizontalPadding),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(999),
        border: _border,
        boxShadow: _shadow,
      ),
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
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
