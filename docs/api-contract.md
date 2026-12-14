# LOME 接口契约（api-contract）

> 版本：v0.1 骨架 · 2026-11-30 · 维护人：队长（吕宛泽）
> 本文件由代码逐条核对生成（`lib/services/*`、`lib/utils/app_constants.dart`、`cloudbase/functions/*`）。
> 规则：**新增或修改接口，先改本文件，队长确认后再写调用代码。** 未记录在本文件的接口视为不存在。

## 1. 通用约定

### 1.1 Base URL 与路径

- Base URL 取自 `lib/utils/app_constants.dart` 的 `AppConstants.baseUrl`：默认指向演示环境，联调自有环境用 `flutter run --dart-define=CLOUD_BASE_URL=https://<域名>` 覆盖，不修改源码。
- 本文件所有路径均为相对路径，如 `/api/v1/messages/list`。
- 页面层禁止内联 `/api/v1/...`；路径只能出现在 `app_constants.dart` 或 `lib/services/*.dart`。

### 1.2 请求方式

- `GET`：参数走 query string。
- `POST` / `PUT`：参数走 JSON body（`Content-Type: application/json`）。
- 图片上传：原始二进制 body + 图片真实 MIME 的 `Content-Type`（不是 JSON，不能 base64 套 JSON）。

### 1.3 统一响应信封

```json
{ "code": 0, "message": "ok", "data": { } }
```

- `code == 0` 表示成功，其余均为业务错误（见第 2 节错误码表）。
- 业务错误仍可能以 **HTTP 200** 返回；客户端必须判断 `code`，不能只看 HTTP 状态码。
- 慢信 / 绑定一族接口（`letters/*`、`bind/*`）额外返回 `requestId`，排障时请把它带进问题描述。
- 旧函数（`login`、`message*`、日历等）在极少数路径错误时返回 HTTP 400/403/404，body 仍是同一信封。

### 1.4 鉴权

- 请求头：`Authorization: Bearer <JWT>`（HS256，有效期 7 天）。
- 身份一律由后端从 JWT 解出 `userId`。**请求体不允许出现 `userId` / `partnerId` 等身份字段**，后端也不信任客户端传入。
- 双人数据隔离在后端执行：只能读写「自己 + 当前伴侣」的数据。
- 未带 Token 或 Token 失效返回 `4001`。

### 1.5 时间与分页

| 场景 | 格式 |
| --- | --- |
| 日期（日历） | `YYYY-MM-DD` |
| 月份（日历） | `YYYY-MM` |
| 信件送达时间 `arriveAt` | 带时区的 ISO8601，如 `2026-12-01T20:00:00+08:00` |
| 历史字段 `createTime` | 毫秒时间戳（沿用旧函数，不改） |
| 留言分页 | `cursor`（数字）+ `pageSize` |
| 信件分页 | `cursor`（不透明字符串）+ `limit`，响应含 `hasMore` / `nextCursor` |

### 1.6 幂等

- 慢信寄出带 `clientRequestId`（客户端生成的 UUID）。重试必须复用同一个值；同键不同内容返回 `12005`。

## 2. 错误码表（以代码为准）

### 通用

| code | 含义 |
| ---: | --- |
| 0 | 成功 |
| 400 | 请求方法/请求体不合法 |
| 4001 | 未登录 / Token 无效或过期 |
| 4002 | 用户不存在 |
| 500 | 服务器内部错误 |

### 按模块

| code | 模块 | 含义 |
| ---: | --- | --- |
| 2001 | 登录 | 验证码错误（当前为演示后门，接真实短信时重定义） |
| 4003 | 互动 | 无效的互动类型 |
| 4004 | 留言 | 参数校验失败（空内容、超长等） |
| 4005 | 留言 | 留言不存在 |
| 4006 | 留言 | 无权限 / 业务拒绝（非作者、未绑定伴侣等） |
| 5001 | 绑定 | 已绑定伴侣，不能重复生成/绑定 |
| 6001 | 绑定 | 绑定码无效、不存在或已使用 |
| 6002 | 绑定 | 绑定码已过期 |
| 6003 | 绑定 | 不能绑定自己 |
| 6004 | 绑定 | 对方已绑定他人 |
| 7001 | 慢信 | 尚未绑定 / 伴侣关系已变化或结束 |
| 12001 | 慢信 | 信件尚未到达，不能拆阅 |
| 12002 | 慢信 | 信件不可用（不存在或超出当前关系） |
| 12003 | 慢信 | 图片/附件无效（格式、尺寸、状态） |
| 12004 | 慢信 | 标题须 1～60 字，正文须 200～5000 字 |
| 12005 | 慢信 | 幂等键已用于其他寄信内容或关系 |
| 12006 | 慢信 | 回信目标无效 |
| 12007 | 慢信 | 阅读凭证无效或已过期 |
| 12008 | 慢信 | 送达时间无效（须带时区、至少延后 24 小时、不超过 5 年） |
| 12009 | 慢信 | 信封样式参数无效 |
| 12010 | 慢信 | 对方称呼不合法（1～20 字单行） |

## 3. 现有接口清单

图例：鉴权列「JWT」= 必须带 Bearer Token。

### 3.1 账号 / 绑定

