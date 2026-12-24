# LOME Agent v2.2 数据模型（T0.3 七集合 + v2.2 新集合）

> 维护人：队长（吕宛泽）· 2026-12-24
> 依据：v2.2 §3.1 新增集合（含 v2.2 增补）、〔docs/api-contract.md〕§3.5（T0.1 v2.2 已合入：#59、#64）、T0.2 锚点规范（#60）、〔汤圆Agent-v2.2-气泡与对话-设计结论〕。
> 建表真源：`cloudbase/tools/slow-letter-cloud.js` 的 `COLLECTIONS`（`provision` 自动建集合、置 `ADMINONLY`、补索引）；本文件是字段与隔离口径的说明文档，两边必须一致。
> v2.2 状态（2026-12-24 已对齐 T0.1 v2.2 契约）：原七集合按 v2.2 调整口径（`annotations.content` 改 `{"turns":[{"q","a"},…]}` 并增 `summonId`、`agent_consents` 去掉 `letter_review`、`books` 增单方读完标记 `finishedBy`）；新增 `coread_circles`、`letter_chats` 两集合，字段已按契约 §3.5.17–§3.5.19 定稿，已写入 `COLLECTIONS`（`cloudbase/tools/slow-letter-cloud.js`），待 T0.3 由队长执行 `provision` 建表。

## 0. 通用口径（v2.2 全部集合适用）

- **关系隔离**：`relationshipId` 一律来自 `relationship_core.js` 的 `current()` / `authorize(userId)`（校验 `memberIds`、`status === 'active'`、`relationshipId` 一致），绝不从请求体读；未绑定 / 关系失效时 `authorize` 抛 7001，Agent 侧统一映射为 `13003`。
- **私有归属**：私有内容的查询条件必须同时带 `relationshipId` 与 `ownerId = JWT 解出的 userId`，**禁止先查后过滤**；对方不可读私有内容，连「存在一份私有记录」也不暴露。
- **共享层**：共享文档 `ownerId` 置 `null`，只按 `relationshipId` 隔离；写入时作者字段（`authorId` / `createdBy`）取自 JWT，不信任请求体。
- **身份只来自 JWT**：请求体出现 `userId / partnerId / ownerId / senderId / receiverId / authorId` 直接拒绝（`13002`，见 `agentInvoke/index.js`）。
- **时间**：`createdAt / updatedAt / revealedAt / expiredAt / finishedAt / answeredAt` 等时间戳统一为带时区的 ISO 8601 字符串（北京时间 `+08:00`），与契约 §3.5 示例一致；纯日期字段（`date`、`window.start/end`）为 `YYYY-MM-DD`（北京时间）。
- **不物理删除**：画像被覆盖用 `supersededBy` 指向新记录、否认用 `status: 'rejected'`；书目归档用 `status: 'archived'`；笔记归档用 `archived: true`。
- **幂等**：`books / annotations / reading_notes` 携带 `clientRequestId`（UUID），按 `relationshipId + clientRequestId` 唯一索引防重；同键不同内容拒绝（`13204`）。`agent_question` 的 `clientRequestId` 取 `agent/invoke`（coread）请求携带的 `clientRequestId`（同键同内容重放原结果、不追加新轮次，异内容 `13204`，契约 §3.5.2）。v2.2：读书会消息（按关系、书、日期、发言者、请求键幂等，异内容 `13204`）与 `letter_chats` 的用户消息（按关系、本人、信件、请求键幂等，异内容 `12005`）同样携带 `clientRequestId`。
- **权限**：全部集合在 CloudBase 均置 `ADMINONLY`，客户端不直连读写；`agent_profiles / agent_signals / agent_consents / daily_questions` 与 v2.2 新集合（`coread_circles`、`letter_chats`）前端不写，只由云函数写入。
- **索引命名**：`relationship` 开头（或 `relationship_*` / `owner_book` / `book_*`）；所有索引首字段均为 `relationshipId`，保证隔离条件下推到查询。

## 1. agent_profiles（画像表）

