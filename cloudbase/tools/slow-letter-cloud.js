// CloudBase 管理编排：敏感配置只在进程内传递，不写入日志、参数文件或仓库。
// 用法见 docs/api-contract.md 与 ONBOARDING.md：默认只允许演示环境；
// 部署 lome-dev 需用 LOME_ALLOWED_ENVS=<envId> 显式登记目标环境。
const fs = require('node:fs');
const path = require('node:path');
const { randomBytes } = require('node:crypto');
const { CloudBaseMcpClient } = require('./cloudbase-mcp-client');

const DEMO_ENV_ID = 'love-app1-0g8yva6l11e713ef';
const DEFAULT_REGION = 'ap-shanghai';

// 网关路由：与 docs/api-contract.md 和前端实际调用保持一致。
// 前端未调用的旧函数（messageReplyDelete / interaction / importantDayList）只部署、不建路由。
const ROUTES = {
  sendSms: '/api/v1/auth/code',
  login: '/api/v1/auth/login',
  getUserInfo: '/api/v1/user/me',
  generateBindCode: '/api/v1/bind/generate',
  useBindCode: '/api/v1/bind/use',
  unbind: '/api/v1/bind/unbind',
  messageList: '/api/v1/messages/list',
  messageDetail: '/api/v1/messages/detail',
  messageRead: '/api/v1/messages/read',
  messageCreate: '/api/v1/messages/create',
  messageUpdate: '/api/v1/messages/update',
  messageDelete: '/api/v1/messages/delete',
  messageReply: '/api/v1/messages/reply',
  calendarMonthly: '/api/v1/calendar/monthly',
  calendarDaily: '/api/v1/calendar/daily',
  recordCreate: '/api/v1/record/create',
  recordUpdate: '/api/v1/record/update',
  recordDelete: '/api/v1/record/delete',
  planCreate: '/api/v1/plan/create',
  planUpdate: '/api/v1/plan/update',
  planToggle: '/api/v1/plan/toggle',
  planDelete: '/api/v1/plan/delete',
  importantDayCreate: '/api/v1/important/day/create',
  importantDayDelete: '/api/v1/important/day/delete',
  uploadImage: '/api/v1/upload/image',
  letterOverview: '/api/v1/letters/overview',
  letterListV1: '/api/v1/letters/list',
  letterDetail: '/api/v1/letters/detail',
  letterSend: '/api/v1/letters/send',
  letterContent: '/api/v1/letters/content',
  letterRead: '/api/v1/letters/read',
  letterAttachmentUpload: '/api/v1/letters/attachment/upload',
  letterAttachmentContent: '/api/v1/letters/attachment/content',
  agentInvoke: '/api/v1/agent/invoke',
  letterChatSend: '/api/v1/agent/letter_chat/send',
  letterChatSync: '/api/v1/agent/letter_chat/sync',
};

