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
  });

  const AppStateView.loading({super.key, this.message})
    : type = AppStateType.loading,
      icon = null,
      onRetry = null,
      retryText = '重试';

  const AppStateView.empty({super.key, this.message, this.icon})
    : type = AppStateType.empty,
      onRetry = null,
      retryText = '重试';

  const AppStateView.error({
    super.key,
    this.message,
    this.icon,
    this.onRetry,
    this.retryText = '重试',
  }) : type = AppStateType.error;

  final AppStateType type;
  final String? message;
  final IconData? icon;
  final VoidCallback? onRetry;
  final String retryText;

  String get _effectiveMessage =>
      message ??
      switch (type) {
        AppStateType.loading => '加载中…',
        AppStateType.empty => '这里还什么都没有',
        AppStateType.error => '加载失败，请稍后重试',
      };

  @override
  Widget build(BuildContext context) {
    if (type == AppStateType.loading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppTextStyles.spacingXL),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: AppColors.secondary,
                ),
              ),
              const SizedBox(height: 12),
              Text(_effectiveMessage, style: AppTextStyles.body),
            ],
          ),
        ),
      );
    }

    final isError = type == AppStateType.error;
    final effectiveIcon =
        icon ?? (isError ? Icons.cloud_off_outlined : Icons.inbox_outlined);
    final iconColor = isError ? AppColors.error : AppColors.textPrimary;
    final iconBackground =
        isError ? AppColors.errorSoft : AppColors.primarySoft;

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
                color: iconBackground,
                shape: BoxShape.circle,
              ),
              child: Icon(effectiveIcon, size: 32, color: iconColor),
            ),
            const SizedBox(height: AppTextStyles.spacingM),
            Text(
              _effectiveMessage,
              textAlign: TextAlign.center,
              style: AppTextStyles.body,
            ),
            if (isError && onRetry != null) ...[
              const SizedBox(height: 20),
              AppButton(
                label: retryText,
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.medium,
                onPressed: onRetry,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
