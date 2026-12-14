import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform;
import 'package:flutter/gestures.dart' show kPrimaryButton, kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:lome/styles/app_motion.dart';

/// 全 App 唯一的按压缩放反馈（iOS 手感）。
///
/// - 按下：指针落下即缩到 [pressedScale]，不走过渡动画（跟手的第一要素）；
/// - 松手 / 滑出取消：跑 [spring] 物理回弹，默认 [AppMotion.pressSpring]，
///   柔和、几乎不过冲；回弹途中再按下会立刻停住，不排队；
/// - 系统「移除动画」开启时，松手直接归位，不做弹簧；
/// - [feedbackOnly] 用于子组件自己带手势（如 MD 水波纹 InkWell）时，
///   只叠加按压缩放，不抢点击。
///
/// 只动 transform，不触发布局，可安全放在列表里。
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.96,
    this.spring,
    this.haptic = false,
    this.feedbackOnly = false,
    this.behavior = HitTestBehavior.opaque,
  }) : assert(
         !feedbackOnly || onTap == null,
         'feedbackOnly 时点击交给 child（如 InkWell），不要再传 onTap',
       );

  final Widget child;

  /// 点击回调；为 null 且非 [feedbackOnly] 时视为禁用：不响应、无反馈。
  final VoidCallback? onTap;

  /// 按下时的目标缩放，克制区间 0.92–0.98。
  final double pressedScale;

  /// 松手回弹弹簧，null 时取 [AppMotion.pressSpring]。
  final SpringDescription? spring;

  /// 按下时是否触发轻震动（仅真机 iOS / Android 生效）。
  /// 页面已有 `_onTapWithHaptic` 一类手动触觉时保持 false，避免双重震动。
  final bool haptic;

  /// 只做按压视觉，点击由 child 自己处理（如 InkWell 水波纹）。
  final bool feedbackOnly;

  final HitTestBehavior behavior;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale>
    with SingleTickerProviderStateMixin {
  /// 0 = 原尺寸，1 = [PressableScale.pressedScale]；弹簧允许轻微越过两端。
  late final AnimationController _controller = AnimationController.unbounded(
    vsync: this,
  );

  int? _activePointer;
  Offset? _downPosition;
  bool _pressed = false;

  bool get _enabled => widget.onTap != null || widget.feedbackOnly;

  void _press() {
    if (_pressed) return;
    _pressed = true;
    if (widget.haptic &&
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.android)) {
      HapticFeedback.lightImpact();
    }
    // 按下即时到目标值：iOS 的高亮没有过渡，过渡只留给松手回弹。
    _controller.stop();
    _controller.value = 1.0;
  }

  void _release() {
    if (!_pressed) return;
    _pressed = false;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.stop();
      _controller.value = 0.0;
      return;
    }
    _controller.animateWith(
      SpringSimulation(
        widget.spring ?? AppMotion.pressSpring,
        _controller.value,
        0.0,
        0.0,
        tolerance: const Tolerance(distance: 0.002, velocity: 0.05),
        snapToEnd: true,
      ),
    );
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (!_enabled || _activePointer != null) return;
    // 只认主键 / 手指，右键、中键不触发按压反馈。
    if (event.buttons != kPrimaryButton) return;
    _activePointer = event.pointer;
    _downPosition = event.position;
    _press();
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer || _downPosition == null) return;
    // 手指滑出触控阈值即视为取消：立即回弹，不等 recognizer 结算。
    if ((event.position - _downPosition!).distance > kTouchSlop) {
      _downPosition = null;
      _release();
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    _downPosition = null;
    _release();
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    _downPosition = null;
    _release();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: widget.behavior,
      onPointerDown: _enabled ? _handlePointerDown : null,
      onPointerMove: _enabled ? _handlePointerMove : null,
      onPointerUp: _enabled ? _handlePointerUp : null,
      onPointerCancel: _enabled ? _handlePointerCancel : null,
      child: GestureDetector(
        behavior: widget.behavior,
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final scale = 1.0 - (1.0 - widget.pressedScale) * _controller.value;
            return Transform.scale(scale: scale, child: child);
          },
          child: widget.child,
        ),
      ),
    );
  }
}
