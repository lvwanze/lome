// M4.4 慢信读后深聊后端：letter_chat send / sync（契约 §3.5.19，数据模型 §9）。
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomBytes, randomUUID } = require('node:crypto');
const jwt = require('jsonwebtoken');
const { createLetterService } = require('../functions/slow_letter_core');
const { createCrypto } = require('../functions/slow_letter_crypto');
const { createRelationships } = require('../functions/relationship_core');
const { PAGE_SIZE } = require('../functions/agent_letter_chat');
const { createHandler: createSendHandler } = require('../functions/letterChatSend/index.js');
const { createHandler: createSyncHandler } = require('../functions/letterChatSync/index.js');
// 各函数目录是独立部署单元：handler 内部 require 自带副本，测试按其副本构造依赖避免 BusinessError 双实例
const sendRels = require('../functions/letterChatSend/relationship_core');
const syncRels = require('../functions/letterChatSync/relationship_core');
const sendChatMod = require('../functions/letterChatSend/agent_letter_chat');
const syncChatMod = require('../functions/letterChatSync/agent_letter_chat');
const guard = require('../functions/agent_guard');
const { buildPrompt } = require('../functions/agent_prompts');
const rootCore = require('../functions/agent_core');
const { ROUTES, COLLECTIONS, agentEnvFromProcess } = require('../tools/slow-letter-cloud');

process.env.JWT_SECRET = process.env.JWT_SECRET || 'lome-letter-chat-test-secret';
const REPLY_OK = JSON.stringify({ reply: '我听见了，那段时光对你很重要。' });
const BEIJING_OFFSET = 8 * 3600000;
const beijing = (ms) => new Date(ms + BEIJING_OFFSET).toISOString().replace('Z', '+08:00');

// 内存实现模拟事务串行化、回滚和查询；不访问真实用户数据。
class MemoryStore {
  constructor() { this.collections = new Map(); this.queue = Promise.resolve(); }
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

function sign(userId) {
  return jwt.sign({ userId }, process.env.JWT_SECRET, { algorithm: 'HS256', expiresIn: '1h' });
}

function httpEvent(userId, body, method = 'POST') {
  const headers = userId ? { authorization: `Bearer ${sign(userId)}` } : {};
  const payload = body === undefined ? undefined : (typeof body === 'string' ? body : JSON.stringify(body));
  return { httpMethod: method, headers, body: payload };
}

function httpGet(userId, query) {
  return { httpMethod: 'GET', headers: userId ? { authorization: `Bearer ${sign(userId)}` } : {}, queryStringParameters: query || {} };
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
    } catch { return { error: { code: 4001, message: 'Token无效或已过期' } }; }
  };
}

async function setup({ model } = {}) {
  const store = new MemoryStore();
  for (const [userId, partnerId] of [['a', 'b'], ['b', 'a'], ['c', 'd'], ['d', 'c']]) {
    await store.put('users', userId, { partnerId, isBound: true, nickname: `称呼${userId}` });
  }
  await store.put('users', 'z', { partnerId: null, isBound: false, nickname: '独身' });
  const relationships = createRelationships(store);
  const crypt = createCrypto({ k1: randomBytes(32).toString('base64') }, 'k1');
  let time = Date.parse('2026-12-24T02:00:00Z');
  const now = () => time;
  const letters = createLetterService({ store, crypt, now });
  const calls = [];
  const modelCall = async (prompt, options) => {
    calls.push({ prompt, options });
    return model ? model(prompt, options) : REPLY_OK;
  };
  const sendChat = sendChatMod.createLetterChat({ store, relationships: sendRels.createRelationships(store), crypt, now, env: {}, callModel: modelCall });
  const syncChat = syncChatMod.createLetterChat({ store, relationships: syncRels.createRelationships(store), crypt, now, env: {}, callModel: modelCall });
  const send = createSendHandler({ chat: sendChat, getAuthUser: fakeAuth(store) });
  const sync = createSyncHandler({ chat: syncChat, getAuthUser: fakeAuth(store) });
  const param = (overrides = {}) => ({
    clientRequestId: randomUUID(), expectedPartnerId: 'b', title: '写给你的信',
    content: '我们一起认真生活。'.repeat(30), arriveAt: new Date(time + 86400000).toISOString(), ...overrides,
  });
  const sendLetter = (overrides = {}) => letters.send('a', param(overrides));
  async function deliverAndRead(letterId) {
    time += 86400000;
    const content = await letters.content('b', { letterId });
    await letters.read('b', { letterId, viewToken: content.viewToken });
  }
  return { store, relationships, crypt, letters, send, sync, calls, param, sendLetter, deliverAndRead, advance: (ms) => { time += ms; } };
}