const COLLECTIONS = {
  users: [],
  records: [],
  messages: [],
  plans: [],
  important_days: [],
  bindCodes: [],
  couple_relationships: [],
  slow_letters: [
    ['relationship_sequence_unique', true, [['relationshipId', '1'], ['sequence', '1']]],
    ['pair_created', false, [['relationshipId', '1'], ['senderId', '1'], ['receiverId', '1'], ['createTime', '-1'], ['_id', '-1']]],
    ['pair_arrival', false, [['relationshipId', '1'], ['senderId', '1'], ['receiverId', '1'], ['arriveTime', '-1']]],
    ['pair_unread', false, [['relationshipId', '1'], ['senderId', '1'], ['receiverId', '1'], ['openedAt', '1'], ['arriveTime', '-1'], ['createTime', '-1'], ['_id', '-1']]],
  ],
  slow_letter_attachments: [['pending_expiry', false, [['state', '1'], ['expiresAt', '1']]]],
  // ---- 汤圆 Agent v2.1 七集合（T0.3，字段与隔离口径见 docs/agent-data-model.md）----
  // 全部 relationshipId 打头，保证双人数据隔离下推到查询；私有表一律再带 ownerId。
  agent_profiles: [
    ['relationship', false, [['relationshipId', '1']]],
    ['relationship_owner', false, [['relationshipId', '1'], ['ownerId', '1'], ['updatedAt', '-1']]],
    ['relationship_layer', false, [['relationshipId', '1'], ['layer', '1']]],
  ],
  agent_signals: [
    ['relationship', false, [['relationshipId', '1']]],
    ['relationship_type_created', false, [['relationshipId', '1'], ['type', '1'], ['createdAt', '-1']]],
  ],
  agent_consents: [
    ['relationship', false, [['relationshipId', '1']]],
    ['relationship_owner_target', true, [['relationshipId', '1'], ['ownerId', '1'], ['target', '1']]],
  ],
  daily_questions: [
    ['relationship', false, [['relationshipId', '1']]],
    ['relationship_date', true, [['relationshipId', '1'], ['date', '1']]],
  ],
  books: [
    ['relationship', false, [['relationshipId', '1']]],
    ['relationship_status', false, [['relationshipId', '1'], ['status', '1'], ['createdAt', '-1']]],
    ['relationship_request', true, [['relationshipId', '1'], ['clientRequestId', '1']]],
  ],
  annotations: [
    ['relationship', false, [['relationshipId', '1']]],
    ['book_sync', false, [['relationshipId', '1'], ['bookId', '1'], ['createdAt', '1'], ['_id', '1']]],
    ['book_author', false, [['relationshipId', '1'], ['bookId', '1'], ['authorId', '1'], ['createdAt', '1'], ['_id', '1']]],
    ['relationship_request', true, [['relationshipId', '1'], ['clientRequestId', '1']]],
  ],
  reading_notes: [
    ['relationship', false, [['relationshipId', '1']]],
    ['owner_book', false, [['relationshipId', '1'], ['ownerId', '1'], ['bookId', '1'], ['createdAt', '1']]],
    ['relationship_request', true, [['relationshipId', '1'], ['clientRequestId', '1']]],
  ],
  // ---- 汤圆 Agent v2.2 新集合（契约 §3.5.17–§3.5.19，字段见 docs/agent-data-model.md §8–§9）----
  coread_circles: [
    ['relationship', false, [['relationshipId', '1']]],
    ['relationship_book_date', true, [['relationshipId', '1'], ['bookId', '1'], ['date', '1']]],
  ],
  letter_chats: [
    ['relationship', false, [['relationshipId', '1']]],
    ['owner_letter', false, [['relationshipId', '1'], ['ownerId', '1'], ['letterId', '1'], ['createdAt', '1'], ['_id', '1']]],
    ['owner_letter_request', true, [['relationshipId', '1'], ['ownerId', '1'], ['letterId', '1'], ['clientRequestId', '1']]],
  ],
};

// 汤圆 Agent 模型服务：部署 agent 函数（agentInvoke 及 letterChat* 等）时从当前进程环境透传，只在进程内写入云函数配置，不打印明文。
// 进程未传的键由 variablesOf(current) 沿用云函数现有值；未配置时模型不可用，各模式走 agent_guard.js 模板兜底。
const AGENT_ENV_KEYS = [
  'AGENT_MODEL_BASE_URL', 'AGENT_MODEL_API_KEY', 'AGENT_MODEL_ENDPOINT',
  'AGENT_MODEL_DEFAULT', 'AGENT_MODEL_WEEKLY', 'AGENT_MODEL_COREAD', 'AGENT_MODEL_INSIGHT', 'AGENT_MODEL_DAILY',
  'AGENT_MODEL_LETTER_CHAT',
  'AGENT_MODEL_TIMEOUT_MS',
];
const AGENT_FUNCTIONS = new Set(['agentInvoke', 'letterChatSend', 'letterChatSync']);

function agentEnvFromProcess(env = process.env) {
  return Object.fromEntries(AGENT_ENV_KEYS.filter((key) => typeof env[key] === 'string' && env[key].trim()).map((key) => [key, env[key].trim()]));
}

function detailOf(result) { return result.data?.functionDetail; }
function variablesOf(detail) { return Object.fromEntries((detail?.Environment?.Variables || []).map((item) => [item.Key, item.Value])); }

function assertAllowedEnv(envId) {
  if (!envId) throw new Error('请指定环境 ID：node tools/slow-letter-cloud.js deploy <envId>');
  const allowed = new Set([
    DEMO_ENV_ID,
    ...String(process.env.LOME_ALLOWED_ENVS || '').split(',').map((value) => value.trim()).filter(Boolean),
  ]);
  if (!allowed.has(envId)) {
    throw new Error(`环境 ${envId} 未登记。部署 lome-dev 请用 LOME_ALLOWED_ENVS=${envId} 重试`);
  }
}

function deployableFunctions() {
  const root = path.resolve(__dirname, '../functions');
  return fs.readdirSync(root, { withFileTypes: true })
    .filter((entry) => entry.isDirectory())
    .map((entry) => entry.name)
    .filter((name) => fs.existsSync(path.join(root, name, 'index.js')))
    .sort();
}

