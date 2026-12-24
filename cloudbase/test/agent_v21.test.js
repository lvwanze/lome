const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const jwt = require('jsonwebtoken');
const rootCore = require('../functions/agent_core');
const syncedCore = require('../functions/agentInvoke/agent_core');
const rootRels = require('../functions/relationship_core');
const syncedRels = require('../functions/agentInvoke/relationship_core');
const { buildPrompt, BASE_PROMPT, OUTPUT_RULE } = require('../functions/agent_prompts');
const { createHandler } = require('../functions/agentInvoke/index.js');
const { ROUTES, COLLECTIONS } = require('../tools/slow-letter-cloud');

process.env.JWT_SECRET = process.env.JWT_SECRET || 'lome-agent-v21-test-secret';
const WEEKLY_RANGE = { start: '2026-12-14', end: '2026-12-20' };
const WEEKLY_OK = JSON.stringify({ summary: '这周留下了三条留言。', mood: '平静', highlight: '周六一起散步' });

// 内存实现模拟事务串行化、回滚和查询；不访问真实用户数据。
class MemoryStore {
  constructor() { this.collections = new Map(); this.files = new Map(); this.queue = Promise.resolve(); }
  collection(name) { if (!this.collections.has(name)) this.collections.set(name, new Map()); return this.collections.get(name); }
  async get(name, id) { const value = this.collection(name).get(id); return value ? structuredClone(value) : null; }
  async put(name, id, value) { this.collection(name).set(id, { ...structuredClone(value), _id: id }); }
  async update(name, id, value) { const original = await this.get(name, id); if (!original) throw new Error('不存在'); await this.put(name, id, { ...original, ...value }); }
  async remove(name, id) { this.collection(name).delete(id); }
  async transaction(callback) {
    const preceding = this.queue;
    let release; this.queue = new Promise((resolve) => { release = resolve; });
    await preceding;
    const snapshot = structuredClone(this.collections);
    try { return await callback({}); } catch (error) { this.collections = snapshot; throw error; } finally { release(); }
  }
  matches(value, filter) {
    return Object.entries(filter).every(([key, expected]) => {
      if (key === '$or') return expected.some((condition) => this.matches(value, condition));
      if (key === '$and') return expected.every((condition) => this.matches(value, condition));
      if (expected && typeof expected === 'object') return Object.entries(expected).every(([operator, operand]) => ({ $lt: () => value[key] < operand, $lte: () => value[key] <= operand, $gt: () => value[key] > operand, $gte: () => value[key] >= operand })[operator]());
      return value[key] === expected;
    });
  }
  async query(name, filter, { order = [], limit = 20 } = {}) {
    const values = [...this.collection(name).values()].filter((value) => this.matches(value, filter));
    values.sort((a, b) => {
      for (const [field, direction] of order) if (a[field] !== b[field]) return (a[field] < b[field] ? -1 : 1) * (direction === 'asc' ? 1 : -1);
      return 0;
    });
    return structuredClone(values.slice(0, limit));
  }
  async count(name, filter) { return [...this.collection(name).values()].filter((value) => this.matches(value, filter)).length; }
}

const code = (expected) => (error) => error.code === expected;

function sign(userId) {
  return jwt.sign({ userId }, process.env.JWT_SECRET, { algorithm: 'HS256', expiresIn: '1h' });
}

function fakeAuth(store) {
  return async (event = {}) => {
    const headers = Object.fromEntries(Object.entries(event.headers || {}).map(([key, value]) => [key.toLowerCase(), value]));
    const token = String(headers.authorization || '').replace(/^Bearer\s+/i, '') || (typeof event.token === 'string' ? event.token : '');
    if (!token) return { error: { code: 4001, message: '未登录' } };
    try {
      const decoded = jwt.verify(token, process.env.JWT_SECRET);
      const user = await store.get('users', decoded.userId);
      if (!user) return { error: { code: 4002, message: '用户不存在' } };
      return { userId: decoded.userId, user, partnerId: user.partnerId || null };
    } catch (error) {
      return { error: { code: 4001, message: 'Token无效或已过期' } };
    }
  };
}

function httpEvent(userId, body, method = 'POST') {
  const headers = userId ? { authorization: `Bearer ${sign(userId)}` } : {};
  const payload = body === undefined ? undefined : (typeof body === 'string' ? body : JSON.stringify(body));
  return { httpMethod: method, headers, body: payload };
}

