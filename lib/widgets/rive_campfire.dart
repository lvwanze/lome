import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:rive/rive.dart' as rive;

/// 篝火（Rive）—— 常燃火苗摇曳、点按切换点燃/熄灭，并给角色的"被摸"做火苗呼应。
///
/// Rive 侧工程在 `rive/fire/scene.rml`（发布为 `assets/rive/fire.riv`，
/// 画板 `Artboard 1`、状态机 `State Machine 1`），状态机输入：
/// - `lit`   Boolean（默认 true）：true = 常燃 `Burn` 循环；
///           false = `Extinguish`（一次性：火苗压扁渐隐）→ `Out`（熄灭循环：
///           三团烟错峰上升淡出）；再置 true → `Ignite`（一次性回弹点燃）→ `Burn`。
/// - `cheer` Trigger：一次性 `Cheer`（火苗上窜再回弹）。与 lit 同在 Fire layer
///           （Burn → Cheer → Burn）；实测 Web 运行时跨 layer 的同对象 key
///           会被先声明的 layer 吃掉，故 cheer 不做独立 layer。
///           熄灭（火焰透明度 0）时触发看不出变化，[cheer] 已直接忽略。
///
/// 手势与 Rive 自带的命中测试都关掉（`HitTestBehavior.none` + `IgnorePointer`），
/// 点按唯一来源是本组件外层的 GestureDetector，与 `RiveCharacter` 同一套做法。
class RiveCampfire extends StatefulWidget {
  const RiveCampfire({
    super.key,
    required this.assetPath,
    this.artboard = 'Artboard 1',
    this.stateMachine = 'State Machine 1',
    required this.size,
    this.initiallyLit = true,
    this.onLitChanged,
    this.hitTest,
  });

  /// `.riv` 资源路径，例如 `assets/rive/fire.riv`。
  final String assetPath;

  /// 画板名称。
  final String artboard;

  /// 状态机名称。
  final String stateMachine;

  /// 显示边长（正方形）。
  final double size;

  /// 初始是否点燃（与 Rive 里 `lit` 输入默认值一致：true）。
  final bool initiallyLit;

  /// 点燃/熄灭切换后回调（方便页面做提示或联动）。
  final ValueChanged<bool>? onLitChanged;

  /// 可选的可点区域判定：入参是组件自身方框（[size]×[size]）内的局部坐标与方框
  /// 尺寸；返回 false 时该点命中穿透到下层（不触发点按）。
  /// 不传时整个方框都是热区（[HitTestBehavior.opaque]）。
  final bool Function(Offset localPosition, Size size)? hitTest;

  @override
  State<RiveCampfire> createState() => RiveCampfireState();
}

/// 公开 State：页面可通过 `GlobalKey<RiveCampfireState>` 调 [cheer] / [setLit]。
class RiveCampfireState extends State<RiveCampfire> {
  rive.File? _riveFile;
  rive.RiveWidgetController? _controller;

  late bool _lit = widget.initiallyLit;

  /// 当前是否点燃。
  bool get isLit => _lit;

  @override
  void initState() {
    super.initState();
    _loadRive();
  }

  Future<void> _loadRive() async {
    try {
      final file = await rive.File.asset(
        widget.assetPath,
        riveFactory: rive.Factory.rive,
      );
      if (file == null) {
        debugPrint('RiveCampfire: 资源不存在 ${widget.assetPath}');
        return;
      }
      final controller = rive.RiveWidgetController(
        file,
        artboardSelector: rive.ArtboardSelector.byName(widget.artboard),
        stateMachineSelector: rive.StateMachineSelector.byName(
          widget.stateMachine,
        ),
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
      // 加载期间如果已经被切换过状态，把当前 lit 写进去（默认 true 与 Rive 一致，写入无害）。
      _applyLit();
    } catch (e) {
      // 加载失败时保持空白，不阻塞页面其余部分。
      debugPrint('RiveCampfire: 加载 ${widget.assetPath} 失败: $e');
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _riveFile?.dispose();
    super.dispose();
  }

  void _applyLit() {
    // 状态机输入目前仍是 rive 0.14.x 支持的接口（官方后续推荐 ViewModel）。
    final sm = _controller?.stateMachine;
    // ignore: deprecated_member_use
    sm?.boolean('lit')?.value = _lit;
  }

  /// 切换点燃 / 熄灭（点按火堆时调用）。
  void toggle() => setLit(!_lit);

  /// 设定点燃状态：false = 熄灭（火苗渐隐 + 冒烟），true = 点燃（回弹复燃）。
  void setLit(bool lit) {
    if (_lit == lit) return;
    setState(() => _lit = lit);
    _applyLit();
    widget.onLitChanged?.call(lit);
  }

  /// 火苗呼应：一次性上窜回弹（角色被 pet 时由页面调用）。熄灭时忽略。
  void cheer() {
    if (!_lit) return;
    final sm = _controller?.stateMachine;
    // ignore: deprecated_member_use
    sm?.trigger('cheer')?.fire();
  }

  void _onTap() {
    HapticFeedback.lightImpact();
    toggle();
  }

  @override
  Widget build(BuildContext context) {
    Widget interactive = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _onTap,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: _buildVisual(),
      ),
    );
    final hitTest = widget.hitTest;
    if (hitTest != null) {
      interactive = _HitRegion(hitTest: hitTest, child: interactive);
    }
    return Semantics(
      button: true,
      label: '篝火',
      value: _lit ? '燃烧中' : '已熄灭',
      child: interactive,
    );
  }

  Widget _buildVisual() {
    final controller = _controller;
    if (controller != null) {
      // 与 RiveCharacter 相同：Web 上 RiveWidget 自带 PlatformView 会抢手势，
      // 用 IgnorePointer 整棵移出命中测试，点击统一交给外层 GestureDetector。
      return IgnorePointer(
        child: rive.RiveWidget(
          controller: controller,
          fit: rive.Fit.contain,
          hitTestBehavior: rive.RiveHitTestBehavior.none,
        ),
      );
    }
    return const SizedBox.expand();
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
