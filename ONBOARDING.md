# 上手指南
> 目标：第 3 天能交出第一个合格 PR。
> 阅读顺序就是执行顺序：先搭环境（第 1 节）→ 再学联调（第 2 节）→ 认领任务（第 3 节）→ 按规矩干活（第 4–7 节）。
> 配套必读：[OWNERS.md](OWNERS.md)（你负责哪些文件）、[docs/api-contract.md](docs/api-contract.md)（接口怎么调）。



## 0. 先装工具

| Qoder CN | 国内版下载：https://qoder.com.cn/download （手机号登录；国际版为 https://qoder.com） |
| VS Code + 内置 AI 助手 | 也能用，本文的 prompt 模板通用 |
| Flutter SDK | `3.29.0` 及以上 |
| Node.js | `18.x`（跑后端测试、部署脚本用） |
| Git + GitHub 账号 |clone 一直失败就先走 1.1 的方式 B |

> 直接用 Qoder CN：它就是那种开箱带 AI 对话和 Agent的工具，能读整个项目，少装一堆插件。每天能领100积分。
> 拉取代码有困难的同学：不用卡在装 Git，直接看 **1.1 方式 B（GitHub 下载 ZIP）**，当天照样能跑起来。


## 1. 第一天：重新把项目跑起来（约 30 分钟）（1.1-2.3都可以直接让Qoder给你弄，你们熟悉一下操作）

### 1.1 第一步：拿到代码（两种方式任选）

方式 A：git clone（推荐，后续能正常提 PR）

git clone https://github.com/lvwanze/lome.git
cd lome


> clone 报错/超时多半是网络问题：先换网络或手机热点再试；还不行找我帮看。不要用第三方镜像站。

方式 B：GitHub 直接下载 ZIP（clone 困难时的备用方案）

1. 浏览器打开 https://github.com/lvwanze/lome
2. 点绿色 **Code** 按钮 → **Download ZIP**
   （直达链接：https://github.com/lvwanze/lome/archive/refs/heads/main.zip）
3. 解压到**不带中文、不带空格**的路径，例如 `D:\lome`
4. 用 Qoder「打开文件夹」选 `D:\lome`，然后照 1.2 继续

> ZIP 包里没有 `.git`：**能读、能跑、能改着练，但不能直接提 PR，也收不到后续更新。**
> 正式接任务前二选一：
> ① 装 Git for Windows 后改用方式 A（推荐，一劳永逸）；
> ② 小改动走 GitHub 网页版：仓库页按 `.` 打开在线编辑器 → 新建分支 → 提交 → 网页上提 PR，PR 规范不变。

### 1.2 装依赖、启动


flutter pub get
flutter run -d edge --no-web-resources-cdn


> Windows 上推荐 `-d edge`；`-d chrome` 偶发字体加载失败。桌面版（`-d windows`）需要 Visual Studio C++ 工具链，没有就用 Edge，效果一样。
>
> **`--no-web-resources-cdn` 必须带**：国内网络拉不到 Google CDN 上的 CanvasKit，不带这条会白屏（VS Code 的「lome (Edge)」启动配置已经带好）。
> **Debug 模式（DDC）本身偏慢，只用来验功能，不要用它判断卡不卡**；看真实流畅度用 1.6 的 release 预览。
> 团队统一用 Flutter 3.29.3（与 CI 一致）。`flutter pub get` 后若 `pubspec.lock` 出现大面积版本变动，是本地 SDK 版本差异导致的，**别把 lock 的变更混进功能 PR**。

### 1.3 登录

- 这是团队共用演示环境，*不要在里面存真实手机号、真实照片、真实聊天内容*。
- 绑定流程要两个账号：账号 A 登录后进引导页点生成绑定码；开一个无痕窗口用*另一个手机号*登录账号 B，在引导页输入这 6 位码完成绑定。绑定码入口在引导页，个人信息页也能进。

### 1.4 把 5 个模块完整走一遍（这是你以后所有工作的判断基准）

1. 留言板：发一条带图留言 → 进详情 → 回应 → 返回看已读状态
2. 日历：加一条记录、一条规划、标一个重要日 → 回来看展示
3. 慢信：写信 → 设送达时间 → 寄出 → 拆信 → 回信
4. 个人信息 / 设置：改昵称、看绑定日期、点每个按钮试试
5. 首页：每个入口点进去再返回

拿备忘录记下所有别扭地方：多余弹窗、重复提示、点了没反应、要返回两次、文案看不懂。这就是你之后要消灭的东西——我们的产品标准就一句话：操作丝滑、没有多余的东西、用户觉得方便有用。

### 1.5 两个必备的本地命令


