# 主页新场景（Figma「主页面 9」）图层清单与素材规范

> 对应页面：`lib/pages/home_scene_page.dart`，正式路由 `/home`（登录 / 引导 / 绑定成功后都落到这里）；预览别名 `/home_scene`，旧主页暂留 `/home_old` 备对照。
> 本文记录当前已接入的图层、画布坐标换算规则、角色命名、SVG 归一化处理，以及还没到位的素材，
> 后续每批素材按同一规则往里叠即可。

## 1. 画布与缩放

- 设计画布 = **680 × 1491**（量自效果图画框，Figma 导出的 SVG 是 1x，画框是它的 **0.525** 倍）。
- 所有图层用画布坐标 `Positioned(left, top, width, height)` 叠在 `Stack` 里，
  `width = svgW × 0.525`，`height = svgH × 0.525`。
- 整幅画布再统一等比缩放：手机竖屏比例（宽高比 < 0.58）画布保持 680 宽、`BoxFit.cover` 铺满裁切；
  更宽的视口**不再 contain 留蓝边**，而是把画布加宽到视口比例
  （`HomeSceneBackground.widthForAspect(aspect) = max(680, aspect × 1491)`），再 `BoxFit.cover`
  整幅铺满（画布比例 == 视口比例，无裁切无留边）。加宽后的锚定规则：岛面 `BoxFit.fill` 横向延展铺满、
  三颗星与远景山体随中心偏移 `dx = (画布宽 − 680) / 2`、松树与白云贴左不偏移；
  主页前景（角色 / 篝火 / dock / 顶栏胶囊 / 齿轮）统一 `left + _dx` 居中，**热区椭圆仍用 680 基准坐标**
  （hitTest 闭包加的是 base left，随 widget 一起平移）。阈值 0.58 沿用竖屏 cover 的判定。
- 注意：`Scaffold.body` 给的是松约束，`FittedBox` 外面必须先套 `SizedBox.expand` 撑满视口，
  否则 `FittedBox` 会先把自己缩成等比内接矩形，`cover` 退化成四周留黑边。

## 2. 已接入图层（自底向顶）