function collectDomains(value, found = new Set()) {
  if (typeof value === 'string') {
    // 必须连同域名前缀整体匹配（如 love-app1-xxx-1418513210.ap-shanghai.app.tcloudbase.com）；
    // 旧正则 [a-z0-9-]+\.app\.tcloudbase\.com 会从中间截断，只匹配到 ap-shanghai.app.tcloudbase.com。
    for (const match of value.match(/[a-z0-9-]+(?:\.[a-z0-9-]+)*\.app\.tcloudbase\.com/gi) || []) found.add(match.toLowerCase());
  } else if (value && typeof value === 'object') {
    for (const item of Object.values(value)) collectDomains(item, found);
  }
  return found;
}

// 域名优先级：LOME_GATEWAY_DOMAIN > 环境现有路由 > 环境信息兜底。
async function resolveDomain(client, envId) {
  const explicit = String(process.env.LOME_GATEWAY_DOMAIN || '').trim();
  if (explicit) return explicit;
  try {
    const routes = await client.call('queryGateway', { action: 'listRoutes' });
    const found = [...collectDomains(routes)][0];
    if (found) return found;
  } catch (error) {
    console.log(`读取现有网关路由失败，继续尝试其他方式：${error.message}`);
  }
  try {
    const info = await client.call('queryEnv', { action: 'info', envId });
    const found = [...collectDomains(info)][0];
    if (found) return found;
  } catch (error) {
    console.log(`读取环境信息失败：${error.message}`);
  }
  throw new Error('无法自动确定 HTTP 访问域名。请在控制台开启 HTTP 访问服务后，用 LOME_GATEWAY_DOMAIN=<域名> 重试');
}

async function provision(client) {
  for (const [collectionName, definitions] of Object.entries(COLLECTIONS)) {
    const check = await client.call('readNoSqlDatabaseStructure', { action: 'checkCollection', collectionName });
    const exists = check.exists ?? check.data?.exists ?? check.data?.exist;
    // 不以错误当作不存在；checkCollection 的实际结构在初次执行时核对。
    if (exists === undefined) { console.log(JSON.stringify({ collectionName, check })); throw new Error('集合检查返回结构待核对'); }
    if (!exists) await client.call('writeNoSqlDatabaseStructure', { action: 'createCollection', collectionName });
    await client.call('managePermissions', { action: 'updateResourcePermission', resourceType: 'noSqlDatabase', resourceId: collectionName, permission: 'ADMINONLY' });
    if (definitions.length) {
      const existing = await client.call('readNoSqlDatabaseStructure', { action: 'listIndexes', collectionName });
      const serialized = JSON.stringify(existing);
      const missing = definitions.filter(([name]) => !serialized.includes(`\"${name}\"`));
      if (missing.length) await client.call('writeNoSqlDatabaseStructure', { action: 'updateCollection', collectionName, updateOptions: { CreateIndexes: missing.map(([IndexName, MgoIsUnique, keys]) => ({ IndexName, MgoKeySchema: { MgoIsUnique, MgoIndexKeys: keys.map(([Name, Direction]) => ({ Name, Direction })) } })) } });
    }
    console.log(`集合及权限已核对：${collectionName}`);
  }
}

async function maintenancePermissions(client) {
  // 云函数安全规则是环境级映射；保留既有通配和其他函数规则，只补维护函数禁用客户端调用。
  const current = await client.call('queryPermissions', { action: 'getResourcePermission', resourceType: 'function', resourceId: '*' });
  const text = current.data?.permissions?.[0]?.SecurityRule;
  if (!text) throw new Error('未取得环境级函数规则，拒绝覆盖');
  const rules = JSON.parse(text);
  if (!rules['*']) throw new Error('环境级函数规则缺少通配配置，拒绝覆盖');
  rules.letterAttachmentCleanup = { invoke: false };
  await client.call('managePermissions', { action: 'updateResourcePermission', resourceType: 'function', resourceId: '*', permission: 'CUSTOM', securityRule: JSON.stringify(rules) });
  const verified = await client.call('queryPermissions', { action: 'getResourcePermission', resourceType: 'function', resourceId: '*' });
  const actual = JSON.parse(verified.data.permissions[0].SecurityRule);
  if (actual.letterAttachmentCleanup?.invoke !== false) throw new Error('维护函数权限未生效');
  console.log('环境级函数规则已保留，维护函数客户端调用已禁用');
}

