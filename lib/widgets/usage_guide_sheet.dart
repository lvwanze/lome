import 'package:flutter/material.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_button.dart';

/// 在底部弹层展示当前模块的使用说明。
Future<void> showUsageGuide(
  BuildContext context,
  String title,
  List<({String title, String body})> items,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppColors.surfaceSheet,
    constraints: const BoxConstraints(maxWidth: 560),
    builder:
        (sheetContext) => SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.75,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppTextStyles.spacingL,
                0,
                AppTextStyles.spacingL,
                AppTextStyles.spacingL,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.dialogTitle,
                  ),
                  for (final item in items) ...[
                    const SizedBox(height: AppTextStyles.spacingM),
                    Text(item.title, style: AppTextStyles.cardTitle),
                    const SizedBox(height: AppTextStyles.spacingXS),
                    Text(item.body, style: AppTextStyles.body),
                  ],
                  const SizedBox(height: AppTextStyles.spacingL),
                  AppButton(
                    label: '关闭',
                    size: AppButtonSize.medium,
                    expand: true,
                    onPressed: () => Navigator.of(sheetContext).pop(),
                  ),
                ],
              ),
            ),
          ),
        ),
  );
}