test('M4.4 路由 / 集合 / 模型环境变量登记齐全', () => {
  assert.equal(ROUTES.letterChatSend, '/api/v1/agent/letter_chat/send');
  assert.equal(ROUTES.letterChatSync, '/api/v1/agent/letter_chat/sync');
  assert.ok(Array.isArray(COLLECTIONS.letter_chats) && COLLECTIONS.letter_chats.length === 3);
  const env = agentEnvFromProcess({ AGENT_MODEL_LETTER_CHAT: ' m1 ', AGENT_MODEL_BASE_URL: 'https://x.test/v1' });
  assert.deepEqual(env, { AGENT_MODEL_BASE_URL: 'https://x.test/v1', AGENT_MODEL_LETTER_CHAT: 'm1' });
  const configured = rootCore.resolveModelConfig('letter_chat', { AGENT_MODEL_LETTER_CHAT: 'm-letter', AGENT_MODEL_BASE_URL: 'https://x.test/v1', AGENT_MODEL_API_KEY: 'k' });
  assert.equal(configured.model, 'm-letter');
  assert.equal(configured.ready, true);
  assert.equal(rootCore.resolveModelConfig('letter_chat', { AGENT_MODEL_BASE_URL: 'https://x.test/v1', AGENT_MODEL_API_KEY: 'k' }).model, 'deepseek-chat');
});

test('letter_chat prompt 含场景与约束；guard 校验字段并拦禁词；模板兜底过闸', () => {
  const prompt = buildPrompt('letter_chat', {
    mode: 'letter_chat', letter: { title: '写给你的信', content: '正文' },
    readableLetters: [], profile: [], history: [], userMessage: '我很想念那段时光。',
  });
  assert.ok(prompt.includes('慢信读后深聊'));
  assert.ok(prompt.includes('我很想念那段时光。'));
  assert.ok(prompt.includes('不替本人写回信'));
  const template = guard.fallbackFor('letter_chat', {});
  assert.equal(template.fallback, true);
  const { fallback, ...fields } = template;
  assert.equal(guard.validateOutput('letter_chat', fields).ok, true);
  const bad = guard.validateOutput('letter_chat', { reply: 'TA 其实是在意你的。' });
  assert.equal(bad.ok, false);
  assert.ok(bad.errors.some((error) => error.startsWith('reply:intent')));
  const extra = guard.validateOutput('letter_chat', { reply: '听起来今天很累。', question: '不该外泄' });
  assert.equal(extra.ok, true);
  assert.deepEqual(Object.keys(extra.value), ['reply']);
});

test('读信置待聊：首次拆信成功写 chatPending，sync 返回 readyToChat=true 空列表', async () => {
  const s = await setup();
  const sent = await s.sendLetter();
  s.advance(86400000);
  const content = await s.letters.content('b', { letterId: sent.letterId });
  const receipt = await s.letters.read('b', { letterId: sent.letterId, viewToken: content.viewToken });
  assert.equal(receipt.firstOpen, true);
  assert.equal((await s.store.get('slow_letters', sent.letterId)).chatPending.b, true);
  const res = JSON.parse((await s.sync(httpGet('b', { letterId: sent.letterId }))).body);
  assert.deepEqual(res, { code: 0, message: 'ok', data: { readyToChat: true, items: [], nextCursor: null, hasMore: false } });
});