// 复用已有环境的密钥；全新环境自动生成，明文只在进程内使用，不打印、不落盘。
async function resolveSecrets(client, names) {
  const secrets = {};
  const candidates = ['login', 'letterSend', ...names].filter((name, index, list) => names.has(name) && list.indexOf(name) === index);
  for (const name of candidates) {
    if (secrets.JWT_SECRET && secrets.LETTER_MASTER_KEYS) break;
    try {
      const detail = detailOf(await client.call('queryFunctions', { action: 'getFunctionDetail', functionName: name, revealEnvValues: true }));
      const variables = variablesOf(detail);
      if (!secrets.JWT_SECRET && variables.JWT_SECRET && variables.JWT_SECRET !== '***') secrets.JWT_SECRET = variables.JWT_SECRET;
      if (!secrets.LETTER_MASTER_KEYS && variables.LETTER_MASTER_KEYS && variables.LETTER_MASTER_KEYS !== '***') {
        secrets.LETTER_MASTER_KEYS = variables.LETTER_MASTER_KEYS;
        secrets.LETTER_ACTIVE_KEY_VERSION = variables.LETTER_ACTIVE_KEY_VERSION || 'k1';
      }
    } catch (error) {
      if (error.message.includes('TOOL_ERROR') === false) throw error;
    }
  }
  if (!secrets.JWT_SECRET) {
    secrets.JWT_SECRET = randomBytes(32).toString('base64url');
    console.log('未找到可复用的 JWT_SECRET，已生成新值（仅写入云函数环境变量，不打印明文）');
  }
  if (!secrets.LETTER_MASTER_KEYS) {
    secrets.LETTER_MASTER_KEYS = JSON.stringify({ k1: randomBytes(32).toString('base64') });
    secrets.LETTER_ACTIVE_KEY_VERSION = 'k1';
    console.log('未找到可复用的 LETTER_MASTER_KEYS，已生成 k1 密钥环（不打印明文）');
  }
  return secrets;
}

async function deploy(client, envId, domain) {
  await provision(client);
  const names = new Set(deployableFunctions());
  const secrets = await resolveSecrets(client, names);
  const existing = new Set((await client.call('queryFunctions', { action: 'listFunctions', limit: 100 })).data.functions.map((value) => value.FunctionName));
  const ordered = [...names];
  const from = process.argv[4];
  if (from && !names.has(from)) throw new Error('续部署函数名称无效');
  console.log(`目标环境：${envId}，网关域名：${domain}，函数 ${ordered.length} 个`);
  for (const name of ordered.slice(from ? ordered.indexOf(from) : 0)) {
    console.log(`开始部署：${name}`);
    const current = existing.has(name) ? detailOf(await client.call('queryFunctions', { action: 'getFunctionDetail', functionName: name, revealEnvValues: true })) : null;
    const agentEnv = AGENT_FUNCTIONS.has(name) ? agentEnvFromProcess() : {};
    const envVariables = {
      ...variablesOf(current),
      ENV_ID: envId,
      JWT_SECRET: secrets.JWT_SECRET,
      ...(name.startsWith('letter') ? { LETTER_MASTER_KEYS: secrets.LETTER_MASTER_KEYS, LETTER_ACTIVE_KEY_VERSION: secrets.LETTER_ACTIVE_KEY_VERSION } : {}),
      ...agentEnv,
    };
    if (AGENT_FUNCTIONS.has(name)) console.log(`Agent 模型环境变量：${Object.keys(agentEnv).length ? `当前进程已传入 ${Object.keys(agentEnv).join(', ')}` : '当前进程未传入（沿用云函数现有值）'}`);
    if (!current) await client.call('manageFunctions', { action: 'createFunction', func: { name, type: 'Event', runtime: 'Nodejs18.15', handler: 'index.main', timeout: 30, envVariables, isWaitInstall: true, ignore: ['node_modules', '.git'] }, functionRootPath: path.resolve(__dirname, '../functions') });
    else {
      await client.call('manageFunctions', { action: 'updateFunctionConfig', functionName: name, timeout: 30, envVariables });
      await client.call('manageFunctions', { action: 'updateFunctionCode', functionName: name, functionRootPath: path.resolve(__dirname, '../functions'), func: { name, isWaitInstall: true, ignore: ['node_modules', '.git'] } });
    }
    let actual;
    for (let attempt = 0; attempt < 30; attempt++) {
      actual = detailOf(await client.call('queryFunctions', { action: 'getFunctionDetail', functionName: name }));
      if (actual.Status === 'Active' && actual.CodeResult === 'success') break;
      if (actual.CodeResult?.includes('fail') || actual.Status === 'CreateFailed' || actual.Status === 'UpdateFailed') throw new Error(`${name} 平台部署失败`);
      await new Promise((resolve) => setTimeout(resolve, 2000));
    }
    if (actual.Status !== 'Active' || actual.CodeResult !== 'success') throw new Error(`${name} 尚未处于可用状态`);
    console.log(`部署完成：${name}，状态=${actual.Status}`);
  }
  try {
    await maintenancePermissions(client);
  } catch (error) {
    // 新环境可能没有环境级函数规则；维护函数自身也会拒绝非触发器调用，这里降级为提示。
    console.log(`函数权限规则核对跳过：${error.message}`);
  }
  const triggers = await client.call('queryFunctions', { action: 'listFunctionTriggers', functionName: 'letterAttachmentCleanup' });
  if (!JSON.stringify(triggers).includes('slow-letter-attachment-cleanup')) await client.call('manageFunctions', { action: 'createFunctionTrigger', functionName: 'letterAttachmentCleanup', triggers: [{ name: 'slow-letter-attachment-cleanup', type: 'timer', config: '0 */30 * * * * *' }] });
  let existingRoutes = '';
  try {
    existingRoutes = JSON.stringify(await client.call('queryGateway', { action: 'listRoutes', domain }));
  } catch (error) {
    console.log(`读取现有路由失败，按空路由处理：${error.message}`);
  }
  for (const [name, route] of Object.entries(ROUTES)) {
    if (!existingRoutes.includes(`\"${route}\"`)) await client.call('manageGateway', { action: 'createRoute', domain, targetName: name, path: route, upstreamResourceType: 'SCF', auth: false });
    else {
      const current = JSON.stringify(await client.call('queryGateway', { action: 'getRoute', domain, path: route }));
      if (!current.includes(`\"${name}\"`)) throw new Error(`路径已被其他资源占用：${route}`);
    }
    console.log(`网关已核对：${route}`);
  }
}

