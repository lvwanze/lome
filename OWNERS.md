# LOME 协作与文件归属（OWNERS）

> 上手流程、prompt 模板、PR 标准和文件树说明见 [ONBOARDING.md](ONBOARDING.md)。
> 本文件是 5 人并行开发期间的唯一归属依据：改文件前先查这里；不在名单里的文件默认不动。


## 1. 节点总任务拆解 / 角色与负责模块

### 目前的情况是共读还没有实现，主要应该我负责推进，现阶段主要是把已有的交互细节做好。需要你们参与的（详情条如下）：

**统一原则：视觉与交互的唯一基准是组件库，不是任何一个页面。**组件库 = `lib/widgets/app_*.dart`（AppButton / AppToast / AppDialog / AppStateView）+ `lib/styles/*` 令牌 + `/gallery` 预览页。

- 页面要做到「顶层统一」：把旧按钮、裸 SnackBar、自制弹窗替换成组件库基础件；页面之间不互相抄样式，也不写「照某个页面改」。
- 缺组件时：先在 `/gallery` 加样例，由 WP1（李卓）定稿，再进业务页面。
- 组件库本体只有李卓改（队长 review）；其他人只引用、不修改。

1. 慢信模块所有页面、留言板、个人信息、设置、留言详情：顶层效果统一——全部替换为组件库基础件与令牌，观感以 `/gallery` 定稿为准。
2. 设置页面的几个按钮真实可操作，内容按照常规的去做。
3. 首页聊天入口开发出聊天功能。
4. 给每个模块加上使用说明入口。
5. 绑定成功后页面双方均显示「绑定成功」，而不是「绑定为情侣」（app 定位已调整）；去掉现有的彩条符号，做一个动画优化，让显示页面更美观。
6. 慢信多个信（超出 10 封后的边界情况测试，再判断怎么优化）。
7. 留言板：编辑页面样式优化；情绪标签选择去重；留言板详情图片大图查看；已读状态异常（自动显示已读）；留言条显示两个（用户xx，需要去重）；基于留言一周状态生成功能（基于文字 + 情绪标签）。
8. 重要日：选择去重（根本不需要重要日日历弹窗）；点击重要日后进入的弹窗去重（现在有「去记录」「去规划」，是不需要的）；已有记录/规划进入无法查看图片；对于不同天有不同的属性（用户添加过记录/规划/标过重要日）怎么优化。
9. 解除绑定功能异常：已有解除绑定提示弹窗，操作没有设思考门槛。
10. 个人信息绑定日期显示异常。
11. 个人信息退出登录弹窗、留言板删除留言弹窗统一用 AppDialog（destructive）；慢信提示条、记录/规划提示条统一用 AppToast；色彩选择不要高饱和。
12. 个人信息页面头像选择功能。

### 拆分合并后如下（不理解可以看详情条对应内容）：

| WP | 内容 | 类型 | 涉及文件 |
| --- | --- | --- | --- |
| WP1 组件与弹窗体系 | 组件库维护与 `/gallery` 定稿；11（弹窗/提示条统一）；全页面顶层统一到组件库；低饱和配色 | 基建 | `lib/widgets/app_*.dart`、`lib/gallery_main.dart`、`lib/pages/dev/app_gallery_page.dart`、`lib/styles/*`（共享文件走 review） |
| WP2 留言板修复包 | 7 全部（编辑页样式、标签去重、大图、已读、重复条、周报） | 缺陷 + 小功能 | message_board / detail / editor、message_service |
| WP3 绑定链路 | 5（双端成功页/文案/去彩条/动画）、9（解绑门槛）、10（绑定日期） | 缺陷 + 跨端 | bind_success、welcome_guide、Profile、auth_service + 后端 |
| WP4 日历/重要日 | 8（去重、去掉「去记录/去规划」、图片查看、日详情模型） | 设计重构 | calendar_home_page（1360 行） |
| WP5 个人信息与设置 | 2、12（头像）、11 的退出登录弹窗 | 功能补全 | Profile_Page、settings_page、uploadImage + 后端 |
| WP6 慢信收口 | 1（所有页面替换为组件库基础件）、6（>10 封边界） | 一致性 + 边界 | slow_letter_*、my_letters、envelope_preview |
| WP7 新功能 | 3（聊天）、4（使用说明）、共读 | 新模块 | 新建 |

> 优先级与排期见 [ONBOARDING.md](ONBOARDING.md) 第 3.1 节（P0 → P1 → P2）。

### 每个人具体哪块工作：

| 成员 | 负责内容 | 负责文件 |
| --- | --- | --- |
| 队长（吕宛泽） | 共读（新建）+ WP4 日历/重要日 | `lib/pages/calendar_home_page.dart`、`add_plan_page.dart`、`add_record_page.dart`、`weekly_report_page.dart`、`lib/main.dart`、`lib/utils/app_constants.dart`、`lib/services/api_service.dart`、`cloudbase/` 全部 |
| 李卓 | WP1 组件库维护 + 顶层统一落地；WP7 聊天 | `lib/gallery_main.dart`、`lib/widgets/app_*.dart`、`lib/pages/dev/app_gallery_page.dart`、新建 `lib/pages/chat_page.dart`、`lib/services/chat_*.dart` |
| 范嘉博 | WP2 留言板修复与优化 | `message_board_page.dart`、`message_detail_page.dart`、`message_editor_page.dart`、`lib/services/message_service.dart` |
| 岳英昊 | WP6 慢信全模块 + 使用说明组件 | `slow_letter_*.dart`、`letter_*.dart`、`envelope_*.dart`、`my_letters_page.dart`、`slow_message_home_page.dart`、`lib/services/slow_letter_api.dart`、`lib/services/letter_store.dart`、新建 `lib/widgets/usage_guide_sheet.dart` |
| 申金玄 | WP5 设置 / 个人信息 / 头像 / 引导页 | `settings_page.dart`、`Profile_Page.dart`、`welcome_guide_page.dart`、`bind_success_page.dart`（动画改造） |

