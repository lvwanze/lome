# LOME 工程证据页

> 用途：面试前 2 分钟翻完，每条结论都能对应到仓库里的文件或一条命令。
> 基线：2026-12-07 本机实跑 + GitHub Actions `main` 分支 run。
> 原则：数字以实跑为准，不借其他项目的数字；未实现的能力如实标注。

---

## 1. 一句话概括

LOME 是 Flutter + 腾讯云开发 CloudBase 的双人关系沟通应用。工程上最值钱的三件事：**JWT 身份只从 Token 解析 + 实时 partnerId 双人数据隔离**、**慢信 AES-256-GCM 信封加密 + 密钥环版本化**、**寄信的 UUID 幂等键 + 请求哈希 + 事务保证并发唯一**。这三个决策都有测试，不是只写在文档里。

---

## 2. 测试证据（实跑数字）

| 检查项 | 命令 | 结果 |
|---|---|---|
| 后端单元/集成测试 | `cd cloudbase && npm test` | **21/21 通过** |
| Flutter 静态分析 | `flutter analyze` | **0 issues** |
| Flutter 测试 | `flutter test` | **27/27 通过** |
| 共享代码一致性 | `cd cloudbase && node tools/sync-common.js --check` | 0/21 个文件不一致 |
| 慢信同步检查 | `cd cloudbase && node tools/sync-slow-letters.js --check` | 见下方「已知缺口」 |
| 代码格式 | `dart format --output=none --set-exit-if-changed lib test` | 见下方「已知缺口」 |

**一键本地复现**：仓库根目录执行 `bash tool/check.sh`，跑的就是上面这组命令，与 CI 同序同参。

### 21 条后端用例覆盖的场景

测试文件：`cloudbase/test/slow_letters.test.js`（内存数据库替身，不触碰线上环境）

- **并发与幂等**：并发双向寄信生成不重复连续序列；并发重复提交返回同一信件且只消耗一个编号；同图片并发关联只允许一封信成功；并发回执保留首次时间
- **越权与隔离**：密文在途列表/详情不向收信人泄露正文与附件 ID；收件人提前取正文被拒；他人附件与伪造阅读凭证被拒；其他关系对独立从 1 开始计数
- **加密与重放**：密文存储；密文不能跨信件重放；篡改认证标签无法解密
- **状态与时序**：解绑保留旧序列、重绑新关系从 0001 开始；回信只允许已拆阅的来信；过了送达时间仍可用原幂等键找回首次结果
- **分页与校验**：同毫秒多封信分页不重不漏，游标与用户/方向/过滤条件绑定；字数与送达日期按契约校验，组合 emoji 计一个字符
- **附件与清理**：图片密文保存、归属与送达验证后返回二进制；清理过期暂存图片但保留正式附件，可重复执行
- **HTTP 入口**：校验登录和 JSON，返回真实图片集成响应而非 base64 JSON

### 27 条 Flutter 用例覆盖的场景

- `test/auth_service_test.dart`（7 条）：登录、读取用户、生成绑定码、使用绑定码、解绑、登出、初始未登录态——全部用 `MockClient` 本地假后端，CI 不依赖线上服务
- `test/message_detail_page_test.dart`：已读回执三态、缓存正文保留、空详情重试入口、失去访问权限时不展示缓存、缩略图与图片预览
- `test/my_letters_page_test.dart`：逐封进度标记、分页总数、翻页首末限制、在途信快照收起、失败重试与空态
- `test/slow_letter_navigation_test.dart`：窄屏写信页页头与草稿恢复
- `test/usage_guide_sheet_test.dart`：窄屏分隔条与使用说明开关

---

## 3. CI 证据

- 配置文件：`.github/workflows/ci.yml`
- 流水线：push / pull_request / 手动触发，三个并行 job
  - `后端测试 (Node)`：`npm ci` + `npm test`（Node 22）
  - `Flutter Analyze`：`flutter pub get` + `flutter analyze`（Flutter 3.29.3）
  - `Flutter Test`：`flutter pub get` + `flutter test`
- 徽章：README 顶部，指向 `github.com/lvwanze/lome/actions/workflows/ci.yml`
- 已验证：PR #37 合并后，`main` 分支三个 job 全部 success

---

## 4. 部署证据

- 后端：37 个云函数，一键部署脚本（环境白名单 + 密钥自动生成）
- 一致性校验：`npm run check:common`、`npm run check:letters`（脚本见 `cloudbase/tools/`）
- 客户端环境注入：`--dart-define=CLOUD_BASE_URL=<你的环境域名>`，默认指向团队演示环境
- 接口契约：`docs/api-contract.md`（慢信）、`docs/calendar_api.md`（日历）

---

## 5. 已知缺口（面试主动说，不要藏）

| 缺口 | 现状 | 计划 |
|---|---|---|
| 固定验证码 | 演示环境为固定后门 `666666`，未接短信服务 | 接短信服务并加有效期/频控，去除万能码 |
| Token 明文存储 | 登录 Token 目前以明文存入 `SharedPreferences` | `flutter_secure_storage` 依赖已引入，迁移后 prefs 只留非敏感画像 |
| 内容审核 | UGC 场景无内容审核与举报入口 | 未实现 |
| 隐私合规 | 无隐私政策/用户协议文本，设置页「隐私」入口仅弹提示 | 上线前补齐并取得单独同意 |

**已闭环的工程缺口（不再是缺口）**：生成文件漂移已通过 `sync-slow-letters.js` 重新同步，`check:common` / `check:letters` 已接入 CI backend job；Dart 代码已全量 `dart format`，`--set-exit-if-changed` 格式门禁已接入 CI analyze job；泄漏的历史主账号密钥已于 2026-12-07 在控制台禁用，后续如需 API 密钥改用子账号最小权限（`QcloudTCBFullAccess`）。

**不能说成已实现的能力**：AI 情绪识别、关系健康周报、同屏共读、虚拟形象（均为规划）；短信验证码；Cron 定时投递（实际由客户端触发）；获奖或软著（没有）。

---

## 6. 口径速查

- 提交/PR 数字：204 次提交、11 个 tag 为团队累计；95 次提交为 LOME 项目累计；20+ PR 是审核合并，不是个人提交
- 角色：发起人 / 全栈开发，主导团队；队友协助组件库、留言板、慢信、设置，本人负责 review 验收
- 所有测试数字以本页第 2 节实跑结果为准；投递前若改过代码，重跑 `bash tool/check.sh` 并更新本页
