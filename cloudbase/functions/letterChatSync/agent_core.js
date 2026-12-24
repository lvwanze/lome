// agent_core.js —— 汤圆 Agent 编排：参数校验 → 关系/授权 → 拼 prompt → 调模型 → 口径校验 → 兜底
//
// 真源位于 cloudbase/functions/，改动后执行 node cloudbase/tools/sync-agent.js 同步到各函数目录。
// 模型适配 callModel 收敛在本文件：密钥 / 地址 / 模型名走环境变量，超时 8s，mode → model 配置表。

const { BusinessError, fail } = require('./relationship_core');
const { buildPrompt } = require('./agent_prompts');
const guard = require('./agent_guard');

// agent/invoke 对外只开放这三种模式；daily 只走猜题三个专用接口（内部由本模块 daily 处理器生成）
const INVOKE_MODES = ['weekly', 'coread', 'insight'];
const CORE_MODES = ['weekly', 'coread', 'insight', 'daily'];

// mode → model 配置表：换模型只改云函数环境变量，不改代码
//   AGENT_MODEL_WEEKLY / AGENT_MODEL_COREAD / AGENT_MODEL_INSIGHT / AGENT_MODEL_DAILY / AGENT_MODEL_LETTER_CHAT
//   未单设的模式回落到 AGENT_MODEL_DEFAULT，再回落到表里的默认模型名
//   地址与密钥：AGENT_MODEL_BASE_URL（拼 /chat/completions）或 AGENT_MODEL_ENDPOINT、AGENT_MODEL_API_KEY
const DEFAULT_TIMEOUT_MS = 8000;
const MODEL_ROUTES = {
  weekly: { envKey: 'AGENT_MODEL_WEEKLY', defaultModel: 'deepseek-chat' },
  coread: { envKey: 'AGENT_MODEL_COREAD', defaultModel: 'deepseek-chat' },
  insight: { envKey: 'AGENT_MODEL_INSIGHT', defaultModel: 'deepseek-chat' },
  daily: { envKey: 'AGENT_MODEL_DAILY', defaultModel: 'deepseek-chat' },
  letter_chat: { envKey: 'AGENT_MODEL_LETTER_CHAT', defaultModel: 'deepseek-chat' },
};

class ModelError extends Error {
  constructor(code, message) {
    super(message);
    this.name = 'ModelError';
    this.code = code;
  }
}

function resolveModelConfig(mode, env = process.env) {
  const route = MODEL_ROUTES[mode] || {};
  const baseUrl = String(env.AGENT_MODEL_BASE_URL || '').trim().replace(/\/+$/, '');
  const endpoint = String(env.AGENT_MODEL_ENDPOINT || '').trim() || (baseUrl ? `${baseUrl}/chat/completions` : '');
  const apiKey = String(env.AGENT_MODEL_API_KEY || '').trim();
  const model = String(env[route.envKey] || env.AGENT_MODEL_DEFAULT || route.defaultModel || '').trim();
  const configured = Number(env.AGENT_MODEL_TIMEOUT_MS);
  const timeoutMs = Number.isFinite(configured) && configured > 0 ? configured : DEFAULT_TIMEOUT_MS;
  return { mode, endpoint, apiKey, model, timeoutMs, ready: !!(endpoint && apiKey && model) };
}

// 单个模型调用入口：OpenAI 兼容 chat/completions；超时 / 网络 / 非 2xx / 空回复一律抛 ModelError
async function callModel(prompt, options = {}) {
  const config = resolveModelConfig(options.mode, options.env || process.env);
  if (!config.ready) throw new ModelError('not_configured', '模型服务未配置');
  const fetchImpl = options.fetch || globalThis.fetch;
  if (typeof fetchImpl !== 'function') throw new ModelError('not_configured', '当前运行环境不支持 fetch');
  const controller = new AbortController();
  let timedOut = false;
  const timer = setTimeout(() => { timedOut = true; controller.abort(); }, config.timeoutMs);
  try {
    const response = await fetchImpl(config.endpoint, {
      method: 'POST',
      headers: { 'content-type': 'application/json', authorization: `Bearer ${config.apiKey}` },
      body: JSON.stringify({ model: config.model, messages: [{ role: 'user', content: prompt }], temperature: 0.4, stream: false }),
      signal: controller.signal,
    });
    if (!response || !response.ok) throw new ModelError('http_error', `模型服务返回异常（${response ? response.status : '无响应'}）`);
    const payload = await response.json();
    const content = payload && payload.choices && payload.choices[0] && payload.choices[0].message && payload.choices[0].message.content;
    if (typeof content !== 'string' || !content.trim()) throw new ModelError('empty', '模型返回为空');
    return content.trim();
  } catch (error) {
    if (error instanceof ModelError) throw error;
    if (timedOut || (error && error.name === 'AbortError')) throw new ModelError('timeout', '模型调用超时');
    throw new ModelError('network', '模型服务不可达');
  } finally {
    clearTimeout(timer);
  }
}

