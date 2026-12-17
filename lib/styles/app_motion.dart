import 'package:flutter/animation.dart';

/// 全 App 统一动效令牌，页面里不要再散写 Duration / Curves / SpringDescription。
class AppMotion {
  AppMotion._();

  /// 按压反馈、勾选等即时响应
  static const Duration fast = Duration(milliseconds: 120);

  /// 按钮按压回弹（日历页同款 150ms，配合 [standard])
  static const Duration press = Duration(milliseconds: 150);

  /// 常规状态切换（淡入淡出、透明度）
  static const Duration base = Duration(milliseconds: 200);

  /// 页面内元素进出场
  static const Duration medium = Duration(milliseconds: 300);

  /// 整页转场、拆信等强调动画
  static const Duration slow = Duration(milliseconds: 500);

  /// 默认缓动（减速收尾）
  static const Curve standard = Curves.easeOutCubic;

  /// 强调/轻微回弹。仅限低频庆祝时刻（如绑定成功徽章弹入）；
  /// 按压反馈不要用它，按压统一走 [pressSpring]。
  static const Curve emphasized = Curves.easeOutBack;

  /// 收起、消失
  static const Curve exit = Curves.easeInCubic;

  // ===== iOS 弹簧：按压回弹专用（PressableScale 默认取 [pressSpring]）=====

  /// 柔和弹簧：治愈风主力。阻尼比 0.82，松手几乎不过冲、收尾自然，
  /// 从按下态回到原位约 0.3–0.4s。
  static final SpringDescription pressSpring =
      SpringDescription.withDampingRatio(
        mass: 1.0,
        stiffness: 220,
        ratio: 0.82,
      );

  /// 活泼弹簧：阻尼比 0.70，松手有轻微「弹一下」。
  /// 只给低频、想表达情绪的按钮用，不要全站铺开。
  static final SpringDescription pressSpringLively =
      SpringDescription.withDampingRatio(
        mass: 1.0,
        stiffness: 180,
        ratio: 0.70,
      );

  /// 液态玻璃返回键：阻尼比 0.55，松手有明显但不夸张的果冻回弹。
  /// 这是一处刻意的过冲例外，只给低频的玻璃返回键用。
  static final SpringDescription pressSpringGlass =
      SpringDescription.withDampingRatio(
        mass: 1.0,
        stiffness: 240,
        ratio: 0.55,
      );

  /// 主按钮果冻弹簧：阻尼比 0.45，松手过冲更明显、回弹更「弹」。
  /// 只给 AppButton 用；返回键等低频玻璃件仍用 [pressSpringGlass]。
  static final SpringDescription pressSpringJelly =
      SpringDescription.withDampingRatio(
        mass: 1.0,
        stiffness: 210,
        ratio: 0.45,
      );
}
