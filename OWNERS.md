# LOME 协作与文件归属（OWNERS）

> 上手流程、prompt 模板、PR 标准和文件树说明见 [ONBOARDING.md](ONBOARDING.md)。
> 本文件是 4 人并行开发（v2.2 汤圆与共读）期间的唯一归属依据：改文件前先查这里；不在名单里的文件默认不动。
> 最近补登：2026-12-23，按《汤圆Agent-v2.2-气泡与对话-设计结论》与 v2.2 §8.9 / §8.10 / §10 同步（总项数 45 → 48：新增 W2.4 / M4.4 / C6.5 / F6.6，R5.1 并入 W2.4，R9.2 只留 `comeHere`，F4.1 收窄为设置页隐私开关）；旧版 WP1–WP7 五人分工表（含范嘉博）已退役，存量文件归属沿用 §1.4。

## 1. v2.2 分工与文件归属

### 1.1 分工总表（4 人 48 项）

| 成员 | 承担任务（v2.2 §8.9） | 负责文件 / 目录 | 说明 |
| --- | --- | --- | --- |
| 吕宛泽（队长） | T0.3；B1.1–B1.5；W2.1–W2.4；Q3.1–Q3.3；M4.1–M4.4；E7.1（18 项） | 后端默认 `cloudbase/` 全部（见 §1.2）；本轮新增 `cloudbase/functions/agent_core.js`、`agent_prompts.js`、`agent_guard.js`、`agent_letter_chat.js`、`cloudbase/functions/agentInvoke/`、`letterChatSend/`、`letterChatSync/`、`cloudbase/tools/sync-agent.js`、`cloudbase/tools/slow-letter-cloud.js`、`cloudbase/test/agent_v21.test.js`、`cloudbase/test/agent_redline.test.js`、`cloudbase/test/agent_letter_chat.test.js`、`docs/agent-data-model.md`、`docs/api-contract.md`（拍板）；v2.2 新增 W2.4 深周报生成、M4.4 慢信读后深聊后端（落在 `agent_letter_chat.js` 与新函数目录 `letterChatSend/`、`letterChatSync/`，不新开前端文件）；存量前端：`lib/pages/calendar_home_page.dart`、`add_plan_page.dart`、`add_record_page.dart`（v2.2 无改动计划，暂归队长） | 后端全量（除 §1.2 C6 破例）；另：T0.1/T0.2 评审拍板（含 v2.2 增补与多轮追问同步方案）、猜题与共读错误码号段拍板、OWNERS 补登、rive README 重发、C6.1–C6.5 PR review、合并与演示环境部署；禁词表（`agent_guard.js`）由队长维护 |
| 岳英昊 | T0.1（含 v2.2 增补）、T0.2；F6.1、F6.3、F6.5、F6.6；F4.3、F5.1（8 项） | T0.1/T0.2 交付：`docs/api-contract.md`（已合入，后续归队长拍板）、`docs/coread-anchors.docx`；共读前端（实际落盘见 §1.3）：`lib/pages/coread_shelf_page.dart`、`lib/pages/coread_create_page.dart`（F6.1）、`lib/pages/coread_annotation_page.dart`、`lib/widgets/coread_annotation_panel.dart`、`lib/widgets/coread_widgets.dart`（F6.3/F6.5）；服务层：`lib/services/coread_api.dart`、`coread_book.dart`、`coread_service.dart`、`coread_session.dart`；v2.2 新增（暂定名）：F6.6 读书会线程 `lib/pages/coread_circle_page.dart`；慢信侧：`lib/pages/slow_letter_editor_page.dart`（F4.3 轻回执）、`lib/pages/slow_message_home_page.dart`（F5.1 删 / 改回链）、F5.1 慢信读后气泡 + 深聊页（新建，暂定 `lib/pages/slow_letter_chat_page.dart`；删除或改造 `slow_letter_review_page.dart`，原阶段回顾并入深周报）；存量慢信文件见 §1.4 | T0.1/T0.2 为全员硬前置（T0.1 含 v2.2 增补：turns / summonId、finish 重定义、circle/message + circle/sync、records 收窄、consent 去 letter_review）；其后共读前端收口（书架 / 批注面板 / 角标与相遇 / 读书会线程）+ PR #56 返工 + 慢信读后气泡与深聊页（慢信文件归口） |
| 申金玄 | R9.1–R9.5；F6.4、F6.2；F2.3（8 项） | 动效：`rive/avatar/`、`rive/tangyuan/`、`rive/user2/`（R9.1、R9.2 状态机改动）、`rive/letter/`（R9.5 新增 `send` 画板）、**新建** `rive/snow/`（R9.3）、**新建** `rive/duo/`（R9.4）、对应导出 `assets/rive/*.riv`、Rive 包装组件 `lib/widgets/rive_*.dart`；共读阅读：`lib/widgets/coread_paragraph_view.dart`、`coread_anchor_highlight.dart`、`coread_question_slot.dart`、`coread_question_bubble.dart`（F6.4 阅读组件库件，v2.2 含多轮召唤对话卡与读书会卡片，新建，暂定名）、`lib/pages/coread_reader_page.dart`（F6.2 阅读器页，新建，暂定名）；F2.3 周报就绪气泡接线：`lib/pages/home_page.dart`、`lib/pages/home_scene_page.dart` | 动效五卡 + 阅读组件库件→阅读器页（同一修复链同人推进）+ 周报就绪气泡接入（C1）+ F2.3；R9.2 按 v2.2 只留 `comeHere`（`weeklyReady` 取消）；F6.4 的 `/gallery` 样例由李卓定稿合入（`lib/pages/dev/app_gallery_page.dart` 归李卓）；组件库本体 `lib/widgets/app_*.dart` 只有李卓可改 |
| 李卓 | C6.1–C6.5；C1；F2.1、F2.2；F3.1、F3.2；F4.1、F4.2；E7.2、E7.3（14 项） | C6 共读后端（破例，见 §1.2）：`cloudbase/functions/coread*/`（新建，暂定目录名以 C6.1 PR 为准，PR 交队长 review；v2.2 C6.5 读书会同类目录，自带 `common.js` 副本）；C1 气泡：`lib/widgets/tangyuan_bubble.dart`（新建，暂定名）+ `/gallery` 样例；记录与周报：`lib/pages/tangyuan_records_page.dart`（F2.2 记录列表，新建，暂定名）、`lib/pages/tangyuan_record_detail_page.dart`（F2.2 记录详情，新建，暂定名）、`lib/pages/weekly_report_page.dart`（F2.1 周报详情，由队长移交，可改造或重做）；猜题：`lib/pages/daily_quiz_page.dart`（F3.1，新建，暂定名）、`lib/widgets/daily_quiz_card.dart`（F3.2 猜题卡，新建，暂定名）；设置页新文件：F4.1 隐私开关（新建，暂定 `lib/pages/privacy_settings_page.dart`；v2.2 收窄为设置页隐私开关——仅镜子开关 + 首次知情提示，不展示任何画像 / 假设卡片）、`lib/widgets/self_tags_section.dart`（F4.2 自填标签区，新建，暂定名）；服务层：`lib/services/agent_service.dart`、`lib/services/daily_quiz_service.dart`（新建，暂定名）；E7.2/E7.3：`cloudbase/test/agent_isolation.test.js`（新建，暂定名）、离线演示脚本 `tool/demo-agent.sh`（新建，暂定名）、`docs/engineering.md` 数字更新（队长 review，可交队长兜底）；存量：`lib/gallery_main.dart`、`lib/widgets/app_*.dart`、`lib/pages/dev/app_gallery_page.dart`、`lib/pages/chat_page.dart`、`lib/services/chat_*.dart` | 共读后端（原预案「C6 系可换给 P4」的落地）；cloudbase 破例：仅共读五函数，PR 交队长 review，合并与演示环境部署仍只有队长执行；C1 气泡定稿（F2.3/F3.2/F5.1/F6.3/F6.6 前置）+ 周报（轻 + 深）详情与归档 + 猜题前端链 + 设置页新文件（接入前与申金玄对齐 `settings_page.dart`，该文件仍归申金玄）+ 质量演示 |
| 合计（4 人） | 48 项（18 + 14 + 8 + 8） | — | 契约拍板 / 评审 / 合并 / 演示环境部署 / OWNERS 补登仍归队长 |