async function setup({ model, root = false, fetch, env } = {}) {
  const agent = root ? rootCore : syncedCore;
  const relMod = root ? rootRels : syncedRels;
  const store = new MemoryStore();
  for (const [userId, partnerId] of [['a', 'b'], ['b', 'a'], ['c', 'd'], ['d', 'c']]) {
    await store.put('users', userId, { partnerId, isBound: true, nickname: `称呼${userId}` });
  }
  await store.put('users', 'z', { partnerId: null, isBound: false, nickname: '独身' });
  const relationships = relMod.createRelationships(store);
  const relA = await relationships.authorize('a');
  const relC = await relationships.authorize('c');
  const calls = [];
  const coreOptions = { store, relationships };
  if (model) coreOptions.callModel = async (prompt, options) => { calls.push({ prompt, options }); return model(prompt, options); };
  if (fetch) coreOptions.fetch = fetch;
  if (env) coreOptions.env = env;
  const core = agent.createAgentCore(coreOptions);
  const handle = createHandler({ core, getAuthUser: fakeAuth(store) });
  return { store, relationships, core, handle, relA, relC, calls };
}

async function grantLetterReview(store, relationshipId, ownerId, on) {
  await store.put('agent_consents', rootCore.consentDocId(relationshipId, ownerId, 'letter_review'), {
    relationshipId, ownerId, target: 'letter_review', on,
  });
}

// ---------------- 提示词（B1.3） ----------------

test('agent_prompts：四种模式 prompt 拼装完整、含本次数据与输出规则', () => {
  const weekly = buildPrompt('weekly', { mode: 'weekly', range: WEEKLY_RANGE });
  assert.ok(weekly.startsWith(BASE_PROMPT));
  assert.ok(weekly.includes('关系周报'));
  assert.ok(weekly.includes('"start": "2026-12-14"'));
  assert.ok(weekly.endsWith(OUTPUT_RULE));
  for (const mode of ['weekly', 'coread', 'insight', 'daily']) {
    const prompt = buildPrompt(mode, { mode });
    assert.equal(typeof prompt, 'string');
    assert.ok(prompt.includes('【本次数据】'));
    assert.ok(prompt.includes(`"mode": "${mode}"`));
  }
  assert.throws(() => buildPrompt('unknown', {}), /未知的 prompt 模式/);
  assert.ok(BASE_PROMPT.includes('不做裁判'));
});

// ---------------- 模型适配层（B1.4） ----------------

test('callModel：按 mode 读取模型名与地址、拼 OpenAI 兼容请求并返回正文', async () => {
  const env = { AGENT_MODEL_BASE_URL: 'https://model.test/v1/', AGENT_MODEL_API_KEY: 'sk-test', AGENT_MODEL_WEEKLY: 'm-weekly' };
  let seen;
  const fetch = async (url, options) => {
    seen = { url, options };
    return { ok: true, status: 200, json: async () => ({ choices: [{ message: { content: `  ${WEEKLY_OK}  ` } }] }) };
  };
  const raw = await rootCore.callModel('hello prompt', { mode: 'weekly', env, fetch });
  assert.equal(raw, WEEKLY_OK);
  assert.equal(seen.url, 'https://model.test/v1/chat/completions');
  assert.equal(seen.options.headers.authorization, 'Bearer sk-test');
  const body = JSON.parse(seen.options.body);
  assert.equal(body.model, 'm-weekly');
  assert.deepEqual(body.messages, [{ role: 'user', content: 'hello prompt' }]);
  assert.equal(body.stream, false);
});

