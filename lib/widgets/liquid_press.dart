import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:lome/styles/app_motion.dart';

/// 液态玻璃按压核心：按下即时压缩、按住跟手形变、松手果冻回弹。
///
/// 只负责「手势 → 形变」这一层；点击语义交给内部 child 自己处理
/// （AppButton 用 InkWell 保留 MD 水波纹，返回键用 GestureDetector），
/// 外层 Listener 不抢手势，也不会挡水波纹。
///
/// 形变只作用在 transform 上，不改变布局与触控热区。
class LiquidPress extends StatefulWidget {
  const LiquidPress({
    super.key,
    required this.builder,
    this.enabled = true,
    this.haptic = false,
    this.maxDrag = 10.0,
    this.squashX = 0.06,
    this.squashY = 0.075,
    this.stretch = 0.005,
    this.tilt = 0.0035,
    this.follow = 0.24,
    this.spring,
  });

  /// 构建被形变的表面。[progress]：0 静止、1 按实；松手时弹簧可能
  /// 短暂给出负值形成果冻过冲，负责玻璃透明度/图标闪白的调用方
  /// 需要自行 clamp(0, 1)。
  final Widget Function(BuildContext context, double progress) builder;

  /// 是否响应按压。禁用/加载中传 false。
  final bool enabled;

  /// 按下时是否带轻震动（仅真机 iOS / Android 生效）。
  final bool haptic;

  /// 拖拽形变限幅（px）。
  final double maxDrag;

  /// 按下时横向压扁比例。
  final double squashX;

  /// 按下时纵向压扁比例。
  final double squashY;

  /// 跟手拖拽带来的拉伸系数。
  final double stretch;

  /// 跟手拖拽带来的倾斜系数（弧度 / px）。
  final double tilt;

  /// 跟手拖拽带来的位移系数。
  final double follow;

  /// 松手回弹弹簧；默认 [AppMotion.pressSpringGlass]。
  final SpringDescription? spring;

  @override
  State<LiquidPress> createState() => _LiquidPressState();
}

class _LiquidPressState extends State<LiquidPress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press = AnimationController.unbounded(
    vsync: this,
  );

  int? _pointer;
  Offset _downPosition = Offset.zero;
  Offset _drag = Offset.zero;

  @override
  void didUpdateWidget(LiquidPress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && _pointer != null) {
      _pointer = null;
      _release();
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (!widget.enabled ||
        _pointer != null ||
        event.buttons != kPrimaryButton) {
      return;
    }
    _pointer = event.pointer;
    _downPosition = event.position;
    if (widget.haptic &&
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.android)) {
      HapticFeedback.lightImpact();
    }
    _press.stop();
    _press.value = 1.0;
    setState(() => _drag = Offset.zero);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    final Offset delta = event.position - _downPosition;
    final Offset next = Offset(
      delta.dx.clamp(-widget.maxDrag, widget.maxDrag),
      delta.dy.clamp(-widget.maxDrag, widget.maxDrag),
    );
    if (next == _drag) return;
    setState(() => _drag = next);
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    _release();
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    _release();
  }

  void _release() {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _press.stop();
      _press.value = 0;
      setState(() => _drag = Offset.zero);
      return;
    }
    _press.animateWith(
      SpringSimulation(
        widget.spring ?? AppMotion.pressSpringGlass,
        _press.value,
        0.0,
        0.0,
        tolerance: const Tolerance(distance: 0.002, velocity: 0.05),
        snapToEnd: true,
      ),
    );
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _handlePointerDown,
      onPointerMove: _handlePointerMove,
      onPointerUp: _handlePointerUp,
      onPointerCancel: _handlePointerCancel,
      child: AnimatedBuilder(
        animation: _press,
        builder: (context, _) {
          final double p = _press.value;
          final double dx = _drag.dx;
          final double dy = _drag.dy;

          // 液态玻璃形变：整体压扁 + 沿拖拽方向拉伸 + 微倾斜 + 跟手位移。
          final double scaleX =
              1.0 - widget.squashX * p + widget.stretch * dx * p;
          final double scaleY =
              1.0 - widget.squashY * p - widget.stretch * dy * p;
          final double angle = widget.tilt * dx * p;
          final Offset shift = _drag * (widget.follow * p);
          final double cosA = math.cos(angle);
          final double sinA = math.sin(angle);
          final Matrix4 transform =
              Matrix4.identity()
                ..setEntry(0, 0, cosA * scaleX)
                ..setEntry(0, 1, -sinA * scaleX)
                ..setEntry(1, 0, sinA * scaleY)
                ..setEntry(1, 1, cosA * scaleY)
                ..setEntry(0, 3, shift.dx)
                ..setEntry(1, 3, shift.dy);

          return Transform(
            transform: transform,
            alignment: Alignment.center,
            child: widget.builder(context, p),
          );
        },
      ),
    );
  }
}
