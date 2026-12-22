import 'package:flutter/material.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'app_button.dart';

enum AppStateType { loading, empty, error }

/// 全 App 统一的三态占位视图：加载中 / 空 / 失败。
class AppStateView extends StatelessWidget {
  const AppStateView({
    super.key,
    required this.type,
    this.message,
    this.icon,
    this.onRetry,
    this.retryText = '重试',
    this.onDark = false,
  });

  const AppStateView.loading({super.key, this.message, this.onDark = false})
    : type = AppStateType.loading,
      icon = null,
      onRetry = null,
      retryText = '重试';

  const AppStateView.empty({
    super.key,
    this.message,
    this.icon,
    this.onDark = false,
  }) : type = AppStateType.empty,
       onRetry = null,
       retryText = '重试';

  const AppStateView.error({
    super.key,
    this.message,
    this.icon,
    this.onRetry,
    this.retryText = '重试',
    this.onDark = false,
  }) : type = AppStateType.error;

  final AppStateType type;
  final String? message;
  final IconData? icon;
  final VoidCallback? onRetry;
  final String retryText;

  /// 直接铺在深夜色主页背景上（而非白色卡片内）时置 true：
  /// 文案与重试按钮改用白色前景，避免灰字压深蓝底看不清。
  final bool onDark;

  TextStyle get _messageStyle =>
      onDark
          ? AppTextStyles.body.copyWith(
            color: Colors.white.withValues(alpha: 0.92),
          )
          : AppTextStyles.body;

  String get _effectiveMessage =>
      message ??
      switch (type) {
        AppStateType.loading => '加载中…',
        AppStateType.empty => '这里还什么都没有',
        AppStateType.error => '加载失败，请稍后重试',
      };

  /// 三态统一基础色：婴儿蓝，保留一点通透（85%，不做 100% 实色）。
  static final Color _baseColor = AppColors.babyBlue.withValues(alpha: 0.85);

  @override
  Widget build(BuildContext context) {
    if (type == AppStateType.loading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppTextStyles.spacingXL),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: _baseColor,
                ),
              ),
              const SizedBox(height: 12),
              Text(_effectiveMessage, style: _messageStyle),
            ],
          ),
        ),
      );
    }

    final isError = type == AppStateType.error;
    final effectiveIcon =
        icon ?? (isError ? Icons.cloud_off_outlined : Icons.inbox_outlined);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTextStyles.spacingXL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: _baseColor,
                shape: BoxShape.circle,
              ),
              child: Icon(effectiveIcon, size: 32, color: Colors.white),
            ),
            const SizedBox(height: AppTextStyles.spacingM),
            Text(
              _effectiveMessage,
              textAlign: TextAlign.center,
              style: _messageStyle,
            ),
            if (isError && onRetry != null) ...[
              const SizedBox(height: 20),
              AppButton(
                label: retryText,
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.medium,
                foregroundColor: onDark ? Colors.white : null,
                onPressed: onRetry,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