私有（默认）或关系共享的长期画像条目；`coread` 仅可用于挑提问角度，永不进入输出。

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `_id` | string | 记录 ID（对外即 `profileId`） |
| `relationshipId` | string | 关系隔离，来自 `current()` |
| `ownerId` | string \| null | 私密画像归属者（`layer: 'private'` 时为 JWT userId）；共享层置 `null` |
| `layer` | `'private'` \| `'shared'` | 私密 / 共享 |
| `kind` | `'fact'` \| `'pattern'` | `fact` = L1 事实、`pattern` = L2 反应模式；`judgment`（人格判定 / 判决）禁止写入 |
| `content` | string | 一条事实或模式，短句（契约字段 `text` 即此字段） |
| `confidence` | number | 置信度 0–1，供「可纠正」与覆盖判断 |
| `sourceRef` | `{type, id}` | 来源引用：`letter`（信）/ `daily`（猜题日 YYYY-MM-DD）/ `note`（笔记）/ `interaction`（互动）/ `coread`（共读）；不存来源正文 |
| `status` | `'active'` \| `'rejected'` \| `'superseded'` | 生效 / 已否认 / 已替代（与契约 `/agent/profiles.status` 一致） |
| `createdAt` / `updatedAt` | string | 阶段快照时间 |
| `supersededBy` | string \| null | 被新证据覆盖时指向新记录 ID，不物理删除 |

索引：`relationship`（relationshipId）、`relationship_owner`（relationshipId, ownerId, updatedAt desc）、`relationship_layer`（relationshipId, layer）。

隔离：私有查询带 `ownerId = userId`；共享层仅 `layer: 'shared'` 且 `ownerId: null` 对双方可见；对方私有画像不可读且不暴露存在性。v2.2：用户侧不展示画像卡片、不设用户可见画像页（「汤圆对我的理解」取消），画像只作内部能力（写后镜子、coread 选题、慢信读后深聊可读本人私有画像）；`/agent/profile/correct` 接口保留。

## 2. agent_signals（线索表）

只记行为观察（如「近 7 天 A 发起 0 次、B 发起 5 次」），不记评价；事件聚合写入，前端不写。

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `_id` | string | 记录 ID |
| `relationshipId` | string | 关系隔离 |
| `type` | string | 聚合类型，如 `week_activity`（周互动计数）/ `weekly_deep`（深周报主题频次，W2.4 同次产出、阶段回顾并入，契约 §3.5.16）/ `daily_topic`（猜题话题） |
| `facts` | object | 结构化中性观察（计数 / 频次 / 日期），如 `{ topics: [{name, count}] }`；**禁止**写评价、推断、人格判断 |
| `window` | `{start, end}` | 观察窗口，`YYYY-MM-DD`（首尾均含） |
| `createdAt` | string | 写入时间 |

索引：`relationship`（relationshipId）、`relationship_type_created`（relationshipId, type, createdAt desc）。

隔离：关系级只读（本关系内共享观察，仅含中性事实）；仅云函数写入。

## 3. agent_consents（开关表）

所有 AI 读内容的链路先查这里。一人一 target 一条，文档 ID 固定为 `${relationshipId}_${target}_${ownerId}`，便于幂等 upsert。

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `_id` | string | `${relationshipId}_${target}_${ownerId}` |
| `relationshipId` | string | 关系隔离 |
| `ownerId` | string | 授权人 = JWT userId |
| `target` | `'mirror'` \| `'notice_read'` | 镜子开关（默认开）/ 首次知情提示已读；v2.2 去掉 `letter_review`（阶段回顾并入深周报，不再设双方同意门槛） |
| `on` | boolean | 开关值；`mirror` 无记录视为 `true`，`notice_read` 默认 `false` |
| `createdAt` / `updatedAt` | string | 首次写入 / 最近变更 |

索引：`relationship`（relationshipId）、`relationship_owner_target` **唯一**（relationshipId, ownerId, target）。

隔离：查询带 `relationshipId` + `ownerId = userId`；v2.2 起不再校验阶段回顾双方同意（`letter_review` 取消，旧记录保留但不再读取）。

## 4. daily_questions（猜题表）