**新建文件登记规则**：上表「新建」文件名是开工前的暂定名；落盘时若另起名，在**同一个 PR** 里到 §1.3 补登一行（文件路径 + 归属人 + 对应任务）。不在本表且未登记的 `lib/`、`cloudbase/functions/` 新文件默认不动。页面文件在 `lib/pages/` 平铺目录下按文件名认领，不按目录。

**服务层归口**：Agent 调用统一归口 `lib/services/agent_service.dart`（李卓）；共读调用统一归口 `lib/services/coread_api.dart`（岳英昊）。其他任务如需增补方法，在 PR 描述标注并 @归口人 review，不另起重复文件。

### 1.2 cloudbase/ 权限与 C6 破例口径（v2.2 §8.10 / §10 已裁决）

- **默认只有队长可改 `cloudbase/` 全部**：`cloudbase/functions/` 根目录共享模块（`common.js`、`slow_letter_*.js`、`relationship_core.js`、`agent_core.js`、`agent_prompts.js`、`agent_guard.js` 等）、各函数目录、`cloudbase/tools/`（`slow-letter-cloud.js`、`sync-*.js`）、`cloudbase/test/` 的 `agent_*.test.js`、`docs/agent-data-model.md`、`docs/api-contract.md`（队长拍板后更新）。
- **唯一破例：C6.1–C6.5 共读后端由李卓执笔**，范围仅限共读函数目录 `cloudbase/functions/coread*/`（暂定名，以 C6.1 PR 为准）。PR 交队长 review；**合并与演示环境部署仍只有队长执行**。
  - C6 新增函数目录必须自带 `common.js` 副本（`node cloudbase/tools/sync-common.js` 只校验已登记目标，绝不新建目录）。
  - `cloudbase/tools/slow-letter-cloud.js`（`ROUTES` / `COLLECTIONS`）、`sync-*.js` 与共享模块仍只有队长可改；C6 所需的路由 / 集合 / 同步脚本改动在 PR 描述里列清，由队长合入。