test('发送一轮：模型回复入库、首轮后清待聊、sync 升序返回两条并带 replyTo/fallback；第二轮带历史', async () => {
  const s = await setup();
  const sent = await s.sendLetter();
  await s.deliverAndRead(sent.letterId);
  const first = JSON.parse((await s.send(httpEvent('b', { letterId: sent.letterId, content: '  我很想念那段时光。  ', clientRequestId: randomUUID() }))).body);
  assert.equal(first.code, 0);
  assert.equal(first.message, 'ok');
  assert.equal(first.data.fallback, false);
  assert.match(first.data.messageId, /^lcm_[0-9a-f]{40}$/);
  assert.match(first.data.replyId, /^lcr_[0-9a-f]{40}$/);
  assert.equal(s.calls.length, 1);
  assert.equal(s.calls[0].options.mode, 'letter_chat');
  assert.ok(s.calls[0].prompt.includes('写给你的信'));
  assert.ok(s.calls[0].prompt.includes('我们一起认真生活'));
  assert.ok(s.calls[0].prompt.includes('我很想念那段时光。'));
  const stored = await s.store.get('slow_letters', sent.letterId);
  assert.equal(stored.chatPending.b, false);
  const out = JSON.parse((await s.sync(httpGet('b', { letterId: sent.letterId }))).body).data;
  assert.equal(out.readyToChat, false);
  assert.equal(out.items.length, 2);
  assert.equal(out.items[0].role, 'user');
  assert.equal(out.items[0].content, '我很想念那段时光。');
  assert.equal(out.items[0].replyTo, undefined);
  assert.equal(out.items[1].role, 'agent');
  assert.equal(out.items[1].content, '我听见了，那段时光对你很重要。');
  assert.equal(out.items[1].replyTo, out.items[0].messageId);
  assert.equal(out.items[1].fallback, false);
  assert.equal(out.nextCursor, null);
  assert.equal(out.hasMore, false);
  assert.match(out.items[0].createdAt, /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}\+08:00$/);

  const second = JSON.parse((await s.send(httpEvent('b', { letterId: sent.letterId, content: '那是我第一次去海边。', clientRequestId: randomUUID() }))).body);
  assert.equal(second.code, 0);
  assert.equal(s.calls.length, 2);
  assert.ok(s.calls[1].prompt.includes('我很想念那段时光。'));
  assert.ok(s.calls[1].prompt.includes('我听见了，那段时光对你很重要。'));
  const all = JSON.parse((await s.sync(httpGet('b', { letterId: sent.letterId }))).body).data;
  assert.equal(all.items.length, 4);
  for (let index = 1; index < all.items.length; index++) {
    assert.ok(all.items[index - 1].createdAt <= all.items[index].createdAt);
  }
  assert.ok(all.items[0].createdAt < all.items[2].createdAt);
});

test('幂等：同键同内容重放同一对消息不重复调模型；异内容 12005；并发双击只落一对消息', async () => {
  const s = await setup();
  const sent = await s.sendLetter();
  await s.deliverAndRead(sent.letterId);
  const body = { letterId: sent.letterId, content: '我想再读一遍这封信。', clientRequestId: randomUUID() };
  const first = JSON.parse((await s.send(httpEvent('b', body))).body);
  const again = JSON.parse((await s.send(httpEvent('b', { ...body, content: `  ${body.content}  ` }))).body);
  assert.equal(first.code, 0);
  assert.deepEqual(again.data, first.data);
  assert.equal(s.calls.length, 1);
  const changed = JSON.parse((await s.send(httpEvent('b', { ...body, content: '换了一句话。' }))).body);
  assert.equal(changed.code, 12005);
  assert.equal(changed.data, null);

  const dedup = { letterId: sent.letterId, content: '同时点两下。', clientRequestId: randomUUID() };
  const results = await Promise.all([s.send(httpEvent('b', dedup)), s.send(httpEvent('b', dedup))]);
  const payloads = results.map((item) => JSON.parse(item.body));
  assert.equal(payloads[0].code, 0);
  assert.deepEqual(payloads[0].data, payloads[1].data);
  assert.equal(s.calls.length, 2);
  const stored = await s.sync(httpGet('b', { letterId: sent.letterId }));
  assert.equal(JSON.parse(stored.body).data.items.length, 4);

  // 同键并发异内容：只允许一个成立，另一个直接 12005
  const raceKey = randomUUID();
  const raced = await Promise.all([
    s.send(httpEvent('b', { letterId: sent.letterId, content: 'A 说法', clientRequestId: raceKey })),
    s.send(httpEvent('b', { letterId: sent.letterId, content: 'B 说法', clientRequestId: raceKey })),
  ]);
  const codes = raced.map((item) => JSON.parse(item.body).code).sort();
  assert.deepEqual(codes, [0, 12005].sort());
  assert.equal(s.calls.length, 3);
});

