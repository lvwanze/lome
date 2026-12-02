import 'package:flutter/animation.dart';

/// 全 App 统一动效令牌，页面里不要再散写 Duration / Curves。
class AppMotion {
  AppMotion._();

  /// 按压反馈、勾选等即时响应
  static const Duration fast = Duration(milliseconds: 120);

  /// 按钮按压回弹（日历页同款 150ms，配合 [emphasized])
  static const Duration press = Duration(milliseconds: 150);

  /// 常规状态切换（淡入淡出、透明度）
  static const Duration base = Duration(milliseconds: 200);

  /// 页面内元素进出场
  static const Duration medium = Duration(milliseconds: 300);

  /// 整页转场、拆信等强调动画
  static const Duration slow = Duration(milliseconds: 500);

  /// 默认缓动（减速收尾）
  static const Curve standard = Curves.easeOutCubic;

  /// 强调/轻微回弹（按钮按压、卡片出现）
  static const Curve emphasized = Curves.easeOutBack;

  /// 收起、消失
  static const Curve exit = Curves.easeInCubic;
}
