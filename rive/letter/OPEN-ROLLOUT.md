# 慢信开信动画补齐操作手册（按「寸不已-糖屑纸杯蛋糕」定稿推广到其余 15 个画板）

> 面向：接手补齐 16 个开信动画的队友。
> 目标：把 k8（寸不已-糖屑纸杯蛋糕）已验收的「翻盖式 Open + 1050 长信纸」推广到其余 15 个画板，删掉临时预览监听，发布出一份 16 画板齐全的 `assets/rive/letter.riv`。
> 唯一参考实现：`rive/letter/themes/寸不已.rml` 中 id 前缀 `8:` 的画板（k8）。**不要自创新做法，照抄 k8 改 id 前缀与主题色。**

---

## 0. 验收口径（做完必须全满足）

1. 16 个画板（4 主题 × 4 封口贴）都能走完 `peel → open → pull → reset` 全链路，无报错、无残影。
2. Open 为**翻盖式**：前盖绕顶部铰链竖直翻起（scaleY 1→−1），翻到一半换背面浅色；打开后信纸露出、可拉出。
3. 信纸为 **1050 长纸**：合上时折叠（scaleY≈0.6667），Pull 时展开到 1 并上移露出全文。
4. 合上 / 打开 / 拉出三个停留态干净：不该看见的面 opacity=0，层级不穿帮。
5. `rive . --verify` 与 `rive inspect . --summary` 通过；16 画板、每画板 1 个状态机、4 个 trigger 齐全。
6. 所有 `TEMP-PREVIEW` 注释块删除（scene 16 处行、寸不已 4 处行）。
7. 发布后 `assets/rive/letter.riv` 与 `build/letter.riv` 一致；真机 / 真浏览器演示页四按钮可交互。

---

## 1. 资源清单（改什么文件、用什么资源）

| 资源 | 路径 | 说明 |
|---|---|---|
| 参考画板 k8 | `rive/letter/themes/寸不已.rml` L428–612 | 唯一照抄源 |
| 日子沉淀 k1–4 | `rive/letter/scene.rml` | 纸仍 700，需加长 |
| 寸不已 k5–7 | `rive/letter/themes/寸不已.rml`（前缀 5/6/7） | 纸已 1050，仅缺翻盖节点+旧 Open |
| 哲思 k9–12 | `rive/letter/themes/哲思.rml` | 纸仍 700 |
| 星星日 k13–16 | `rive/letter/themes/星星日.rml` | 纸仍 700 |
| 封口贴组件 | `scene.rml` 内 artboard `91:1/92:1/93:1/94:1`（ComponentAsset `91:6…94:6`） | 各画板用 `NestedArtboard artboardId="9X:1"` 引用，**不要复制封口贴本体** |
| 信纸 / 信封 SVG | `assets/letter/{envelope,paper,seal}/` | 设计源，Rive 内已重绘为矢量，一般不用动 |
| 发布产物 | `build/letter.riv` → `assets/rive/letter.riv` | `rive . --publish` 后 cmp/cp |
| Web 演示页 | `lib/pages/dev/letter_rive_demo_page.dart`，路由 `#/letter-demo` | 四按钮验收用 |
| Web runtime 补丁 | `web/rive33/wasm/rive_native.{js,wasm}` | 修 Chrome/Edge 159 灰屏，见 §7 |

画板命名 = `主题-封口贴`，如 `寸不已-糖屑纸杯蛋糕`。id 前缀对照：k1–4=`1/2/3/4`（scene），k5–8=`5/6/7/8`（寸不已），k9–12=`9/10/11/12`（哲思），k13–16=`13/14/15/16`（星星日）。**下文用 `N:` 代表目标画板前缀。**

---

## 2. 实现原理（为什么这么做）

### 2.1 翻盖 = 绕顶铰链的 scaleY 镜像，不是 rotation
- `前盖轴` 放在 `(697, 2)`＝信封顶边铰链；内层再套一个 `(-697,-2)` 的补偿 Node，使几何回到原位。
- Open 里对 `前盖轴` 的 **scaleY（propertyKey 17）** 做 `1 → −1`（frame 0→36，cubic `.42,0,.58,1`），即绕顶边竖直镜像翻起。**rotation 保持 0。** 旧做法（rotation 0→+1.5708 淡出 + 后盖 −1.5708→0 淡入）已废弃，见 k6 旧 Open `寸不已.rml L247–258`，不要沿用。
- 翻到一半（frame 18）做**换面**：`前盖`(正面深色) opacity 1→0，`前盖反`(背面浅色) 0→1，两者同路径同位置，只换填充色，模拟纸的背面。
- 打开停留态不用镜像的前盖，而用独立的 `翻盖背轴`：静态 `scaleY=-1, opacity 0→1`，浅色填充。它在子级顺序里**排在 `信纸轴` 之后**，保证翻起的盖子压在信纸上面、又不挡住拉出的纸。
- `后盖轴` 全程 opacity=0（保留节点但永不显示）。