test('兜底：模型超时/不可达/输出不合规 → 安全模板 fallback:true，禁词不落库', async () => {
  const models = [
    async () => { throw new rootCore.ModelError('timeout', 'slow'); },
    async () => { throw new rootCore.ModelError('network', 'down'); },
    async () => '不是 JSON',
    async () => JSON.stringify({ reply: 'TA 其实是在意你的。' }),
    async () => JSON.stringify({ reply: '字'.repeat(301) }),
  ];
  for (const model of models) {
    const s = await setup({ model });
    const sent = await s.sendLetter();
    await s.deliverAndRead(sent.letterId);
    const res = JSON.parse((await s.send(httpEvent('b', { letterId: sent.letterId, content: '读完了，有点想你。', clientRequestId: randomUUID() }))).body);
    assert.equal(res.code, 0);
    assert.equal(res.data.fallback, true);
    const out = JSON.parse((await s.sync(httpGet('b', { letterId: sent.letterId }))).body).data;
    assert.equal(out.items.length, 2);
    assert.equal(out.items[1].fallback, true);
    assert.equal(out.items[1].content, guard.fallbackFor('letter_chat', {}).reply);
    assert.deepEqual(guard.scanBanned(out.items[1].content), []);
    assert.equal(out.items[1].replyTo, out.items[0].messageId);
  }
});

test('边界：未送达/未读/未置待聊 13004；寄信人/他人/无权信 12002；未绑定与解绑后 13003', async () => {
  const s = await setup();
  const sent = await s.sendLetter();
  let res = JSON.parse((await s.send(httpEvent('b', { letterId: sent.letterId, content: '在吗', clientRequestId: randomUUID() }))).body);
  assert.equal(res.code, 13004);
  res = JSON.parse((await s.sync(httpGet('b', { letterId: sent.letterId }))).body);
  assert.equal(res.code, 13004);

  s.advance(86400000);
  const content = await s.letters.content('b', { letterId: sent.letterId });
  res = JSON.parse((await s.send(httpEvent('b', { letterId: sent.letterId, content: '在吗', clientRequestId: randomUUID() }))).body);
  assert.equal(res.code, 13004);
  res = JSON.parse((await s.sync(httpGet('b', { letterId: sent.letterId }))).body);
  assert.equal(res.code, 13004);

  await s.letters.read('b', { letterId: sent.letterId, viewToken: content.viewToken });
  await s.store.update('slow_letters', sent.letterId, { chatPending: { b: false } });
  res = JSON.parse((await s.sync(httpGet('b', { letterId: sent.letterId }))).body);
  assert.deepEqual(res.data, { readyToChat: false, items: [], nextCursor: null, hasMore: false });
  res = JSON.parse((await s.send(httpEvent('b', { letterId: sent.letterId, content: '在吗', clientRequestId: randomUUID() }))).body);
  assert.equal(res.code, 13004);

  for (const who of ['a', 'c']) {
    res = JSON.parse((await s.sync(httpGet(who, { letterId: sent.letterId }))).body);
    assert.equal(res.code, 12002);
    res = JSON.parse((await s.send(httpEvent(who, { letterId: sent.letterId, content: '试探', clientRequestId: randomUUID() }))).body);
    assert.equal(res.code, 12002);
  }
  res = JSON.parse((await s.sync(httpGet('b', { letterId: 'ltr_missing' }))).body);
  assert.equal(res.code, 12002);
  res = JSON.parse((await s.send(httpEvent('b', { letterId: 'ltr_missing', content: '试探', clientRequestId: randomUUID() }))).body);
  assert.equal(res.code, 12002);
  res = JSON.parse((await s.sync(httpGet('z', { letterId: sent.letterId }))).body);
  assert.equal(res.code, 13003);
  res = JSON.parse((await s.send(httpEvent('z', { letterId: sent.letterId, content: '试探', clientRequestId: randomUUID() }))).body);
  assert.equal(res.code, 13003);

  await s.relationships.unbind('b');
  res = JSON.parse((await s.sync(httpGet('b', { letterId: sent.letterId }))).body);
  assert.equal(res.code, 13003);
  res = JSON.parse((await s.send(httpEvent('b', { letterId: sent.letterId, content: '试探', clientRequestId: randomUUID() }))).body);
  assert.equal(res.code, 13003);
  assert.equal(s.calls.length, 0);
});