function isIsoDate(value) {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const [year, month, day] = value.split('-').map(Number);
  const date = new Date(Date.UTC(year, month - 1, day));
  return date.getUTCFullYear() === year && date.getUTCMonth() === month - 1 && date.getUTCDate() === day;
}

function parseRange(range) {
  if (!range || typeof range !== 'object' || Array.isArray(range)) fail(13002, 'range 缺失或不合法');
  const { start, end } = range;
  if (!isIsoDate(start) || !isIsoDate(end)) fail(13002, 'range 日期格式应为 YYYY-MM-DD');
  const startMs = Date.parse(`${start}T00:00:00Z`);
  const endMs = Date.parse(`${end}T00:00:00Z`);
  if (startMs > endMs) fail(13002, 'range 起始日期不能晚于结束日期');
  if ((endMs - startMs) / 86400000 > 366) fail(13002, 'range 跨度不能超过 366 天');
  return { start, end };
}

// anchorId = bookId:chapterIdx:paraIdx；章段零基、无前导零、bookId 不含半角冒号（T0.2）
function parseAnchor(anchorId) {
  if (typeof anchorId !== 'string') return null;
  const match = anchorId.match(/^([^:]+):(0|[1-9]\d*):(0|[1-9]\d*)$/);
  if (!match) return null;
  return { bookId: match[1], chapterIdx: Number(match[2]), paraIdx: Number(match[3]) };
}

// 授权（consent）读取：所有 AI 读内容的链路先查 agent_consents。
// 查询一律带 relationshipId + ownerId（由 JWT userId 决定），不做"先查后过滤"。
function consentDocId(relationshipId, ownerId, target) {
  return `${relationshipId}_${target}_${ownerId}`;
}

async function readConsents(store, relationshipId, userId, partnerId) {
  const own = (target) => store.query('agent_consents', { relationshipId, ownerId: userId, target }, { limit: 1 });
  const [mirror, letterReviewOwn, letterReviewPartner, noticeRead] = await Promise.all([
    own('mirror'),
    own('letter_review'),
    store.query('agent_consents', { relationshipId, ownerId: partnerId, target: 'letter_review' }, { limit: 1 }),
    own('notice_read'),
  ]);
  return {
    mirror: mirror.length ? mirror[0].on === true : true, // 镜子开关默认开：无记录视为开
    letterReviewOwn: !!(letterReviewOwn[0] && letterReviewOwn[0].on === true),
    letterReviewPartner: !!(letterReviewPartner[0] && letterReviewPartner[0].on === true),
    noticeRead: !!(noticeRead[0] && noticeRead[0].on === true),
  };
}

