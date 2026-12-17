# 003 — AppToast 收口 29 处裸 SnackBar

- **Status**: TODO
- **Commit**: 678cf6d
- **Severity**: MEDIUM
- **Category**: Cohesion & tokens（7）
- **Estimated scope**: 6 个文件、29 处替换 + 1 个小 API 扩展
- **前置**：无（可与 002 并行，但两者都改 `app_gallery_page.dart` 时先做 002；本计划不新增 gallery 区块，不与 002 冲突）

## Problem

`lib/widgets/app_toast.dart:7` 的注释写明「新代码禁止直接写 ScaffoldMessenger.showSnackBar」，模块页（message/profile/settings/welcome 等 10 个文件）也确实在用 `AppToast`——但 5 个页面共 29 处仍在裸写 Material SnackBar，呈现深色横条，与 AppToast 的浮动圆角卡片是两套视觉语言。

两类现状（`lib/pages/add_plan_page.dart:63-69`、`lib/pages/login_page.dart:55-58`）：

```dart
    if (_totalImages >= _maxImages) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('最多只能添加4张图片'),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 2),
        ),
      );
```

```dart
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('💌 验证码已发送，快去查看')));
```

另有一个 API 缺口：`AppToast.info/success/error/warning` 四个便捷方法目前**不接受 duration**（只有 `show()` 接受），而部分调用点需要 1s/3s 的展示时长，所以需要先给四个方法加可选 `duration` 参数。

## Target

### 1. `lib/widgets/app_toast.dart` 便捷方法加 duration（69-79 行区域，现状为四行表达式体）

现状：

```dart
  static void info(BuildContext context, String message) =>
      show(context, message);

  static void success(BuildContext context, String message) =>
      show(context, message, type: AppToastType.success);

  static void error(BuildContext context, String message) =>
      show(context, message, type: AppToastType.error);

  static void warning(BuildContext context, String message) =>
      show(context, message, type: AppToastType.warning);
```

替换为：

```dart
  static void info(
    BuildContext context,
    String message, {
    Duration duration = _defaultDuration,
  }) => show(context, message, duration: duration);

  static void success(
    BuildContext context,
    String message, {
    Duration duration = _defaultDuration,
  }) => show(context, message, type: AppToastType.success, duration: duration);

  static void error(
    BuildContext context,
    String message, {
    Duration duration = _defaultDuration,
  }) => show(context, message, type: AppToastType.error, duration: duration);

  static void warning(
    BuildContext context,
    String message, {
    Duration duration = _defaultDuration,
  }) => show(context, message, type: AppToastType.warning, duration: duration);
```

（`_defaultDuration = 2s` 保持不变；SnackBar 的视觉样式一点不动。）

### 2. 五个页面各加 import

在各自现有的 `package:lome/...` import 组内加一行：

```dart
import 'package:lome/widgets/app_toast.dart';
```

涉及：`lib/pages/add_plan_page.dart`、`lib/pages/add_record_page.dart`、`lib/pages/calendar_home_page.dart`、`lib/pages/home_page.dart`、`lib/pages/login_page.dart`。

### 3. 逐点替换（29 处）

原则：**消息文案、插值、时长不变；`if (mounted)` 等守卫不动；只换机制。** 未标 duration 的用默认 2s。行号为 678cf6d 基准，若漂移按消息文本匹配。

#### `lib/pages/add_plan_page.dart`（8 处）

| 行 | 目标调用 |
|---|---|
| 64 | `AppToast.warning(context, '最多只能添加4张图片');` |
| 157 | `AppToast.warning(context, '请至少填写一项内容');` |
| 199 | `AppToast.success(context, isEdit ? '规划已更新' : '规划已保存');` |
| 210 | `AppToast.error(context, response['message'] ?? '保存失败，请重试');` |
| 222 | `AppToast.error(context, '网络异常，请稍后再试');` |
| 256 | `AppToast.success(context, '已取消规划');` |
| 267 | `AppToast.error(context, response['message'] ?? '取消失败');` |
| 279 | `AppToast.error(context, '取消失败，请重试');` |

#### `lib/pages/add_record_page.dart`（8 处，与上表同构，仅文案是「记录」）

| 行 | 目标调用 |
|---|---|
| 65 | `AppToast.warning(context, '最多只能添加4张图片');` |
| 158 | `AppToast.warning(context, '请至少填写一项内容');` |
| 200 | `AppToast.success(context, isEdit ? '记录已更新' : '记录已保存');` |
| 211 | `AppToast.error(context, response['message'] ?? '保存失败，请重试');` |
| 223 | `AppToast.error(context, '网络异常，请稍后再试');` |
| 257 | `AppToast.success(context, '已取消记录');` |
| 268 | `AppToast.error(context, response['message'] ?? '取消失败');` |
| 280 | `AppToast.error(context, '取消失败，请重试');` |

#### `lib/pages/calendar_home_page.dart`（5 处）