# 组件预览页：所有按钮/弹窗/提示的标准样式都在这里
flutter run -t lib/gallery_main.dart -d edge --no-web-resources-cdn

# 后端测试（不需要云资源，21 个用例应全部通过）
cd cloudbase && npm ci && npm test


> 如果 `npm test` 一启动就退出且没有任何输出，把终端换成系统自带的 CMD / PowerShell 再试（Git Bash 偶发环境变量问题）。

### 1.6 看真实效果 / 验收（和比赛评审同款）

Debug 模式天然发慢，判断「页面卡不卡」必须用 release 静态包，别在 debug 里下结论：


flutter build web --release --no-web-resources-cdn --output build/app_web
python -m http.server 8766 --directory build/app_web


- 浏览器打开 http://localhost:8766；组件预览直接看 http://localhost:8766/#/gallery
- 重新构建后**刷新两次**（或 DevTools → Application → Service Workers → Unregister），否则看到的是 Service Worker 缓存的旧包
- 没装 Python 的话，任何静态服务器都行（如 VS Code 的 Live Server），端口随意

这次优化后，写代码守三条：

1. **Web 端玻璃不用实时 BackdropFilter**（每帧读背景，玻璃按钮一多就掉帧），统一用 `lib/widgets/glass_surface.dart` 的静态霜面方案；移动端原生仍保留真模糊，同一套代码不用写分支。
2. **按钮样式只改 `AppButton`**：底色已统一为 85% 婴儿蓝细磨砂玻璃，按压/拖拽形变与果冻回弹为加强档；返回键白边收细收柔（`rimWidth`/`rimStrength`）；按钮现在固定高度，放进 `Scaffold.bottomNavigationBar` 也不会撑满整屏（有回归测试守着）。
3. **所有 web 命令都带 `--no-web-resources-cdn`**（run / build 都要），否则国内网络白屏。



## 2. 在环境内联调（没有本地后端，App 直连云开发环境）

> 所有人都默认连**演示环境**；谁想随便造数据，就用自己的腾讯云账号建一个独立开发环境（见 2.3），数据、实验随便来。本节按「默认怎么联调 → 自己的环境怎么搭 → 每次改完怎么自检」的顺序看。

### 2.1 默认：演示环境（所有人）

- 不改任何配置，`flutter run` 起来就是演示环境（地址在 `lib/utils/app_constants.dart`，只有队长能改）。
- 联调方式 = **双账号互相操作**：A 发 → B 看；改完已读/送达/绑定类逻辑，两个账号各操作一遍，确认双方看到的状态一致。
- 演示环境规矩：
  - 只用 App 正常操作（发留言、发信、绑定），**不碰控制台、不部署云函数、不删集合数据**；
  - 测试数据用测试手机号，不存真实信息。

### 2.2 前端连到自己的开发环境（改了后端或要造数据后自测）


flutter run -d edge --no-web-resources-cdn --dart-define=CLOUD_BASE_URL=https://<你的环境域名>

不要改 `app_constants.dart`——默认地址永远指向演示环境，切环境只用编译参数。

### 2.3 搭自己的开发环境 lome-dev-<你的名字>（人人可建，一次性约 20 分钟）

> 每个队友都可以用自己的腾讯云账号建独立环境，数据、实验、压测随便造，**代码照样走 PR**；演示环境是共用的，不许拿它做实验。

**建环境**

1. 用**你自己的腾讯云账号**创建环境，命名建议 `lome-dev-<姓名缩写>`：地域 `ap-shanghai`、按量计费、设 10 元预算告警（足够整个开发期）。
2. 在控制台开通「HTTP 访问服务」，记下默认域名。
3. 本机装好 CloudBase MCP（与 Qoder 同一套），用**你自己的账号**登录，执行 `node tools/cloudbase-mcp-client.js status`，确认 `auth_status: READY`。

**一条命令部署**


cd cloudbase
LOME_ALLOWED_ENVS=<envId> LOME_GATEWAY_DOMAIN=<域名> node tools/slow-letter-cloud.js deploy <envId>


脚本会自动完成：9 个集合创建 + ADMINONLY 权限、全部 37 个云函数部署、缺失的 `JWT_SECRET` / `LETTER_MASTER_KEYS` 自动生成（明文不打印不落盘）、慢信维护函数定时触发器、33 条 HTTP 网关路由（`auth: false`，鉴权在函数内）。

- 重复执行即增量更新；中途失败可用 `deploy <envId> <函数名>` 从该函数续部署。
- 域名能自动识别时可省略 `LOME_GATEWAY_DOMAIN`；识别失败按报错提示补上即可。


