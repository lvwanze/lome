# 001 — 动效令牌修正：pressIn / pressOut / 强 ease-out

- **Status**: TODO
- **Commit**: 678cf6d
- **Severity**: MEDIUM
- **Category**: Easing & duration（2）、Cohesion & tokens（7）
- **Estimated scope**: 3 个文件、约 40 行

## Problem

`lib/styles/app_motion.dart` 是 2026-12 之前新建的令牌文件，但三个关键值有问题，且已被页面引用，错误会持续扩散：

当前文件全文（`lib/styles/app_motion.dart:1-31`）：

```dart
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
```

逐条问题：

1. `emphasized = Curves.easeOutBack` 的文档写着用于「按钮按压」——**按压不能过冲**（只有手势带着动量甩出时过冲才成立）。目前 `lib/widgets/app_button.dart:111` 正在这么用，全站每个按钮每次按下/松开都在抖（由 002 修复调用侧；本计划先把令牌语义掰正）。
2. `exit = Curves.easeInCubic`——UI 退场用 ease-in 起步慢，延迟用户正在看的那个瞬间，是审计规则里的「永远算问题」。全库当前**零引用**，直接删除，避免后来者误用。
3. `standard = Curves.easeOutCubic` 是内建弱曲线；规则要求强 ease-out `cubic-bezier(0.23, 1, 0.32, 1)`，起步更快、收尾更稳。
4. 只有单一 `press = 150ms`，无法表达「按入快（100–160ms）、回弹略慢」的不对称节奏；且 `press` 被 `lib/widgets/app_button.dart:110` 和 `lib/pages/envelope_preview_page.dart:217` 引用，需要同步改名。

## Target

`lib/styles/app_motion.dart` 目标全文（已用 `flutter analyze` 实测零错误：本 SDK 中 `package:flutter/animation.dart` 单独即可提供 `Cubic`，无需额外 import）：

```dart
import 'package:flutter/animation.dart';

/// 全 App 统一动效令牌，页面里不要再散写 Duration / Curves。
class AppMotion {
  AppMotion._();

  /// 按压反馈：按下。100–160ms 区间取 110ms，按下必须即时。
  static const Duration pressIn = Duration(milliseconds: 110);

  /// 按压反馈：松手回弹。略慢于按下，形成「按入快、回弹稳」的不对称。
  static const Duration pressOut = Duration(milliseconds: 180);

  /// 勾选、进度点等高频微小状态
  static const Duration fast = Duration(milliseconds: 120);

  /// 常规状态切换（淡入淡出、颜色、透明度）
  static const Duration base = Duration(milliseconds: 200);

  /// 页面内元素进出场
  static const Duration medium = Duration(milliseconds: 300);

  /// 整页转场、拆信等强调动画
  static const Duration slow = Duration(milliseconds: 500);

  /// 默认缓动：强 ease-out，入场 / 退场 / 按压 / 状态切换都用它。
  /// cubic-bezier(0.23, 1, 0.32, 1) — 起步快、收尾稳，肉眼可感的「响应快」。
  static const Curve standard = Cubic(0.23, 1, 0.32, 1);

  /// 强调回弹。仅限低频庆祝时刻（如绑定成功徽章弹入），
  /// 禁止用于按压、hover、高频交互——过冲在天天见的地方会显得廉价。
  static const Curve emphasized = Curves.easeOutBack;
}
```

**`standard` 换曲线的连带影响（有意为之，全部是变快一点、方向不变）**：
`lib/pages/bind_success_page.dart:81,181`、`lib/pages/envelope_preview_page.dart:218`、`lib/pages/message_board_page.dart:607`、`lib/pages/my_letters_page.dart:249`、`lib/pages/settings_page.dart`（仅用 `base` 时长）、`lib/pages/welcome_guide_page.dart:245,279,302`。执行后无需逐一验证曲线效果，只需确认这些页面动效仍在、可读。

## Repo conventions to follow

- 令牌集中在本文件；页面禁止裸写 `Duration(...)` / `Curves.*`（本批只约束新增代码，存量替换在第二批）。
- 注释用中文、`///` 文档注释解释用途——本文件已是此风格。
- 正确用法的既有样板：`lib/pages/envelope_preview_page.dart:216-219`（`AnimatedScale` + `AppMotion.press` + `AppMotion.standard`，缩放值 0.97 克制）。

## Steps

1. **重写 `lib/styles/app_motion.dart`** 为上面 Target 全文（整文件替换；该文件只有令牌，无逻辑）。
2. **`lib/pages/envelope_preview_page.dart:217`**：
   - 现状：`duration: AppMotion.press,`
   - 改为：`duration: AppMotion.pressIn,`
3. **`lib/widgets/app_button.dart:110`**（本计划只做重命名，保持行为不变，曲线仍为 `emphasized`，由 002 统一重写）：
   - 现状：`duration: AppMotion.press,`
   - 改为：`duration: AppMotion.pressIn,`
4. 全库确认旧令牌无残留：
   - `grep -rnE "AppMotion\.(press|exit)\b" lib` → 期望 **0 结果**（`pressIn/pressOut` 含 "press" 前缀，此正则用 `\b` 区分，不会误匹配）。
   - 确认 `AppMotion.emphasized` 仅剩 `lib/widgets/app_button.dart:111` 与 `lib/pages/bind_success_page.dart:178` 两处引用。

## Boundaries

- 不要改 `standard` 的名字；不要新增弹簧/`SpringDescription` 令牌（第三批做手势时在使用点内联）。
- 不要顺手把页面里的裸 `Curves.elasticOut` / `Curves.easeOutBack` 换掉（home/calendar，属第二批）。
- 不要把 `bind_success_page.dart:178` 的 `emphasized` 换走——庆祝徽章弹入是过冲的合法场景。
- 不改任何布局、业务逻辑、文案。
- 若执行时 `lib/widgets/app_button.dart` 已被 002 的计划改过（没有 `AppMotion.press` 残留），跳过 Step 3。
- 不要自行 commit / push。

## Verification

- **Mechanical**：
  - `flutter analyze` → 0 issues。
  - `flutter test` → 现有 5 个测试文件全部通过（`auth_service_test` / `message_detail_page_test` / `my_letters_page_test` / `slow_letter_navigation_test` / `usage_guide_sheet_test`）。
  - Step 4 的两条 grep 符合预期。
- **Feel check**（`flutter run -t lib/gallery_main.dart`）：
  - 切换 AppToast/弹窗等仍正常；进场动效肉眼无「变慢/变卡」感（强 ease-out 应显得更跟手）。
  - 本计划不改按压曲线本身，按钮手感变化留到 002 后验收。
- **Done when**：analyze/test 全绿，旧令牌 `press`、`exit` 在 `lib` 内零引用，`standard` 为 `Cubic(0.23, 1, 0.32, 1)`。
