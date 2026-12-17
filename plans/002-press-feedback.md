# 002 — 按压反馈统一为 PressableScale（按钮 / 卡片 / 返回键）

- **Status**: TODO
- **Commit**: 678cf6d
- **Severity**: HIGH
- **Category**: Easing & duration（2）、Physicality & origin（3）、Cohesion & tokens（7）
- **Estimated scope**: 5 个既有文件 + 1 个新组件，约 150 行
- **前置**：001（需要 `AppMotion.pressIn / pressOut / standard`）

## Problem

全站按压反馈有三套语言，其中两套带「橡皮筋」过冲：

**1. 唯一按钮组件在每次按压时过冲**——`lib/widgets/app_button.dart:35-36, 98-123`（现状节选）：

```dart
class _AppButtonState extends State<AppButton> {
  bool _pressed = false;
  // ...
  Widget build(BuildContext context) {
    final enabled = _enabled;
    final button = MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? widget.onPressed : null,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        child: AnimatedScale(
          scale: _pressed ? 0.95 : 1.0,
          duration: AppMotion.press,
          curve: AppMotion.emphasized,   // Curves.easeOutBack — 每次按下/松开都过冲
          child: AnimatedOpacity(
            opacity: enabled ? 1 : 0.5,
            duration: AppMotion.base,
            child: _buildContent(),
          ),
        ),
      ),
    );
    // ...
```

`easeOutBack` 让缩放在 0.95↔1.0 两端各弹一下：低频庆祝成立，全站最高频的交互不成立（审计规则：过冲只留给带动量的事件）。

**2. 可点卡片零反馈**——`lib/widgets/app_card.dart:34-42`：

```dart
    if (onTap == null) return card;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: card,
    );
```

**3. 页头返回键是 Material 水波纹**——`lib/widgets/app_page_header.dart:60-84`：

```dart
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
```

自定义视觉语言里混入 InkWell 水波纹，和缩放反馈互斥且突兀。

## Target

### 1. 新建 `lib/widgets/pressable_scale.dart`（全文，代码已实测 `flutter analyze` 零错误）

```dart
import 'package:flutter/material.dart';
import 'package:lome/styles/app_motion.dart';

/// 全 App 唯一的按压缩放反馈。
///
/// 按下即时缩小（[AppMotion.pressIn]），松手略慢回弹（[AppMotion.pressOut]），
/// 统一强 ease-out、无过冲；[animateTo] 从当前值继续，连点/中途取消都不跳变。
/// 系统「移除动画」开启时由 AnimationController 自动近即时完成。
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.96,
    this.behavior = HitTestBehavior.opaque,
  });

  final Widget child;

  /// 为 null 时视为禁用：不响应、无反馈。
  final VoidCallback? onTap;

  /// 按下时的目标缩放，克制区间 0.92–0.98。
  final double pressedScale;

  final HitTestBehavior behavior;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.pressIn,
  );

  late final Animation<double> _scale = Tween<double>(
    begin: 1.0,
    end: widget.pressedScale,
  ).animate(CurvedAnimation(parent: _controller, curve: AppMotion.standard));

  bool get _enabled => widget.onTap != null;

  void _press() {
    if (!_enabled) return;
    _controller.animateTo(
      1.0,
      duration: AppMotion.pressIn,
      curve: AppMotion.standard,
    );
  }

  void _release() {
    if (!_enabled) return;
    _controller.animateTo(
      0.0,
      duration: AppMotion.pressOut,
      curve: AppMotion.standard,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: widget.behavior,
      onTap: widget.onTap,
      onTapDown: _enabled ? (_) => _press() : null,
      onTapUp: _enabled ? (_) => _release() : null,
      onTapCancel: _enabled ? _release : null,
      child: ScaleTransition(scale: _scale, child: widget.child),
    );
  }
}
```

关键点：`ScaleTransition` 只动 transform（合成器层，不触发布局）；`animateTo` 从当前动画值继续，天然可中断；时长不对称（按入 110ms / 回弹 180ms）。

### 2. `lib/widgets/app_button.dart`

- 增加 import：`import 'package:lome/widgets/pressable_scale.dart';`
- 删除 `_AppButtonState` 内 `bool _pressed = false;`（35-36 行区域）。
- `build()` 整体替换为：

```dart
  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    final button = MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: PressableScale(
        onTap: enabled ? widget.onPressed : null,
        pressedScale: 0.96,
        child: AnimatedOpacity(
          opacity: enabled ? 1 : 0.5,
          duration: AppMotion.base,
          curve: AppMotion.standard,
          child: _buildContent(),
        ),
      ),
    );
    return widget.expand
        ? SizedBox(width: double.infinity, child: button)
        : button;
  }
```

（其余 getter、`_buildContent()`、构造函数与尺寸枚举全部不动；类保持 `StatefulWidget` 结构，只去掉已无用的 `_pressed`。）

### 3. `lib/widgets/app_card.dart`