| # | 图层 | 资源 | 源文件（Figma） | 画布 left, top | 画布宽, 高 | 备注 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 深夜空底 | —（`ColoredBox`） | 背景 fill | 0, 0 | 680, 1491 | `AppColors.homeNight` #070941 |
| 2 | 星星 ×3 | `assets/scene/home/star.svg`（54×47） | Star 3 | (558, 234) / (314, 278) / (514, 432) | 28.35, 24.675 | 同一颗星复用三次，`AppColors.homeStar` #FFEA00 |
| 3 | 远景山体 | `assets/scene/home/mountain.svg`（747×1435） | 背景 · 小雪山 | 290.9, 460.8 | 392.2, 753.4 | 含山体 #435E87、白雪花帽、山腰小云（白 0.8 透明度） |
| 4 | 小岛 | `assets/scene/home/island.svg`（1299×1173） | Group 4 | 0, 878 | 682.0, 615.8 | 白色雪坡 + 底部暖沙 #DBC8BF，压住山脚 |
| 5 | 后景松树（深） | `assets/scene/home/tree_back.svg`（379×972） | Group 3 (1) | -0.66, 454.2 | 199.0, 510.3 | 左侧被画框裁掉，右下被前景树遮盖 |
| 6 | 前景松树（亮） | `assets/scene/home/tree_front.svg`（509×790） | Group 3 | -2.98, 535.0 | 267.2, 414.8 | 遮住后景树的一部分 |
| 7 | 左侧白云（Flutter 慢飘） | `assets/scene/home/cloud.svg`（216×145，单 path 白 80%） | cloud.svg | -10, 624.2 | 136.08, 91.35 | 相对 _k 再放大 1.2×；左缘被画布裁掉一小截。`_DriftingCloud`：12s 周期正弦漂移 ±6 / ±1.8 画布单位，`RepaintBoundary` 光栅化一次只挪图层 |
| 8 | 篝火（Rive） | `assets/rive/fire.riv`（画板 480×480） | 火堆 (2).svg | 348.6, 894.6 | 252, 252 | 常燃摇曳；点按切换点燃/熄灭（熄灭冒烟、再点复燃）；角色被 pet 时火苗 cheer 上窜呼应。见 2.3 |
| 9 | user2 小鸡（Rive） | `assets/rive/user2.riv`（画板 377×394） | Frame (1).svg | 画面槽位 190, 717（RiveCharacter 方框 185.54, 717） | 197.9, 206.9（方框 206.85×206.85） | 已接入 Rive：点按 pet（笑眼 + 抬右翅连挥）、按住 isHeld 压扁回弹、拖动 drag；热区见 2.2 |
| 10 | user1 小海豹（Rive） | `assets/rive/avatar.riv`（画板 500×500） | Frame.svg | 画板左上 339.65, 724.6（方框同） | 画板 191.68×191.68 | 已接入 Rive。avatar.riv 是旧导出（内容与 user1.svg 略异），按可见内容高度对齐旧槽位并中心对齐，可见内容画布 x 391.0–509.9、y 754.5–909.4；热区见 2.2 |
| 11 | 汤圆 · 智能体（Rive） | `assets/rive/tangyuan.riv`（画板 187×118） | 汤圆 (1).svg | 画面槽位 530, 767（RiveCharacter 方框 530, 748.89） | 98.2, 62.0（方框 98.175×98.175） | 悬浮在雪山前；已接入 Rive：点按 pet 跳起 + 笑眼、按住 isHeld 压扁回弹、拖动 drag；热区见 2.2 |
| 12 | 底部玻璃 dock 背板 | Flutter 装饰（`_FrostedPanel`），参考 `assets/scene/home/dock_bg.svg` | 导航栏背景.svg | 42.5, 1348.5 | 582, 105 | #E6E6E6 20% 填充 + 1px 白 30% 亮边 + #AFC5AE 50% 下投影（dy 4.2，只画在胶囊外侧，对应 SVG `filter` 的 drop-shadow）。见 4.1 |
| 13 | 四个主功能入口 | `assets/scene/home/nav_calendar.svg` / `nav_message_board.svg` / `nav_slow_letter.svg` / `nav_coread.svg`（各 67.2×67.2） | 日历 (1).svg / 留言板 (1).svg / 慢信 (1).svg / 共读 (3).svg | 日历 (103, 1368) / 留言板 (239, 1368) / 慢信 (375, 1368) / 共读 (504, 1366) | 67.2, 67.2 | 128×128 SVG × 0.525；触控热区放大到 84×84 居中；点击见 2.1 |
| 14 | 左上用户名胶囊 | —（Flutter 组件，复用旧主页入口） | 效果图 | 49, 61 | 291, 95 | 白 18% 玻璃胶囊 + 1px 白 12% 亮边；头像 67 灰圆 #D9D9D9；昵称 26px w400（默认 `USERNAME`，登录后取 `AuthService.getUserInfo()`）；点击 → `ProfilePage(isBound)` |
| 15 | 右上齿轮 | `assets/images/settings_icon.png`（500×500，图形本体 405×400） | 效果图 / 旧主页 `settings_icon.png` | 532.3, 63.7（显示框 92.6×92.6，图形本体 75×74 落在 541, 73） | 92.6, 92.6 | 点击 → `SettingsPage` |

### 2.1 底部四个入口的行为（与旧主页一致）

| 入口 | 跳转 |
| --- | --- |
| 日历 | `CalendarPage`（`calendar_home_page.dart`） |
| 留言板 | `MessageBoardPage` |
| 慢信 | `SlowMessageHomePage` |
| 共读 | 未开发，`AppToast.info('共读开发中')` |

所有入口用 `PressableScale`（按下缩小、松手弹簧回弹、真机轻震动）；导航用 `Navigator.push(MaterialPageRoute)`，模块页左上返回键回到场景。

### 2.2 角色（Rive）的接入方式

三个角色用 `RiveCharacter`（`lib/widgets/rive_character.dart`，画板 `Artboard 1` / 状态机 `State Machine 1`）替换了原静态 SVG 占位（`assets/characters/*.svg` 不再被主页引用，文件保留）：

- **摆位**：`RiveCharacter` 在 `size×size` 方框里按 `Fit.contain` 居中画板，所以方框边长 = 画板长边 × 0.525，
  左上角 = 槽位左上角 − 居中留白。user2 方框 (185.54, 717) 206.85；汤圆方框 (530, 748.89) 98.175。
  小海豹 `avatar.riv` 是旧导出（画板 500×500，内容盒 310×404 px，与 `user1.svg` 的 219×295 略异），
  按内容高度 154.875（= 295×0.525）对齐旧槽位并中心对齐：缩放 t = 154.875/404 = 0.383354，
  方框 (339.65, 724.6) 191.68；可见内容画布 x 391.0–509.9 / y 754.5–909.4（旧 SVG 为 393.0–507.9 / 754.5–909.4）。
