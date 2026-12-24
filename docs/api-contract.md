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
| 12005 | 慢信 | 幂等键已用于其他寄信内容、深聊内容或关系 |
| 12006 | 慢信 | 回信目标无效 |
| 12007 | 慢信 | 阅读凭证无效或已过期 |
| 12008 | 慢信 | 送达时间无效（须带时区、至少延后 24 小时、不超过 5 年） |
| 12009 | 慢信 | 信封样式参数无效 |
| 12010 | 慢信 | 对方称呼不合法（1～20 字单行） |
| 13001 | Agent | 不支持的调用模式 |
| 13002 | Agent 与共读通用 | 参数缺失或不合法 |
| 13003 | Agent 与共读通用 | 未绑定伴侣或当前关系不可用 |
| 13004 | Agent | 素材不足或缺少必要授权 |
| 13005 | Agent | 模型调用失败且无可用兜底结果 |
| 13006 | Agent | 输出未通过校验 |
| 13101 | 猜题 | 今日无题 |
| 13102 | 猜题 | 题目已过期 |
| 13103 | 猜题 | 已提交答案，不能改答 |
| 13104 | 猜题 | 双方尚未答完，结果未揭晓 |
| 13105 | 猜题 | 画像建议不可用 |
| 13201 | 共读 | 书目不存在或不属于当前关系 |
| 13202 | 共读 | 锚点无效或不属于当前书目 |
| 13203 | 共读 | 书目正文无效或超限 |
| 13204 | 共读 | 同一幂等键对应不同请求内容 |
| 13205 | 共读 | 同步游标失效 |
| 13206 | 共读 | 批注、笔记或提问内容无效 |
| 13207 | 共读 | 召唤不存在、无权追问或锚点不匹配 |
| 13208 | 共读 | 双方尚未读完，读书会未开启 |
| 13209 | 共读 | 读书会消息无效 |
| 13301 | 画像 | 画像条目不存在或不属于本人 |
| 13302 | 画像 | 纠正动作无效 |
| 13303 | 画像 | 画像条目已被替代 |
| 13401 | 授权 | 授权目标无效 |
| 13402 | 授权 | 开关值无效 |
| 13403 | 授权 | 授权阶段已失效 |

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

### 3.5 汤圆 Agent 与共读（v2.2 评审稿）

沿用 §1。GET 走 query，POST 走 JSON。身份、关系、记录归属均由服务端依据 JWT 校验。书目、来源、游标及请求键必须限定当前关系和允许访问的用户。所有错误均返回非零 code，失败 data 为 null，即使 HTTP 200 也需判 code。未单列的参数错误统一返回 `13002`。以下每条 Mock 都是完整成功响应。问号表示可选，日期按北京时间，时间戳带时区。

四种模式中 weekly、coread、insight 共用 agent/invoke，daily 只走下列三个专用接口。模型调用前查授权，fallback 为 true 表示模板结果。不得在共享输出中复述私有笔记、信件、画像或给出人格与意图判断。

共读书目保存关系级不可变章节快照。anchorId = bookId:chapterIdx:paraIdx，章段均从零计数。clientRequestId 为 UUID v4，丢失响应时重用原键，同键不同内容拒绝。书架与问答只使用下列八个共读接口及已有的 agent/invoke。前端比较本人阅读锚点与对方最近的共享批注锚点来提示相遇或跳转，禁止据此推断对方在线或增加在线判断接口。

沿用 Agent 13001–13006。保留猜题 131xx、共读 132xx、画像 133xx、授权 134xx 各自的号段，读书会沿用共读号段。已确认 13207–13209 及 §3.5.13 的追问快照方案。当前 agent_core.js 仍接受旧触发方式并返回单轮问答，数据模型仍为 v2.1。§3.5.19 的两条慢信接口供 F5.1 与 M4.4 联调评审。切换前由队长同步网关、集合和模型，李卓对齐 C6.3–C6.5，客户端与服务端一同升级。