test('callModel：缺配置 / 非 2xx / 空回复 / 网络错误 / 超时均抛 ModelError', async () => {
  const base = { AGENT_MODEL_BASE_URL: 'https://model.test/v1', AGENT_MODEL_API_KEY: 'sk-test' };
  let called = false;
  await assert.rejects(
    rootCore.callModel('x', { mode: 'weekly', env: {}, fetch: async () => { called = true; } }),
    (error) => error instanceof rootCore.ModelError && error.code === 'not_configured',
  );
  assert.equal(called, false);
  await assert.rejects(rootCore.callModel('x', { mode: 'weekly', env: base, fetch: async () => ({ ok: false, status: 503 }) }), (error) => error.code === 'http_error');
  await assert.rejects(rootCore.callModel('x', { mode: 'weekly', env: base, fetch: async () => ({ ok: true, status: 200, json: async () => ({ choices: [{ message: { content: '   ' } }] }) }) }), (error) => error.code === 'empty');
  await assert.rejects(rootCore.callModel('x', { mode: 'weekly', env: base, fetch: async () => { throw new TypeError('fetch failed'); } }), (error) => error.code === 'network');
  const slow = (url, options) => new Promise((resolve, reject) => {
    options.signal.addEventListener('abort', () => { const error = new Error('aborted'); error.name = 'AbortError'; reject(error); });
  });
  await assert.rejects(rootCore.callModel('x', { mode: 'weekly', env: { ...base, AGENT_MODEL_TIMEOUT_MS: '20' }, fetch: slow }), (error) => error.code === 'timeout');
});

test('resolveModelConfig：mode → model 配置表、默认超时 8s、未配置时 ready=false', () => {
  assert.equal(rootCore.DEFAULT_TIMEOUT_MS, 8000);
  const env = {
    AGENT_MODEL_ENDPOINT: 'https://e.test/chat', AGENT_MODEL_API_KEY: 'k',
    AGENT_MODEL_DEFAULT: 'd-model', AGENT_MODEL_COREAD: 'c-model', AGENT_MODEL_TIMEOUT_MS: '3000',
  };
  const weekly = rootCore.resolveModelConfig('weekly', env);
  assert.deepEqual(weekly, { mode: 'weekly', endpoint: 'https://e.test/chat', apiKey: 'k', model: 'd-model', timeoutMs: 3000, ready: true });
  assert.equal(rootCore.resolveModelConfig('coread', env).model, 'c-model');
  const blank = rootCore.resolveModelConfig('weekly', {});
  assert.equal(blank.ready, false);
  assert.equal(blank.timeoutMs, 8000);
  assert.equal(blank.endpoint, '');
  assert.equal(blank.model, 'deepseek-chat');
});

// ---------------- 授权与关系（B1.1） ----------------

test('readConsents：镜子默认开、阶段回顾默认关、按 ownerId 分开读取', async () => {
  const store = new MemoryStore();
  const rid = 'rel_x';
  assert.equal(rootCore.consentDocId(rid, 'u1', 'mirror'), 'rel_x_mirror_u1');
  let consents = await rootCore.readConsents(store, rid, 'u1', 'u2');
  assert.deepEqual(consents, { mirror: true, letterReviewOwn: false, letterReviewPartner: false, noticeRead: false });
  await store.put('agent_consents', rootCore.consentDocId(rid, 'u1', 'mirror'), { relationshipId: rid, ownerId: 'u1', target: 'mirror', on: false });
  consents = await rootCore.readConsents(store, rid, 'u1', 'u2');
  assert.equal(consents.mirror, false);
  await store.put('agent_consents', rootCore.consentDocId(rid, 'u2', 'letter_review'), { relationshipId: rid, ownerId: 'u2', target: 'letter_review', on: true });
  consents = await rootCore.readConsents(store, rid, 'u1', 'u2');
  assert.equal(consents.letterReviewOwn, false);
  assert.equal(consents.letterReviewPartner, true);
});

test('未绑定 / 关系已结束：调用 agent_core 一律 13003', async () => {
  const s = await setup({ root: true, model: async () => WEEKLY_OK });
  await assert.rejects(s.core.invoke({ userId: 'z', mode: 'weekly', params: { range: WEEKLY_RANGE } }), code(13003));
  await s.store.update('couple_relationships', s.relC.relationshipId, { status: 'ended' });
  await assert.rejects(s.core.invoke({ userId: 'c', mode: 'weekly', params: { range: WEEKLY_RANGE } }), code(13003));
});

// ---------------- weekly（B1.1） ----------------

test('weekly：模型正常返回时严格输出四字段并带 fallback=false', async () => {
  const s = await setup({ root: true, model: async () => `\`\`\`json\n${WEEKLY_OK}\n\`\`\`` });
  const data = await s.core.invoke({ userId: 'a', mode: 'weekly', params: { range: WEEKLY_RANGE } });
  assert.deepEqual(data, { summary: '这周留下了三条留言。', mood: '平静', highlight: '周六一起散步', fallback: false });
  assert.equal(s.calls.length, 1);
  assert.ok(s.calls[0].prompt.includes('"end": "2026-12-20"'));
  assert.equal(s.calls[0].options.mode, 'weekly');
});