- 增加 import：`import 'package:lome/widgets/pressable_scale.dart';`
- 34-42 行替换为：

```dart
    if (onTap == null) return card;
    return PressableScale(onTap: onTap, pressedScale: 0.98, child: card);
```

### 4. `lib/widgets/app_page_header.dart` 的 `_BackCircle`

- 增加 import：`import 'package:lome/widgets/pressable_scale.dart';`
- 整个类替换为：

```dart
class _BackCircle extends StatelessWidget {
  const _BackCircle({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '返回',
      child: PressableScale(
        onTap: onTap,
        pressedScale: 0.92,
        child: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.surfaceSheet,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 3)],
          ),
          child: const Icon(
            Icons.arrow_back_ios_new,
            size: 20,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
```

（原 `IconButton` 的隐式最小触控区是 48×48，这里显式固定，视觉不变、热区不变、水波纹消失。）

### 5. `lib/pages/dev/app_gallery_page.dart` 增加验收区块

- 增加 import：`import 'package:lome/widgets/pressable_scale.dart';`
- 在「按钮 · 尺寸与状态」区块的结束 `]),` 与 `_section('轻提示 AppToast', [`（约 88-89 行）之间插入：

```dart
          _section('按压反馈 PressableScale（全站唯一按压语言）', [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final scale in [0.96, 0.98, 0.92])
                  PressableScale(
                    pressedScale: scale,
                    onTap: () => AppToast.info(context, '按压回弹 $scale'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text('按我 · $scale', style: AppTextStyles.body),
                    ),
                  ),
              ],
            ),
          ]),
```

## Repo conventions to follow

- 共享组件放在 `lib/widgets/`，一文件一个主类，中文 `///` 注释（参照 `app_button.dart` / `app_card.dart` 现有写法）。
- 动效数值只从 `AppMotion` 取，不写裸 `Duration` / `Curves`。
- 反馈缩放的克制样板（现有，即将在第二批迁移）：`lib/pages/envelope_preview_page.dart:216-219`，0.97 + 150ms。
- 可点组件统一用 `HitTestBehavior.opaque`（现状即如此）。

## Steps

1. 新建 `lib/widgets/pressable_scale.dart`（Target 1 全文）。
2. 按 Target 2 重写 `lib/widgets/app_button.dart` 的按压机制。
3. 按 Target 3 替换 `lib/widgets/app_card.dart` 的点击包装。
4. 按 Target 4 替换 `lib/widgets/app_page_header.dart` 的 `_BackCircle`。
5. 按 Target 5 在 gallery 插入验收区块。

## Boundaries

- **不要**迁移仍手写按压的页面：`lib/pages/home_page.dart`（5 处 `AnimatedScale`+`elasticOut`）、`lib/pages/calendar_home_page.dart:1150-1157`（`easeOutBack`）、`lib/pages/my_letters_page.dart:304-317`、`lib/pages/envelope_preview_page.dart:211-219`——全部属于第二批。
- 不改 `AppButton` 的公开 API（构造参数、`AppButtonVariant`/`AppButtonSize`、loading、expand 行为）。
- 保留 `MouseRegion` 光标逻辑；不要在 `PressableScale` 里加触觉反馈（页面的 `_onTapWithHaptic` 模式保持原样）。
- 不改 `AnimatedOpacity` 的禁用态语义（0.5 透明度）。
- 不删 `app_button.dart` 里任何尺寸/配色 getter。
- 不要自行 commit / push。

## Verification

- **Mechanical**：
  - `flutter analyze` → 0 issues；`flutter test` → 5 个测试文件全绿（重点：`usage_guide_sheet_test` 与 `my_letters_page_test` 会 pump 含 `AppButton` 的页面）。
  - `grep -rn "AnimatedScale" lib/widgets` → 应为 0（按钮的 AnimatedScale 已移除）。
- **Feel check**（`flutter run -t lib/gallery_main.dart`，全程 0.25x 慢放录屏复核一次）：
  - 逐个按 gallery 全部按钮：按下 110ms 内缩到 0.96，松手 180ms 回 1.0，**两端都无过冲、无二次抖动**。
  - 按住不放：停在缩小态；手指滑出按钮再松开：回到 1.0，无卡顿（`onTapCancel`）。
  - 快速连点 10 次：无跳变、无闪烁（`animateTo` 从当前值继续）。
  - 禁用态按钮（gallery 的 `const AppButton(label: '禁用')`）：透明度 0.5、按压无任何缩放。
  - 页头返回键（gallery「页头 AppPageHeader」区块）：按下 0.92，无水波纹；触控热区仍为一整颗圆角按钮。
  - 可点卡片（gallery「卡片 AppCard」区块底部的可点击卡片）：按压 0.98，非常克制。
  - 系统开「移除动画」（Android 无障碍）后按钮反馈接近即时，但不出现闪跳。
- **Done when**：analyze/test 全绿；gallery 内按钮、返回键、可点卡片按压行为如上；`lib/widgets` 中不再存在用于按压的 `AnimatedScale`。