#### 3.5.1 周报

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `POST /api/v1/agent/invoke` |
| 鉴权 | JWT（必须） |
| 请求 | {mode:"weekly", range:{start:日期,end:日期}}，首尾日期均包含 |
| 成功 data | {summary:string,mood:string,highlight:string,fallback:bool} |
| 业务错误码 | 4001、13001–13006 |
| 新增/修改 | 新增 |
| 兼容性 | 旧客户端无调用，既有接口不变 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"summary":"这周留下了三条留言。","mood":"平静","highlight":"周六一起散步","fallback":false}}` |

#### 3.5.2 共读提问

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `POST /api/v1/agent/invoke` |
| 鉴权 | JWT（必须） |
| 请求 | {mode:"coread",bookId:string,anchorId:string,passage:string,question?:string,summonId?:string,trigger:"inline",clientRequestId:string}。首轮省略 summonId，追问传原值。用户提问时传 1–300 字，未传问题时由汤圆引导。服务端核验当前关系、书目、段落及追问发起者，同一关系、本人、请求键下，相同请求重放原结果，不追加新轮次，内容变化返回 13204 |
| 成功 data | {turns:[{q:string,a:string}],summonId:string,fallback:bool}。返回追加后的完整对话。服务端按 §3.5.13 追加一条共享记录，客户端不另写批注。fallback 表示本轮使用模板 |
| 业务错误码 | 4001、13001–13006、13201、13202、13204、13206、13207 |
| 新增/修改 | 修改 |
| 兼容性 | 取消 finish 触发和单轮响应。旧批注由服务端迁移为单轮 turns 并分配 summonId。 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"turns":[{"q":"灯为什么亮了？","a":"也许有人在等船靠岸。"},{"q":"会是谁？","a":"再读读下一段，看看石阶上坐着谁。"}],"summonId":"s1","fallback":false}}` |

#### 3.5.3 察觉

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `POST /api/v1/agent/invoke` |
| 鉴权 | JWT（必须） |
| 请求 | {mode:"insight",source:"weekly"}。仅使用获准的周报行为线索 |
| 成功 data | {observation:string,question:string,fallback:bool}，只描述获准的周报行为事实 |
| 业务错误码 | 4001、13001–13006 |
| 新增/修改 | 修改 |
| 兼容性 | 仅支持 weekly。移除 letter_review 来源，旧来源返回 13002。深周报底部的主题频次和桥接问句由 W2.4 一并生成，见 §3.5.16。 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"observation":"近期三次提到旅行。","question":"下一次想去哪儿？","fallback":false}}` |

#### 3.5.4 今日猜题

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `GET /api/v1/daily/today` |
| 鉴权 | JWT（必须） |
| 请求 | 无。每天每关系一题，主角按日轮换，题目按本人视角返回 |
| 成功 data | {date,subjectId,question,answered:bool,revealed:bool,partnerPending:bool,guess?,answer?,profileSuggestions?}。未揭晓省略双方答案和建议 |
| 业务错误码 | 4001、13003、13101 |
| 新增/修改 | 新增 |
| 兼容性 | 旧客户端无调用，既有接口不变 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"date":"2026-12-22","subjectId":"a","question":"最想去哪里散步？","answered":false,"revealed":false,"partnerPending":true}}` |

#### 3.5.5 提交答案

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `POST /api/v1/daily/answer` |
| 鉴权 | JWT（必须） |
| 请求 | {date:日期,answer:string}。同日同答重试返回现状，次日未完成作废 |
| 成功 data | {revealed:bool,guess?:string,answer?:string,profileSuggestions?:[{id,text}]}。仅双方答完才返回答案及本人建议 |
| 业务错误码 | 4001、13002、13003、13101–13103 |
| 新增/修改 | 新增 |
| 兼容性 | 旧客户端无调用，既有接口不变 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"revealed":true,"guess":"海边","answer":"海边","profileSuggestions":[{"id":"s1","text":"喜欢海边散步"}]}}` |

#### 3.5.6 确认猜题建议

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `POST /api/v1/daily/confirm` |
| 鉴权 | JWT（必须） |
| 请求 | {date:日期,suggestionIds:string[]}。只接受本人已揭晓的建议，按建议去重 |
| 成功 data | {profileIds:string[]}。sourceRef 指向当日题，未确认不入库 |
| 业务错误码 | 4001、13002、13003、13102、13104、13105 |
| 新增/修改 | 新增 |
| 兼容性 | 旧客户端无调用，既有接口不变 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"profileIds":["p1"]}}` |