说明：页面文件都在 `lib/pages/` 平铺目录下，按文件名认领，不按目录。

## 2. 共享文件：单人通道

以下文件**任何人不直接修改**。需要改动时，在 PR 描述里标注「共享文件」并指定队长 review，由队长合入：

- `lib/main.dart`（路由表）
- `lib/utils/app_constants.dart`（接口地址、常量）
- `lib/services/api_service.dart`（请求封装）
- `lib/styles/*`（颜色、字体、主题、动效令牌）
- `lib/widgets/app_button.dart`、`app_toast.dart`、`app_dialog.dart`、`app_state_view.dart`（基础件本体，只有大三-B 可改，队长 review）
- `lib/models/*`（数据模型：改字段会影响所有调用方）
- `cloudbase/functions/common.js`、`slow_letter_*.js`、`relationship_core.js`（后端共享模块，只有队长可改，改完 `npm run sync:letters`）

## 3. 接口与样式规则（写代码前必读）

1. **接口契约先行**：新增或修改接口，先改 `docs/api-contract.md`，队长确认后才写调用代码。接口路径只允许出现在 `app_constants.dart` 和 `lib/services/*.dart`，页面里禁止内联 `/api/v1/...`（存量 11 处逐步迁移，新代码零容忍）。
2. **样式只用令牌**：颜色一律 `AppColors.*`，字号/字重走 `AppTextStyles.*`，动效时长/曲线走 `AppMotion.*`。禁止 `Colors.pink`、`Color(0xFF...)`（在页面里）、裸 `Duration(milliseconds:...)`、裸 `fontSize:`。
3. **组件只用基础件**：按钮用 `AppButton`（样式/尺寸/加载/禁用已内置），提示用 `AppToast`，弹窗用 `AppDialog`（删除、解绑用 `destructive: true`），加载/空/失败用 `AppStateView`。新组件先在 `/gallery` 里加样例自测，通过后再进业务页面。
4. **身份只来自 JWT**：请求体不传 `userId` / `partnerId`；后端一律从 Token 解出身份。
5. **响应统一信封**：`{code, message, data}`，`code == 0` 为成功，其余见契约的错误码表。

## 4. Git 与 PR 规则

- 分支命名：`feat/<模块>-<内容>`（如 `feat/message-board-read-fix`）；一个 PR 只做一件事，diff 建议 ≤ 400 行。
- 不直接 push `main`；所有改动走 PR，至少 1 人 review（队长或模块相邻负责人）。
- 提交前：`dart format` 自己改过的文件；`flutter analyze` 不允许新增 error；PR 描述附**操作路径 + 截图/录屏**。
- 同步基线用 `git pull --rebase origin main`；禁止对 `main` force push。
- 共享文件冲突由该文件负责人解决，其他人不要强推。
- 不提交：`.env`、任何密钥、`node_modules/`、个人调试日志。
附：pr严格参考格式：<标题格式：feat: xxx / fix: xxx / docs: xxx >
改了什么   
验证操作路径：截图 / 录屏：
影响面
- [ ] 只改了我负责的文件（对照 OWNERS.md）
- [ ] 涉及共享文件（列出文件，并已 @队长 review）
- [ ] 涉及接口变更（已先更新 docs/api-contract.md）
自检
- [ ] `dart format` 已执行（只格式化本 PR 改过的文件）
- [ ] `flutter analyze` 无新增 error
- [ ] 用户视角走查：主流程 / 空态 / 加载 / 失败 / 连点 3 次
- [ ] 未提交 .env、密钥、node_modules


## 5. 云开发控制台权限

主环境（演示环境）控制台：只有队长 李卓岳英昊有账号；其他人不发放 SecretId/SecretKey。演示环境只读不写。
队友本地联调默认打演示环境（`AppConstants.baseUrl` 已是演示地址）。
**个人开发环境**：**每个队友都可以用自己的腾讯云账号建独立环境**（建议命名 `lome-dev-<姓名>`），数据、实验随便造；谁建谁部署、密钥归本人，队长不持有；前端用 `--dart-define=CLOUD_BASE_URL=...` 连过去。操作见 [ONBOARDING.md](ONBOARDING.md) 第 2.3 节。
- 云函数部署：演示环境只有队长执行；个人开发环境由环境主人执行（`node tools/slow-letter-cloud.js deploy <envId>`）。代码改动照样走 PR，不因有部署权限跳过评审。

## 6. 完成定义（DoD）

一个页面/功能算完成，需要同时满足：

1. 自己当用户走一遍主流程 + 空态 + 加载 + 失败 + 重复点击（连点 3 次不重复提交/不重复弹窗）。
2. 边界数据可用：长文本、0 条、>10 条、图片大图查看。
3. 视觉与组件库一致：同一操作在 App 内只有一种表现（按钮、弹窗、提示条、颜色全部来自 `app_*.dart` 与令牌，效果参照 `/gallery`）。
4. 文案无占位符、无「开发中」；入口可达且可返回。
5. PR 已合入 `main`，`/gallery` 无回归。
