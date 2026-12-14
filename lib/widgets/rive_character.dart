import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 角色语义输入：把 Flutter 手势翻译成 Rive 状态机能消费的三种输入。
///
/// ⚠️ Rive 侧请按以下名称建 input，两边才对得上（大小写敏感）：
/// - `pet`    Trigger（一次性触发）—— 被轻点
/// - `drag`   Number 0.0~1.0      —— 拖动进度（0 = 原位，1 = 最大位移）
/// - `isHeld` Boolean             —— 是否正被按住/拖拽
///
/// 只要 Rive 状态机里存在这三个 input，接入层就不需要改任何一行。
enum CharacterInput {
  /// 轻点：让角色做一个"被摸头/打招呼"的反应。
  pet,

  /// 拖动进度变化：参数为 0.0~1.0，用于身体倾斜、跟随倾斜等。
  drag,

  /// 按住状态变化：参数为 true（按下）/ false（松开）。
  isHeld,
}

/// 角色展示与交互的空壳组件 —— 只负责「手势 → 语义输入」这一层。
///
/// ## 当前状态
/// 项目尚未引入 `rive` 依赖，也还没有 `.riv` 文件，所以本组件此刻
/// **不渲染任何图形**（仅 debug 模式画一个极淡的虚线圆，方便对位），
/// 手势照常工作，事件会通过 [onInput] 抛出来便于验证。
///
/// ## 接入 .riv 需要两步（等你的文件就绪后做）
/// 1. `pubspec.yaml`
///    ```yaml
///    dependencies:
///      rive: ^0.13.0            # 以当时 pub 上的最新版为准
///    flutter:
///      assets:
///        - assets/rive/         # 新建目录，把 rabbit.riv 放进去
///    ```
/// 2. 把本文件里的 `_buildVisual()` 换成真正的 Rive 渲染：
///    ```dart
///    // rive 0.13 及以上
///    _controller = RiveWidgetController(
///      File.asset(widget.assetPath),
///      stateMachineName: widget.stateMachine,
///      artboardName: widget.artboard,
///    )..stateMachine.trigger('pet');       // 触发
///    // RiveWidget(controller: _controller)
///
///    // rive 0.11~0.12
///    // RiveAnimation.asset(widget.assetPath,
///    //     stateMachines: [widget.stateMachine ?? 'State Machine 1'])
///    ```
///    然后在本组件的 `_emit()` 里把 input 写进状态机即可，
///    手势部分**完全不用动**。
///
/// ## 锚点约定
/// 组件以**底部中心**为锚点（脚踩地），所以你在父亲里用 `Positioned`
/// 摆放时，`top` 交给"地面位置"即可，不用自己减去身高。
class RiveCharacter extends StatefulWidget {
  const RiveCharacter({
    super.key,
    required this.assetPath,
    this.stateMachine,
    this.artboard,
    this.size = 96,
    this.maxDragOffset = 28,
    this.breatheInFlutter = false,
    this.onInput,
  });

  /// `.riv` 资源路径，例如 `assets/rive/rabbit.riv`。
  final String assetPath;

  /// 状态机名称；为空时用 Rive 文件里的默认状态机。
  final String? stateMachine;

  /// 画板名称；为空时用默认画板。
  final String? artboard;

  /// 显示边长（正方形）。高度按此缩放，宽度自适应比例请用 [size] 配合 `FittedBox`。
  final double size;

  /// 拖动限幅（像素），超过即视为 1.0，避免拖出画面。
  final double maxDragOffset;

  /// 是否在 Flutter 侧叠加极轻微呼吸。
  /// **Rive 里已经做了呼吸就保持 false**，否则会叠加成双重抖动。
  final bool breatheInFlutter;

  /// 调试用：观察手势是否被正确翻译成语义输入。
  final void Function(CharacterInput input, Object? value)? onInput;

  @override
  State<RiveCharacter> createState() => _RiveCharacterState();
}