一天一关系一条；`subjectId` = 当日主角，按日轮换；当日未答次日过期作废，不补不攒。

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `_id` | string | 记录 ID |
| `relationshipId` | string | 关系隔离 |
| `date` | string | `YYYY-MM-DD`（北京时间），当日题唯一 |
| `subjectId` | string | 当日主角（双方之一的 userId） |
| `questionSubject` | string | 主角自我表达题 |
| `questionGuess` | string | 镜像猜测题（与 `questionSubject` 同话题成对，一次生成） |
| `answerSubject` | `{ownerId, text, answeredAt}` \| null | 主角答案 |
| `answerGuess` | `{ownerId, text, answeredAt}` \| null | 另一方猜测 |
| `revealedAt` | string \| null | 双方都答完后置位（解锁时间） |
| `expiredAt` | string | 次日 00:00（北京时间）过期作废 |
| `profileSuggestions` | `[{id, ownerId, text, confirmedProfileId?}]` | 揭晓后自动建议的画像条目（待用户 `daily/confirm` 确认，非直接入库） |
| `createdAt` / `updatedAt` | string | 生成 / 最近更新 |

索引：`relationship`（relationshipId）、`relationship_date` **唯一**（relationshipId, date）。

隔离：整条关系级（双方可见题面与本人视角字段）；答题与揭晓规则由云函数判定；到期后不返回答案与建议（`13102`）。

## 5. books（书架表）

共读书目：关系级不可变章节快照，两人同一套 `anchorId`（`bookId:chapterIdx:paraIdx`，章段零基、无前导零）。

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `_id` | string | 书目 ID（对外 `bookId`），不含半角冒号 |
| `relationshipId` | string | 关系隔离 |
| `title` / `author` | string | 书名 / 作者 |
| `cover` | string \| null | 封面地址（可选） |
| `chapters` | `[{title, paragraphs: string[]}]` | 章节快照（不可变；修订另建书目） |
| `status` | `'reading'` \| `'finished'` \| `'archived'` | 书架分栏；v2.2：未齐为 `reading`，双方读完为 `finished`，归档为 `archived`（契约 §3.5.10）；归档不物理删除 |
| `source` | `'manual'` \| `'txt'` | 来源（首期仅手动录入 + TXT） |
| `clientRequestId` | string | 创建幂等键（UUID） |
| `createdBy` | string | 创建者 userId（取自 JWT） |
| `lastAnchors` | `{ [ownerId]: anchorId }` | 各自阅读位置；接口按 JWT 只返回本人那一项（`lastAnchor`） |
| `finishedBy` | `{ [ownerId]: ISO8601 }` | v2.2 双方各自「读完了」的确认时间（`coread/finish`，契约 §3.5.15）；对外只暴露 `myFinished`（本人是否已标记）与 `bothFinished`（双方都标记） |
| `createdAt` / `updatedAt` | string | 创建 / 更新 |
| `finishedAt` | string \| null | 双方读完（`status: 'finished'`）的时间；v2.2 取双方 `finishedBy` 的较晚者 |

索引：`relationship`（relationshipId）、`relationship_status`（relationshipId, status, createdAt desc）、`relationship_request` **唯一**（relationshipId, clientRequestId）。

隔离：关系级共享；`lastAnchor` 只取本人；书目正文为关系级不可变快照。v2.2：「读完了」改为双方各自标记（`coread/finish`，存 `finishedBy: { [ownerId]: ISO8601 }`，契约只暴露 `myFinished` / `bothFinished`）；双方首次读齐时，以第二人确认的北京时间自然日（`YYYY-MM-DD`）为 `date`，按 `(relationshipId, bookId, date)` 幂等创建 `coread_circles` 当日节点（§8，契约 §3.5.15）；并发与跨日重试不重复建会。

## 6. annotations（共享批注表）