test('参数校验与 HTTP 入口：身份字段 / 方法 / JSON / 缺参 / 多余键一律拒绝，模型不被调用', async () => {
  const s = await setup();
  const sent = await s.sendLetter();
  await s.deliverAndRead(sent.letterId);
  const body = { letterId: sent.letterId, content: '你好', clientRequestId: randomUUID() };
  const expectEnvelope = async (promise, expected) => {
    const res = await promise;
    const payload = JSON.parse(res.body);
    assert.equal(payload.code, expected);
    assert.equal(payload.data, null);
    assert.deepEqual(Object.keys(payload), ['code', 'message', 'data']);
  };
  await expectEnvelope(s.send({ httpMethod: 'POST', headers: {}, body: JSON.stringify(body) }), 4001);
  await expectEnvelope(s.send(httpEvent('b', body, 'GET')), 400);
  await expectEnvelope(s.send(httpEvent('b', '{oops')), 13002);
  await expectEnvelope(s.send(httpEvent('b', { ...body, userId: 'b' })), 13002);
  await expectEnvelope(s.send(httpEvent('b', { ...body, ownerId: 'b' })), 13002);
  await expectEnvelope(s.send(httpEvent('b', { ...body, content: '   ' })), 13002);
  await expectEnvelope(s.send(httpEvent('b', { ...body, content: '字'.repeat(2001) })), 13002);
  await expectEnvelope(s.send(httpEvent('b', { ...body, clientRequestId: 'not-a-uuid' })), 13002);
  await expectEnvelope(s.send(httpEvent('b', { letterId: sent.letterId, content: '缺键' })), 13002);
  await expectEnvelope(s.send(httpEvent('b', { ...body, extra: 1 })), 13002);
  await expectEnvelope(s.sync({ httpMethod: 'GET', headers: {}, queryStringParameters: { letterId: sent.letterId } }), 4001);
  await expectEnvelope(s.sync({ httpMethod: 'POST', headers: { authorization: `Bearer ${sign('b')}` }, body: '{}', queryStringParameters: { letterId: sent.letterId } }), 400);
  await expectEnvelope(s.sync(httpGet('b', { letterId: sent.letterId, userId: 'b' })), 13002);
  await expectEnvelope(s.sync(httpGet('b', {})), 13002);
  await expectEnvelope(s.sync(httpGet('b', { letterId: sent.letterId, cursor: 'bad-cursor' })), 13002);
  await expectEnvelope(s.sync(httpGet('b', { letterId: sent.letterId, extra: 'x' })), 13002);
  assert.equal(s.calls.length, 0);

  const ok = await s.send(httpEvent('b', body));
  assert.equal(ok.statusCode, 200);
  assert.equal(ok.isBase64Encoded, false);
  assert.equal(ok.headers['content-type'], 'application/json; charset=utf-8');
  assert.equal(ok.headers['cache-control'], 'no-store');
  assert.equal(ok.headers['x-content-type-options'], 'nosniff');
  assert.deepEqual(Object.keys(JSON.parse(ok.body)), ['code', 'message', 'data']);
  assert.equal(s.calls.length, 1);

  // 非 HTTP 直接调用（控制台 / CLI）
  const direct = await s.sync({ letterId: sent.letterId, token: sign('b') });
  assert.equal(direct.code, 0);
  assert.equal(direct.data.items.length, 2);
  const directSend = await s.send({ letterId: sent.letterId, content: '直接调用', clientRequestId: randomUUID(), token: sign('b') });
  assert.equal(directSend.code, 0);
  assert.equal(s.calls.length, 2);
});

