// 把 Agent 共享实现（functions 根目录真源）同步到各 Agent 云函数目录。
// CloudBase 按函数目录独立打包，所以每个 agent 函数目录都要带一份副本。
//
// 用法：
//   node cloudbase/tools/sync-agent.js          写入不一致的文件
//   node cloudbase/tools/sync-agent.js --check  只检查不写，有不一致时退出码 1
//
// 注：common.js 由 sync-common.js 负责；本脚本只同步 Agent 领域与关系/存储依赖。
const fs = require('node:fs');
const path = require('node:path');

const root = path.resolve(__dirname, '../functions');
const CHECK = process.argv.includes('--check');
// 后续新增的 agent 函数目录（dailyToday / dailyAnswer / dailyConfirm / coread* / agentProfiles…）登记到这里
// letterChat*（M4.4 慢信读后深聊）同时需要慢信密文模块 slow_letter_crypto.js 与 agent_letter_chat.js
const targets = ['agentInvoke', 'letterChatSend', 'letterChatSync'];
const sources = ['agent_core.js', 'agent_prompts.js', 'agent_guard.js', 'agent_letter_chat.js', 'relationship_core.js', 'slow_letter_store.js', 'slow_letter_crypto.js'];
const normalize = (s) => s.replace(/\r\n/g, '\n');

let mismatches = 0;
function sync(destination, value) {
  if (fs.existsSync(destination) && normalize(fs.readFileSync(destination, 'utf8')) === normalize(value)) return;
  mismatches++;
  if (CHECK) {
    console.log('[不一致]', path.relative(root, destination));
    return;
  }
  fs.mkdirSync(path.dirname(destination), { recursive: true });
  fs.writeFileSync(destination, value);
}

for (const name of targets) {
  const directory = path.join(root, name);
  if (!CHECK && !fs.existsSync(directory)) {
    console.log('[缺失目录]', path.relative(root, directory));
    continue;
  }
  for (const source of sources) {
    sync(path.join(directory, source), fs.readFileSync(path.join(root, source), 'utf8'));
  }
}

console.log(`${CHECK ? 'Agent 同步检查' : 'Agent 同步完成'}：${mismatches} 个文件`);
if (CHECK && mismatches) process.exit(1);
module.exports = { targets, sources };