LOME_ALLOWED_ENVS=<envId> node tools/smoke-slow-letters.js <envId>


慢信全链路冒烟（合成数据、自动清理），再用 App 手动过一遍：`666666` 登录 → 双账号绑定 → 发留言 → 发信；前端按 2.2 连过去。

> 每个环境的数据和密钥完全独立：演示环境里的账号在新环境不存在，要重新用 `666666` 登录并重新绑定测试账号。


**红线**

- 演示环境只读不写（控制台配置与部署只有队长）；自己环境的密钥只存在于该环境云函数变量，不进仓库、不在群里发明文。
- 集合结构、接口路径的实验性改动，合入 `main` 前先更新 `docs/api-contract.md`。
- 云函数部署权限：演示环境只有队长；个人开发环境只有环境主人（谁建谁部署）。

### 2.4 每次改完代码的联调自检（提交 PR 前必做）

1. 双账号互发/互看一遍：已读、未读、送达时间跟真实操作一致；
2. 停掉网络或后端，点一次按钮：有失败提示、不白屏、不重复提交；
3. 提交类按钮连点 3 次：只成功一次、只弹一次提示。




### 3.3 依赖顺序

1. 全员：环境跑通 → 走查记账（第 1 节）；
2. 大三-B 先收口基础件（`/gallery` 定稿，约 1–2 天）；其他人这期间先在Qoder CN 开对话，搭环境，把项目传到工作区、不动 UI 代码，避免样式返工；
3. 基础件定稿后，大二-A / B / C **并行修各自模块**，只动自己文件；
4. 每完成一件就提 PR、@reviewer，不攒大 PR；队长统一合并，合完大家 `git pull --rebase origin main`。



## 4. 开工前必读的三份文件

1. OWNERS.md — 你的模块、你的文件、共享文件禁改清单、完成定义（DoD）。
2. docs/api-contract.md— 接口路径/参数/错误码。**页面里不准自己发明接口路径。**
3. 组件预览页 `/gallery` — 按钮、提示、弹窗、三态占位只用这里展示的基础件。（待维护）



## 5. 用 Qoder 干活：prompt 怎么写

AI 不知道项目规矩，你不说它就乱来。三条铁律：

1. 先给上下文：每个任务开头让它先读 `OWNERS.md` + `docs/api-contract.md` + 你要改的文件，再动手。
2. 一次只做一件事：一个 prompt 只改一个交互点，禁止「顺便帮我优化一下」。
3. 明确禁区：不许动共享文件、不许加依赖、不许内联接口路径、不许新造颜色和字号、不许自己改后端。

### 模板 A：改现有页面（最常用，直接复制改内容）

告诉agent
你是 LOME 项目的开发。先读 OWNERS.md、docs/api-contract.md 和
lib/pages/message_board_page.dart，再开始。