- **热区**：`RiveCharacter.hitTest` 回调（内部 `_HitRegion` 命中过滤层）把可点范围收成可见轮廓的椭圆
  （轮廓包围盒各边 +4%，画布坐标）：user2 心 (290.80, 824.36) rx 60.06 ry 82.17；user1 心 (450.44, 831.94)
  rx 61.80 ry 80.53；汤圆 心 (579.09, 798.24) rx 48.32 ry 28.12。三个椭圆互不相交（user2 与 user1 的方框
  重叠约 53 宽的竖条是透明留白），点空白处不会误触，也不会被相邻角色的方框抢走点击。
- **交互**：点按 → `pet` + 轻震动；按住 → `isHeld`；左右拖 → `drag`。语义标签：`user2 黄色小鸡` / `user1 小海豹` / `汤圆 智能体`。
- **与篝火联动**：任一角色收到 `pet` 时，页面经 `GlobalKey<RiveCampfireState>` 调 `cheer()`，火苗上窜回弹一次（熄灭时忽略）。

### 2.3 篝火（Rive）的接入方式

`RiveCampfire`（`lib/widgets/rive_campfire.dart`）+ Rive 工程 `rive/fire/scene.rml` → `assets/rive/fire.riv`
（画板 `Artboard 1` 480×480、状态机 `State Machine 1`，源 SVG 备份 `rive/fire/fire.svg`）：

- **状态机输入**：`lit` Boolean（默认 true）、`cheer` Trigger。单一 Fire layer：
  `Burn`（96f 循环摇曳）→`Extinguish`（36f 压扁渐隐）→`Out`（150f 循环，三团烟错峰上升淡出）→`Ignite`（42f 过冲复燃）→`Burn`；
  `Burn`/`Cheer` 上收 `cheer` trigger → `Cheer`（60f 上窜回弹，峰值平台 f10–26）→ 回 `Burn`。
  **cheer 不做独立 layer**：实测 Web 运行时里后声明 layer 对「先声明 layer 也在 key 的对象」不生效，
  故 cheer 与 lit 同 layer，且 cheer 只 key 专属包裹枢轴 `cheer轴`（火焰整体的父节点，底部中心 250,386）。
- **烟团为手绘简单形状**（三个 Ellipse，冷灰 #9EA3AB / #A8ADB5 / #B2B7BF，透明度峰值 0.85/0.78/0.72），
  未用 `rive illustrate`（不花积分）；石头/圆木顶点逐字转录自源 SVG。
- **交互**：点按篝火 → `toggle()` 切换 lit（轻震动）；`setLit(bool)` / `isLit` / `onLitChanged` 供页面联动；
  `cheer()` 由角色 pet 触发。语义标签 `篝火`，value `燃烧中 / 已熄灭`。
- **热区**：与角色同一套 `_HitRegion` 椭圆收口（画布坐标）：心 (474.1, 1046.85) rx 97.0 ry 79.4
  （可见轮廓包围盒 +5%），顶 967.45 与小海豹热区底 912.47 留 55 空隙；方框其余透明部分点击穿透。
- **手势**：与 `RiveCharacter` 相同——`IgnorePointer` + `RiveHitTestBehavior.none` 关掉 Rive 自带命中
  （Web 上 PlatformView 会抢手势），点按唯一来源是外层 `GestureDetector`。

## 3. 角色命名（以 Figma 为准）

| 角色 | 身份 | 形象 | 静态资产 | Rive 工程 / 动效 |
| --- | --- | --- | --- | --- |
| **user1** | 用户一方（「我」） | 白色小海豹、浅黄领巾 | `assets/characters/user1.svg`（源 Frame.svg） | `rive/avatar/` → `assets/rive/avatar.riv`，**已接入主页**（pet 笑眼 + 招手 / drag / isHeld，见 `rive/avatar/AGENTS.md`） |
| **user2** | 用户另一方（对方） | 黄色小鸡、蓝围巾 | `assets/characters/user2.svg`（源 Frame (1).svg） | `rive/user2/` → `assets/rive/user2.riv`，**已接入主页**（契约同 avatar：pet 笑眼 + 抬右翅连挥，isHeld 按压回弹；Breathe 呼吸摆翅、Blink 眨眼） |
| **汤圆** | 智能体（agent） | 白色圆团 + 两只豆豆眼 + 两侧小气囊 | `assets/characters/tangyuan.svg`（源 汤圆 (1).svg） | `rive/tangyuan/` → `assets/rive/tangyuan.riv`，**已接入主页**（Rive 版新增淡粉色小嘴，形状复用小鸡的嘴 #F8BBD0；契约同 avatar：pet 跳起 + 笑眼，isHeld 压扁回弹；Breathe 气囊呼吸摆动、Blink 眨眼） |