test('weekly：模型不可达时走模板兜底 fallback=true，且模板通过口径校验', async () => {
  const s = await setup({ root: true, model: async () => { throw new rootCore.ModelError('network', 'down'); } });
  const data = await s.core.invoke({ userId: 'a', mode: 'weekly', params: { range: WEEKLY_RANGE } });
  assert.equal(data.fallback, true);
  assert.equal(data.mood, '平和');
  assert.equal(typeof data.summary, 'string');
  assert.equal(typeof data.highlight, 'string');
  assert.deepEqual(Object.keys(data).sort(), ['fallback', 'highlight', 'mood', 'summary']);
});

test('weekly：模型输出非法 JSON / 缺字段 / 含禁词一律 13006', async () => {
  const cases = [
    '这不是 JSON',
    JSON.stringify({ summary: '还行', mood: '平静' }),
    JSON.stringify({ summary: '这周你们之间有问题。', mood: '平静', highlight: '散步' }),
  ];
  for (const raw of cases) {
    const s = await setup({ root: true, model: async () => raw });
    await assert.rejects(s.core.invoke({ userId: 'a', mode: 'weekly', params: { range: WEEKLY_RANGE } }), code(13006));
  }
});

test('weekly：range 参数校验失败一律 13002', async () => {
  const s = await setup({ root: true, model: async () => WEEKLY_OK });
  const badRanges = [
    undefined,
    { start: '2026-12-14' },
    { start: '2026-02-30', end: '2026-03-01' },
    { start: '2026-12-21', end: '2026-12-20' },
    { start: '2025-01-01', end: '2026-12-31' },
    { start: '2026/12/14', end: '2026-12-20' },
  ];
  for (const range of badRanges) {
    await assert.rejects(s.core.invoke({ userId: 'a', mode: 'weekly', params: { range } }), code(13002));
  }
  assert.equal(s.calls.length, 0);
});

// ---------------- insight（B1.1） ----------------

test('insight：weekly 源模型正常返回 {observation,question}，主语句式通过口径校验', async () => {
  const observation = '我们观察到，近期三次提到旅行。';
  const question = '下一次想去哪儿？';
  const s = await setup({ root: true, model: async () => JSON.stringify({ observation, question }) });
  const data = await s.core.invoke({ userId: 'a', mode: 'insight', params: { source: 'weekly' } });
  assert.deepEqual(data, { observation, question, fallback: false });
});

test('insight：letter_review 需双方分别同意，缺任意一方 13004', async () => {
  const s = await setup({ root: true, model: async () => JSON.stringify({ observation: '我们观察到，这一阶段的信里，旅行被反复提起三次。', question: '下一封信想不想多聊聊那次旅行？' }) });
  await assert.rejects(s.core.invoke({ userId: 'a', mode: 'insight', params: { source: 'letter_review' } }), code(13004));
  await grantLetterReview(s.store, s.relA.relationshipId, 'a', true);
  await assert.rejects(s.core.invoke({ userId: 'a', mode: 'insight', params: { source: 'letter_review' } }), code(13004));
  await grantLetterReview(s.store, s.relA.relationshipId, 'b', false);
  await assert.rejects(s.core.invoke({ userId: 'a', mode: 'insight', params: { source: 'letter_review' } }), code(13004));
  await grantLetterReview(s.store, s.relA.relationshipId, 'b', true);
  const data = await s.core.invoke({ userId: 'a', mode: 'insight', params: { source: 'letter_review' } });
  assert.equal(data.fallback, false);
  assert.equal(typeof data.observation, 'string');
  assert.match(data.question, /？$/);
});