| 方法 | 路径 | 请求 | 成功 data | 备注 |
| --- | --- | --- | --- | --- |
| POST | `/api/v1/auth/code` | `{phone}` | `{}` | 发送验证码；当前为桩实现 |
| POST | `/api/v1/auth/login` | `{phone, code}` | `{userId, phone, nickname, token, isBound}` | 当前固定验证码 `666666` |
| GET | `/api/v1/user/me` | — | `{userId, phone, nickname, isBound, partnerId, partnerNickname}` | JWT |
| POST | `/api/v1/bind/generate` | — | `{bindCode, expireTime}`（expireTime 单位为秒） | JWT |
| POST | `/api/v1/bind/use` | `{bindCode}` | 绑定结果 | JWT；错误码 6001～6004、5001 |
| POST | `/api/v1/bind/unbind` | — | 解绑结果 | JWT |

### 3.2 留言板（JWT）

| 方法 | 路径 | 请求 | 说明 |
| --- | --- | --- | --- |
| GET | `/api/v1/messages/list` | `type, pageSize, cursor?` | 列表；`type` 为留言类型过滤 |
| GET | `/api/v1/messages/detail` | `messageId` | 详情 |
| PUT | `/api/v1/messages/read` | — | ⚠️ 当前语义为「全部标为已读」，无参数；改为单条已读需先改本契约 |
| POST | `/api/v1/messages/create` | `{content, images[], emotionTag?}` | 发布 |
| POST | `/api/v1/messages/update` | `{messageId, content, images[], emotionTag?}` | 编辑（仅作者） |
| POST | `/api/v1/messages/delete` | `{messageId}` | 删除（仅作者） |
| POST | `/api/v1/messages/reply` | `{messageId, content}` | 回应（不能回应自己的留言） |

### 3.3 日历（JWT）

字段级定义（请求/响应结构、示例）以 `docs/calendar_api.md` 为准；该文档中 `important-day` 路径为历史写法，**实际调用路径是下表**。

| 方法 | 路径 | 请求 | 说明 |
| --- | --- | --- | --- |
| GET | `/api/v1/calendar/monthly` | `month=YYYY-MM` | 月历概览 |
| GET | `/api/v1/calendar/daily` | `date=YYYY-MM-DD` | 日详情（记录 + 规划） |
| POST | `/api/v1/record/create` | 见日历文档 | 创建记录 |
| POST | `/api/v1/record/update` | 见日历文档 | 更新记录 |
| POST | `/api/v1/record/delete` | `{recordId}` | 删除记录 |
| POST | `/api/v1/plan/create` | 见日历文档 | 创建规划 |
| PUT | `/api/v1/plan/toggle` | 见日历文档 | 规划完成状态切换 |
| POST | `/api/v1/plan/update` | 见日历文档 | 更新规划 |
| POST | `/api/v1/plan/delete` | `{planId}` | 删除规划 |
| POST | `/api/v1/important/day/create` | 见日历文档 | 标记重要日 |
| POST | `/api/v1/important/day/delete` | `{importantDayId}` | 取消重要日 |
| POST | `/api/v1/upload/image` | 原始图片字节 | 通用图片上传，返回图片地址 |

### 3.4 慢信（JWT）

| 方法 | 路径 | 请求 | 说明 |
| --- | --- | --- | --- |
| GET | `/api/v1/letters/overview` | — | 信件概览 |
| GET | `/api/v1/letters/list` | `box, stage, limit, cursor?` | 分页列表；响应 `{items, hasMore, nextCursor}` |
| POST | `/api/v1/letters/send` | `{clientRequestId, expectedPartnerId, title, content, recipientLabel, appearance{stampId,paperId,sealId,envelopeId}, arriveAt, attachmentId?}` | 寄出 |
| POST | `/api/v1/letters/content` | `{letterId}` | 取信件内容（拆阅），返回 `viewToken` |
| POST | `/api/v1/letters/read` | `{letterId, viewToken}` | 阅读回执 |
| POST | `/api/v1/letters/attachment/upload` | 原始图片字节，`Content-Type` 为真实 MIME | 上传附件，返回 `{attachmentId}` |
| GET | `/api/v1/letters/attachment/content` | query `letterId, attachmentId` | 取附件原图 |

## 4. 新增接口模板

复制本节填写，随 PR 一起提交本文件的修改：

```markdown
### <模块>-<动作>

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `POST /api/v1/<module>/<action>` |
| 鉴权 | JWT（必须） |
| 请求 | `{ field: type, ... }` |
| 成功 data | `{ ... }` |
| 业务错误码 | `43xx: ...`（新码段先与队长分配，禁止复用已有码） |
| 新增/修改 | 新增 / 修改（修改需列出受影响页面） |
| 兼容性 | 是否影响旧客户端；需要的话写降级方案 |
| Mock 示例 | 见下方响应示例 |
```

响应示例：

```json
{ "code": 0, "message": "ok", "data": { "example": true } }
```

## 5. 变更流程与红线

1. 提 PR 只改本文件（`docs/api-contract.md`），说明动机与影响面；队长确认合入。
2. 后端实现（`cloudbase/functions/`）+ 前端调用（`lib/services/*`）在后续 PR 里落地；前端 PR 必须引用本文件对应小节。
3. HTTP 网关路由表已随仓库管理（`cloudbase/tools/slow-letter-cloud.js` 的 `ROUTES`）。**新增或修改路径必须同时改 `ROUTES` 与本文件对应小节**，再执行部署脚本使路由生效；不要在控制台手工加单条路由（会造成文档 ≠ 实际调用，`docs/calendar_api.md` 的 `important-day` 即为反例）。
4. 删除字段、改字段类型、改错误码属于破坏性变更，必须同时更新所有调用方，不保留兼容分支。
5. 云函数部署：演示环境只有队长执行；个人开发环境由环境主人执行 `node tools/slow-letter-cloud.js deploy <envId>`（见 ONBOARDING.md 第 2.3 节）。队友不持有演示环境的 SecretId/SecretKey。