async function connect(envId) {
  assertAllowedEnv(envId);
  const client = await new CloudBaseMcpClient().connect();
  const status = await client.call('auth', { action: 'status' });
  if (status.auth_status !== 'READY') throw new Error('CloudBase 登录尚未就绪');
  await client.call('auth', { action: 'set_env', envId, region: process.env.LOME_REGION || DEFAULT_REGION, site: 'domestic' });
  return client;
}

async function main() {
  const [mode, envId] = process.argv.slice(2);
  const client = await connect(envId);
  try {
    if (mode === 'inspect') {
      const tasks = [
        ['environment', 'queryEnv', { action: 'info', envId }],
        ['functions', 'queryFunctions', { action: 'listFunctions', limit: 100, offset: 0 }],
        ['collections', 'readNoSqlDatabaseStructure', { action: 'listCollections', limit: 100 }],
        ['routes', 'queryGateway', { action: 'listRoutes' }],
        ['jwtConfigShape', 'queryFunctions', { action: 'getFunctionDetail', functionName: 'login' }],
      ];
      for (const [name, tool, args] of tasks) {
        try {
          const result = await client.call(tool, args);
          if (name === 'jwtConfigShape') console.log(JSON.stringify({ name, variables: detailOf(result)?.Environment?.Variables?.map((value) => ({ key: value.Key, length: value.ValueLength })) }));
          else if (name === 'functions') console.log(JSON.stringify({ name, functions: result.data.functions.map((value) => ({ name: value.FunctionName, status: value.Status })) }));
          else console.log(JSON.stringify({ name, result }));
        } catch (error) {
          console.log(JSON.stringify({ name, error: error.message }));
        }
      }
    } else if (mode === 'binary-docs') {
      console.log(JSON.stringify(await client.call('searchKnowledgeBase', { mode: 'docs', action: 'searchDocs', query: 'HTTP 访问服务 云函数 isBase64Encoded 响应' })));
    } else if (mode === 'provision') await provision(client);
    else if (mode === 'deploy') await deploy(client, envId, await resolveDomain(client, envId));
    else if (mode === 'permissions') await maintenancePermissions(client);
    else throw new Error('未知管理操作');
  } finally { client.close(); }
}

module.exports = { connect, detailOf, variablesOf, resolveDomain, agentEnvFromProcess, ROUTES, COLLECTIONS, DEMO_ENV_ID };

if (require.main === module) {
  main().catch((error) => { console.error(error.message); process.exitCode = 1; });
}
