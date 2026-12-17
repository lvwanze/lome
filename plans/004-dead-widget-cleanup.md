# 004 — 删除死组件与死代码

- **Status**: TODO
- **Commit**: 678cf6d
- **Severity**: LOW
- **Category**: Cohesion & tokens（7）
- **Estimated scope**: 删除 4 个文件 + 1 个文件内清理，约 -170 行
- **前置**：002（新的 `PressableScale` 落地后，这批旧组件才完全没有存在理由）

## Problem

组件库存在「第二套按钮语言」的残骸。以下 4 个组件在 `lib` 与 `test` 内**零引用**（已用 `grep -rn` 全仓核实，仅命中自身文件）：

- `lib/widgets/pressable_button.dart` — 下沉 5px 的 `AnimatedContainer` 按压按钮（79 行）
- `lib/widgets/elastic_button.dart` — hover 时按压反馈会被覆盖、hover 缩放瞬跳的 `AnimationController` 按钮（79 行）
- `lib/widgets/rounded_action_button.dart` — 无按压反馈的胶囊按钮（58 行）
- `lib/widgets/feature_nav_item.dart` — 无按压反馈的导航项（47 行）

它们与现行 `AppButton` / 新 `PressableScale` 的语言互相矛盾，留着只会让后来者复制错的那一套。

另有死代码一处：`lib/pages/home_page.dart:16-62` 的「退出登录弹窗」，自身带 `// ignore: unused_element`，使用 `AlertDialog + TextButton + ElevatedButton` 旧样式（`home_page.dart:16-62`）：

```dart
  // 退出登录弹窗
  // ignore: unused_element
  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            backgroundColor: const Color(0xFFFDF7F0),
            // ... 旧样式弹窗，约 45 行 ...
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text("取消", style: TextStyle(color: Colors.grey[500])),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.pink.shade200,
                  // ...
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pushReplacementNamed(context, '/login');
                },
                child: const Text("退出登录", style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
    );
  }
```

该方法也是 `lib/pages/home_page.dart:6` 的 `import 'package:google_fonts/google_fonts.dart';` 的**唯一**使用点（`home_page.dart:29` 的 `GoogleFonts.caveat(...)`）；删方法后必须同步删该 import，否则 analyze 报 unused_import。

## Target

- 4 个文件从仓库移除。
- `lib/pages/home_page.dart` 变为：

```dart
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}
```

- `home_page.dart` 顶部不再有 `package:google_fonts/google_fonts.dart`（保留 `dart:ui`——`ImageFilter` 仍在用；保留 `flutter/services.dart`——`HapticFeedback` 仍在用）。

## Repo conventions to follow

- 组件统一用语：可点反馈 = `PressableScale`（002 新增）；按钮 = `AppButton`；弹窗 = `AppDialog`；提示 = `AppToast`。
- 文件删除走 `git rm`（仓库内已跟踪文件，保留历史可追溯）；如环境拦截 `git rm`，用普通删除并确认 `git status` 显示为已删除。

## Steps

1. 删除 4 个死组件（保留在 git 历史中）：

```bash
git rm lib/widgets/pressable_button.dart \
       lib/widgets/elastic_button.dart \
       lib/widgets/rounded_action_button.dart \
       lib/widgets/feature_nav_item.dart
```

2. `lib/pages/home_page.dart`：
   - 删除第 6 行 `import 'package:google_fonts/google_fonts.dart';`。
   - 删除 `_showLogoutDialog` 整个方法及其注释：从 `  // 退出登录弹窗` 行起，到该方法的收尾 `  }`（原 16-62 行）为止，连同其后多余空行。删除后 `HomePage` 类体只剩构造函数与 `createState()`（见 Target）。
3. 全仓确认零残留：

```bash
grep -rnE "PressableButton|ElasticButton|RoundedActionButton|FeatureNavItem" lib test
grep -rn "GoogleFonts" lib/pages/home_page.dart
```

两条均期望 0 结果。

## Boundaries

- 只删上述 4 个文件与 `_showLogoutDialog`；**不要**顺手删除或改动 `app_button.dart`、`app_card.dart`、`app_page_header.dart`、`app_toast.dart`、`app_network_image.dart`、`envelope_template.dart`、`info_card.dart` 等仍在使用的组件。
- 不改 `home_page.dart` 的其他任何逻辑（`_onTapWithHaptic`、导航、动效均保持现状，页面迁移属第二批）。
- 不动测试文件；若 `flutter test` 意外失败，先停下核对是否误删，而不是改测试。
- 不要自行 commit / push（`git rm` 只暂存删除动作，是否提交由用户决定）。

## Verification

- **Mechanical**：
  - `flutter analyze` → 0 issues（会兜住任何遗漏的引用/import）。
  - `flutter test` → 5 个测试文件全绿。
  - 上述两条 grep 0 结果。
  - `flutter build web --no-tree-shake-icons` 或 `flutter run -t lib/gallery_main.dart` 能正常编译启动（任选其一即可，目的是证明 lib 整体可编译）。
- **Feel check**：无动效变化需要手感验证；只需确认 gallery 页面正常渲染、导航无异常。
- **Done when**：4 个文件消失、`home_page.dart` 无 `GoogleFonts` 与 `_showLogoutDialog`、analyze/test 全绿。