#### 3.5.7 我的画像

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `GET /api/v1/agent/profiles` |
| 鉴权 | JWT（必须） |
| 请求 | 无，仅本人私有层 |
| 成功 data | {profiles:[{profileId,level,text,status,sourceRef:{type,id}}]}。`level` 取 `L1`（事实）或 `L2`（反应模式）。`status` 取 `active`（生效）、`rejected`（已否认）或 `superseded`（已替代）。不返回来源正文，无画像时返回空数组 |
| 业务错误码 | 4001、13003 |
| 新增/修改 | 新增 |
| 兼容性 | 旧客户端无调用，既有接口不变 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"profiles":[{"profileId":"p1","level":"L1","text":"喜欢海边散步","status":"active","sourceRef":{"type":"daily","id":"2026-12-22"}}]}}` |

#### 3.5.8 纠正画像

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `POST /api/v1/agent/profile/correct` |
| 鉴权 | JWT（必须） |
| 请求 | {profileId:string,action:"reject" 或 "supersede",text?:string}。`action="supersede"` 时必填 `text`，缺失或去除首尾空白后为空返回 `13002`。`action="reject"` 时无需传 `text`。两种操作均保留历史版本 |
| 成功 data | {profileId:string,supersededBy:string 或 null}，拒绝时后者为空 |
| 业务错误码 | 4001、13002、13003、13301–13303 |
| 新增/修改 | 新增 |
| 兼容性 | 旧客户端无调用，既有接口不变 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"profileId":"p1","supersededBy":"p2"}}` |

#### 3.5.9 授权开关

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `POST /api/v1/agent/consent` |
| 鉴权 | JWT（必须） |
| 请求 | {target:"mirror" 或 "notice_read",on:bool}。仅允许本人操作，notice_read 表示已阅读首次知情提示 |
| 成功 data | {target:string,on:bool}。镜子默认开，知情提示默认未读，撤回立即生效 |
| 业务错误码 | 4001、13003、13401–13403 |
| 新增/修改 | 修改 |
| 兼容性 | 移除阶段回顾授权目标，旧值不视作深聊授权。 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"target":"mirror","on":true}}` |

#### 3.5.10 书架

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `GET /api/v1/coread/books` |
| 鉴权 | JWT（必须） |
| 请求 | 无，返回当前关系的书目，lastAnchor 仅取本人 |
| 成功 data | {books:[{bookId,title,author,cover?,status,source,chapters:[{title,paragraphs:string[]}],lastAnchor?,myFinished:bool}]}。未齐为 reading，双方读完为 finished，归档为 archived。myFinished 仅表示本人 |
| 业务错误码 | 4001、13003 |
| 新增/修改 | 修改 |
| 兼容性 | 新增本人读完标记。 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"books":[{"bookId":"b7","title":"等潮水来","author":"林岚","status":"reading","source":"txt","chapters":[{"title":"第一章","paragraphs":["列车停靠。"]},{"title":"第二章","paragraphs":["灯亮了。"]}],"lastAnchor":"b7:1:0","myFinished":false}]}}` |

#### 3.5.11 创建书目

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `POST /api/v1/coread/book/create` |
| 鉴权 | JWT（必须） |
| 请求 | {title:string,author:string,cover?:string,chapters:[{title,paragraphs:string[]}],source:"manual" 或 "txt",clientRequestId:string}，建议 UTF-8 正文上限 1 MiB |
| 成功 data | {bookId:string}，两端使用相同快照，修订另建书目 |
| 业务错误码 | 4001、13003、13203、13204 |
| 新增/修改 | 新增 |
| 兼容性 | 旧客户端无调用，既有接口不变 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"bookId":"b7"}}` |

#### 3.5.12 写共享批注

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `POST /api/v1/coread/annotation/create` |
| 鉴权 | JWT（必须） |
| 请求 | {bookId,anchorId,content:string,clientRequestId}。只允许普通批注，不允许伪造作者或问答 |
| 成功 data | {annotationId:string} |
| 业务错误码 | 4001、13003、13201、13202、13204、13206 |
| 新增/修改 | 新增 |
| 兼容性 | 旧客户端无调用，既有接口不变 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"annotationId":"c1"}}` |

