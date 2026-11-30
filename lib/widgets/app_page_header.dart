import 'package:flutter/material.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_text_styles.dart';

/// 日历同款页头：圆形返回按钮 + 居中淡蓝大标题 + 鼠尾草分隔条。
/// 模块主页面统一用它，不再各页复制一份返回+标题代码。
class AppPageHeader extends StatelessWidget {
  const AppPageHeader({
    super.key,
    required this.title,
    this.onBack,
    this.showDivider = true,
    this.bottomGap = 24,
  });

  final String title;
  final VoidCallback? onBack;
  final bool showDivider;
  final double bottomGap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 40),
        Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: _BackCircle(
                onTap:
                    onBack ??
                    () {
                      final navigator = Navigator.of(context);
                      if (navigator.canPop()) navigator.pop();
                    },
              ),
            ),
            Text(title, style: AppTextStyles.pageTitle),
          ],
        ),
        if (showDivider) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            height: 10,
            decoration: BoxDecoration(
              color: AppColors.sage.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(100),
            ),
          ),
        ],
        SizedBox(height: bottomGap),
      ],
    );
  }
}

class _BackCircle extends StatelessWidget {
  const _BackCircle({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceSheet,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 3)],
      ),
      child: IconButton(
        padding: EdgeInsets.zero,
        onPressed: onTap,
        icon: const Icon(
          Icons.arrow_back_ios_new,
          size: 20,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}
