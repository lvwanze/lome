# 动效整改执行计划 — 第一批（组件层）

- **审计来源**：emilkowalski/skills · `improve-animations`（八类审计规则）＋ `apple-design`（响应/可中断/不做过冲）
- **基准提交**：`678cf6d`（计划内所有行号以此为准）
- **范围**：只改令牌层与共享组件层，不动页面业务逻辑与页面编排。页面级迁移（home / calendar / my_letters / slow_letter_open / welcome_guide 等）属于第二批，不在本目录。
- **价值**：第一批全部落在共享层，一处修复全站生效；页面侧会在第二批把这些组件"用回去"。

## 计划清单

| 计划 | 标题 | 级别 | 覆盖审计发现 | 依赖 | 状态 |
|---|---|---|---|---|---|
| 001 | 动效令牌修正（pressIn/pressOut、强 ease-out、删除 exit） | MEDIUM | #5 | — | TODO |
| 002 | 按压反馈统一为 PressableScale（按钮 / 卡片 / 返回键） | HIGH | #1（组件部分）、#6 | 001 | TODO |
| 003 | AppToast 收口 29 处裸 SnackBar | MEDIUM | #4 | — | TODO |
| 004 | 删除死组件与死代码 | LOW | #13 | 002 | TODO |

**推荐执行顺序**：001 → 002 → 003 → 004。002 与 003 都会改 `lib/pages/dev/app_gallery_page.dart`（002 新增按压演示区块），因此 003 放在 002 之后可避免冲突；003 与 001 无依赖，可单独拆出并行。

## 通用约定

- 动效数值全部来自 AUDIT.md 规则表（按压 100–160ms、强 ease-out `cubic-bezier(0.23, 1, 0.32, 1)`＝Flutter `Cubic(0.23, 1, 0.32, 1)`、按入快/回弹略慢的不对称），不在此处重复发明数值。
- Flutter 冷知识（已验证）：系统「移除动画」开启时 `AnimationController`（默认 `AnimationBehavior.normal`）会把时长压到 5%（`animation_controller.dart:668`），因此令牌层不需要额外分支；不要为此加 `MediaQuery.disableAnimations` 判断。
- 每个计划都必须独立可编译、可验证——按顺序单独执行任意一份都不会让仓库编译失败。
- 未经指示不要 commit / push。
- 若代码与计划中的行号/片段对不上（相对 678cf6d 有漂移），以片段文本为准重新定位；结构差异过大则停止并报告，不要即兴发挥。
- 组件预览验证入口：`flutter run -t lib/gallery_main.dart`（`lib/gallery_main.dart` 是组件库独立入口）。

## 不在第一批的事情

- 首页/日历/信件列表/拆信页的手写按压与裸曲线替换（第二批）。
- 信封拖拽跟手、拆信动画并行化、欢迎页时间线（第三批）。
- Hero、路由转场统一（机会项，另行立项）。
