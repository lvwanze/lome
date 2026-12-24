// letterChatSync：慢信读后深聊同步历史与待聊状态（GET /api/v1/agent/letter_chat/sync，契约 §3.5.19）
// 共享实现（agent_letter_chat / agent_core / agent_prompts / agent_guard 等）真源在 functions 根目录，
// 改动后执行 node cloudbase/tools/sync-agent.js 同步到本目录。
const { randomUUID } = require('node:crypto');
const { BusinessError, fail } = require('./relationship_core');
const { createLetterChat } = require('./agent_letter_chat');

// 合约 §1.4：身份只来自 JWT，请求出现身份字段直接拒绝
const IDENTITY_FIELDS = ['userId', 'partnerId', 'ownerId', 'senderId', 'receiverId', 'authorId'];
const MAX_BODY_BYTES = 96 * 1024;

function response(payload) {
  return {
    statusCode: 200,
    isBase64Encoded: false,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store',
      'x-content-type-options': 'nosniff',
    },
    body: JSON.stringify(payload),
  };
}

// HTTP GET 走 queryStringParameters；非 HTTP 直接调用（控制台/CLI）兼容根参数与字符串 body
function parseQuery(event, hasHttp) {
  let raw;
  if (hasHttp) raw = event.queryStringParameters || {};
  else {
    const { httpMethod, headers, requestContext, token, ...rest } = event || {};
    raw = rest.body !== undefined && Object.keys(rest).length === 1 ? rest.body : rest;
  }
  if (typeof raw === 'string') {
    if (Buffer.byteLength(raw) > MAX_BODY_BYTES) fail(13002, '请求体过大');
    if (!raw.trim()) return {};
    try { raw = JSON.parse(raw); } catch { fail(13002, '请求体不是合法的 JSON'); }
  }
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) fail(13002, '请求体必须是 JSON 对象');
  return raw;
}

function createHandler(deps = {}) {
  let chat = deps.chat || null;
  let getAuthUser = deps.getAuthUser || null;

  function ensure() {
    if (!chat) {
      // 延迟加载：测试注入 chat 时不触发 @cloudbase/node-sdk 初始化
      const common = require('./common');
      const { createStore } = require('./slow_letter_store');
      const { createRelationships } = require('./relationship_core');
      const store = deps.store || createStore(common.app);
      const relationships = deps.relationships || createRelationships(store);
      chat = createLetterChat({ store, relationships, crypt: deps.crypt, env: deps.env, fetch: deps.fetch, callModel: deps.callModel, now: deps.now });
      if (!getAuthUser) getAuthUser = common.getAuthUser;
    }
    if (!getAuthUser) getAuthUser = require('./common').getAuthUser;
    return { chat, getAuthUser };
  }

  return async function handle(event = {}) {
    const requestId = `req_${randomUUID()}`;
    const hasHttp = !!(event.httpMethod || (event.requestContext && event.requestContext.httpMethod));
    const respond = (payload) => (hasHttp ? response(payload) : payload);
    try {
      const method = String(event.httpMethod || (event.requestContext && event.requestContext.httpMethod) || '').toUpperCase();
      if (hasHttp && method !== 'GET') fail(400, '请求方法不支持');
      const runtime = ensure();
      const auth = await runtime.getAuthUser(event);
      if (!auth || auth.error) {
        const error = (auth && auth.error) || { code: 4001, message: '未登录' };
        fail(error.code || 4001, error.message || '未登录');
      }
      const params = parseQuery(event, hasHttp);
      const identityField = IDENTITY_FIELDS.find((field) => params[field] !== undefined);
      if (identityField) fail(13002, '请求不允许携带身份字段');
      const data = await runtime.chat.sync(auth.userId, params);
      return respond({ code: 0, message: 'ok', data });
    } catch (error) {
      if (!(error instanceof BusinessError)) {
        console.error(JSON.stringify({ requestId, route: 'agent/letter_chat/sync', errorType: error && error.name, code: String((error && error.code) || 'INTERNAL').slice(0, 80) }));
      }
      const payload = {
        code: error instanceof BusinessError ? error.code : 500,
        message: error instanceof BusinessError ? error.message : '服务器内部错误',
        data: null,
      };
      return respond(payload);
    }
  };
}

const main = createHandler();

module.exports = { main, createHandler, parseQuery };