### 2.2 长信纸折叠
- `信纸` Rectangle `950×1050 corner40`。
- 合上 / 打开停留：`信纸轴` y=402、scaleY=0.6667（≈700/1050，视觉等价旧短纸）。
- Pull（60 帧）：y `402→−520`、scaleY `0.6667→1`，纸边上升边展开。
- Pulled 停留：y=−520、scaleY=1。
- 因此 **Rectangle height 必须=1050** 与 0.6667 配套；只改其一会导致纸长度错乱。

### 2.3 propertyKey 速查
`13=x, 14=y, 15=rotation, 16=scaleX, 17=scaleY, 18=opacity`。

### 2.4 状态机（所有画板已一致，不用改结构）
单 layer `Letter`；trigger `peel/open/pull/reset`；链 `Closed→(peel)→Peel→(exit100)→Peeled→(open)→Open→(exit100)→Opened→(pull)→Pull→(exit100)→Pulled`；AnyState→(reset)→Closed duration12 earlyExit。**Web 跨 layer 的 key 有 bug，禁止加第二层。** 只需改各 `LinearAnimation` 内容，SM 节点/transition 不动。

### 2.5 子级绘制顺序（k8，务必保持）
`封口贴轴 → 前盖轴(前盖+前盖反) → 合上正文 → 前兜 → 信纸轴 → 翻盖背轴 → 内衬 → 后盖轴`。
插入新节点时严格按此顺序：`前盖反` 紧跟 `前盖` 之后（同在前盖轴内层 Node 里）；`翻盖背轴` 插在 `信纸轴` 之后、`内衬` 之前。

---

## 3. 现状分层（哪些已做、哪些缺）

| 画板 | 纸 1050 | 折叠 0.6667 | 前盖反/翻盖背轴 | Open 翻盖 | TEMP-PREVIEW |
|---|---|---|---|---|---|
| k8 寸不已-蛋糕 | ✅ | ✅ | ✅ | ✅ 定稿 | 4 行（删） |
| k5–7 寸不已其余 | ✅ | ✅ | ❌ 缺 | ❌ 旧 rotation | 无 |
| k1–4 日子沉淀 | ❌ 700 | ❌ | ❌ 缺 | ❌ 旧 | 16 行（删） |
| k9–12 哲思 | ❌ 700 | ❌ | ❌ 缺 | ❌ 旧 | 无 |
| k13–16 星星日 | ❌ 700 | ❌ | ❌ 缺 | ❌ 旧 | 无 |

---

## 4. 逐文件步骤

### 4.A 寸不已 k5–7（`themes/寸不已.rml`，前缀 5/6/7）
纸与折叠已就绪，只补节点 + 换动画。
1. **加 `前盖反`**：照抄 k8 `L448–459`，插到该画板 `前盖`(N:22) 之后、同在内层 Node 内；id 改 `N:31`；`Fill` 色保持 `FFDBEFB4`（寸不已背面）。
2. **加 `翻盖背轴`**：照抄 k8 `L482–497`，插到 `信纸轴`(N:25) 之后、`内衬`(N:27) 之前；id 改 `N:34`(轴)/`N:35`(背)；填充 `FFDBEFB4`；轴属性 `scaleY="-1" opacity="0"`。
3. **整段替换 5 个动画** `Closed/Open/Opened/Pull/Pulled`：照抄 k8 `L541–557, L569–611`，把 objectId 前缀 `8:` 全换 `N:`。**Peel/Peeled 不动。**
   - 替换后 Closed 会自带 `N:31 opacity0`、`N:34 opacity0`、`N:25 scaleY0.6667` 等键，正好补齐停留态。
4. 保存 → `rive . --verify` + `rive inspect . --summary`。

### 4.B 日子沉淀 k1–4（`scene.rml`，前缀 1/2/3/4）
在 4.A 基础上**再加纸加长**：
1. `信纸` Rectangle `height="700"`→`"1050"`（L356/784/1033/1186）。
2. 加 `前盖反`(N:31)、`翻盖背轴`(N:34/N:35)，位置同 4.A；**背面浅色建议 `FFF3FAF4`**（正面 `FFE7F6E9` 与白约 50% 混合）。
3. 整段替换 Closed/Open/Opened/Pull/Pulled 照 k8（前缀换 N:）。折叠键随 k8 状态自动带入，无需另加。
4. verify + inspect。