关系级共享批注，含汤圆问答（`kind: 'agent_question'`）。排序键 `(createdAt asc, annotationId asc)` 与同步游标一致。

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `_id` | string | 批注 ID（对外 `annotationId`） |
| `relationshipId` | string | 关系隔离 |
| `bookId` | string | 所属书目 |
| `anchorId` | string | 锚点 `bookId:chapterIdx:paraIdx` |
| `authorId` / `authorName` | string | 作者 userId（取自 JWT）/ 展示名 |
| `kind` | `'comment'` \| `'agent_question'` | 普通批注 / 汤圆问答对（只允许服务端写入，不接受客户端伪造） |
| `content` | string | `comment` 为文本；`agent_question` 为 `{"turns":[{"q","a"},…]}` 的 JSON 字符串（v2.2：一次召唤一条、支持多轮追问；`q` 为用户原话，`a` 为汤圆回答） |
| `summonId` | string \| 缺省 | v2.2 `agent_question` 才有；一次召唤的稳定标识，同一召唤每轮追问沿用同一 `summonId`（契约 §3.5.13 已定稿：每轮追加新 `annotationId` + 完整 turns 快照，不原地改旧记录；客户端按 `summonId` 聚合取轮次最多的快照） |
| `clientRequestId` | string | 幂等键（普通批注由客户端 UUID；`agent_question` 取 `agent/invoke`（coread）请求携带的 `clientRequestId`，契约 §3.5.2） |
| `createdAt` | string | 创建时间（带时区 ISO 8601） |

索引：`relationship`（relationshipId）、`book_sync`（relationshipId, bookId, createdAt asc, _id asc）、`book_author`（relationshipId, bookId, authorId, createdAt asc, _id asc）、`relationship_request` **唯一**（relationshipId, clientRequestId）。

隔离：关系级共享（仅当前关系、本书）；私有笔记不进入本表；`partnerLastAnchor` 只由本表对方 `authorId` 的最后一条推出，不表示实时位置。v2.2：同一召唤每轮追加新记录（新 `annotationId` + 同 `summonId` + 完整 turns 快照），不原地改旧记录，排序键仍为 `(createdAt, annotationId)`；读书会（§8）不进本表。

## 7. reading_notes（私有笔记表）

仅本人可读；授权后 agent 仅用于选题（画像角度），原文与近似复述不得进入输出。

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `_id` | string | 笔记 ID（对外 `noteId`） |
| `relationshipId` | string | 关系隔离 |
| `ownerId` | string | 归属者 = JWT userId（**必须**进查询条件） |
| `bookId` | string | 所属书目 |
| `anchorId` | string \| null | 绑定的锚点（可选） |
| `content` | string | 笔记正文 |
| `tags` | string[] | 标签（如「重读」） |
| `archived` | boolean | 归档标记，不物理删除 |
| `clientRequestId` | string | 幂等键（UUID） |
| `createdAt` / `updatedAt` | string | 创建 / 更新 |

索引：`relationship`（relationshipId）、`owner_book`（relationshipId, ownerId, bookId, createdAt asc）、`relationship_request` **唯一**（relationshipId, clientRequestId）。

隔离：`ownerId = userId` 下推到查询；对方不可读且不暴露存在性；`coread/sync` 只在无 `since` 时全量返回本人笔记（`myNotes`）。

## 8. coread_circles（读书会日期节点表，v2.2 新增 · 契约 §3.5.17–§3.5.18 已定稿，待建表）

共读读完后的三人异步线程（双方 + 汤圆）。一条 = 一个「当日读书会」节点 + 消息数组；**不塞 `annotations`**（避免污染 `partnerLastAnchor` 与 `anchorId` 语义）。字段与契约 §3.5.17–§3.5.18 对齐（T0.1 v2.2 已定稿）。

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `_id` | string | 节点 ID（对外不暴露，按 `bookId` + `date` 定位） |
| `relationshipId` | string | 关系隔离 |
| `bookId` | string | 所属书目 |
| `date` | string | `YYYY-MM-DD`（北京时间）；双方首次读齐日 = 第二人确认「读完了」的北京时间自然日（契约 §3.5.15）；按 `(relationshipId, bookId, date)` 幂等建节点，并发与跨日重试不重复建会；后续发言仍归该节点，不按发送日重开 |
| `createdBy` | string | 后完成「读完了」的用户（取自 JWT） |
| `messages` | `[{messageId, role, authorId?, authorName, content, replyTo?, fallback?, clientRequestId?, createdAt}]` | 线程消息，按 `(createdAt, messageId)` 升序；`role: 'user'` 带 `authorId`（取 JWT）/ `authorName`，`replyTo` 为空；`role: 'agent'` 为汤圆（`authorName` 取「汤圆」），`replyTo` 指向对应人消息 `messageId`，`fallback` 标记模板兜底。**首条 = 汤圆开场问句**（建节点时生成一次；`role: 'agent'`、无 `replyTo`；模型 8 秒超时 / 失败用模板句「读完这本书，你最想和对方分享哪一段？」，`fallback: true`），由首屏 `circle/sync` 返回、不重发。每条人消息触发一次汤圆回复（两人同时发送也分别回复） |
| `createdAt` / `updatedAt` | string | 建节点 / 最近消息时间 |