class _RiveCharacterState extends State<RiveCharacter>
    with SingleTickerProviderStateMixin {
  AnimationController? _breathe;

  /// 拖动进度 0.0~1.0，仅用于驱动视觉反馈与对外上报。
  double _dragProgress = 0;
  bool _held = false;

  @override
  void initState() {
    super.initState();
    if (widget.breatheInFlutter) {
      _breathe = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 3200),
      )..repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _breathe?.dispose();
    super.dispose();
  }

  void _emit(CharacterInput input, [Object? value]) {
    widget.onInput?.call(input, value);
    // TODO(rive): 在这里把 input 写进 Rive 状态机（见类文档第 2 步）。
    //   trigger: _controller.stateMachine.trigger('pet');
    //   number : _controller.stateMachine.number('drag').value = v;
    //   boolean: _controller.stateMachine.boolean('isHeld').value = held;
  }

  void _onTap() {
    HapticFeedback.lightImpact();
    _emit(CharacterInput.pet);
  }

  void _onHoldStart() {
    _held = true;
    _emit(CharacterInput.isHeld, true);
  }

  void _onHoldEnd() {
    if (!_held) return;
    _held = false;
    _emit(CharacterInput.isHeld, false);
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final next = (_dragProgress * widget.maxDragOffset + details.delta.dx)
        .clamp(-widget.maxDragOffset, widget.maxDragOffset);
    final progress = (next / widget.maxDragOffset).clamp(-1.0, 1.0);
    setState(() => _dragProgress = progress.toDouble());
    _emit(CharacterInput.drag, progress.abs());
  }

  void _onDragEnd() {
    setState(() => _dragProgress = 0);
    _emit(CharacterInput.drag, 0.0);
  }

  @override
  Widget build(BuildContext context) {
    // 以底部中心为锚点：角色"站在地上"，方便直接贴到场景地平线。
    return Align(
      alignment: Alignment.bottomCenter,
      widthFactor: 1,
      heightFactor: 1,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _onHoldStart(),
        onTapUp: (_) => _onHoldEnd(),
        onTapCancel: _onHoldEnd,
        onTap: _onTap,
        onPanStart: (_) => _onHoldStart(),
        onPanUpdate: _onDragUpdate,
        onPanEnd: (_) {
          _onDragEnd();
          _onHoldEnd();
        },
        onPanCancel: () {
          _onDragEnd();
          _onHoldEnd();
        },
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: _buildVisual(),
        ),
      ),
    );
  }

  /// 渲染层。接入 Rive 后替换此处（见类文档第 2 步）。
  Widget _buildVisual() {
    // 轻微呼吸（仅在 Rive 未承担呼吸时启用）。
    final breathe = _breathe;
    if (breathe == null) return _buildPlaceholder();

    return AnimatedBuilder(
      animation: breathe,
      builder: (context, child) {
        final s = 1.0 + 0.015 * Curves.easeInOut.transform(breathe.value);
        return Transform.scale(scale: s, child: child);
      },
      child: _buildPlaceholder(),
    );
  }

  /// 未接入 Rive 时的占位：只在 debug 下画一个极淡虚线圆，便于对位，
  /// release 包体里不渲染任何东西（避免丑占位流到线上）。
  Widget _buildPlaceholder() {
    if (!kDebugMode) return const SizedBox.expand();
    return CustomPaint(painter: _PlaceholderPainter(tilt: _dragProgress));
  }
}

class _PlaceholderPainter extends CustomPainter {
  const _PlaceholderPainter({required this.tilt});

  /// -1.0~1.0 的拖动进度，用于给占位一点倾斜反馈。
  final double tilt;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 2;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(tilt * 0.08);
    canvas.translate(-center.dx, -center.dy);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x33FFFFFF);

    // 手绘虚线圆：不需要额外依赖。
    const dash = 4.0;
    const gap = 4.0;
    final circumference = 2 * math.pi * radius;
    final count = (circumference / (dash + gap)).floor();
    for (var i = 0; i < count; i++) {
      final start = i * (dash + gap) / radius;
      final sweep = dash / radius;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        sweep,
        false,
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PlaceholderPainter old) => old.tilt != tilt;
}