test('insight：同意按关系隔离，另一对的同意不生效', async () => {
  const s = await setup({ root: true, model: async () => JSON.stringify({ observation: '我们观察到，这一阶段的信里，旅行被反复提起三次。', question: '下一封信想不想多聊聊那次旅行？' }) });
  await grantLetterReview(s.store, s.relA.relationshipId, 'a', true);
  await grantLetterReview(s.store, s.relA.relationshipId, 'b', true);
  assert.notEqual(s.relA.relationshipId, s.relC.relationshipId);
  await assert.rejects(s.core.invoke({ userId: 'c', mode: 'insight', params: { source: 'letter_review' } }), code(13004));
  await grantLetterReview(s.store, s.relC.relationshipId, 'c', true);
  await grantLetterReview(s.store, s.relC.relationshipId, 'd', true);
  const data = await s.core.invoke({ userId: 'c', mode: 'insight', params: { source: 'letter_review' } });
  assert.equal(data.fallback, false);
});

test('insight：模型输出用 TA/他/她 作主语或问句无问号 → 13006', async () => {
  const bad = [
    JSON.stringify({ observation: 'TA 这周没有留下记录。', question: '要不要问问 TA 最近怎么样？' }),
    JSON.stringify({ observation: '我们观察到，他这周只写了一条。', question: '周末想不想一起散步？' }),
    JSON.stringify({ observation: '我们观察到，这一周有一次留言。', question: '周末想不想一起散步' }),
  ];
  for (const raw of bad) {
    const s = await setup({ root: true, model: async () => raw });
    await assert.rejects(s.core.invoke({ userId: 'a', mode: 'insight', params: { source: 'weekly' } }), code(13006));
  }
});

test('insight：模型失败走模板兜底；source 参数非法 13002', async () => {
  const s = await setup({ root: true, model: async () => { throw new rootCore.ModelError('timeout', 'slow'); } });
  const data = await s.core.invoke({ userId: 'a', mode: 'insight', params: { source: 'weekly' } });
  assert.equal(data.fallback, true);
  assert.match(data.observation, /^我们观察到/);
  assert.match(data.question, /？$/);
  await assert.rejects(s.core.invoke({ userId: 'a', mode: 'insight', params: { source: 'letters' } }), code(13002));
  await assert.rejects(s.core.invoke({ userId: 'a', mode: 'insight', params: {} }), code(13002));
});

// ---------------- coread（B1.1） ----------------

test('coread inline：question 回填用户原话、answer 取模型，锚点原样返回', async () => {
  const prompt = '用户提问：为什么灯塔偏偏在涨潮时亮起来呢';
  const s = await setup({ root: true, model: async () => JSON.stringify({ question: '模型不该改写的问句', answer: '这一段写得很安静，适合两个人一起读。' }) });
  const data = await s.core.invoke({ userId: 'a', mode: 'coread', params: { bookId: 'b7', anchorId: 'b7:1:0', passage: '灯亮了。', question: prompt, trigger: 'inline' } });
  assert.deepEqual(data, { question: prompt, answer: '这一段写得很安静，适合两个人一起读。', anchorId: 'b7:1:0', fallback: false });
  assert.ok(s.calls[0].prompt.includes(prompt));
});

test('coread inline：模型不可达无模板可兜，返回 13005', async () => {
  const s = await setup({ root: true, model: async () => { throw new rootCore.ModelError('network', 'down'); } });
  await assert.rejects(s.core.invoke({ userId: 'a', mode: 'coread', params: { bookId: 'b7', anchorId: 'b7:1:0', passage: '灯亮了。', question: '为什么？', trigger: 'inline' } }), code(13005));
});

test('coread finish：返回模型问句；模型失败走模板兜底 fallback=true', async () => {
  const modelQuestion = '读到灯塔亮起这一段，你想和对方聊点什么？';
  const ok = await setup({ root: true, model: async () => JSON.stringify({ question: modelQuestion, answer: '把这句话留在这里，见面时慢慢聊。' }) });
  const data = await ok.core.invoke({ userId: 'a', mode: 'coread', params: { bookId: 'b7', anchorId: 'b7:1:0', passage: '灯亮了。', trigger: 'finish' } });
  assert.deepEqual(data, { question: modelQuestion, answer: '把这句话留在这里，见面时慢慢聊。', anchorId: 'b7:1:0', fallback: false });

  const down = await setup({ root: true, model: async () => { throw new rootCore.ModelError('timeout', 'slow'); } });
  const fallback = await down.core.invoke({ userId: 'a', mode: 'coread', params: { bookId: 'b7', anchorId: 'b7:1:0', passage: '灯亮了。', trigger: 'finish' } });
  assert.equal(fallback.fallback, true);
  assert.equal(fallback.anchorId, 'b7:1:0');
  assert.match(fallback.question, /？$/);
  assert.match(fallback.question, /^我们一起想想/);
});