- 改完共享模块后按顺序跑：`npm run check:common`、`npm run check:letters`、`npm run check:agent`（或 `bash tool/check.sh`）。
- 合作规矩（v2.2 §8.9）：接口先行，改字段群里同步并改 `docs/api-contract.md`；prompt 独立成文件；禁词表由队长维护（`agent_guard.js`）；测试脚本队友可协助写但文件归属先补进本文件。

### 1.3 新建文件登记（落盘时补登）

| 文件路径 | 归属人 | 任务 | 备注 |
| --- | --- | --- | --- |
| `cloudbase/functions/agent_core.js` | 吕宛泽 | B1.1–B1.4 | 已落盘（W1） |
| `cloudbase/functions/agent_prompts.js` | 吕宛泽 | B1.1–B1.4 | 已落盘（W1） |
| `cloudbase/functions/agent_guard.js` | 吕宛泽 | B1.2 / E7.1 | 已落盘（W1），禁词表由队长维护 |
| `cloudbase/functions/agentInvoke/` | 吕宛泽 | B1.1 | 已落盘（W1），含 `common.js` 副本与同步副本 |
| `cloudbase/tools/sync-agent.js` | 吕宛泽 | B1.1 | 已落盘（W1） |
| `cloudbase/test/agent_v21.test.js` | 吕宛泽 | B1.1–B1.4 | 已落盘（W1） |
| `cloudbase/test/agent_redline.test.js` | 吕宛泽 | E7.1 | 已落盘（W1），17 项红线用例起笔 |
| `docs/agent-data-model.md` | 吕宛泽 | T0.3 | 已落盘（W1） |
| `lib/services/coread_api.dart`、`lib/services/coread_book.dart`、`lib/services/coread_service.dart`、`lib/services/coread_session.dart` | 岳英昊 | F6.1 / F6.3 / F6.5 | 共读六接口、章节快照、服务接口与双端模拟、增量同步 |
| `lib/pages/coread_shelf_page.dart`、`lib/pages/coread_create_page.dart`、`lib/coread_demo_main.dart` | 岳英昊 | F6.1 | 书架、建书和独立联调入口 |
| `lib/pages/coread_annotation_page.dart`、`lib/widgets/coread_annotation_panel.dart`、`lib/widgets/coread_widgets.dart` | 岳英昊 | F6.3 / F6.5 | 批注定位、面板、角标与相遇。F6.2 阅读器仍归申金玄 |
| `lib/widgets/slow_letter_sent.dart`、`lib/pages/slow_letter_review_page.dart` | 岳英昊 | F4.3 / F5.1 | 送信收尾与回执、慢信回顾详情（v2.2：`slow_letter_review_page.dart` 删 / 改，原阶段回顾并入深周报，由 F5.1 深聊页替代） |
| `test/coread_api_test.dart`、`test/coread_test.dart`、`test/slow_letter_v21_test.dart` | 岳英昊 | F6.1 / F6.3 / F6.5 / F4.3 / F5.1 | 共读契约、双端交互与慢信回归 |
| `lib/pages/slow_letter_chat_page.dart`（暂定名） | 岳英昊 | F5.1 | v2.2 新增，待落盘：慢信读后气泡 + 深聊页（仅本人）；替代 / 改造 `slow_letter_review_page.dart`（原阶段回顾并入深周报） |
| `lib/pages/coread_circle_page.dart`（暂定名） | 岳英昊 | F6.6 | v2.2 新增，待落盘：读书会线程（`coread/circle/message` + `coread/circle/sync` 客户端、3–5 秒轮询） |
| `lib/pages/privacy_settings_page.dart`（暂定名） | 李卓 | F4.1 | v2.2 新增，待落盘：设置页隐私开关（仅镜子开关 + 首次知情提示，不展示任何画像 / 假设卡片） |
| `lib/widgets/coread_circle_card.dart`（暂定名） | 申金玄 | F6.4 | v2.2 新增，待落盘：读书会卡片（读书会线程 UI 件）；`/gallery` 样例由李卓定稿合入 |
| `cloudbase/functions/coread*/`（C6.5 读书会目录，暂定名） | 李卓 | C6.5 | v2.2 新增，待落盘：自带 `common.js` 副本，PR 交队长 review；`ROUTES` / `COLLECTIONS` 改动由队长合入 |
| `cloudbase/functions/agent_letter_chat.js` | 吕宛泽 | M4.4 | 已落盘：慢信读后深聊（send / sync），由 `sync-agent.js` 同步到三个 Agent 函数目录 |
| `cloudbase/functions/letterChatSend/` | 吕宛泽 | M4.4 | 已落盘：`POST /api/v1/agent/letter_chat/send`（目录以 `letter` 开头才注入 `LETTER_MASTER_KEYS`），含 `common.js` 与同步副本 |
| `cloudbase/functions/letterChatSync/` | 吕宛泽 | M4.4 | 已落盘：`GET /api/v1/agent/letter_chat/sync`（同上），含 `common.js` 与同步副本 |
| `cloudbase/test/agent_letter_chat.test.js` | 吕宛泽 | M4.4 | 已落盘：慢信深聊契约 / 隔离 / 幂等 / 兜底 / 游标用例 |
| `rive/welcome/`、`assets/rive/welcome.riv`、`docs/welcome/` | 范嘉博 | 首次引导 W1–W3 | 雪景工程、三幕节奏表与截图。汤圆醒来和跨页动作在 `rive/tangyuan/`，首页默认交互仍按 R9 分工维护 |
| `rive/hearth/` | 范嘉博 | 首页围炉动效 | 雪夜围炉合成与时序。首页页面接入和 R9.4 仍归申金玄 |

