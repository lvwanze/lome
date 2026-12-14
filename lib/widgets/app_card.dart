import 'package:flutter/material.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/widgets/pressable_scale.dart';

/// 日历同款玻璃卡片：白 82% + 圆角 20 + 轻阴影。
/// 页面里的信息卡 / 统计卡 / 可点击入口统一用它，不要再各写 Container 装饰。
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 20,
    this.color,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? AppColors.surfaceGlass,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)],
      ),
      child: child,
    );
    if (onTap == null) return card;
    return PressableScale(onTap: onTap, pressedScale: 0.98, child: card);
  }
}