test('coread：参数与锚点校验（13002 / 13202 / 13206）', async () => {
  const s = await setup({ root: true, model: async () => JSON.stringify({ question: '读到灯塔亮起这一段，你想和对方聊点什么？', answer: '把这句话留在这里，见面时慢慢聊。' }) });
  const base = { bookId: 'b7', anchorId: 'b7:1:0', passage: '灯亮了。', trigger: 'finish' };
  await assert.rejects(s.core.invoke({ userId: 'a', mode: 'coread', params: { ...base, bookId: undefined } }), code(13002));
  await assert.rejects(s.core.invoke({ userId: 'a', mode: 'coread', params: { ...base, passage: '   ' } }), code(13002));
  await assert.rejects(s.core.invoke({ userId: 'a', mode: 'coread', params: { ...base, trigger: 'other' } }), code(13002));
  await assert.rejects(s.core.invoke({ userId: 'a', mode: 'coread', params: { ...base, anchorId: 'b7:01:0' } }), code(13202));
  await assert.rejects(s.core.invoke({ userId: 'a', mode: 'coread', params: { ...base, anchorId: 'b8:1:0' } }), code(13202));
  await assert.rejects(s.core.invoke({ userId: 'a', mode: 'coread', params: { ...base, anchorId: 'b7:1' } }), code(13202));
  await assert.rejects(s.core.invoke({ userId: 'a', mode: 'coread', params: { ...base, passage: '字'.repeat(4001) } }), code(13206));
  await assert.rejects(s.core.invoke({ userId: 'a', mode: 'coread', params: { ...base, trigger: 'inline' } }), code(13002));
  await assert.rejects(s.core.invoke({ userId: 'a', mode: 'coread', params: { ...base, trigger: 'inline', question: '字'.repeat(301) } }), code(13206));
  assert.equal(s.calls.length, 0);
});

// ---------------- daily 内部分发（B1.1，暴露入口在 Q3.1 专用接口） ----------------

test('daily：核心处理器可生成成对题目；模型失败走模板；日期非法 13002', async () => {
  const pair = { questionSubject: '最近哪件小事让你觉得被惦记着？', questionGuess: '猜猜对方会选哪一个：一句晚安 / 一顿热饭 / 一次散步？' };
  const s = await setup({ root: true, model: async () => JSON.stringify(pair) });
  const data = await s.core.invoke({ userId: 'a', mode: 'daily', params: { date: '2026-12-23' } });
  assert.deepEqual(data, { ...pair, fallback: false });
  assert.ok(s.calls[0].prompt.includes('"date": "2026-12-23"'));
  await assert.rejects(s.core.invoke({ userId: 'a', mode: 'daily', params: { date: '2026/12/23' } }), code(13002));

  const down = await setup({ root: true, model: async () => { throw new rootCore.ModelError('empty', 'blank'); } });
  const fallback = await down.core.invoke({ userId: 'a', mode: 'daily', params: {} });
  assert.equal(fallback.fallback, true);
  assert.match(fallback.questionSubject, /？$/);
  assert.match(fallback.questionGuess, /？$/);
});

test('不支持的模式：核心与 HTTP 入口都回 13001（daily 不走 invoke）', async () => {
  const s = await setup({ root: true, model: async () => WEEKLY_OK });
  await assert.rejects(s.core.invoke({ userId: 'a', mode: 'chat', params: {} }), code(13001));
  const h = await setup({ model: async () => WEEKLY_OK });
  const res = await h.handle(httpEvent('a', { mode: 'daily' }));
  const payload = JSON.parse(res.body);
  assert.equal(payload.code, 13001);
  assert.equal(payload.data, null);
});

// ---------------- agentInvoke HTTP 入口（B1.1） ----------------

test('agentInvoke：JWT POST weekly 返回统一信封 {code,message,data}', async () => {
  const s = await setup({ model: async () => WEEKLY_OK });
  const res = await s.handle(httpEvent('a', { mode: 'weekly', range: WEEKLY_RANGE }));
  assert.equal(res.statusCode, 200);
  assert.equal(res.isBase64Encoded, false);
  assert.equal(res.headers['content-type'], 'application/json; charset=utf-8');
  assert.equal(res.headers['cache-control'], 'no-store');
  assert.equal(res.headers['x-content-type-options'], 'nosniff');
  const payload = JSON.parse(res.body);
  assert.deepEqual(payload, { code: 0, message: 'ok', data: { summary: '这周留下了三条留言。', mood: '平静', highlight: '周六一起散步', fallback: false } });
  assert.deepEqual(Object.keys(payload), ['code', 'message', 'data']);
});