function createAgentCore(deps = {}) {
  const { store, relationships } = deps;
  if (!store || !relationships) throw new Error('createAgentCore 需要 store 与 relationships');
  const env = deps.env || process.env;
  const fetchImpl = deps.fetch;
  const model = deps.callModel || ((prompt, options = {}) => callModel(prompt, { ...options, env, fetch: options.fetch || fetchImpl }));

  async function loadContext(userId) {
    try {
      const ctx = await relationships.authorize(userId);
      return { ...ctx, partnerId: ctx.partner._id };
    } catch (error) {
      if (error instanceof BusinessError && error.code === 7001) fail(13003, '未绑定伴侣或当前关系不可用');
      throw error;
    }
  }

  function requireString(value, code, message) {
    if (typeof value !== 'string' || !value.trim()) fail(code, message);
    return value.trim();
  }

  // 调模型并做 JSON/结构/禁词校验：模型返回不合规 → 13006；调模型本身失败（超时/不可达）原样抛出交给兜底
  async function askModel(mode, promptData, meta) {
    const prompt = buildPrompt(mode, promptData);
    const raw = await model(prompt, { mode });
    const parsed = guard.parseModelJson(raw);
    if (!parsed) fail(13006, '模型输出未通过校验');
    const checked = guard.validateOutput(mode, parsed, meta);
    if (!checked.ok) fail(13006, '模型输出未通过校验');
    return checked.value;
  }

  // 模型不可达/超时 → 该模式的模板兜底（data.fallback = true）；无模板或模板自身不过闸 → 13005
  async function askWithFallback(mode, promptData, meta, fallbackContext, wrap) {
    let value;
    try {
      value = await askModel(mode, promptData, meta);
    } catch (error) {
      if (error instanceof BusinessError) throw error;
      const template = guard.fallbackFor(mode, fallbackContext);
      if (!template) fail(13005, '模型调用失败且无可用兜底结果');
      const { fallback, ...fields } = template;
      const checked = guard.validateOutput(mode, fields, meta);
      if (!checked.ok) fail(13005, '模型调用失败且无可用兜底结果');
      return wrap(checked.value, true);
    }
    return wrap(value, false);
  }

  const handlers = {
    async weekly(ctx, params) {
      const range = parseRange(params.range);
      // W2.1 接入前：确定性聚合为空（stats: null）；接入后只填 stats，模板与 prompt 同步受益
      const promptData = { mode: 'weekly', range, stats: null };
      return askWithFallback('weekly', promptData, {}, { stats: null }, (value, fallback) => ({
        summary: value.summary, mood: value.mood, highlight: value.highlight, fallback,
      }));
    },

    async coread(ctx, params) {
      const bookId = requireString(params.bookId, 13002, 'bookId 缺失或不合法');
      if (bookId.includes(':')) fail(13202, '锚点无效或不属于当前书目');
      const anchorId = requireString(params.anchorId, 13002, 'anchorId 缺失或不合法');
      const anchor = parseAnchor(anchorId);
      if (!anchor || anchor.bookId !== bookId) fail(13202, '锚点无效或不属于当前书目');
      const passage = requireString(params.passage, 13002, 'passage 缺失或不合法');
      if (passage.length > 4000) fail(13206, '批注、笔记或提问内容无效');
      const trigger = params.trigger;
      if (trigger !== 'inline' && trigger !== 'finish') fail(13002, 'trigger 只能为 inline 或 finish');
      let question = '';
      if (trigger === 'inline') {
        question = requireString(params.question, 13002, 'inline 需要提供 question');
        if (question.length > 300) fail(13206, '批注、笔记或提问内容无效');
      } else if (params.question !== undefined && typeof params.question !== 'string') {
        fail(13002, 'question 不合法');
      }
      const meta = trigger === 'inline' ? { trigger, userQuestion: question } : { trigger };
      const promptData = {
        mode: 'coread', bookId, anchorId, passage, trigger,
        sharedAnnotations: [], // C6.4 接入：读当前锚点附近共享批注；angle 仅取本人授权内容，绝不出现在输出
        ...(trigger === 'inline' ? { userQuestion: question } : {}),
      };
      return askWithFallback('coread', promptData, meta, { trigger, question }, (value, fallback) => ({
        question: trigger === 'inline' ? question : value.question,
        answer: value.answer,
        anchorId,
        fallback,
      }));
    },

    async insight(ctx, params, consents) {
      const source = params.source;
      if (source !== 'weekly' && source !== 'letter_review') fail(13002, 'source 只能为 weekly 或 letter_review');
      if (source === 'letter_review' && !(consents.letterReviewOwn && consents.letterReviewPartner)) {
        fail(13004, '阶段回顾需要双方同意');
      }
      // W2.3 / R5.1 接入前：facts 占位；letter_review 的主题频次由阶段回顾统计后填入
      const facts = source === 'letter_review' ? { topics: [] } : null;
      const promptData = { mode: 'insight', source, facts };
      return askWithFallback('insight', promptData, {}, { source, topics: [] }, (value, fallback) => ({
        observation: value.observation, question: value.question, fallback,
      }));
    },

    // daily 不走 agent/invoke（由猜题专用接口在 Q3.1 接入）；处理器在此保证四个 mode 都可分发
    async daily(ctx, params) {
      if (params.date !== undefined && !isIsoDate(params.date)) fail(13002, 'date 格式应为 YYYY-MM-DD');
      const promptData = { mode: 'daily', date: params.date || null };
      return askWithFallback('daily', promptData, {}, {}, (value, fallback) => ({
        questionSubject: value.questionSubject, questionGuess: value.questionGuess, fallback,
      }));
    },
  };

  async function invoke({ userId, mode, params = {} }) {
    if (typeof mode !== 'string' || !CORE_MODES.includes(mode)) fail(13001, '不支持的调用模式');
    const ctx = await loadContext(userId);
    // 所有模式先查授权：weekly 不强依赖授权；coread 用 mirror 决定是否读取私有角度；letter_review 需双方同意
    const consents = await readConsents(store, ctx.relationshipId, userId, ctx.partnerId);
    return handlers[mode](ctx, params, consents);
  }

  return { invoke };
}

module.exports = {
  createAgentCore,
  callModel,
  resolveModelConfig,
  readConsents,
  consentDocId,
  isIsoDate,
  parseRange,
  parseAnchor,
  ModelError,
  INVOKE_MODES,
  CORE_MODES,
  MODEL_ROUTES,
  DEFAULT_TIMEOUT_MS,
};
