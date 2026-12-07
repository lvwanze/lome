# LOME

[![CI](https://github.com/lvwanze/lome/actions/workflows/ci.yml/badge.svg)](https://github.com/lvwanze/lome/actions/workflows/ci.yml)

> **面向重要人际关系的双人情感深层交互与关系成长平台的设计与实现**  
> 基于 Flutter + 腾讯云开发 CloudBase 的跨端双人情感交互应用（大模型相关能力为规划项，当前未实现）

LOME 面向异地、高压力忙碌状态下的重要关系双方，覆盖挚友、恋人与家人，打造专属、私密的数字化沟通空间。项目以 **记录、陪伴、沟通** 为三大核心价值，坚持「AI 作为辅助而非替代」的原则：AI 仅承担理解、提醒、整理与引导，表达权和决定权始终归属于关系双方。我们相信，爱的本质在于郑重而真诚的表达与付出，而非技术代劳的慰藉。

---

## 📜 复现性声明

1. **真实开发过程**：本项目为团队真实 Vibe-Coding 协同开发产物，非直接复制完整开源项目。代码由 AI 辅助生成，全部经过人工阅读、审查、重构、Bug 调试，模块架构、业务逻辑、产品需求均由团队自主定义。
2. **Git 版本记录**：Git 仓库为 Public 公开仓库，保留按功能迭代的提交历史。需要说明的是，早期为图部署方便把云函数的 `node_modules` 一并提交过（单次提交最多涉及 1654 个文件），现已停止跟踪并将 `**/node_modules/` 加入 `.gitignore`，历史体积仍在。
3. **过程材料**：仓库内可直接查阅的是 `docs/dev_log/git_commit_log.txt`（Git 提交导出日志）与 `daily-logs/` 下 3 份开发日志（2026-05-11 / 05-18 / 05-25）。完整的 AI 对话 Prompt 链、Bug 修复交互截图与演示视频存放在网盘参赛包中，未随仓库提交。
4. **环境配置说明**：本项目依赖外部腾讯云 CloudBase 环境，前端源码可直接浏览。仓库内 `.env.example` 为云函数环境变量模板（`ENV_ID` / `JWT_SECRET` / `LETTER_MASTER_KEYS` / `LETTER_ACTIVE_KEY_VERSION`），**不包含任何真实密钥**，实际值需在部署时由使用者自行填充。
5. **历史密钥泄漏说明（已处置）**：早期提交曾把腾讯云 `SecretId` / `SecretKey` 硬编码进 `lib/services/cloudbase_service.dart` 并进入公开历史，现已从工作区代码中移除（当前 `main` 不含该值），并已在腾讯云控制台**禁用该泄漏的主账号密钥**（2026-12-07）。若后续需要 API 密钥，改用**子账号 + 最小权限**（仅授予 `QcloudTCBFullAccess`），不走主账号。当前客户端调用走 HTTP 网关 + JWT、部署走本机 CloudBase 登录态，均不依赖 `SecretId` / `SecretKey`；克隆本仓库的评审者请勿复用历史提交中的任何凭证。

---

## ✨ 产品核心理念

- **回忆承载**
  - 双人日历：图文记录 + AI 关系周报
  - 定时慢信：信件加密归档
  - 同屏共读：阅读痕迹留存

- **有效陪伴**
  - 留言板：无打扰异步留言
  - 关系状态感知
  - 异地实时同屏共读

- **深层交流**
  - 同屏共读：思想与价值观碰撞
  - 定时慢信：延时深度表达，提供情绪缓冲空间

### 适用场景

LOME 覆盖三类重要关系，共用同一套双人沟通机制：

- **恋人与挚友**：异地或忙碌状态下，通过低压力的异步沟通维持深度联结。
- **家人**：借助慢信与留言板完成非即时、有质量的表达。

产品不针对特定关系另做端或另设入口，在拓展服务对象边界的同时保持工程上的克制与聚焦。

---

## 📋 功能模块与开发状态

| 功能模块 | 核心能力 | 开发状态 |
| :--- | :--- | :---: |
| 用户账号 | 手机号验证码登录、绑定码绑定、身份鉴权、个人信息与解绑 | ⚠️ 业务流程已完成，但验证码为固定后门，未接短信服务 |
| 留言板 | 图文异步留言、已读回执、编辑删除、双向回应、双人数据隔离 | ✅ 已完成 |
| 双人日历 | 共同记录图文与心情、规划行程、纪念日标记、本月记录统计 | ✅ 已完成 |
| 慢信 | 长文写信、本地加密草稿、自定义送达时间、信封加密存储、拆信动效、回信 | ✅ 已完成（已合并 `main`，后端 9 个 `letter*` 云函数） |
| 同屏共读 | 实时同步翻页、批注共享、AI 话题引导、角色扮演共读 | ⏳ 规划中 |
| 虚拟形象 | 首页形象展示、点击互动、状态同步、装扮与礼物联动 | ⏳ 规划中 |
| AI 增强能力 | 关系健康周报、关系小事录、情绪识别、每日一问、共读话题生成 | ⏳ 规划中 |

---

## 🛠 技术栈

### 客户端（`pubspec.yaml` 实际引入的依赖）

- **Flutter + Dart**：同一套代码可构建 Android / iOS / Web / 桌面平台
- **google_fonts**：全局字体；**image_picker**：图文记录与留言选图
- **http**：直连 CloudBase HTTP 网关调用云函数
- **shared_preferences**：登录 Token 与用户信息缓存（明文，属待改造项）
- **flutter_secure_storage**：慢信草稿的端侧加密存储
- **flutter_dotenv**：依赖已声明，但 `dotenv.load()` 尚未在启动流程中调用，客户端配置目前硬编码于 `lib/utils/app_constants.dart`

### 后端云服务（腾讯云开发 CloudBase）

- **云函数**：37 个云函数（`cloudbase/functions/`），承载鉴权、绑定、日历、留言板、慢信业务
- **云数据库**：持久化业务数据；集合权限设为仅管理端可读写，访问统一经云函数
- **云存储**：信件图片、静态资源
- **鉴权**：`jsonwebtoken` 签发 HS256 Token（有效期 7 天），业务侧以 JWT 解出的 `userId` 为准做双人 ID 数据隔离，全仓不存在信任客户端传入 `userId` 的写法
- ⚠️ **演示态限制**：`sendSms` 未接入短信服务，`login` 接受固定验证码 `666666`；这是开发后门，不代表真实鉴权能力，上线前必须替换

### 通信与任务调度（当前实现）

- 请求-响应式 HTTP 调用，无长连接；实时同步、批注推送尚未实现
- 慢信投递由客户端在服务端到期判定基础上触发，定时任务与失败重试属规划项

### AI 应用层（均为规划，尚无代码实现）

- 大语言模型 API 接入、情绪识别、关系周报、共读话题生成
- 目前仓库内不存在模型调用代码，请勿按已交付能力评估

### 安全与合规

已落地：

- JWT 身份校验 + 双人数据访问隔离
- 慢信内容信封加密：AES-256-GCM + 密钥环版本化，过期派生密钥即时清除，令牌比较使用 `timingSafeEqual`
- 上传图片做 magic-byte 校验，不信任扩展名与 MIME
- 数据库集合权限为管理端专用，客户端无法直读

待补齐（当前缺失，评审请以此为准）：

- 真实短信验证码与验证码有效期/频控，去除万能码
- `jwt.verify` 统一固定 `algorithms`，移除 `JWT_SECRET` 缺失时的兜底默认值
- 绑定码改用 `crypto` 随机源并增加失败次数限制
- 云函数日志中手机号与验证码脱敏
- 登录 Token 迁移到安全存储
- 隐私政策、用户协议、注销与数据删除流程
- 内容审核与举报入口（UGC 场景必需，尚未实现）
- 项目若实际对外提供持续性情感互动类 AI 服务，需按《人工智能拟人化互动服务管理暂行办法》（2026-04-10 公布、2026-07-15 施行）履行安全评估与算法备案义务；当前 AI 能力未实现，暂按个人信息保护相关要求整改

### 工程化

- Git 版本管理，按功能开分支，主要功能经 Pull Request 合并
- **GitHub Actions CI**：`.github/workflows/ci.yml`，push 与 PR 时并行跑三组检查，顶部徽章显示实时状态：
  - 后端（Node 22）：`npm test`（21 条，内存数据库替身）＋ `check:common` ＋ `check:letters`（拦住生成文件漂移）
  - Analyze：`flutter analyze` ＋ `dart format --output=none --set-exit-if-changed lib test`
  - Test：`flutter test`（27 条，认证等接口用本地假客户端，CI 无需连接 CloudBase）
- **一键本地检查**：`bash tool/check.sh`，与 CI 同序同参，六步全过才退出 0
- **工程证据页**：`docs/engineering.md`，逐条列出测试数、用例覆盖场景、CI、部署能力与已知缺口
- API 文档：`docs/api-contract.md`（慢信）、`docs/calendar_api.md`（日历）
- 质量整改记录：历史上 `flutter analyze` 有 402 条告警，已批量替换 `withOpacity` → `withValues(alpha: …)`、清理未使用字段与导入、补齐 async 后的 `mounted` 检查，并删除空的模板测试与死代码；现为 0 告警，`dart format` 也已收敛
- 已知缺口：登录 Token 暂以明文存入 SharedPreferences，改进计划见上文「安全与合规」（迁移至已引入的 `flutter_secure_storage`）；详见 `docs/engineering.md` 第 5 节

---

## 🎨 设计规范与组件库

组件库是全 App 视觉与交互的**唯一基准**，页面之间不互相抄样式。取值基准来自已实现的日历模块，整体为低饱和暖色系。

- **设计令牌**（`lib/styles/`）：
  - `app_colors.dart` — 唯一色板：暖白底、粉 / 玫瑰灰主色、暖棕文字灰阶、鼠尾草绿 / 暖金 / 淡蓝点缀、低饱和状态色、82% / 95% 白玻璃面
  - `app_text_styles.dart` — 9 级字体（手写大标题 → 页面标题 → 弹窗 / 卡片标题 → 正文 → 辅助文字）与间距常量
  - `app_motion.dart` — 动效时长（120–500ms，含 150ms 按压）与三条缓动曲线
- **基础组件**（`lib/widgets/app_*.dart`）：`AppButton`（4 变体 × 3 尺寸、按压缩放回弹）、`AppToast`、`AppDialog`（含危险操作确认）、`AppStateView`（loading / empty / error 三态）、`AppCard`（玻璃卡）、`AppPageHeader`（页头）
- **验收方式**：`flutter run -t lib/gallery_main.dart` 独立打开组件预览页（或运行主 App 后访问 `/gallery` 路由），按钮 / 提示 / 弹窗 / 三态 / 页头 / 卡片 / 字体 / 色板均可交互查看，改动以该页定稿为准
- **使用约定**：页面禁止裸写 `Color(0xFF…)`、`Duration(...)`，禁止自造按钮 / 弹窗 / 提示条；缺组件先在 `/gallery` 补基础件再进业务页；组件体由组件库维护人统一修改

---

## 🎯 Prompt 意图控制与 AI 代码约束策略

> 评审维度：方法创新性与意图控制  
>
> 本项目大量业务代码由 AI 辅助生成，团队采用多层约束，避免 AI 输出不可控代码。

1. **上下文约束**：向 AI 输入需求时，前置传入项目现有架构文档、数据模型、接口定义，强制 AI 遵循现有模块划分，禁止 AI 随意新增文件、随意自定义数据表。
2. **架构约束**：要求 AI 遵守分层：`utils/config 公共层 → services 服务层 → models 模型层 → pages 页面层 → widgets 组件层`（与仓库实际目录一致）。执行程度需如实说明：页面层确实不直接引 `http` 包、统一经 `services/` 出口，但仍有 11 处把 `/api/v1/...` 接口路径内联写在页面里、5 个页面各自直接读 `SharedPreferences`，且 `pages/` 下存在 1700 行级别的单文件，分层约束在慢信模块之外执行得最松。
3. **安全约束**：每次生成后端 / 鉴权相关代码，明确要求必须带上双人 ID 鉴权校验，拒绝无权限校验的代码。
4. **迭代约束**：不一次性要求 AI 输出完整大模块，而是拆分为小任务迭代生成；AI 输出代码后人工审查，再进行 Bug 调试，遇到异常通过多轮 Prompt 引导 AI 定位并修复问题。
5. **输出边界约束**：AI 仅负责编码实现，**产品需求、数据表、业务规则全部由人预先定义**。

---

## 📁 项目目录结构

```text
lome/
├── lib/                            # Flutter 前端（51 个 .dart 文件）
│   ├── config/env.dart             # dotenv 读取封装（尚未接入启动流程）
│   ├── models/                     # 4 个数据模型：api_response / calendar_models / message_model / user_model
│   ├── pages/                      # 19 个业务页面（扁平目录 + pages/dev 组件预览）
│   ├── services/                   # 6 个服务：api/auth/letter_store/message_service/slow_letter_api + 遗留的 cloudbase_service
│   ├── styles/                     # 3 个设计令牌：颜色 app_colors / 字体 app_text_styles / 动效 app_motion
│   ├── utils/                      # 3 个：app_constants、校验器等
│   ├── widgets/                    # 13 个公共组件（组件库基础件 app_* / 信封 / 网络图，原 widgets/login 已删除）
│   ├── gallery_main.dart           # 组件库预览独立入口（flutter run -t lib/gallery_main.dart）
│   └── main.dart                   # 入口与命名路由表（含 /gallery 预览路由）
│
├── cloudbase/                      # 腾讯云开发后端
│   ├── functions/                  # 37 个云函数 + 6 份共享模块源文件
│   │   ├── common.js               # 旧函数的鉴权/响应工具（source of truth）
│   │   ├── slow_letter_core.js     # 慢信业务核心（另有 11 份部署副本）
│   │   ├── slow_letter_crypto.js   # AES-256-GCM 信封加密与密钥环
│   │   ├── slow_letter_runtime.js  # HTTP 入口：鉴权/校验/错误映射
│   │   ├── slow_letter_store.js    # 数据访问层
│   │   └── relationship_core.js    # 双人关系校验
│   ├── test/slow_letters.test.js   # 后端 21 个测试用例
│   ├── tools/                      # 部署与一致性校验脚本（sync-*/slow-letter-cloud）
│   └── package.json                # npm test / check:common / check:letters
│
├── assets/images/                  # 33 个图片资源（约 47 MB，未启用 Git LFS）
├── test/                           # auth_service_test.dart + 空的 widget_test.dart
├── daily-logs/                     # 3 份开发日志（05-11 / 05-18 / 05-25）
├── docs/
│   ├── calendar_api.md             # 日历模块接口文档（约 1000 行）
│   └── dev_log/git_commit_log.txt  # Git 提交导出日志
├── android/ ios/ web/ linux/ macos/ windows/   # Flutter 平台工程
├── .env.example                    # 环境变量模板（不含真实密钥）
├── pubspec.yaml                    # Flutter 依赖与环境约束
└── README.md
```

> 注：`lib/` 目前未按 `auth/calendar/message_board/slow_letter` 等业务域分子目录，页面文件直接平铺；慢信相关页面以 `slow_letter_*`、`letter_*`、`envelope_*` 前缀区分。

---

## 🚀 环境搭建与本地运行

> ⚠️ **先读这一段**：仓库指向的是团队**共用演示环境**，登录使用固定后门验证码 `666666`（`sendSms` 未接入真实短信服务）。请勿在该环境存放任何真实个人数据；需要完整演示请自建 CloudBase 环境自行部署。
>
> 纯读代码约 2 分钟；跑通后端测试约 1 分钟（无需云资源）；自建后端部署约 20 分钟。

### 环境版本要求

- Flutter SDK：`3.29.0` 及以上
- Dart：`3.7.2` 及以上（依据 `pubspec.yaml` 的 `environment.sdk: ^3.7.2`）
- Node.js：`18.x`（后端测试与云函数部署脚本）
- 腾讯云 CloudBase 环境：自备独立环境 ID
- 大模型 API：**当前无需**，AI 能力尚未实现，详见上文「AI 应用层」

### 步骤 1：拉取代码（约 1 分钟）

```bash
git clone https://github.com/lvwanze/lome.git
cd lome
```

### 步骤 2：安装前端依赖（约 2 分钟）

```bash
flutter pub get
```

> ✅ 到此步骤完成，即可打开 IDE 浏览全部前端代码、UI 组件、业务逻辑，不需要密钥。
>
> ⚠️ 但直接 `flutter run` 会连到演示环境——生效的网关地址硬编码在 `lib/utils/app_constants.dart:9`（`lib/services/cloudbase_service.dart:12-14` 另有一份同样的地址，但该文件在 `lib/` 内无任何引用，属遗留代码）。

### 步骤 3：只跑后端测试（无需云资源、无需网络）

```bash
cd cloudbase
npm ci
npm test
```

预期 21 个用例全部通过。测试用内存数据替身替换数据库，不触碰线上环境。
另有一致性校验脚本：`npm run check:common`、`npm run check:letters`。

### 步骤 4：部署云函数到自己的环境

```bash
cd cloudbase
# 先确认本机已登录 CloudBase MCP（部署脚本复用本机登录态）
node tools/cloudbase-mcp-client.js status
# 演示环境之外的环境需显式登记；全新环境若无法自动识别网关域名，再加 LOME_GATEWAY_DOMAIN
LOME_ALLOWED_ENVS=<你的环境ID> node tools/slow-letter-cloud.js deploy <你的环境ID>
```

部署脚本一条命令完成：9 个集合创建与 ADMINONLY 权限、全量 37 个云函数部署（环境变量缺失的 `JWT_SECRET` / `LETTER_MASTER_KEYS` 自动生成且不打印明文）、慢信维护函数定时触发器、33 条 HTTP 网关路由（`auth: false`，鉴权在函数内部执行）。

部署前请注意：

1. 环境白名单机制：默认只允许演示环境，其他环境必须用 `LOME_ALLOWED_ENVS=<envId>` 显式登记，防止误部署。
2. 各函数目录内的 `common.js`、`slow_letter_*.js` 是**部署副本**：只改 `cloudbase/functions/` 根目录那份，再执行 `npm run sync:letters` 同步，避免副本漂移。
3. 前端未调用的旧函数（`messageReplyDelete` / `interaction` / `importantDayList`）只部署、不建路由；`LETTER_MASTER_KEYS` 只在 `letter*` 函数上配置。

### 步骤 5：指向你自己的后端并启动 App

`baseUrl` 已支持编译参数注入，默认指向演示环境，不需要改代码：

```bash
flutter run --dart-define=CLOUD_BASE_URL=https://<你的环境域名>
```

- `lib/utils/app_constants.dart` — 默认地址与接口路径的唯一入口（`ApiService`、`SlowLetterApi` 都取这里）
- `lib/services/cloudbase_service.dart` — 同样一份地址，但该文件在 `lib/` 内无任何引用，属遗留代码，不影响运行
- `flutter_dotenv` 仍在依赖中但未接入启动流程，当前环境注入统一走 `--dart-define`

### 复现说明

1. 没有腾讯云资源时，评审可执行步骤 1–3：阅读全部源码 + 跑通 21 个后端测试。
2. AI 相关能力处于方案设计阶段，仓库内没有模型调用代码。
3. ✅ `flutter test` 当前 **27 条全部通过**：认证等接口用 `MockClient` 本地假后端，CI 与本地都不连接演示环境、不向线上写数据。原空模板 `test/widget_test.dart` 已删除。
4. 真实密钥不会提交到仓库；历史提交中曾出现的云开发 SecretId/SecretKey 已从工作区移除，泄漏的主账号密钥已在控制台禁用，后续如需 API 密钥改用子账号最小权限（见「复现性声明」第 5 条）。

---

## 📂 演进过程材料查阅指引

1. **Git 提交历史**：查看 GitHub 提交记录，或 `docs/dev_log/git_commit_log.txt`（导出的提交日志）。
2. **开发日志**：`daily-logs/` 下 3 份，覆盖 2026-05-11 项目初始化、05-18 登录页与云开发配置、05-25 主页联调。05-18 那份原文记录了「编写 `sendSms` 云函数（固定验证码 666666）」与「获取环境ID和密钥」两条工作项,正好是上文鉴权后门与密钥泄漏的原始出处；密钥已在后续提交从代码中移除。
3. **接口文档**：`docs/calendar_api.md`，日历模块的请求/响应结构与错误码。
4. **Prompt 迭代链、UI 设计稿、演示视频与 PDF 技术文档**：存放于网盘完整作品包，仓库内不包含这些材料。

---

## 📦 代码仓库

GitHub：[https://github.com/lvwanze/lome](https://github.com/lvwanze/lome)

> 网盘参赛包内同步存放完整源码压缩包，作为离线兜底查阅版本。

---

## 👥 团队信息

- **团队名称**：LOME
- **参赛院校**：河南师范大学软件学院
- **指导教师**：于红斌
- **参赛者**：
  - 吕宛泽（队长、全栈开发）
  - 队内成员协助：李卓（组件库维护、聊天）、范嘉博（留言板）、岳英昊（慢信）、申金玄（设置 / 个人信息 / 引导页）

---

## 📝 定位更新记录

- **2026-11-30**：服务对象由“异地与高压力忙碌的挚友或恋人”扩展为“异地、高压力忙碌状态下的重要关系双方，覆盖挚友、恋人与家人”，不再限定青年群体；功能命名去掉情侣色彩（“情侣日历”→“双人日历”、“恋爱小事录”→“关系小事录”）；明确“爱的本质在于郑重而真诚的表达与付出”，AI 退居辅助位置，表达权与决定权归关系双方。本仓库与《LOME 作品介绍文档.docx》口径已同步。
- 关系覆盖的扩展不改变技术实现：三类关系共用同一套双人沟通机制，仓库内不存在微信程序、小程序或 H5 端的实现与规划。

---

## 📄 声明

本项目为赛事参赛作品，代码仅供学习交流，未经团队许可，禁止商用、二次分发。

补充说明（如实标注当前缺口，避免评审按已交付能力评估）：

- **许可**：仓库未附带标准开源许可证文件（无 `LICENSE`），依上述声明默认保留所有权利。
- **隐私与用户协议**：仓库内没有隐私政策与用户协议文本，App 设置页的「隐私」入口目前只弹出提示、无实际页面；上线前需补齐并取得单独同意。
- **演示环境**：`main` 分支指向团队共用的 CloudBase 演示环境，验证码为固定后门 `666666`，请勿在其中存放真实个人数据。
