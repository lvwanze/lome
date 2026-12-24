// agent_letter_chat.js —— 慢信读后深聊（F5.1 / M4.4 后端）：仅本人的多轮对话 + 待聊标记
//
// 两条入口：letterChatSend（POST /api/v1/agent/letter_chat/send）、letterChatSync（GET /api/v1/agent/letter_chat/sync）。
// 契约见 docs/api-contract.md §3.5.19；集合与隔离口径见 docs/agent-data-model.md §9。
// 真源位于 cloudbase/functions/，改动后执行 node cloudbase/tools/sync-agent.js 同步到各函数目录。

const { createHash } = require('node:crypto');
const { BusinessError, fail } = require('./relationship_core');
const { buildPrompt } = require('./agent_prompts');
const guard = require('./agent_guard');
const { callModel, readConsents } = require('./agent_core');
const { createCrypto } = require('./slow_letter_crypto');

const LETTERS = 'slow_letters';
const CHATS = 'letter_chats';
const UUID_V4 = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const RESOURCE_ID = /^[a-zA-Z0-9_-]{1,160}$/;
const MAX_CONTENT_CHARS = 2000;
const PAGE_SIZE = 50;
const HISTORY_LIMIT = 12;
const LETTER_CONTEXT_LIMIT = 6;
const LETTER_CONTEXT_CHARS = 1200;
const PROFILE_LIMIT = 10;
const CURSOR_TTL_MS = 86400000;
const TZ_OFFSET_MS = 8 * 3600000;

const hash = (value) => createHash('sha256').update(value).digest('hex');
// 北京时间 ISO 8601（带毫秒：同一秒内多轮仍能按字符串稳定排序）
const isoTime = (ms) => new Date(ms + TZ_OFFSET_MS).toISOString().replace('Z', '+08:00');
const clip = (text, max) => (typeof text === 'string' && text.length > max ? `${text.slice(0, max)}…` : text);

function checkAllowed(params, keys) {
  if (!params || typeof params !== 'object' || Array.isArray(params) || Object.keys(params).some((key) => !keys.includes(key))) {
    fail(13002, '请求参数不合法');
  }
}

