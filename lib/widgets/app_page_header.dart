import 'package:flutter/material.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/glass_back_button.dart';

/// 模块页统一页头：毛玻璃圆形返回按钮 + 居中淡蓝大标题。
///
/// 旧版标题下的鼠尾草长条分隔已移除；分隔条及其上下留白的垂直空间并入
/// 标题后的留白，页头总高与旧版完全一致，页面内容不会整体位移，
/// 避免各页布局因页头“变长/变短”连锁调整。
class AppPageHeader extends StatelessWidget {
  const AppPageHeader({
    super.key,
    required this.title,
    this.onBack,
    this.bottomGap = 24,
  });

  final String title;
  final VoidCallback? onBack;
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
              child: GlassBackButton(
                iconColor: Colors.white,
                onTap:
                    onBack ??
                    () {
                      final navigator = Navigator.of(context);
                      if (navigator.canPop()) navigator.pop();
                    },
              ),
            ),
            // 两侧各留 56，给返回按钮让位：标题再长也只会省略，不会叠到按钮上。
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 56),
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTextStyles.pageTitle,
              ),
            ),
          ],
        ),
        // 旧版为 16 间隙 + 10 高分隔条，这里原样折算进留白，总高不变。
        SizedBox(height: bottomGap + 26),
      ],
    );
  }
}