### 4.C 哲思 k9–12（`themes/哲思.rml`）
同 4.B：纸 700→1050（L41/178/315/452）；加两节点，**背面建议 `FFFEFCF8`**（正面 `FFFDFAF2`）；替换 5 动画；verify。

### 4.D 星星日 k13–16（`themes/星星日.rml`）
同 4.B：纸 700→1050（L40/177/314/451）；加两节点，**背面建议 `FFFFF8DE`**（正面 `FFFFF1BE`）；替换 5 动画；verify。

> 背面色为建议值（正面与白混半），可按观感微调，但必须比正面浅、且与信纸色可区分。

### 4.E 删 TEMP-PREVIEW
- `scene.rml`：8 个画板各一对注释（共 16 行标记），删掉 `<!-- TEMP-PREVIEW … -->` 到 `<!-- /TEMP-PREVIEW -->` 之间的 TEST-* listener。
- `themes/寸不已.rml`：k8 的 4 行标记块（L521–527） likewise 删除。
- 哲思/星星日无 TEMP-PREVIEW，不用动。
- 删完再 verify + inspect，确认 trigger 仍为 4 个、listener 只剩正式 ones（若无非预览 listener 则 SM 仅 trigger+layer）。

---

## 5. 校验 / 发布 / 预览

```bash
cd rive/letter
rive . --verify                 # 结构校验
rive inspect . --summary        # 16 画板 / SM / trigger 概览
# 无头自检（静态渲染 + 推进）：
rive . --commands <<'EOF'
artboard 寸不已-糖屑纸杯蛋糕
viewport 900x700
fit contain
advance 1s
screenshot E:/tmp/check_closed.png
quit
EOF
rive . --publish                # 产出 build/letter.riv
cmp build/letter.riv ../../assets/rive/letter.riv || cp build/letter.riv ../../assets/rive/letter.riv
```

Web 真浏览器验收（交互必须在这里做，无头只验静态）：
```bash
COMSPEC="C:\\Windows\\System32\\cmd.exe" flutter build web --no-web-resources-cdn \
  -t lib/gallery_main.dart --dart-define=RIVE_NATIVE_WASM_HOST=rive33/
cd build/web && python -u -m http.server 8090 --bind 127.0.0.1
# 浏览器开 http://127.0.0.1:8090/#/letter-demo ，切换主题/封口贴，点 1揭下/2打开/3拉出/重置
```

---

## 6. 已知坑

- **Service Worker 缓存**：改完 build 后旧 SW 会供旧包。验收用硬重载 / 新 profile / 禁 SW，否则看到的还是旧动画。
- **同 URL navigate 不重载**：自动化里对已停在 `#/letter-demo` 的页再 navigate 同 URL 是同文档跳转、不会重载；要 `Page.reload(ignoreCache)` 或先跳别的页再跳回。
- **内置浏览器语义关闭**：Flutter semantics 默认 off，靠 uid/Tab 点按钮不可靠；验收优先真 Chrome + 坐标点击或演示页按钮。
- **Web 跨 layer key bug**：SM 只允许单层 `Letter`。
- **IgnorePointer**：演示页 RiveWidget 外包 IgnorePointer，交互走 Flutter 按钮 fire trigger，不靠 Rive 命中。
- **Chrome/Edge 159 灰屏**：runtime 33 的 PLS 调用缺第 5 参；已 vendored 补丁 `web/rive33/wasm/rive_native.js`（补 `usage=0`），经 `RIVE_NATIVE_WASM_HOST=rive33/` 加载。**不要删该补丁或改回 CDN runtime。**
- **159 动画现状（如实）**：补丁后 159 渲染正常、GL 无报错；但无头 159 点 trigger 后画面不推进（rAF 正常、疑渲染路径问题），**开信动画交互验收以真浏览器 / 旧 Chromium 为准**，159 无头只验静态渲染。此问题未结，不要在它上面阻塞补齐工作。
- **手改文件最小 Edit**：用户手改过的文件只最小修改、改前备份、改后 diff，不整篇覆写。
- **不要 `rive push`**；`rive illustrate` 耗 credits，需先披露。

---

## 7. 提交约定

- 一次提交圈定本任务文件：`rive/letter/{AGENTS.md,CLAUDE.md,rive.yaml,scene.rml,themes/*.rml,OPEN-ROLLOUT.md}`、`assets/rive/letter.riv`、`assets/letter/`、`lib/pages/dev/letter_rive_demo_page.dart`、`lib/gallery_main.dart`、`lib/pages/dev/app_gallery_page.dart`、`pubspec.yaml`、`rive/README.md`、`web/rive33/`。
- **不提交**：`rive/letter/build/`（gitignore）、`.workbuddy/`、`output/`、临时 png/csv、`.bak`。
- 未指示不 push；只 commit。