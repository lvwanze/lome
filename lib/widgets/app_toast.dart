import 'package:flutter/material.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_text_styles.dart';

enum AppToastType { info, success, error, warning }

/// 全 App 统一轻提示。新代码禁止直接写 ScaffoldMessenger.showSnackBar。
class AppToast {
  AppToast._();

  static const Duration _defaultDuration = Duration(seconds: 2);

  static void show(
    BuildContext context,
    String message, {
    AppToastType type = AppToastType.info,
    Duration duration = _defaultDuration,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    final (IconData icon, Color color) = switch (type) {
      AppToastType.info => (Icons.info_outline_rounded, AppColors.accentBlue),
      AppToastType.success => (
        Icons.check_circle_outline_rounded,
        AppColors.success,
      ),
      AppToastType.error => (Icons.error_outline_rounded, AppColors.error),
      AppToastType.warning => (Icons.warning_amber_rounded, AppColors.warning),
    };

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: duration,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          padding: const EdgeInsets.symmetric(
            horizontal: AppTextStyles.spacingM,
            vertical: 12,
          ),
          backgroundColor: AppColors.surfaceSheet,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.border),
          ),
          content: Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: AppTextStyles.spacingS),
              Expanded(
                child: Text(
                  message,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  static void info(BuildContext context, String message) =>
      show(context, message);

  static void success(BuildContext context, String message) =>
      show(context, message, type: AppToastType.success);

  static void error(BuildContext context, String message) =>
      show(context, message, type: AppToastType.error);

  static void warning(BuildContext context, String message) =>
      show(context, message, type: AppToastType.warning);
}