索引：`relationship`（relationshipId）、`relationship_book_date` **唯一**（relationshipId, bookId, date）。

隔离：关系级共享（双方可见）；不读私有笔记 / 画像正文；汤圆开场与回复只取当天阅读材料（当日召唤 + 相关共享批注）+ 线程最近 N 条（N 上限待设计）；无在线状态、无「正在输入」、无推送。尚未读齐时无节点，`coread/circle/sync` 返回成功且 `date`、`nextCursor` 为 null、`items` 为空；单方「读完了」标记存 `books.finishedBy`（§5）。

## 9. letter_chats（慢信读后深聊表，v2.2 新增 · 契约 §3.5.19 已定稿，待建表）

收信人拆阅成功后，M4.4 完成读信并为该信设置本人待聊标记；F5.1 用 `agent/letter_chat/sync` 查到 `readyToChat=true` 时显示「汤圆轻轻地读完了这封信，要聊聊吗」→ 仅本人的多轮深聊；归档慢信模块（线程挂在对应信件下，按信保留）。不点不发言，不创建空消息；首轮发送成功后清除待聊标记。

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `_id` | string | 消息 ID（对外 `messageId`） |
| `relationshipId` | string | 关系隔离 |
| `ownerId` | string | 归属者 = JWT userId（**必须**进查询条件；对方不可读且不暴露存在性；契约 §3.5.19：寄信人、其他关系及无权访问的信统一返回 `12002`，不透露会话、待聊标记或消息数量） |
| `letterId` | string | 对应慢信 ID（线程挂在信件下） |
| `role` | `'user'` \| `'agent'` | 用户 / 汤圆（契约 §3.5.19） |
| `content` | string | 消息正文 |
| `replyTo` | string \| 缺省 | 汤圆回复（`role: 'agent'`）指向对应人消息 `messageId` |
| `fallback` | boolean \| 缺省 | 汤圆回复是否模板兜底（模型失败、输出不合规或 8 秒超时，标记 `fallback: true`） |
| `clientRequestId` | string | 幂等键（用户消息为客户端 UUID，按「关系 + 本人 + 信件 + 请求键」幂等，同键同内容重放同一对消息、不重复调模型，异内容 `12005`；汤圆回复由服务端生成，`clientRequestId` 记为 `reply:<请求键>`，避开唯一索引冲突） |
| `createdAt` | string | 创建时间（带时区 ISO 8601） |

索引：`relationship`（relationshipId）、`owner_letter`（relationshipId, ownerId, letterId, createdAt asc, _id asc）、`owner_letter_request` **唯一**（relationshipId, ownerId, letterId, clientRequestId）。

隔离：仅本人可读（`ownerId = JWT userId` 下推查询）；不进入深周报素材（深周报只取双方可见 = 慢信正文 + 共读归档）；汤圆可读素材仅限本人私有画像（仅本人，受 `mirror` 开关控制）+ 两方的信 + 会话上下文。待聊标记（`readyToChat`）已落地为 `slow_letters.chatPending: { [receiverId]: true }`：`slow_letter_core.read()` 首次拆信时与 `openedAt` 同事务写入 `true`，首轮 `letter_chat/send` 成功时与两条消息同事务置 `false`；`readyToChat = 已送达 && openedAt !== null && chatPending[userId] === true`，仅收信人本人可查。

## 10. 隔离条件（红线）

