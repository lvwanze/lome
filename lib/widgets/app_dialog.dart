import 'package:flutter/material.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'app_button.dart';

/// 全 App 统一弹窗。删除、解绑等破坏性操作使用 destructive: true。
class AppDialog {
  AppDialog._();

  /// 二选一确认，返回 true 表示用户点了确认。
  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    String? content,
    String confirmText = '确定',
    String cancelText = '取消',
    bool destructive = false,
    bool? barrierDismissible,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: barrierDismissible ?? !destructive,
      builder:
          (dialogContext) => _AppDialogFrame(
            title: title,
            content: content,
            actions: [
              Expanded(
                child: AppButton(
                  label: cancelText,
                  variant: AppButtonVariant.ghost,
                  size: AppButtonSize.medium,
                  expand: true,
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                ),
              ),
              const SizedBox(width: AppTextStyles.spacingS + 4),
              Expanded(
                child: AppButton(
                  label: confirmText,
                  variant:
                      destructive
                          ? AppButtonVariant.danger
                          : AppButtonVariant.primary,
                  size: AppButtonSize.medium,
                  expand: true,
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                ),
              ),
            ],
          ),
    );
    return result ?? false;
  }

  /// 单按钮告知。
  static Future<void> alert(
    BuildContext context, {
    required String title,
    String? content,
    String confirmText = '知道了',
  }) {
    return showDialog<void>(
      context: context,
      builder:
          (dialogContext) => _AppDialogFrame(
            title: title,
            content: content,
            actions: [
              Expanded(
                child: AppButton(
                  label: confirmText,
                  variant: AppButtonVariant.primary,
                  size: AppButtonSize.medium,
                  expand: true,
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
              ),
            ],
          ),
    );
  }
}

class _AppDialogFrame extends StatelessWidget {
  const _AppDialogFrame({
    required this.title,
    this.content,
    required this.actions,
  });

  final String title;
  final String? content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surfaceSheet,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(AppTextStyles.spacingL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.dialogTitle,
            ),
            if (content != null && content!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                content!,
                textAlign: TextAlign.center,
                style: AppTextStyles.body.copyWith(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  height: 1.5,
                ),
              ),
            ],
            const SizedBox(height: AppTextStyles.spacingL),
            Row(children: actions),
          ],
        ),
      ),
    );
  }
}