> 后续 PR 新建文件时在此表最下方追加一行；不单独开登记文档。

### 1.4 存量文件归口（沿用，v2.2 未调整的部分）

| 成员 | 存量文件 |
| --- | --- |
| 吕宛泽（队长） | `lib/pages/calendar_home_page.dart`、`lib/pages/add_plan_page.dart`、`lib/pages/add_record_page.dart`；`lib/main.dart`、`lib/utils/app_constants.dart`、`lib/services/api_service.dart`（共享文件，见 §2）；`lib/pages/weekly_report_page.dart` 自 2026-12-24 起移交李卓（F2.1） |
| 李卓 | `lib/gallery_main.dart`、`lib/widgets/app_*.dart`、`lib/pages/dev/app_gallery_page.dart`、`lib/pages/chat_page.dart`、`lib/services/chat_*.dart` |
| 岳英昊 | `lib/pages/slow_letter_*.dart`、`letter_*.dart`、`envelope_*.dart`、`my_letters_page.dart`、`slow_message_home_page.dart`、`lib/services/slow_letter_api.dart`、`lib/services/letter_store.dart`、`lib/widgets/usage_guide_sheet.dart` |
| 申金玄 | `lib/pages/settings_page.dart`、`lib/pages/profile_page.dart`、`lib/pages/welcome_guide_page.dart`、`lib/pages/bind_success_page.dart` |