#### 3.5.13 增量同步

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `GET /api/v1/coread/sync` |
| 鉴权 | JWT（必须） |
| 请求 | {bookId,since?:string}。首屏省略 since，此后原样传 nextCursor。前台每 3～5 秒拉取，hasMore 为真立即续页。收到 `13205` 时清除游标重新拉取，按 `annotationId` 去重 |
| 成功 data | {items:[{annotationId,bookId,anchorId,authorId,authorName,kind,content,summonId?,createdAt}],nextCursor:string,partnerLastAnchor:string 或 null,hasMore:bool,myNotes?:[{noteId,anchorId?,content,tags,createdAt}]} |
| 共享批注 items | 只返回当前关系在本书的共享批注。先按 `createdAt` 升序，时间相同时按 `annotationId` 升序。游标记录这两个排序键，续页从上一页最后一条之后开始。首次无批注时返回空数组和可用于轮询的起始游标。轮询无新增时返回空数组并保留原游标。普通批注（`comment`）的 content 为文本，`agent_question` 必须携带 summonId，content 为 `{"turns":[{"q":"…","a":"…"}]}` 的 JSON 字符串。同一召唤沿用同一 summonId，每轮追加新 annotationId 和该会话的完整 turns 快照，绝不原地改旧记录。服务端按会话串行追加，保证排序键递增。客户端先按 annotationId 去重，再按本书、锚点、作者与 summonId 聚合，取轮次最多的快照，禁止拼接重复历史。访问状态按最新记录 ID 判断 |
| 对方最近批注位置 partnerLastAnchor | 在当前关系、本书的全部共享批注中，按 `authorId` 筛选对方写入的记录（含对方触发的 `agent_question`），取上述排序中最后一条的 `anchorId`。每次同步均返回，不受 `since` 或当前页限制。无记录返回 `null`。该字段不表示实时阅读位置，不读取私有笔记 |
| 私有笔记 myNotes | 未传 `since` 时（首次加载或重置游标后），全量返回本人在本书的笔记，无笔记返回 `[]`。携带 `since` 的续页和轮询省略该字段，客户端保留已有笔记。笔记不进入 `items`，不影响 `nextCursor` 和 `hasMore` |
| 业务错误码 | 4001、13003、13201、13205 |
| 新增/修改 | 修改 |
| 兼容性 | 以新增记录传递追问，沿用原游标。读完状态由 §3.5.18 同步，批注轮询不承担读书会状态同步。 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"items":[{"annotationId":"q1","bookId":"b7","anchorId":"b7:1:0","authorId":"a","authorName":"阿澄","kind":"agent_question","content":"{\"turns\":[{\"q\":\"灯为什么亮了？\",\"a\":\"也许有人在等船靠岸。\"},{\"q\":\"会是谁？\",\"a\":\"再读读下一段，看看石阶上坐着谁。\"}]}","createdAt":"2026-12-22T18:00:00+08:00","summonId":"s1"}],"nextCursor":"c2","partnerLastAnchor":"b7:1:0","hasMore":false,"myNotes":[{"noteId":"n1","anchorId":"b7:1:0","content":"重读灯塔这一段。","tags":["重读"],"createdAt":"2026-12-22T18:02:00+08:00"}]}}` |

#### 3.5.14 写私有笔记

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `POST /api/v1/coread/note/create` |
| 鉴权 | JWT（必须） |
| 请求 | {bookId,anchorId?,content:string,tags:string[],clientRequestId:string}。仅本人可读，授权后 agent 仅用于选题 |
| 成功 data | {noteId:string} |
| 业务错误码 | 4001、13003、13201、13202、13204、13206 |
| 新增/修改 | 新增 |
| 兼容性 | 旧客户端无调用，既有接口不变 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"noteId":"n1"}}` |

