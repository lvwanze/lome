import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:rive/rive.dart' as rive;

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

/// 角色展示与交互组件 —— 负责「手势 → 语义输入 → Rive 状态机」这一层。
///
/// ## 当前状态
/// 已接入 `rive` 运行时：异步加载 [assetPath] 指定的 `.riv`，用
/// [RiveWidgetController] 选择画板与状态机，把 [CharacterInput] 写进
/// `pet` / `drag` / `isHeld` 三个输入。加载完成前（或失败时）退回
/// debug 占位圆，不影响页面其余部分。
///
/// Rive 内部的 pointer listener 通过 `RiveHitTestBehavior.none` 关闭，
/// 手势唯一来源是本组件外层的 GestureDetector，避免双重触发。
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
    this.hitTest,
    this.onWalkOffsetChanged,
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

  /// 可选的可点区域判定：入参是组件自身方框（[size]×[size]）内的局部坐标与方框
  /// 尺寸；返回 false 时该点命中穿透到下层（不触发按压 / 点按 / 拖动）。
  /// 不传时整个方框都是热区（[HitTestBehavior.opaque]）。
  final bool Function(Offset localPosition, Size size)? hitTest;

  /// 跟手位移 [_walkOffset] 变化时回调（供外层在角色脚下铺雪地足迹等效果）。
  final void Function(Offset walkOffset)? onWalkOffsetChanged;

  @override
  State<RiveCharacter> createState() => _RiveCharacterState();
}