| 行 | 目标调用 |
|---|---|
| 489 | `AppToast.error(context, response['message'] ?? '删除失败，请查看控制台日志', duration: const Duration(seconds: 3));` |
| 500 | `AppToast.error(context, '操作异常: $e', duration: const Duration(seconds: 3));` |
| 511 | `AppToast.success(context, '已取消重要日');` |
| 654 | `AppToast.warning(context, '请输入重要日名称', duration: const Duration(seconds: 1));` |
| 700 | `AppToast.success(context, '重要日添加成功');` |

#### `lib/pages/home_page.dart`（4 处）

| 行 | 目标调用 |
|---|---|
| 389-394 | `AppToast.info(context, '🔄 切换虚拟形象', duration: const Duration(seconds: 1));` |
| 452-454 | `AppToast.info(context, '💬 聊天功能开发中');` |
| 556-558 | `AppToast.info(context, '共读开发中');` |
| 668-673 | `AppToast.info(context, '💕 发送了 ${widget.label}！', duration: const Duration(seconds: 1));` |

完整示例（389-394 现状 → 目标，替换后 `_onTapWithHaptic` 的闭包结构不变）：

```dart
      onTap: () {
        _onTapWithHaptic(() {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('🔄 切换虚拟形象'),
              duration: Duration(seconds: 1),
            ),
          );
        });
      },
```

```dart
      onTap: () {
        _onTapWithHaptic(() {
          AppToast.info(
            context,
            '🔄 切换虚拟形象',
            duration: const Duration(seconds: 1),
          );
        });
      },
```

#### `lib/pages/login_page.dart`（4 处）

| 行 | 目标调用 |
|---|---|
| 58 | `AppToast.info(context, '💌 验证码已发送，快去查看');` |
| 64 | `AppToast.error(context, '发送失败：$e');` |
| 83 | `AppToast.success(context, '✨ 欢迎回来，${user.nickname} ✨');` |
| 93 | `AppToast.error(context, '登录失败：$e');` |

**有意的行为变化（唯一一处）**：login 4 处原先走 Material 默认 4s，现统一为 AppToast 默认 2s，与全 App 一致。其余站点的展示时长全部保持原值。

## Repo conventions to follow

- 轻提示一律 `AppToast.xxx(context, message)`；`AppToast` 内部 `hideCurrentSnackBar + showSnackBar`，连续弹会替换旧条，这是既有行为，保持。
- 类型选择：校验/提醒→`warning`；成功/已取消→`success`；失败/网络异常→`error`；中性状态播报→`info`。
- 现成样板：`lib/pages/settings_page.dart`、`lib/pages/profile_page.dart` 的 AppToast 用法。

## Steps

1. 按 Target 1 改 `lib/widgets/app_toast.dart` 四个便捷方法。
2. 按文件逐点替换（建议从文件底部往上改，避免行号漂移；每文件改完即保存并自查同文件无遗漏 `showSnackBar`）：
   1. `lib/pages/add_plan_page.dart`（8 处）
   2. `lib/pages/add_record_page.dart`（8 处）
   3. `lib/pages/calendar_home_page.dart`（5 处）
   4. `lib/pages/home_page.dart`（4 处）
   5. `lib/pages/login_page.dart`（4 处）
3. 全局确认：`grep -rn "showSnackBar" lib` → 期望只剩 `lib/widgets/app_toast.dart` 内 1 处实现。

## Boundaries

- 不改任何消息文案（含 emoji 与插值）；不改 `if (!mounted)` / `if (mounted)` 守卫；不调整这些函数里的业务流程。
- 不动 `AppToast.show` 的视觉（颜色、圆角、边距、图标）与 `_defaultDuration`。
- 不给 AppToast 加 action/undo 等新能力（当前没有调用点需要）。
- 不把 `AppDialog` 的 `showDialog` 换掉；不动 `app_toast.dart` 之外的 SnackBar 结构。
- 替换后如出现未使用的 import（例如 `Colors.orange` 移除后某个 import 无引用），只按 `flutter analyze` 提示清理 import，不做任何其他重构。
- 不要自行 commit / push。

## Verification

- **Mechanical**：
  - `flutter analyze` → 0 issues；`flutter test` → 5 个测试文件全绿。
  - `grep -rn "showSnackBar" lib` → 仅 `lib/widgets/app_toast.dart`。
- **Feel check**（`flutter run -t lib/gallery_main.dart` 验收组件，真机/模拟器验收页面）：
  - gallery「轻提示 AppToast」四态正常（本计划不改它）。
  - 进 `add_plan` 页不填内容直接点保存：出现**浮动圆角卡片**（warning 图标，非深色横条）。
  - 连续快速触发两次校验提示：后一条平滑替换前一条，无横条残影、无排队跳闪。
  - login 页触发一次「发送验证码」（后端可用则实测，否则代码走查）：提示为浮动卡片。
  - 所有提示出现/消失时长与表格一致（1s/2s/3s）。
- **Done when**：29 处全部替换、grep 只剩 AppToast 内部实现、analyze/test 全绿、上述页面实测提示样式统一。