test('agentInvoke：模型不可用时真实 callModel 走模板兜底，HTTP 仍为 code 0 + fallback=true', async () => {
  const s = await setup({
    env: { AGENT_MODEL_BASE_URL: 'https://model.test/v1', AGENT_MODEL_API_KEY: 'sk-test' },
    fetch: async () => { throw new TypeError('fetch failed'); },
  });
  const res = await s.handle(httpEvent('a', { mode: 'weekly', range: WEEKLY_RANGE }));
  const payload = JSON.parse(res.body);
  assert.equal(payload.code, 0);
  assert.equal(payload.message, 'ok');
  assert.equal(payload.data.fallback, true);
  assert.deepEqual(Object.keys(payload.data).sort(), ['fallback', 'highlight', 'mood', 'summary']);
});

test('agentInvoke：鉴权与请求体边界（4001 / 400 / 13002 / 13001）', async () => {
  const s = await setup({ model: async () => WEEKLY_OK });
  const expectEnvelope = async (promise, expectedCode) => {
    const res = await promise;
    const payload = JSON.parse(res.body);
    assert.equal(payload.code, expectedCode);
    assert.equal(payload.data, null);
    assert.deepEqual(Object.keys(payload), ['code', 'message', 'data']);
  };
  await expectEnvelope(s.handle({ httpMethod: 'POST', headers: {}, body: '{}' }), 4001);
  await expectEnvelope(s.handle({ httpMethod: 'POST', headers: { authorization: 'Bearer bad.token' }, body: '{}' }), 4001);
  await expectEnvelope(s.handle(httpEvent('a', { mode: 'weekly', range: WEEKLY_RANGE }, 'GET')), 400);
  await expectEnvelope(s.handle(httpEvent('a', '{oops')), 13002);
  await expectEnvelope(s.handle(httpEvent('a', [1, 2])), 13002);
  await expectEnvelope(s.handle(httpEvent('a', JSON.stringify({ mode: 'weekly', range: WEEKLY_RANGE, pad: 'x'.repeat(100 * 1024) }))), 13002);
  await expectEnvelope(s.handle(httpEvent('a', '')), 13001);
  await expectEnvelope(s.handle(httpEvent('a', { range: WEEKLY_RANGE })), 13001);
  await expectEnvelope(s.handle(httpEvent('a', { mode: 'weekly', range: WEEKLY_RANGE, userId: 'b' })), 13002);
  await expectEnvelope(s.handle(httpEvent('a', { mode: 'weekly', range: WEEKLY_RANGE, partnerId: 'b' })), 13002);
  await expectEnvelope(s.handle(httpEvent('a', { mode: 'coread', bookId: 'b7', anchorId: 'b7:1:0', passage: '灯亮了。', trigger: 'finish', authorId: 'b' })), 13002);
});

test('agentInvoke：未绑定用户与授权不足分别回 13003 / 13004，data 为 null', async () => {
  const s = await setup({ model: async () => WEEKLY_OK });
  const unbound = JSON.parse((await s.handle(httpEvent('z', { mode: 'weekly', range: WEEKLY_RANGE }))).body);
  assert.equal(unbound.code, 13003);
  assert.equal(unbound.data, null);
  const noConsent = JSON.parse((await s.handle(httpEvent('a', { mode: 'insight', source: 'letter_review' }))).body);
  assert.equal(noConsent.code, 13004);
  assert.equal(noConsent.data, null);
});

test('agentInvoke：非 HTTP 直接调用返回裸 payload（控制台/CLI 兼容）', async () => {
  const s = await setup({ model: async () => WEEKLY_OK });
  const payload = await s.handle({ mode: 'weekly', range: WEEKLY_RANGE, token: sign('a') });
  assert.deepEqual(payload, { code: 0, message: 'ok', data: { summary: '这周留下了三条留言。', mood: '平静', highlight: '周六一起散步', fallback: false } });
});