class _RiveCharacterState extends State<RiveCharacter>
    with TickerProviderStateMixin {
  AnimationController? _breathe;
  AnimationController? _walkTicker;

  rive.File? _riveFile;
  rive.RiveWidgetController? _controller;

  /// 拖动进度 0.0~1.0，仅用于驱动视觉反馈与对外上报。
  double _dragProgress = 0;
  bool _held = false;

  Offset _walkOffset = Offset.zero;
  Offset _walkTarget = Offset.zero;
  Offset _fingerLocal = Offset.zero;
  Offset _panDelta = Offset.zero;

  @override
  void initState() {
    super.initState();
    _loadRive();
    _walkTicker = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 16),
    )..repeat();
    _walkTicker?.addListener(_stepWalk);
    if (widget.breatheInFlutter) {
      _breathe = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 3200),
      )..repeat(reverse: true);
    }
  }

  /// 跟手位移缓动：起步快、到位软，不带来回振荡。
  void _stepWalk() {
    final diff = _walkTarget - _walkOffset;
    if (diff.distance < 0.05) {
      if (_walkOffset != _walkTarget && mounted) {
        setState(() => _walkOffset = _walkTarget);
        widget.onWalkOffsetChanged?.call(_walkOffset);
      }
      return;
    }
    if (mounted) {
      final next = _walkOffset + diff * 0.16;
      setState(() => _walkOffset = next);
      widget.onWalkOffsetChanged?.call(next);
    }
  }

  Future<void> _loadRive() async {
    try {
      final file = await rive.File.asset(
        widget.assetPath,
        riveFactory: rive.Factory.rive,
      );
      if (file == null) {
        debugPrint('RiveCharacter: 资源不存在 ${widget.assetPath}');
        return;
      }
      final controller = rive.RiveWidgetController(
        file,
        artboardSelector:
            widget.artboard != null
                ? rive.ArtboardSelector.byName(widget.artboard!)
                : rive.ArtboardSelector.byDefault(),
        stateMachineSelector:
            widget.stateMachine != null
                ? rive.StateMachineSelector.byName(widget.stateMachine!)
                : rive.StateMachineSelector.byDefault(),
      );
      if (!mounted) {
        controller.dispose();
        file.dispose();
        return;
      }
      setState(() {
        _riveFile = file;
        _controller = controller;
      });
    } catch (e) {
      // 加载失败时保留占位，不阻塞页面其余部分。
      debugPrint('RiveCharacter: 加载 ${widget.assetPath} 失败: $e');
    }
  }

  @override
  void dispose() {
    _walkTicker?.dispose();
    _controller?.dispose();
    _riveFile?.dispose();
    _breathe?.dispose();
    super.dispose();
  }

  void _emit(CharacterInput input, [Object? value]) {
    widget.onInput?.call(input, value);

    // 状态机输入目前仍是 rive 0.14.x 支持的接口（官方后续推荐 ViewModel）。
    final sm = _controller?.stateMachine;
    switch (input) {
      case CharacterInput.pet:
        // ignore: deprecated_member_use
        sm?.trigger('pet')?.fire();
      case CharacterInput.drag:
        if (value is num) {
          // ignore: deprecated_member_use
          sm?.number('drag')?.value = value.toDouble();
        }
      case CharacterInput.isHeld:
        if (value is bool) {
          // ignore: deprecated_member_use
          sm?.boolean('isHeld')?.value = value;
        }
    }
  }

  void _onTap() {
    HapticFeedback.lightImpact();
    _emit(CharacterInput.pet);
  }

  void _writeLook(double lookX, double lookY) {
    final sm = _controller?.stateMachine;
    // ignore: deprecated_member_use
    sm?.number('lookX')?.value = lookX;
    // ignore: deprecated_member_use
    sm?.number('lookY')?.value = lookY;
  }

  void _syncLookToFinger() {
    final half = widget.size / 2;
    if (half <= 0) return;
    final dx = ((_fingerLocal.dx - half) / half).clamp(-1.0, 1.0);
    final dy = ((_fingerLocal.dy - half) / half).clamp(-1.0, 1.0);
    _writeLook(50 + 50 * dx, 50 + 50 * dy);
  }

  void _onHoldStart(Offset local) {
    if (_held) {
      _fingerLocal = local;
      _syncLookToFinger();
      return;
    }
    _held = true;
    _fingerLocal = local;
    _panDelta = Offset.zero;
    _walkTarget = Offset.zero;
    _emit(CharacterInput.isHeld, true);
    _syncLookToFinger();
  }

  void _onHoldEnd() {
    if (!_held) return;
    _held = false;
    _walkTarget = Offset.zero;
    _emit(CharacterInput.isHeld, false);
    _writeLook(50, 50);
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final next = (_dragProgress * widget.maxDragOffset + details.delta.dx)
        .clamp(-widget.maxDragOffset, widget.maxDragOffset);
    final progress = (next / widget.maxDragOffset).clamp(-1.0, 1.0);
    setState(() => _dragProgress = progress.toDouble());
    _emit(CharacterInput.drag, progress.abs());

    _panDelta += details.delta;
    _fingerLocal += details.delta;
    final dx = (_panDelta.dx.abs() > 8
            ? (_panDelta.dx - 8 * _panDelta.dx.sign) * 0.85
            : 0.0)
        .clamp(-130.0, 130.0);
    final dy = (_panDelta.dy * 0.5).clamp(-48.0, 48.0);
    _walkTarget = Offset(dx, dy);
    _syncLookToFinger();
  }

  void _onDragEnd() {
    setState(() => _dragProgress = 0);
    _emit(CharacterInput.drag, 0.0);
  }

  @override
  Widget build(BuildContext context) {
    Widget interactive = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (d) => _onHoldStart(d.localPosition),
      onTapUp: (_) => _onHoldEnd(),
      onTapCancel: _onHoldEnd,
      onTap: _onTap,
      onPanStart: (d) => _onHoldStart(d.localPosition),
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
        child: Transform.translate(offset: _walkOffset, child: _buildVisual()),
      ),
    );
    final hitTest = widget.hitTest;
    if (hitTest != null) {
      interactive = _HitRegion(hitTest: hitTest, child: interactive);
    }
    // 以底部中心为锚点：角色"站在地上"，方便直接贴到场景地平线。
    return Align(
      alignment: Alignment.bottomCenter,
      widthFactor: 1,
      heightFactor: 1,
      child: interactive,
    );
  }

  /// 渲染层：Rive 就绪后显示角色；加载中/失败时退回占位。
  Widget _buildVisual() {
    final controller = _controller;
    if (controller != null) {
      // 手势统一走外层 GestureDetector：Rive 自带命中用 none 关掉之外，
      // 还要用 IgnorePointer 把整棵 Rive 子树移出命中测试——RiveWidget
      // 在 Web 上包着 HtmlElementView（PlatformViewRenderBox），它会往
      // 手势竞技场里塞一个自己的识别器并抢先赢下点击，导致外层 tap 永远
      // 收不到（实测点击无反应）。
      return IgnorePointer(
        child: rive.RiveWidget(
          controller: controller,
          fit: rive.Fit.contain,
          hitTestBehavior: rive.RiveHitTestBehavior.none,
        ),
      );
    }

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

/// 命中过滤层：把 [hitTest] 返回 false 的点从命中链里剔除（等价于该处透明）。
class _HitRegion extends SingleChildRenderObjectWidget {
  const _HitRegion({required this.hitTest, super.child});

  final bool Function(Offset localPosition, Size size) hitTest;

  @override
  _RenderHitRegion createRenderObject(BuildContext context) =>
      _RenderHitRegion(hitTest);

  @override
  void updateRenderObject(BuildContext context, _RenderHitRegion renderObject) {
    renderObject.predicate = hitTest;
  }
}

class _RenderHitRegion extends RenderProxyBox {
  _RenderHitRegion(this._predicate);

  bool Function(Offset localPosition, Size size) _predicate;

  // 不能叫 hitTest：会和 RenderBox.hitTest 方法名撞车。
  set predicate(bool Function(Offset localPosition, Size size) value) {
    _predicate = value;
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!_predicate(position, size)) return false;
    return super.hitTest(result, position: position);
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

    final paint =
        Paint()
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