1. 任何读写前先经 `relationship_core.authorize(userId)` 取 `relationshipId`；失败（7001）→ Agent `13003`。
2. 私有表（`agent_profiles` 私有层、`reading_notes`、`letter_chats`）查询必须带 `ownerId = JWT userId` + `relationshipId`；禁止先查全关系再内存过滤。
3. 共享表（含 `coread_circles`）按 `relationshipId`（及 `bookId`、`date` 等）过滤；写入的作者 / 归属字段一律来自 JWT。
4. 所有集合 `ADMINONLY`，前端不直写；`agent_profiles / agent_signals / agent_consents / daily_questions` 与 v2.2 新集合（`coread_circles`、`letter_chats`）仅云函数写入。
5. 身份字段只来自 JWT：请求体带 `userId / partnerId / ownerId / ...` → `13002`。
6. 解绑后关系 `status !== 'active'`，旧 `relationshipId` 下全部数据不可达；跨对隔离由每条查询的 `relationshipId` 保证。
7. v2.2 可见性一条规则：单人线（`letter_chats`）仅本人；共读线（`annotations` 多轮召唤、`coread_circles`）与周报（轻 + 深）双方可见；「汤圆的记录」不再混装不同可见性的内容。

## 11. 逐项对照 v2.2 §3.1 + 设计结论（无缺项清单）

| 集合 | §3.1 要求字段 | 本模型覆盖 | 索引（COLLECTIONS 真源） |
| --- | --- | --- | --- |
| `agent_profiles` | `_id / relationshipId`、`ownerId / layer`、`kind`（fact/pattern，judgment 禁止）、`content / confidence`、`sourceRef`、`createdAt / updatedAt / supersededBy` | ✅ 全部（另加 `status` 对齐契约；v2.2 用户侧不露出画像页） | relationship、relationship_owner、relationship_layer |
| `agent_signals` | 只记行为观察，不记评价，事件聚合写入，前端不写 | ✅ `type / facts / window / createdAt` + 通用字段 | relationship、relationship_type_created |
| `agent_consents` | 镜子开关（默认开）、首次知情已读（v2.2 去掉阶段回顾双方同意） | ✅ `target / on` + `ownerId`，`target` 仅 `mirror / notice_read`，唯一索引防重 | relationship、relationship_owner_target（unique） |
| `daily_questions` | `date / relationshipId / subjectId`、`questionSubject / questionGuess`、`answerSubject / answerGuess`、`revealedAt / expiredAt`、`profileSuggestions` | ✅ 全部（另加 `answeredAt` 于答案对象、`createdAt / updatedAt`） | relationship、relationship_date（unique） |
| `books` | 沿用共读设计（契约 §3.5.10–3.5.11、3.5.15） | ✅ `title / author / cover / chapters / status / source / lastAnchors / clientRequestId`；v2.2 单方「读完了」标记 `finishedBy`（§5） | relationship、relationship_status、relationship_request（unique） |
| `annotations` | 共享批注 + `kind: 'agent_question'`（v2.2 content 改 `{"turns":[{"q","a"},…]}` 多轮），按 `(createdAt, annotationId)` 排序（契约 §3.5.12–3.5.13） | ✅ `bookId / anchorId / authorId / authorName / kind / content / summonId? / clientRequestId / createdAt` | relationship、book_sync、book_author、relationship_request（unique） |
| `reading_notes` | 私有笔记，仅本人可读（契约 §3.5.14） | ✅ `ownerId / bookId / anchorId? / content / tags / archived / clientRequestId` | relationship、owner_book、relationship_request（unique） |
| `coread_circles`（v2.2 新） | 读书会日期节点 + 消息数组；每消息 `messageId / role('user'｜'agent') / authorId? / authorName / content / replyTo? / fallback? / createdAt`；开场为节点首条 agent 消息；不塞 `annotations`（契约 §3.5.17–§3.5.18） | ✅ §8（定稿，待建表） | relationship、relationship_book_date（unique） |
| `letter_chats`（v2.2 新） | 慢信读后深聊消息；`messageId / role('user'｜'agent') / content / replyTo? / fallback? / createdAt`；仅本人可读；不进深周报（契约 §3.5.19） | ✅ §9（定稿，待建表） | relationship、owner_letter、owner_letter_request（unique） |

> 建表执行：`node cloudbase/tools/slow-letter-cloud.js provision <envId>`（仅队长执行，演示环境；个人环境可由环境主人执行）。v2.2 新集合（`coread_circles`、`letter_chats`）已增补进 `COLLECTIONS`，待队长对演示环境执行 `provision` 建表。