> 早期草稿曾把小海豹叫「汤圆」、把智能体叫「毛球」，均已作废，一律以本表为准。

## 4. SVG 归一化（Figma 导出 → flutter_svg）

`flutter_svg` **不支持 `<mask>`**，所以下面两类导出写法做了等价改写：

- **内描边（`<use>` + `<mask>` 把描边裁到形状内部）的树层**：改写为
  「同一条 `<path>` 填色一次 + 再以 `fill="none"` 描边一次并挂 `clip-path="url(#clip_lN)"`」，
  三个 `<clipPath>` 放在 `<defs>` 里，路径与原稿一致。松树每层各一组。
- **小岛 mask 内描边**：改写为内缩 5 的椭圆描边（`rx/ry` 各 −5，`stroke-width="10"`，
  `#AFC5AE` 0.3 透明度），视觉与白岛边缘向内约 10px 的描边一致。
- **山体**：原稿山体上的旋转 `clipPath` 只用来裁负形，实测去掉后与原稿 0 差异，已移除该 `<g clip-path>` / `<defs>`。
- **角色 SVG**：三个角色均无 `<mask>`（user2 只有一个旋转的 `clipPath` 裁切框，flutter_svg 支持），按原样复制使用。
- **导航栏背景（`dock_bg.svg`）**：原稿是 `<rect #E6E6E6 20% rx100>` + 一个 `<filter>` drop-shadow（`#AFC5AE 50%`，dy 8，σ2，`feComposite out` 只留形状外侧）。
  `flutter_svg` 不支持 `<filter>`，所以背板改用 Flutter 装饰按同样数值绘制（1100×200 rx100 ×0.525 ≈ 577.5×105 r52.5，
  落位按效果图实测取 582×105 r52.5）：
  `_FrostedPanel` 负责填色 + 1px 亮边；`_OuterShadowPainter` 用 `saveLayer + BlendMode.clear` 把胶囊内部挖空，
  只画外侧投影（Flutter 自带 `BoxShadow` 会从 20% 透明玻璃底后面透出来，把底染成灰绿）。
  移动端叠加 `BackdropFilter` 真模糊；Web 端按 `GlassSurface` 约定跳过，保留静态霜面。
- **导航栏四个图标**：纯 path（无 mask/filter/clipPath），按原样复制使用。

原始导出文件留档在协作机 `C:/Users/l1513/Downloads`（背景 5 个 + 角色 3 个：Frame.svg、Frame (1).svg、汤圆 (1).svg），仓库内只放处理后的版本。

## 5. 未到的素材（效果图里已有、当前静态舞台上空着）

以下元素在效果图中存在，素材到位后继续按同一画布坐标叠入：

| 元素 | 归属 | 画布位置（约） | 建议做法 |
| --- | --- | --- | --- |
| 雪球（插在雪地的小棍） | 场景道具 | x 60–97, y 887–945 | SVG 叠层 |

（左侧白云、篝火已接入，见第 2 节 #7–#8；顶部用户名胶囊、右上齿轮、底部玻璃 dock + 4 图标见 #12–#15。）

角色资产规则见 `plans/006-style-charter.md`、`plans/007-motion-tech-spec.md`、`plans/008-agent-prompt-spec.md`；Rive 工程约定见 `rive/README.md`（待建）。

## 6. 预览与验收

- 本地构建（Web 预览禁 CDN 资源）：`flutter build web --no-web-resources-cdn`，再用静态服务器托管 `build/web`。
- 路由：`/#/home_scene`。
- 验收要点：三颗星位置、山体（雪帽 + 山腰云）、小岛上下两色（白坡 + 暖沙）、两棵松树前后遮挡关系与左侧裁切、
  三个角色（user2 小鸡在左 / user1 小海豹居中 / 汤圆悬浮在雪山前）位置与效果图一致。