test('上下文边界：带本人私有画像（授权开）与本人有权读的信；不带对方画像 / 未送达信 / 他人信件', async () => {
  const s = await setup();
  const sent = await s.sendLetter({ title: '主信标题', content: '主信正文。'.repeat(40) });
  s.advance(1000);
  const earlier = await s.sendLetter({ title: '旧信标题', content: '旧信正文内容。'.repeat(40) });
  s.advance(1000);
  const future = await s.sendLetter({ title: '未来信标题', content: '未来信正文不该出现。'.repeat(40), arriveAt: new Date(Date.parse('2026-12-24T02:00:00Z') + 5 * 86400000).toISOString() });
  const mine = await s.letters.send('b', s.param({ expectedPartnerId: 'a', title: 'B 寄出的信', content: 'B 寄出正文。'.repeat(40) }));
  const other = await s.letters.send('c', s.param({ expectedPartnerId: 'd', title: '别人家的信', content: '别人家的正文。'.repeat(40) }));
  assert.ok(sent.letterId && earlier.letterId && future.letterId && mine.letterId && other.letterId);

  const rel = await s.relationships.authorize('b');
  await s.store.put('agent_profiles', 'p_b', { relationshipId: rel.relationshipId, ownerId: 'b', layer: 'private', status: 'active', kind: 'fact', content: 'B 小时候喜欢在海边捡贝壳', updatedAt: beijing(Date.parse('2026-12-24T02:00:00Z')) });
  await s.store.put('agent_profiles', 'p_a', { relationshipId: rel.relationshipId, ownerId: 'a', layer: 'private', status: 'active', kind: 'fact', content: 'A 的隐私画像不该出现', updatedAt: beijing(Date.parse('2026-12-24T02:00:00Z')) });
  await s.store.put('agent_profiles', 'p_shared', { relationshipId: rel.relationshipId, ownerId: 'b', layer: 'shared', status: 'active', kind: 'fact', content: '共享画像内容不该进慢信深聊', updatedAt: beijing(Date.parse('2026-12-24T02:00:00Z')) });
  await s.store.put('agent_profiles', 'p_rejected', { relationshipId: rel.relationshipId, ownerId: 'b', layer: 'private', status: 'rejected', kind: 'fact', content: '已否认的画像不该出现', updatedAt: beijing(Date.parse('2026-12-24T02:00:00Z')) });

  // 让主信与旧信送达并由 b 拆阅（未来信仍未送达）
  await s.deliverAndRead(sent.letterId);
  await s.letters.read('b', { letterId: earlier.letterId, viewToken: (await s.letters.content('b', { letterId: earlier.letterId })).viewToken });

  const res = JSON.parse((await s.send(httpEvent('b', { letterId: sent.letterId, content: '想聊聊这封信。', clientRequestId: randomUUID() }))).body);
  assert.equal(res.code, 0);
  const prompt = s.calls[0].prompt;
  assert.ok(prompt.includes('主信标题') && prompt.includes('主信正文'));
  assert.ok(prompt.includes('旧信标题') && prompt.includes('旧信正文内容'));
  assert.ok(prompt.includes('B 寄出的信') && prompt.includes('B 寄出正文'));
  assert.ok(prompt.includes('B 小时候喜欢在海边捡贝壳'));
  assert.ok(prompt.includes('想聊聊这封信。'));
  for (const forbidden of ['未来信标题', '未来信正文不该出现', 'A 的隐私画像不该出现', '共享画像内容不该进慢信深聊', '已否认的画像不该出现', '别人家的信', '别人家的正文']) {
    assert.ok(!prompt.includes(forbidden), `prompt 不应包含：${forbidden}`);
  }
  const data = JSON.parse(prompt.split('【本次数据】')[1].split('只输出一个 JSON')[0]);
  assert.ok(data.readableLetters.length <= 6);

  // 关闭镜子授权后不再读取本人私有画像
  await s.store.put('agent_consents', rootCore.consentDocId(rel.relationshipId, 'b', 'mirror'), { relationshipId: rel.relationshipId, ownerId: 'b', target: 'mirror', on: false });
  const res2 = JSON.parse((await s.send(httpEvent('b', { letterId: sent.letterId, content: '再说一点。', clientRequestId: randomUUID() }))).body);
  assert.equal(res2.code, 0);
  assert.ok(!s.calls[1].prompt.includes('B 小时候喜欢在海边捡贝壳'));
});

