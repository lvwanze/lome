# Rive 工程：从源码重建 .riv

主页、慢信和首次引导的 Rive 动画都以本目录各工程的 **RML 源码** 为准。
`assets/rive/*.riv` 是发布拷贝，App 只读它。改动画 = 改 `scene.rml` → 重建 → 覆盖发布拷贝，两步都要提交。

| 工程 | 发布拷贝 | 用途 | 输入契约 |
| --- | --- | --- | --- |
| `avatar/` | `assets/rive/avatar.riv` | 小白海豹 user1 | `pet` / `drag` / `isHeld` |
| `user2/` | `assets/rive/user2.riv` | 黄色小鸡 user2 | 同上 |
| `tangyuan/` | `assets/rive/tangyuan.riv` | 首页 `Artboard 1`（187 × 118），首次引导 `Guide`（680 × 1491） | 首页默认 7 个输入照旧。引导用 `Guide` → `Journey`，停稳时设 `page`（1–4）。第 2–4 页首次落定后分别在 0.65、0.20、0.35 秒触发 `speak`，依次招手、取暖、转圈 |
| `welcome/` | `assets/rive/welcome.riv` | 680 × 1491，雪岛、前景雪、双云、山与松树 | 第 2 页起持续使用 `SnowIsland` → `Soft`。`forest` 数字 0 只显示岛和雪，1 播放山林生长，2 直接显示长成的山林。静态布局复用入口为 `SnowIsland` → `Home`，独立雪层为默认 `Snowfall` → `Snow` |
| `fire/` | `assets/rive/fire.riv` | 首页和引导共用的篝火、暖光、游动火星与熄灭烟雾 | `lit` 布尔量控制熄灭和复燃，`cheer` 触发火苗上蹿。两个页面各用独立实例 |
| `letter/` | `assets/rive/letter.riv` | 慢信：信封合上/打开 + 封口贴揭下 + 信纸拉出（4 主题 × 4 封口贴 = 16 画板） | `peel` / `open` / `pull` / `reset`(trigger) |

引导页动效由范嘉博对接。背景工程需一起保留 `welcome/scene.rml` 和 `welcome/terrain/` 的四个分层源文件。跨页时序、锚点和验收见[首次引导接入说明](welcome/README.md)。

首页围炉复用上表中的角色、雪景和篝火。54 秒循环、交互入口和关键帧见[围炉工程说明](hearth/README.md)。`hearth/` 存放合成与动作编排源码，无需单独导出 `.riv`。

`letter/` 是多文件工程：`scene.rml` 放 4 个封口贴源画板（`封口贴-*`，isComponent）与「日子沉淀」主题 4 画板，
`themes/{寸不已,哲思,星星日}.rml` 各 4 画板；画板命名 `<主题>-<封口贴>`（封口贴序：小火苗/四叶草/栗子/糖屑纸杯蛋糕）。
状态机单 layer，trigger 链 peel→open→pull，`reset` 走 AnyState 回 Closed。
peel 按封口贴各有性格：火焰晃动飞走（源不透明度 0.75）、四叶草旋转飞走、栗子原地晃两下再飞走、蛋糕被咬两口（缩放阶跃）后消失。
信纸拉出后 App 用 Flutter 真信纸叠在 Rive 之上接管内容渲染。

`build/` 是本地编译产物与自检截图，已被各工程 `.gitignore` 忽略，不要提交。
各工程根下的 `*.svg` 是参考原稿（可用 `rive svg <file>` 转成可编辑 shapes），不参与编译。

## 1. 装 CLI（一次性）

```bash
curl -fsSL https://releases.rive.app/cli/install.sh | sh   # Windows 在 Git Bash 里跑
# 按提示把 ~/.rive/bin 加进 PATH，然后：
rive --version
rive doctor
```

本地重建的编译/自检（`--verify` / `--screenshot` / `--commands`）**不需要登录、可离线**；
但 `--publish` 要走 API 签名，**需要 `rive login` 一次**（免费账号即可，浏览器批准一下；
登录只用于签名，不会上传工程）。`rive push` / `illustrate` 本仓库约定不用（见下）。

## 2. 重建与发布

```bash
cd rive/fire                 # 或 avatar / user2 / tangyuan / letter / welcome
rive . --verify              # 只编译检查，不写 .riv；报错会 exit 1
rive . --publish             # local 默认：写 build/<工程名>.riv（需先 rive login 一次；无脚本时 unsigned）
cmp build/fire.riv ../../assets/rive/fire.riv   # 未改源码时应逐字节一致
# 改了源码并确认效果后：
cp build/fire.riv ../../assets/rive/fire.riv    # 覆盖发布拷贝，连同 scene.rml 一起提交
```

2026-12-17 实测：四个工程按上述流程重建，产物与仓库 `assets/rive/*.riv` 全部逐字节一致。
CLI 可能提示套餐水印（splash）：App 原生运行时实测无开屏水印，不影响验收，无需处理。

## 3. 改动画的规矩（各工程 AGENTS.md 摘要）

- **直接手写编辑 `scene.rml`**；绝不写/跑生成 .rml 的脚本（会丢 id 和编辑器里的手改）。
- 每次编辑后 `rive . --verify` + `rive inspect . --summary`，并读输出确认请求的效果真的在。
- 看效果用 `rive . --screenshot --advance=1` 或 `rive . --commands`（无头自检）；
  `rive .` 预览窗只在用户要求看的时候开。
- **不要 `rive push`**（上传到个人 Rive 云账号）；`rive illustrate` 花 agent 积分，用前先说明。
- 类型/属性名拿不准就 `rive schema <Type>` / `rive docs <topic>`，不要凭记忆猜。

## 4. 已知坑

- **Web 运行时跨 layer 失效**：后声明的 layer 对「先声明 layer 也在 key 的对象」的 key 不生效
  （CLI native 却生效）。所以篝火的 cheer 与 lit 同在单个 Fire layer，且只 key 专属包裹枢轴 `cheer轴`。
  详见 `docs/home-scene-spec.md` §2.3。
- Web 端点击 Rive 画板会被 PlatformView 抢手势：Flutter 侧一律 `IgnorePointer` 包 `RiveWidget`，
  热区用 Flutter 椭圆判定（坐标见 spec）。
- flutter_svg / vector_graphics 不支持 `<mask>` / `<filter>`：Figma 导出带这些的要等价改写（spec §4）。