function createLetterChat(deps = {}) {
  const { store, relationships } = deps;
  if (!store || !relationships) throw new Error('createLetterChat 需要 store 与 relationships');
  const env = deps.env || process.env;
  const fetchImpl = deps.fetch;
  const model = deps.callModel || ((prompt, options = {}) => callModel(prompt, { ...options, env, fetch: options.fetch || fetchImpl }));
  const now = deps.now || Date.now;
  const inflight = new Map();
  let crypt = deps.crypt || null;

  function getCrypt() {
    if (!crypt) {
      let keys = {};
      try { keys = JSON.parse(process.env.LETTER_MASTER_KEYS || '{}'); } catch { keys = {}; }
      crypt = createCrypto(keys, process.env.LETTER_ACTIVE_KEY_VERSION);
    }
    return crypt;
  }

  async function currentContext(userId, transaction) {
    try {
      const ctx = await relationships.current(userId, transaction);
      return { ...ctx, partnerId: ctx.partner._id };
    } catch (error) {
      if (error instanceof BusinessError && error.code === 7001) fail(13003, '未绑定伴侣或当前关系不可用');
      throw error;
    }
  }

  // 读后深聊只属于收信人本人：寄信人、其他关系及无权访问的信统一 12002，不透露存在性
  async function loadLetter(context, userId, letterId, transaction) {
    const letter = await store.get(LETTERS, letterId, transaction);
    if (!letter || letter.relationshipId !== context.relationshipId || letter.senderId !== context.partnerId || letter.receiverId !== userId || letter.senderId === letter.receiverId) {
      fail(12002, '信件不可用');
    }
    return letter;
  }

  function requireReady(letter, time) {
    if (!(letter.arriveTime <= time) || letter.openedAt === null) fail(13004, '慢信读后深聊尚未就绪');
  }

  function payloadOf(letter) {
    return JSON.parse(getCrypt().decrypt(letter.sealed, `letter:${letter._id}`).toString('utf8'));
  }

  async function loadHistory(context, userId, letterId) {
    const rows = await store.query(CHATS, { relationshipId: context.relationshipId, ownerId: userId, letterId }, {
      order: [['createdAt', 'desc'], ['_id', 'desc']],
      limit: HISTORY_LIMIT,
    });
    return rows.reverse().map((row) => ({ role: row.role, content: row.content }));
  }

  // 本人私有画像：仅本人授权（mirror 开关，默认开）时读取，ownerId 下推到查询
  async function loadProfile(context, userId) {
    const consents = await readConsents(store, context.relationshipId, userId, context.partnerId);
    if (!consents.mirror) return [];
    const rows = await store.query('agent_profiles', {
      relationshipId: context.relationshipId, ownerId: userId, layer: 'private', status: 'active',
    }, { order: [['updatedAt', 'desc']], limit: PROFILE_LIMIT });
    return rows.map((row) => (typeof row.content === 'string' ? row.content.trim() : '')).filter(Boolean).map((text) => clip(text, 200));
  }

  // 双方的信：仅取当前关系中本人有权阅读的（本人寄出的 + 已送达给本人的）；当前这封单独放 letter
  async function loadReadableLetters(context, userId, currentLetterId, time) {
    const rows = await store.query(LETTERS, {
      relationshipId: context.relationshipId,
      $or: [{ senderId: userId }, { receiverId: userId, arriveTime: { $lte: time } }],
    }, { order: [['createTime', 'desc']], limit: LETTER_CONTEXT_LIMIT + 1 });
    const result = [];
    for (const letter of rows) {
      if (letter._id === currentLetterId || letter.senderId === letter.receiverId) continue;
      if (![userId, context.partnerId].includes(letter.senderId) || ![userId, context.partnerId].includes(letter.receiverId)) continue;
      try {
        const { title, content } = payloadOf(letter);
        result.push({ direction: letter.senderId === userId ? 'sent' : 'received', title, content: clip(content, LETTER_CONTEXT_CHARS), createTime: isoTime(letter.createTime) });
      } catch { /* 单封密文异常不阻断本次深聊 */ }
      if (result.length >= LETTER_CONTEXT_LIMIT) break;
    }
    return result;
  }

  // 模型失败 / 8 秒超时 / 输出不合规 → 安全模板（契约 §3.5.19：统一标记 fallback:true）；模板自身不过闸才 13005
  async function generateReply(promptData) {
    try {
      const prompt = buildPrompt('letter_chat', promptData);
      const raw = await model(prompt, { mode: 'letter_chat' });
      const parsed = guard.parseModelJson(raw);
      const checked = parsed ? guard.validateOutput('letter_chat', parsed) : null;
      if (checked && checked.ok) return { reply: checked.value.reply, fallback: false };
    } catch { /* 模型不可达 / 超时 / 解析异常：落到模板 */ }
    const template = guard.fallbackFor('letter_chat', {});
    if (!template) fail(13005, '模型调用失败且无可用兜底结果');
    const { fallback: _ignored, ...fields } = template;
    const checked = guard.validateOutput('letter_chat', fields);
    if (!checked.ok) fail(13005, '模型调用失败且无可用兜底结果');
    return { reply: checked.value.reply, fallback: true };
  }

  async function replay(userMessage, context, userId, letterId, content, replyId) {
    if (userMessage.relationshipId !== context.relationshipId || userMessage.ownerId !== userId || userMessage.letterId !== letterId || userMessage.role !== 'user') fail(12002, '信件不可用');
    if (userMessage.content !== content) fail(12005, '幂等键已用于其他深聊内容');
    const reply = await store.get(CHATS, replyId);
    if (!reply || reply.replyTo !== userMessage._id || reply.role !== 'agent') throw new Error('慢信深聊回复缺失');
    return { messageId: userMessage._id, replyId, fallback: reply.fallback === true };
  }

  async function sendOnce(userId, letterId, content, requestId, messageId, replyId) {
    // 阶段 1：只读校验 + 重放检查 + 组装上下文（不持有事务调模型）
    const context = await currentContext(userId);
    const letter = await loadLetter(context, userId, letterId);
    const time = now();
    requireReady(letter, time);
    const existing = await store.get(CHATS, messageId);
    if (existing) return replay(existing, context, userId, letterId, content, replyId);
    const history = await loadHistory(context, userId, letterId);
    if (letter.chatPending?.[userId] !== true && !history.length) fail(13004, '慢信读后深聊尚未就绪');
    const { title, content: body } = payloadOf(letter);
    const promptData = {
      mode: 'letter_chat',
      letter: { title, content: body },
      readableLetters: await loadReadableLetters(context, userId, letterId, time),
      profile: await loadProfile(context, userId),
      history,
      userMessage: content,
    };
    const { reply, fallback } = await generateReply(promptData);

    // 阶段 2：同一事务写入本人消息 + 汤圆回复，并在首轮成功后清除待聊标记
    return store.transaction(async (transaction) => {
      const ctx = await currentContext(userId, transaction);
      const fresh = await loadLetter(ctx, userId, letterId, transaction);
      requireReady(fresh, now());
      const again = await store.get(CHATS, messageId, transaction);
      if (again) return replay(again, ctx, userId, letterId, content, replyId);
      if (fresh.chatPending?.[userId] !== true) {
        const any = await store.query(CHATS, { relationshipId: ctx.relationshipId, ownerId: userId, letterId }, { limit: 1 });
        if (!any.length) fail(13004, '慢信读后深聊尚未就绪');
      }
      const last = await store.query(CHATS, { relationshipId: ctx.relationshipId, ownerId: userId, letterId }, { order: [['createdAt', 'desc'], ['_id', 'desc']], limit: 1 });
      let stamp = now();
      const lastMs = last.length ? Date.parse(last[0].createdAt) : NaN;
      if (Number.isFinite(lastMs) && stamp <= lastMs) stamp = lastMs + 1; // 同一毫秒多轮也保证时间单调
      const createdAt = isoTime(stamp);
      const owner = { relationshipId: ctx.relationshipId, ownerId: userId, letterId };
      await store.put(CHATS, messageId, { ...owner, role: 'user', content, clientRequestId: requestId, createdAt }, transaction);
      await store.put(CHATS, replyId, { ...owner, role: 'agent', content: reply, replyTo: messageId, fallback, clientRequestId: `reply:${requestId}`, createdAt }, transaction);
      if (fresh.chatPending?.[userId] === true) await store.update(LETTERS, letterId, { chatPending: { [userId]: false } }, transaction);
      return { messageId, replyId, fallback };
    });
  }

  return {
    async send(userId, params) {
      checkAllowed(params, ['letterId', 'content', 'clientRequestId']);
      if (typeof params.letterId !== 'string' || !RESOURCE_ID.test(params.letterId)) fail(13002, 'letterId 缺失或不合法');
      if (typeof params.content !== 'string' || !params.content.trim() || params.content.trim().length > MAX_CONTENT_CHARS) fail(13002, 'content 缺失、为空或过长');
      if (typeof params.clientRequestId !== 'string' || !UUID_V4.test(params.clientRequestId)) fail(13002, 'clientRequestId 缺失或不合法');
      const letterId = params.letterId;
      const content = params.content.trim();
      const requestId = params.clientRequestId.toLowerCase();
      const digest = hash(`${userId}:${letterId}:${requestId}`).slice(0, 40);
      const messageId = `lcm_${digest}`;
      const replyId = `lcr_${digest}`;
      const key = `${userId}:${letterId}:${requestId}`;
      const pending = inflight.get(key);
      if (pending) {
        if (pending.content !== content) fail(12005, '幂等键已用于其他深聊内容');
        return pending.promise;
      }
      const promise = sendOnce(userId, letterId, content, requestId, messageId, replyId).finally(() => inflight.delete(key));
      inflight.set(key, { content, promise });
      return promise;
    },

    async sync(userId, params) {
      checkAllowed(params, ['letterId', 'cursor']);
      if (typeof params.letterId !== 'string' || !RESOURCE_ID.test(params.letterId)) fail(13002, 'letterId 缺失或不合法');
      const letterId = params.letterId;
      if (params.cursor !== undefined && (typeof params.cursor !== 'string' || !params.cursor)) fail(13002, 'cursor 不合法');
      const context = await currentContext(userId);
      const letter = await loadLetter(context, userId, letterId);
      const time = now();
      requireReady(letter, time);
      let cursor = null;
      if (params.cursor !== undefined) {
        const verifier = getCrypt();
        try { cursor = verifier.verify(params.cursor, 'letter-chat-cursor'); } catch { fail(13002, '游标无效或已过期'); }
        if (cursor.userId !== userId || cursor.relationshipId !== context.relationshipId || cursor.letterId !== letterId || !Number.isFinite(cursor.expiresAt) || cursor.expiresAt <= time || typeof cursor.createdAt !== 'string' || typeof cursor.messageId !== 'string' || !RESOURCE_ID.test(cursor.messageId)) {
          fail(13002, '游标无效或已过期');
        }
      }
      const base = { relationshipId: context.relationshipId, ownerId: userId, letterId };
      const filter = cursor ? { ...base, $or: [{ createdAt: { $gt: cursor.createdAt } }, { createdAt: cursor.createdAt, _id: { $gt: cursor.messageId } }] } : base;
      const rows = await store.query(CHATS, filter, { order: [['createdAt', 'asc'], ['_id', 'asc']], limit: PAGE_SIZE + 1 });
      const hasMore = rows.length > PAGE_SIZE;
      const page = rows.slice(0, PAGE_SIZE);
      const seen = new Set();
      const items = [];
      for (const row of page) {
        if (seen.has(row._id)) continue;
        seen.add(row._id);
        const item = { messageId: row._id, role: row.role, content: row.content, createdAt: row.createdAt };
        if (row.role === 'agent') {
          item.replyTo = row.replyTo;
          item.fallback = row.fallback === true;
        }
        items.push(item);
      }
      let nextCursor = null;
      const last = page[page.length - 1];
      if (hasMore && last) nextCursor = getCrypt().sign({ userId, relationshipId: context.relationshipId, letterId, createdAt: last.createdAt, messageId: last._id, expiresAt: time + CURSOR_TTL_MS }, 'letter-chat-cursor');
      else if (!items.length && params.cursor !== undefined) nextCursor = params.cursor; // 空页保留原游标
      return { readyToChat: letter.chatPending?.[userId] === true, items, nextCursor, hasMore };
    },
  };
}

module.exports = { createLetterChat, LETTERS, CHATS, MAX_CONTENT_CHARS, PAGE_SIZE };