- 角色验收：三个角色为 Rive 动效——点按各有 pet 反应（小鸡笑眼 + 抬右翅、小海豹笑眼 + 招手、汤圆笑眼 + 跳起），
  按住有按压反馈（压扁/回弹），点角色之间的空白处不触发任何反应（热区椭圆互不相交）。
- 云与篝火验收：左侧白云 12s 周期慢飘（不点击、不抢手势）；雪坡篝火常燃摇曳，点按熄灭（火苗压扁渐隐 +
  三团灰烟错峰上升）、再点复燃（过冲回弹）；点任一角色时火苗上窜呼应一次；点篝火方框内的空白处不切换状态。
- UI 验收：左上用户名胶囊（点头像/昵称进个人页）、右上齿轮（进设置页）、底部玻璃 dock 四个图标
  （日历 / 留言板 / 慢信 进对应页面，共读弹「共读开发中」），按下有缩放回弹反馈。

## 7. 功能页共用背景（背景层抽离）

主页场景的第 1–6 层（深夜空底、三颗星、远景山体、小岛、后景树、前景树）已抽成独立组件
`lib/widgets/home_scene_background.dart`（`HomeSceneBackground`），画布 680×1491、0.525 换算、
`aspect < 0.58 → 680 宽 cover / 其余加宽画布到视口比例后 cover` 的缩放规则与第 1 节完全一致；主页 `home_scene_page.dart`
只是把它作为 `Positioned.fill` 的第一层，再叠角色与 dock / 顶部入口（不再包含角色）。

**已换成该背景的功能页**（原背景图 / 白雾罩层已移除，Scaffold 底色统一 `AppColors.homeNight`）：

| 模块 | 页面文件 |
| --- | --- |
| 日历 | `calendar_home_page.dart`、`add_plan_page.dart`、`add_record_page.dart`、`weekly_report_page.dart` |
| 留言板 | `message_board_page.dart`、`message_detail_page.dart`、`message_editor_page.dart` |
| 慢信 | `slow_message_home_page.dart`、`my_letters_page.dart`、`slow_letter_editor_page.dart`、`slow_letter_open_page.dart`、`envelope_preview_page.dart` |
| 个人 / 设置 / 聊天 | `profile_page.dart`、`settings_page.dart`、`chat_page.dart` |

**不含**：旧主页 `home_page.dart`（已由 `/home` 让位，暂留 `/home_old`）、引导 / 登录页（`login_page`、`welcome_guide_page`、`bind_success_page`）、组件库 `dev/app_gallery_page.dart`。

**换底后的可读性微调**（不改全局色板，仅针对直接压在深蓝夜空上的前景）：

- `AppButton` 新增可选 `foregroundColor`：留言板标签页 / 「本周状态」/「写留言」、`AppStateView` 在深色背景上的「重试」按钮改白色前景。
- `AppStateView` 新增 `onDark`（默认 false）：`message_detail_page`、`slow_message_home_page`、`profile_page` 的状态占位直接落在夜空上时，文案改白 92%、重试按钮白字；落在白色雪坡 / 白卡片上的保持原深色字。
- `GlassBackButton` 默认深色箭头不变（`app_gallery_page` 的「深色箭头」样例仍有效）；`AppPageHeader` 以及日历 / 周报 / 规划 / 记录 / 聊天的独立返回键传 `iconColor: Colors.white`。
- 规划 / 记录页日期副标题 `#C9C0C6 → #887882`，箭头图标与输入框占位提示 `#C9C0C6 → #948892`；留言编辑 / 详情回应输入框占位提示 `AppColors.textHint → #948892`、计数 `12px` 改 `#887882`；聊天顶栏对方昵称 `#776B65 → 白`。

**已知遗留（待后续统一决策，本轮未动）**：

- 82% 白玻璃卡片（`AppCard` / `surfaceGlass` 与规划、记录、周报、日历的自绘卡片）透出背景后偏灰紫，树与山会隐约透进卡面。
- 日历 / 周报卡里的豆沙粉文字（约 #E?C?C? 系）压在灰紫卡面上对比度偏低（约 1.6–1.75），
  `envelope_preview_page` 信件编号与进度灰字压在夜空上约 4.5 属勉强可读；慢信首页说明卡正文约 2.8。