test('sync 游标分页：createdAt、messageId 升序去重，hasMore 续页，空页保留原游标，串用/过期 13002', async () => {
  const s = await setup();
  const sent = await s.sendLetter();
  await s.deliverAndRead(sent.letterId);
  const rel = await s.relationships.authorize('b');
  const base = Date.parse('2026-12-24T10:00:00+08:00');
  for (let index = 0; index < PAGE_SIZE + 5; index++) {
    const id = `m${String(index).padStart(3, '0')}`;
    await s.store.put('letter_chats', id, {
      relationshipId: rel.relationshipId, ownerId: 'b', letterId: sent.letterId,
      role: index % 2 ? 'agent' : 'user', content: `第 ${index} 条`, createdAt: beijing(base + index * 1000),
      ...(index % 2 ? { replyTo: `m${String(index - 1).padStart(3, '0')}`, fallback: false, clientRequestId: `reply:${index}` } : { clientRequestId: randomUUID() }),
    });
  }
  const first = JSON.parse((await s.sync(httpGet('b', { letterId: sent.letterId }))).body).data;
  assert.equal(first.items.length, PAGE_SIZE);
  assert.equal(first.hasMore, true);
  assert.equal(typeof first.nextCursor, 'string');
  assert.equal(first.items[0].messageId, 'm000');
  assert.equal(new Set(first.items.map((item) => item.messageId)).size, PAGE_SIZE);
  for (let index = 1; index < first.items.length; index++) {
    assert.ok(first.items[index - 1].createdAt <= first.items[index].createdAt);
  }
  const second = JSON.parse((await s.sync(httpGet('b', { letterId: sent.letterId, cursor: first.nextCursor }))).body).data;
  assert.equal(second.items.length, 5);
  assert.equal(second.hasMore, false);
  assert.equal(second.nextCursor, null);
  assert.equal(second.items[4].messageId, 'm054');
  assert.equal(second.items[0].messageId, 'm050');
  assert.equal(second.items[0].role, 'user');
  assert.equal(second.items[1].role, 'agent');
  assert.equal(second.items[1].replyTo, second.items[0].messageId);
  assert.equal(second.items[1].fallback, false);

  // 串信 / 防伪 / 过期 / 他人游标
  const other = await s.sendLetter();
  await s.deliverAndRead(other.letterId);
  let res = JSON.parse((await s.sync(httpGet('b', { letterId: other.letterId, cursor: first.nextCursor }))).body);
  assert.equal(res.code, 13002);
  const forged = s.crypt.sign({ userId: 'a', relationshipId: rel.relationshipId, letterId: sent.letterId, createdAt: first.items[49].createdAt, messageId: first.items[49].messageId, expiresAt: Date.parse('2030-01-01T00:00:00Z') }, 'letter-chat-cursor');
  res = JSON.parse((await s.sync(httpGet('b', { letterId: sent.letterId, cursor: forged }))).body);
  assert.equal(res.code, 13002);
  const expired = s.crypt.sign({ userId: 'b', relationshipId: rel.relationshipId, letterId: sent.letterId, createdAt: first.items[49].createdAt, messageId: first.items[49].messageId, expiresAt: 1 }, 'letter-chat-cursor');
  res = JSON.parse((await s.sync(httpGet('b', { letterId: sent.letterId, cursor: expired }))).body);
  assert.equal(res.code, 13002);
  res = JSON.parse((await s.sync(httpGet('b', { letterId: sent.letterId, cursor: `${first.nextCursor}tampered` }))).body);
  assert.equal(res.code, 13002);

  // 空页保留原游标
  const beyond = s.crypt.sign({ userId: 'b', relationshipId: rel.relationshipId, letterId: sent.letterId, createdAt: '9999-12-31T23:59:59.999+08:00', messageId: 'zzz', expiresAt: Date.parse('2030-01-01T00:00:00Z') }, 'letter-chat-cursor');
  const empty = JSON.parse((await s.sync(httpGet('b', { letterId: sent.letterId, cursor: beyond }))).body).data;
  assert.deepEqual(empty, { readyToChat: true, items: [], nextCursor: beyond, hasMore: false });
});

test('agent/letter_chat 同步副本与真源一致', () => {
  const fs = require('node:fs');
  const path = require('node:path');
  const root = path.resolve(__dirname, '../functions');
  const normalize = (file) => fs.readFileSync(file, 'utf8').replace(/\r\n/g, '\n');
  const sources = ['agent_core.js', 'agent_prompts.js', 'agent_guard.js', 'agent_letter_chat.js', 'relationship_core.js', 'slow_letter_store.js', 'slow_letter_crypto.js', 'common.js'];
  for (const dir of ['agentInvoke', 'letterChatSend', 'letterChatSync']) {
    for (const file of sources) {
      assert.equal(normalize(path.join(root, dir, file)), normalize(path.join(root, file)), `${dir}/${file} 副本不一致，执行 node cloudbase/tools/sync-agent.js`);
    }
  }
});