test('agentInvoke：未知内部异常收敛为 500，不泄露内部信息', async () => {
  const handle = createHandler({
    core: { invoke: async () => { throw new Error('内部细节 boom'); } },
    getAuthUser: async () => ({ userId: 'a' }),
  });
  const res = await handle(httpEvent('a', { mode: 'weekly', range: WEEKLY_RANGE }));
  const payload = JSON.parse(res.body);
  assert.deepEqual(payload, { code: 500, message: '服务器内部错误', data: null });
});

// ---------------- T0.3 七集合与路由同步 ----------------

test('T0.3：七集合在 COLLECTIONS 中齐全，索引以 relationshipId 打头，唯一索引按设计建立', () => {
  const expected = ['agent_profiles', 'agent_signals', 'agent_consents', 'daily_questions', 'books', 'annotations', 'reading_notes'];
  for (const name of expected) {
    assert.ok(Array.isArray(COLLECTIONS[name]), `${name} 不在 COLLECTIONS`);
    assert.ok(COLLECTIONS[name].length > 0, `${name} 缺索引`);
    for (const [, , keys] of COLLECTIONS[name]) assert.equal(keys[0][0], 'relationshipId', `${name} 的索引必须 relationshipId 打头`);
  }
  const uniqueOf = (name) => COLLECTIONS[name].filter(([, unique]) => unique).map(([indexName]) => indexName).sort();
  assert.deepEqual(uniqueOf('agent_consents'), ['relationship_owner_target']);
  assert.deepEqual(uniqueOf('daily_questions'), ['relationship_date']);
  assert.deepEqual(uniqueOf('books'), ['relationship_request']);
  assert.deepEqual(uniqueOf('annotations'), ['relationship_request']);
  assert.deepEqual(uniqueOf('reading_notes'), ['relationship_request']);
  assert.deepEqual(COLLECTIONS.agent_consents.find(([name]) => name === 'relationship_owner_target')[2], [['relationshipId', '1'], ['ownerId', '1'], ['target', '1']]);
  assert.equal(ROUTES.agentInvoke, '/api/v1/agent/invoke');
  for (const route of Object.values(ROUTES)) assert.ok(route.startsWith('/api/v1/'));
});

test('T0.3 v2.2：coread_circles / letter_chats 两集合入 COLLECTIONS，索引与数据模型 §8–§9 一致', () => {
  for (const name of ['coread_circles', 'letter_chats']) {
    assert.ok(Array.isArray(COLLECTIONS[name]) && COLLECTIONS[name].length > 0, `${name} 不在 COLLECTIONS`);
    for (const [, , keys] of COLLECTIONS[name]) assert.equal(keys[0][0], 'relationshipId', `${name} 的索引必须 relationshipId 打头`);
  }
  const uniqueOf = (name) => COLLECTIONS[name].filter(([, unique]) => unique).map(([indexName]) => indexName).sort();
  assert.deepEqual(uniqueOf('coread_circles'), ['relationship_book_date']);
  assert.deepEqual(COLLECTIONS.coread_circles.find(([name]) => name === 'relationship_book_date')[2], [['relationshipId', '1'], ['bookId', '1'], ['date', '1']]);
  assert.deepEqual(uniqueOf('letter_chats'), ['owner_letter_request']);
  assert.deepEqual(COLLECTIONS.letter_chats.find(([name]) => name === 'owner_letter')[2], [['relationshipId', '1'], ['ownerId', '1'], ['letterId', '1'], ['createdAt', '1'], ['_id', '1']]);
  assert.deepEqual(COLLECTIONS.letter_chats.find(([name]) => name === 'owner_letter_request')[2], [['relationshipId', '1'], ['ownerId', '1'], ['letterId', '1'], ['clientRequestId', '1']]);
});

test('agentInvoke 同步副本与 functions 根目录真源一致', () => {
  const root = path.resolve(__dirname, '../functions');
  const normalize = (file) => fs.readFileSync(file, 'utf8').replace(/\r\n/g, '\n');
  for (const file of ['agent_core.js', 'agent_prompts.js', 'agent_guard.js', 'relationship_core.js', 'slow_letter_store.js']) {
    assert.equal(normalize(path.join(root, 'agentInvoke', file)), normalize(path.join(root, file)), `${file} 副本不一致，执行 npm run sync:agent`);
  }
});