注：旧 WP1–WP7（五人分工，含范嘉博的留言板修复包）已随 v2.1/v2.2 对号定稿退役；未列入本表的存量文件（如 `message_*`、日历辅助组件等）默认保持现状，确需改动先在本文登记。`settings_page.dart` 仍归申金玄：李卓的 F4.1/F4.2 走设置页新文件，接入前先与申金玄对齐。

## 2. 共享文件：单人通道

以下文件**任何人不直接修改**。需要改动时，在 PR 描述里标注「共享文件」并指定队长 review，由队长合入：

- `lib/main.dart`（路由表）
- `lib/utils/app_constants.dart`（接口地址、常量）
- `lib/services/api_service.dart`（请求封装）
- `lib/styles/*`（颜色、字体、主题、动效令牌）
- `lib/widgets/app_*.dart`（组件库基础件本体，只有李卓可改，队长 review）
- `lib/models/*`（数据模型：改字段会影响所有调用方）
- `lib/pages/dev/app_gallery_page.dart`、`lib/gallery_main.dart`（`/gallery` 样例定稿归李卓）
- `cloudbase/functions/common.js`、`slow_letter_*.js`、`relationship_core.js`、`agent_core.js`、`agent_prompts.js`、`agent_guard.js`（后端共享模块，只有队长可改，改完 `npm run sync:letters` / `npm run sync:agent`）
- `cloudbase/tools/slow-letter-cloud.js`、`sync-common.js`、`sync-slow-letters.js`、`sync-agent.js`（部署与同步脚本，只有队长可改）
- `cloudbase/functions/coread*/`（C6 破例：李卓执笔，PR 交队长 review；见 §1.2）
- `docs/api-contract.md`（接口契约：队长拍板后更新）

## 3. 接口与样式规则（写代码前必读）

0. **组件库统一原则**：视觉与交互的唯一基准是组件库，不是任何一个页面。组件库 = `lib/widgets/app_*.dart`（AppButton / AppToast / AppDialog / AppStateView 等）+ `lib/styles/*` 令牌 + `/gallery` 预览页。页面之间不互相抄样式，也不写「照某个页面改」；缺组件时先在 `/gallery` 加样例，由李卓定稿后再进业务页面。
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

主环境（演示环境）控制台：只有队长、李卓、岳英昊有账号；其他人不发放 SecretId/SecretKey。队友对演示环境只读不写，**演示环境部署只有队长执行**。
队友本地联调默认打演示环境（`AppConstants.baseUrl` 已是演示地址）。
**个人开发环境**：**每个队友都可以用自己的腾讯云账号建独立环境**（建议命名 `lome-dev-<姓名>`），数据、实验随便造；谁建谁部署、密钥归本人，队长不持有；前端用 `--dart-define=CLOUD_BASE_URL=...` 连过去。操作见 [ONBOARDING.md](ONBOARDING.md) 第 2.3 节。
- 云函数部署：演示环境只有队长执行；个人开发环境由环境主人执行（`node tools/slow-letter-cloud.js deploy <envId>`）。代码改动照样走 PR，不因有部署权限跳过评审；C6 共读五函数的破例口径见 §1.2。

## 6. 完成定义（DoD）

一个页面/功能算完成，需要同时满足：

1. 自己当用户走一遍主流程 + 空态 + 加载 + 失败 + 重复点击（连点 3 次不重复提交/不重复弹窗）。
2. 边界数据可用：长文本、0 条、>10 条、图片大图查看。
3. 视觉与组件库一致：同一操作在 App 内只有一种表现（按钮、弹窗、提示条、颜色全部来自 `app_*.dart` 与令牌，效果参照 `/gallery`）。
4. 文案无占位符、无「开发中」；入口可达且可返回。
5. PR 已合入 `main`，`/gallery` 无回归。