任务：修复「进入留言板列表时，所有留言自动变成已读」的问题。
要求：
- 只改 message_board_page.dart 和 message_detail_page.dart（我负责的文件）
- 不改 lib/main.dart、app_constants.dart、api_service.dart、styles/*
- 已读只能由「打开某一条详情」触发，列表页不得标记已读
- 提示用 AppToast，弹窗用 AppDialog，按钮用 AppButton（lib/widgets/app_*.dart）
- 不新增依赖，不改后端
完成后告诉我：改了哪些文件、每处为什么改、我该怎么手动验证。

### 模板 B：新建页面 / 组件


先读 OWNERS.md、lib/widgets/app_*.dart、lib/pages/dev/app_gallery_page.dart，
风格参考 lib/pages/slow_letter_editor_page.dart。

任务：新建「使用说明」底部弹层 lib/widgets/usage_guide_sheet.dart。
要求：
- 只提供一个入口：showUsageGuide(context, title, items)
- 颜色/文字/动效只用 AppColors / AppTextStyles / AppMotion
- 不写死字号和色值，不用第三方弹层库
- 结构简洁：标题 + 逐条说明 + 关闭按钮

### 模板 C：修 Bug（先定位，后改代码）


现象：……
复现步骤：1. …… 2. …… 3. ……
期望：……
实际：……

这一轮只做定位：读相关文件，输出原因假设和证据（文件:行号），不要改代码。
我确认后你再修。

### Qoder 使用习惯（比 prompt 本身更重要）

- 一个任务开一个新会话，别在一个会话里连续干三件不相干的事。
- 重要改动先让它出方案（plan），你确认后再让它写代码。
- **AI 生成的每一行 diff 你都要看懂**；看不懂就让它解释，解释完还不懂就不合并。
- 报错时把**完整报错**粘给它，别只说「跑不起来」。
- VS Code 内置助手同理，把模板里的路径换成 `@文件` 引用即可。


## 6. 文件树：每个文件是干嘛的

### 6.1 前端 `lib/`


lib/
├── main.dart                 # 入口 + 命名路由表（共享文件，只有队长改）
├── gallery_main.dart         # 组件预览独立入口：flutter run -t lib/gallery_main.dart
│
├── pages/                    # 所有业务页面，平铺（不分子目录，按文件名认领）
│   ├── login_page.dart             # 手机号+验证码登录
│   ├── welcome_guide_page.dart     # 绑定引导：生成绑定码 / 输入对方的码
│   ├── bind_success_page.dart      # 绑定成功页（待做动画改造）
│   ├── home_page.dart              # 首页：模块导航中枢、退出登录
│   ├── calendar_home_page.dart     # 日历主页：月视图、日详情、重要日
│   ├── add_record_page.dart        # 新增/编辑日历记录
│   ├── add_plan_page.dart          # 新增/编辑日历规划
│   ├── weekly_report_page.dart     # 本周统计页
│   ├── message_board_page.dart     # 留言板列表
│   ├── message_detail_page.dart    # 留言详情 + 回应 + 大图查看
│   ├── message_editor_page.dart    # 写/编辑留言
│   ├── slow_message_home_page.dart # 慢信主页（信箱入口）
│   ├── slow_letter_editor_page.dart# 写信（最长文件，1789 行，改动小心）
│   ├── my_letters_page.dart        # 我的信件列表
│   ├── slow_letter_open_page.dart  # 拆信动效 + 阅读
│   ├── envelope_preview_page.dart  # 信封样式预览
│   ├── Profile_Page.dart           # 个人信息（历史命名，大写 P，别重命名）
│   ├── settings_page.dart          # 设置页
│   └── dev/app_gallery_page.dart   # 组件预览页（新组件先在这里加样例）
│
├── services/                 # 所有网络请求只写在这里
│   ├── api_service.dart            # HTTP 封装：拼头、带 Token、统一解析（共享文件）
│   ├── auth_service.dart           # 验证码、登录、绑定码、解绑、用户信息
│   ├── message_service.dart        # 留言板 7 个接口
│   ├── slow_letter_api.dart        # 慢信全部接口 + 附件上传
│   ├── letter_store.dart           # 慢信本地草稿的加密存储
│   └── cloudbase_service.dart      # 遗留代码，全项目无引用，不要学它
│
├── models/                   # 数据模型（改字段影响所有调用方，属共享文件）
│   ├── api_response.dart           # 统一响应 {code, message, data}
│   ├── calendar_models.dart        # 记录/规划/重要日/日详情
│   ├── message_model.dart          # 留言与回应
│   └── user_model.dart             # 用户信息
│
├── styles/                   # 设计令牌（共享文件）
│   ├── app_colors.dart             # 唯一色板：暖白底、低饱和粉、状态色
│   ├── app_text_styles.dart        # 字号/字重/间距（spacingXS~XL）
│   ├── app_theme.dart              # 主题与渐变（历史文件）
│   └── app_motion.dart             # 动效时长与曲线令牌
│
├── utils/                    # 工具（app_constants 是共享文件）
│   ├── app_constants.dart          # baseUrl + 接口路径常量（共享文件）
│   ├── validators.dart             # 手机号/输入校验
│   └── app_fonts.dart              # 字体辅助
│
├── widgets/                  # 公共组件
│   ├── app_button.dart             # ★ 全 App 唯一按钮（4 样式 × 3 尺寸）
│   ├── app_toast.dart              # ★ 唯一轻提示
│   ├── app_dialog.dart             # ★ 唯一弹窗（删除/解绑用 destructive）
│   ├── app_state_view.dart         # ★ 加载/空/失败 三态占位
│   ├── app_network_image.dart      # 带加载/失败占位的网络图
│   ├── elastic_button.dart         # 旧按钮（逐步被 AppButton 替代）
│   ├── pressable_button.dart       # 旧按钮（同上）
│   ├── rounded_action_button.dart  # 旧按钮（同上）
│   ├── envelope_template.dart      # 信封模板绘制
│   ├── feature_nav_item.dart       # 首页功能入口卡片
│   ├── info_card.dart              # 信息卡片
│   └── login/                      # 登录页专用组件（倒计时按钮、登录按钮）
│
├── config/env.dart           # dotenv 读取封装（尚未接入启动流程，先别用）
```

**放代码的决策规则：**

| 你要做的事 | 放哪里 |
| --- | --- |
| 新页面 | `lib/pages/<模块>_<名字>_page.dart`，路由找队长加 |
| 页面要调新接口 | 先改 `docs/api-contract.md`，路径常量找队长加，调用写 `lib/services/` |
| 公共小组件 | 先问大三-B / 队长，统一放 `lib/widgets/app_*.dart` |
| 只在一个页面用的局部组件 | 放该页面文件内部（私有 Widget），不要污染 `widgets/` |

### 6.2 后端 `cloudbase/`（前端同学了解即可，不要改）

cloudbase/
├── functions/            # 37 个云函数；你看到的 common.js / slow_letter_*.js 是部署副本
├── test/                 # 21 个后端测试，npm test 运行
├── tools/                # 部署与一致性校验脚本
└── package.json          # npm test / check:common / check:letters

后端规则：**前端同学只在 PR 描述里引用 api-contract 的接口，不改云函数、不部署。**

### 6.3 其他
| `docs/api-contract.md` | 接口契约（新增接口先改它） |
| `docs/calendar_api.md` | 日历模块历史字段文档 |
| `docs/dev_log/`、`daily-logs/` | 开发日志（了解项目历史） |
| `assets/images/` | 图片资源（约 47 MB，加图前先问队长） |
| `test/` | Flutter 测试（当前不可用，别在这浪费时间） |

## 7. PR 标准（不合格会被退回）

### 7.1 分支与提交


git checkout main && git pull --rebase origin main
git checkout -b feat/message-board-read-fix   # 命名：feat/<模块>-<内容>
git add lib/pages/message_board_page.dart ... # 只加自己改的文件
git commit -m "fix: 留言板进入列表不再自动标已读"

- 一个 PR 只做一件事，diff 建议 ≤ 400 行（大页面拆成多个 PR）。
- commit message 前缀：`feat:` 新功能 / `fix:` 修 bug / `docs:` 文档 / `style:` 样式 / `refactor:` 重构。
- 不直接 push `main`；不对 `main` force push。

### 7.2 提交前自检（缺一项就会被退回）

1. `dart format` 只格式化你改过的文件；
2. `flutter analyze` **不允许新增 error**（全仓存量 409 条告警不用管，但你的文件不能变多）；
3. 自己当用户走一遍：主流程 + 空态 + 加载 + 失败 + **连点 3 次**（不重复提交、不重复弹窗），即 2.4 的联调自检；
4. 截图或录屏 1 段，附在 PR 里。



##7.4 流程

1. 推分支 → GitHub 提 PR → 群里发链接 @reviewer（默认队长，涉样式加 @大三-B）；
2. reviewer 1 天内反馈；修改**追加新 commit**，不要 force push；
3. 评审通过后由队长合并（squash），你本地切回 main 拉最新。

## 8. 常见坑（每一条都真实发生过）

1. 别提交 `.env`、密钥、`node_modules/`；克隆后如果后端测试报缺依赖，先 `cd cloudbase && npm ci`。
2. 演示环境是共用的，不要在里面写真实手机号 / 真实照片 / 真实聊天内容。
3. `flutter analyze` 有 409 条存量告警，只看自己文件新增的，不要顺手大改别人的文件。
4. 不要动验证码后门 `666666`（队长统一排期处理）。
5. 演示环境不要自己部署云函数（演示环境部署只有队长做）；你自己建的环境按第 2.3 节操作，谁建谁部署。
6. AI 生成的接口路径 / 字段，必须对照 `docs/api-contract.md`；契约里没有的，停下来问队长，不要先写。
7. 页面里禁止直接写 `/api/v1/...`、`Colors.pink`、`fontSize: 14`、`SnackBar`——一律走常量、令牌和基础件。
8. 慢信编辑器 1789 行、日历主页 1360 行，改动前先让 AI 读完整文件再定位，不要盲改。
9. 用 ZIP 方式拿代码的同学：动手前先确认和 `main` 同步（找队长要最新 ZIP），否则你的改动会基于旧代码；能装 Git 后尽早切到 clone 流程。

9. 遇到问题找谁


| 环境装不上、Flutter 跑不起来、clone 失败 | 群里问，队长帮看 |
| 接口字段、路由、共享文件改动 | 队长 |
| 按钮/弹窗/提示样式、组件预览页 | 李卓 |
| 慢信业务 |岳英昊 |
| 留言板业务 |范嘉博 |
| 设置/个人信息/引导页 | 申金玄|
| 个人开发环境怎么建、部署脚本报错 | 先看第 2.3 节，再问后端队友 |

> 判断标准永远回到这句话：你自己作为用户，用着丝滑吗？有多余的东西吗？方便有用吗？不合格就别提 PR。