#### 3.5.15 本人读完

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `POST /api/v1/coread/finish` |
| 鉴权 | JWT（必须） |
| 请求 | {bookId:string}。只标记本人，每位成员各自手动确认，同一人重试返回当前状态 |
| 成功 data | {myFinished:true,bothFinished:bool}。未齐时提示等待，先读完的一端轮询 §3.5.18。双方首次读齐时，服务端以第二人确认的北京时间自然日（YYYY-MM-DD）为 date，按 (relationshipId, bookId, date) 幂等创建 coread_circles 当日节点。并发和跨日重试不重复建会。后续发言仍归该节点，不按发送日重开 |
| 业务错误码 | 4001、13002、13003、13201 |
| 新增/修改 | 修改 |
| 兼容性 | 不再触发问答，不写 annotations，移除旧响应字段。 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"myFinished":true,"bothFinished":false}}` |

#### 3.5.16 汤圆的记录

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `GET /api/v1/agent/records` |
| 鉴权 | JWT（必须） |
| 请求 | {cursor?:string,limit?:int}，默认 10，范围 1–50，按 createdAt、recordId 倒序，仅限当前关系 |
| 成功 data | {items:[{recordId,type:"weekly",layer:"light" 或 "deep",createdAt,summary,detail}],nextCursor:string 或 null,hasMore:bool}。轻周报 detail 复用 §3.5.1。深周报由 W2.4 同次产出正文和底部字段 topics:[{name:string,count:int}]、question:string（主题频次、桥接问句），不另调 insight。只取双方可见的慢信正文和共读归档，不设封数或阶段授权门槛。无素材时可无深周报。列表不单列读书会或共读问答，严禁取用慢信深聊、私有笔记、画像与镜子结果 |
| 业务错误码 | 4001、13002、13003、13004 |
| 新增/修改 | 修改 |
| 兼容性 | 只归档轻、深周报，取消独立阶段回顾。 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"items":[{"recordId":"r1","type":"weekly","layer":"deep","createdAt":"2026-12-24T10:00:00+08:00","summary":"这一周，我们聊了两次旅行。","detail":{"summary":"这一周，我们聊了两次旅行。","mood":"平静","highlight":"一起看海","topics":[{"name":"旅行","count":2}],"question":"哪一段旅途让你们印象最深？","fallback":false}}],"nextCursor":null,"hasMore":false}}` |

#### 3.5.17 读书会发言

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `POST /api/v1/coread/circle/message` |
| 鉴权 | JWT（必须） |
| 请求 | {bookId:string,date:string,content:string,clientRequestId:string}。date 必须取自 §3.5.18 返回的节点日期。服务端校验当前关系、书目、日期、双方读齐及非空正文。按关系、书、日期、发言者和请求键幂等，同键同内容重放原结果，异内容返回 13204 |
| 成功 data | {messageId:string}。返回本人消息 ID。每条人消息对应一条汤圆回复，以 replyTo 关联。两人同时发送也分别回复，8 秒超时用模板，结果经 §3.5.18 同步 |
| 业务错误码 | 4001、13002、13003、13201、13204、13208、13209 |
| 新增/修改 | 新增 |
| 兼容性 | 按日归档，不写 annotations。日期不匹配或未开会返回 13208，不允许通过发言创建节点 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"messageId":"m1"}}` |

#### 3.5.18 读书会同步

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `GET /api/v1/coread/circle/sync` |
| 鉴权 | JWT（必须） |
| 请求 | {bookId:string,date?:string,since?:string}。等待或首次进入可只传 bookId，服务端定位该书最近一次读齐的节点。指定 date 时只读该日节点。取到日期后续页和轮询均带原 date 与 nextCursor，前台每 3–5 秒一次，hasMore 时立即续页 |
| 成功 data | {myFinished:bool,bothFinished:bool,date:string 或 null,items:[{messageId,role:"user" 或 "agent",authorId?,authorName,content,replyTo?,fallback?,createdAt}],nextCursor:string 或 null,hasMore:bool}。空页也返回本人及双方状态。尚未读齐时无节点，返回成功、date 和 nextCursor 均为 null、items 为空、hasMore 为 false |
| 开场与回复 | 双方读齐后，汤圆结合当日阅读材料、共享批注与召唤生成一次开场问句，**8 秒超时用模板句**「读完这本书，你最想和对方分享哪一段？」。开场是节点首条 role="agent" 消息，省略 replyTo，由首屏同步返回。每条后续 agent 消息携带对应人消息的 replyTo，模板结果标记 fallback:true。人消息带 authorId。不得读取私有笔记或画像正文 |
| 排序与隔离 | 同一关系、书、日期内按 createdAt、messageId 升序，开场先于发言。游标绑定该节点及两个排序键，增量空页保留游标，不重发开场。13205 时保留 date 并重拉首屏，客户端按 messageId 去重 |
| 业务错误码 | 4001、13002、13003、13201、13205、13208（指定的节点不可用） |
| 新增/修改 | 新增 |
| 兼容性 | 与批注游标独立。示例中次日的发言仍归读齐当日 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"myFinished":true,"bothFinished":true,"date":"2026-12-24","items":[{"messageId":"m0","role":"agent","authorName":"汤圆","content":"读完这本书，你最想和对方分享哪一段？","fallback":true,"createdAt":"2026-12-24T21:00:08+08:00"},{"messageId":"m1","role":"user","authorId":"a","authorName":"阿澄","content":"我喜欢最后一段。","createdAt":"2026-12-25T10:00:00+08:00"},{"messageId":"m2","role":"agent","authorName":"汤圆","content":"哪一句让你停了下来？","replyTo":"m1","fallback":false,"createdAt":"2026-12-25T10:00:01+08:00"}],"nextCursor":"circle3","hasMore":false}}` |
| 等待示例 | `{"code":0,"message":"ok","data":{"myFinished":true,"bothFinished":false,"date":null,"items":[],"nextCursor":null,"hasMore":false}}` |

#### 3.5.19 慢信读后深聊（F5.1 / M4.4）

收信人拆阅成功后，M4.4 完成读信并为该信设置本人待聊标记。F5.1 用 sync 查询，`readyToChat=true` 时显示「汤圆轻轻地读完了这封信，要聊聊吗」。不点不发言，不创建空消息。已有对话从对应来信重新进入，加载失败可重试，深聊失败不影响拆信与已读回执。

两条接口都先校验有效关系、来信已送达且本人已读。服务端从 JWT 确定收信人，读写 `letter_chats` 均下推 `relationshipId + ownerId = JWT userId + letterId` 条件。寄信人、其他关系及无权访问的信统一返回 12002，不透露会话、待聊标记或消息数量。解绑后旧关系不可访问。只在慢信模块按信保留，禁止进入深周报、共享记录、共读与其他人的模型上下文。

##### 发送一轮

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `POST /api/v1/agent/letter_chat/send` |
| 鉴权 | JWT（必须，仅本人） |
| 请求 | {letterId:string,content:string,clientRequestId:string}。去空白后非空。仅在待聊或已有对话时允许发送。按当前关系、本人、信件及请求键幂等，同键同内容重放同一对消息，不重复调用模型，异内容返回 12005 |
| 成功 data | {messageId:string,replyId:string,fallback:bool}。每轮存一条本人消息和一条关联回复。首轮成功后清除待聊标记。客户端用 sync 取回消息，丢失响应时复用原键 |
| 上下文与兜底 | 按授权仅取本人私有画像、当前关系中本人有权阅读的双方信件及本线程历史。引导用户梳理自身感受，不代写话术或判断对方动机。经 guard 校验，模型失败、输出不合规或 8 秒超时改用安全模板，标记 fallback:true |
| 业务错误码 | 4001、12002、12005、13002、13003、13004（未就绪或缺授权）、13005、13006 |
| 新增/修改 | 新增 |
| 兼容性 | 独立于寄信和回信，不新增通用聊天模式，不要求阶段回顾授权 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"messageId":"l1","replyId":"l2","fallback":true}}` |

##### 同步本信历史与待聊状态

| 项 | 内容 |
| --- | --- |
| 方法 / 路径 | `GET /api/v1/agent/letter_chat/sync` |
| 鉴权 | JWT（必须，仅本人） |
| 请求 | {letterId:string,cursor?:string}。首次省略 cursor，后续原样传 nextCursor。游标绑定当前关系、本人及信件，过期或串用返回 13002，清除游标后重拉 |
| 成功 data | {readyToChat:bool,items:[{messageId,role:"user" 或 "agent",content,createdAt,replyTo?,fallback?}],nextCursor:string 或 null,hasMore:bool}。按 createdAt、messageId 升序，按 messageId 去重。回复携带 replyTo 和 fallback。hasMore 为真时立即续页，空页保留原游标，首次无消息为 null |
| 业务错误码 | 4001、12002、13002、13003、13004 |
| 新增/修改 | 新增 |
| 兼容性 | 只读，不触发模型或重复邀请。未就绪且无历史时返回 readyToChat:false 和空列表 |
| Mock 示例 | `{"code":0,"message":"ok","data":{"readyToChat":false,"items":[{"messageId":"l1","role":"user","content":"我很想念那段时光。","createdAt":"2026-12-24T10:00:00+08:00"},{"messageId":"l2","role":"agent","content":"读到哪一句时，你有了这样的感受？","replyTo":"l1","fallback":true,"createdAt":"2026-12-24T10:00:08+08:00"}],"nextCursor":"letter2","hasMore":false}}` |
| 待聊示例 | `{"code":0,"message":"ok","data":{"readyToChat":true,"items":[],"nextCursor":null,"hasMore":false}}` |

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
