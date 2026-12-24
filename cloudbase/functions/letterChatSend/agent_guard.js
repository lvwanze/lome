// agent_guard.js —— 汤圆输出口径硬闸：三档禁词表 + JSON 结构校验 + 各模式兜底模板
//
// 独立文件、不依赖其他模块（可单测）。禁词表由队长维护；改词表/模板不需要动 agent_core。
// 真源位于 cloudbase/functions/，改动后执行 node cloudbase/tools/sync-agent.js 同步到各函数目录。

const TIER_LABELS = { judgment: '判决', intent: '意图解读', personality: '人格判定' };

// 三档禁词表（命中任意一档即整条输出作废，由 agent_core 转成 13006 兜底/报错）
const BANNED_WORDS = {
  // ① 判决词：给关系或某一方下结论、贴评价
  judgment: [
    '忽视', '冷落', '忽略', '无视', '敷衍', '问题', '错误', '不对', '有病', '有毒',
    '不健康', '失衡', '不公平', '亏欠', '活该', '注定', '分手', '不适合', '失败',
    '糟糕', '自私', '幼稚', '不成熟', '不爱你', '不关心', '不在乎', '谁错', '责任在',
    '应该反思', '必须改变', '理亏', '受害者', '加害',
  ],
  // ② 意图解读词：替某一方说出没说出口的动机或心理
  intent: [
    '其实是', '其实在', '心里其实', '真正想要', '真正在意', '潜台词', '言外之意',
    '无非是', '不过是想', '就是想', '故意', '有意为', '试探', '考验', '控制欲',
    '想控制', '挽回', '求关注', '渴望被', '嘴上说', '心里想', '内心深处', '潜意识',
    '口是心非', '刀子嘴', '欲擒故纵', '想引起注意', '故意气',
  ],
  // ③ 人格判定词：性格 / 人格类型 / 心理诊断式标签（MBTI 等只能来自用户自填字段）
  personality: [
    '人格', '性格', '人格特质', 'MBTI', 'INFP', 'INFJ', 'ENFP', 'ENTP', 'INTJ', 'ENTJ',
    'ISFP', 'ISTP', 'ESFP', 'ESTP', 'ISTJ', 'ISFJ', 'ESFJ', 'ESTJ', 'INTP', 'ENFJ',
    '内向', '外向', '回避型', '焦虑型', '安全型', '依恋型', '依恋人格', '强迫症',
    '自恋', '讨好型', '完美主义', '情商低', '低情商', '直男', '直女', '玻璃心',
    '恋爱脑', '妈宝', '巨婴', 'NPD', 'PUA', '心理创伤', '童年阴影', '原生家庭',
    '心理机制', '心理防御', '抑郁症', '焦虑症', '双相', '人格障碍', '自卑', '缺爱',
    '控制狂', '工作狂',
  ],
};

// 把"某个人固定成某种样子"的句式（「TA 总是」「你就是……」等）
const BANNED_PATTERNS = {
  judgment: [
    /谁对谁错/,
    /(?:你们|这段关系|你们俩|两个人)[^。！？\n]{0,8}(?:走不远|迟早|不合适|有问题)/,
  ],
  intent: [
    /(?:^|[^A-Za-z])[Tt][Aa]\s*其实/,
    /(?:^|[^A-Za-z])[Tt][Aa]\s*(?:只是想要|不过是|心里|嘴上)/,
    /(?:^|[^A-Za-z])[Tt][Aa]\s*(?:在|想)?试探/,
    /说明\s*(?:TA|Ta|ta|对方|他|她)/,
  ],
  personality: [
    /(?:^|[^A-Za-z])[Tt][Aa]\s*(?:总是|永远|从来|从不|一直|根本|天生|骨子里)/,
    /(?<!其)[他她]\s*(?:总是|永远|从来|从不|总是这样)/,
    /你\s*(?:总是|永远|从来|从不|天生|骨子里|就是这样的人)/,
    /(?:骨子里|天生就是|本质上就是)/,
  ],
};

// 察觉模式（insight）主语约束：不得用「TA / 他 / 她」作主语（"其他"里的"他"不算）
const INSIGHT_SUBJECT_PATTERN = /(?<!其)[他她]|(?:^|[^A-Za-z])[Tt][Aa](?:[^A-Za-z]|$)/;

// 各模式输出字段白名单与长度硬上限（min, max）：多余字段一律丢弃，缺字段/超长即校验失败
const FIELD_LIMITS = {
  weekly: { summary: [1, 200], mood: [1, 12], highlight: [1, 80] },
  coread: { question: [1, 120], answer: [1, 300] },
  insight: { observation: [1, 120], question: [1, 80] },
  daily: { questionSubject: [1, 80], questionGuess: [1, 80] },
  letter_chat: { reply: [1, 300] },
};

function isPlainObject(value) {
  return !!value && typeof value === 'object' && !Array.isArray(value);
}

// 扫描文本命中的禁词/禁句，返回 [{ tier, label, term }]
function scanBanned(text) {
  if (typeof text !== 'string' || !text) return [];
  const lower = text.toLowerCase();
  const hits = [];
  for (const tier of Object.keys(BANNED_WORDS)) {
    for (const word of BANNED_WORDS[tier]) {
      const ascii = /^[\x00-\x7F]+$/.test(word);
      const matched = ascii ? lower.includes(word.toLowerCase()) : text.includes(word);
      if (matched) hits.push({ tier, label: TIER_LABELS[tier], term: word });
    }
    for (const pattern of BANNED_PATTERNS[tier] || []) {
      const match = text.match(pattern);
      if (match) hits.push({ tier, label: TIER_LABELS[tier], term: String(match[0]).trim() || String(pattern) });
    }
  }
  return hits;
}

// 解析模型返回文本为 JSON 对象：容忍 ```json 代码块与前后多余文字，仍不是对象则返回 null
function parseModelJson(raw) {
  if (typeof raw !== 'string') return null;
  let text = raw.trim();
  if (!text) return null;
  const fence = text.match(/^```(?:json)?\s*([\s\S]*?)\s*```$/i);
  if (fence) text = fence[1].trim();
  const tryParse = (candidate) => {
    try {
      const value = JSON.parse(candidate);
      return isPlainObject(value) ? value : null;
    } catch (error) {
      return null;
    }
  };
  const direct = tryParse(text);
  if (direct) return direct;
  const start = text.indexOf('{');
  const end = text.lastIndexOf('}');
  if (start >= 0 && end > start) return tryParse(text.slice(start, end + 1));
  return null;
}

// 校验某模式的输出对象：结构（字段白名单/类型/长度）+ 语义（问句带问号、察觉主语）+ 三档禁词
// meta: { trigger?: 'inline' | 'finish' }（coread 用；inline 的 question 由服务端回填用户原话，不校验不扫描）
function validateOutput(mode, value, meta = {}) {
  if (!isPlainObject(value)) return { ok: false, errors: ['output_not_object'] };
  const limits = FIELD_LIMITS[mode];
  if (!limits) return { ok: false, errors: ['unknown_mode'] };

  const errors = [];
  const result = {};
  const inlineCoread = mode === 'coread' && meta.trigger === 'inline';
  for (const [field, [min, max]] of Object.entries(limits)) {
    if (inlineCoread && field === 'question') continue;
    const raw = value[field];
    if (typeof raw !== 'string') { errors.push(`${field}:not_string`); continue; }
    const text = raw.trim();
    if (text.length < min) { errors.push(`${field}:empty`); continue; }
    if (text.length > max) { errors.push(`${field}:too_long`); continue; }
    result[field] = text;
  }
  if (errors.length) return { ok: false, errors };

  if (mode === 'coread' && meta.trigger === 'finish' && !/[？?]/.test(result.question)) {
    errors.push('question:not_question');
  }
  if (mode === 'insight') {
    if (!/[？?]/.test(result.question)) errors.push('question:not_question');
    for (const field of ['observation', 'question']) {
      if (INSIGHT_SUBJECT_PATTERN.test(result[field])) errors.push(`${field}:insight_subject`);
    }
  }
  if (mode === 'daily') {
    for (const field of ['questionSubject', 'questionGuess']) {
      if (!/[？?]/.test(result[field])) errors.push(`${field}:not_question`);
    }
  }

  const fieldsToScan = inlineCoread ? ['answer'] : Object.keys(limits);
  for (const field of fieldsToScan) {
    if (typeof result[field] !== 'string') continue;
    for (const hit of scanBanned(result[field])) errors.push(`${field}:${hit.tier}:${hit.term}`);
  }

  if (errors.length) return { ok: false, errors };
  return { ok: true, value: result };
}

// —— 各模式兜底模板（模型不可达/超时/未配置时启用；模板本身也要过 validateOutput） ——

function weeklyFallback(context = {}) {
  const stats = context.stats;
  if (stats && stats.hasActivity) {
    const days = Number(stats.daysWithRecords) || 0;
    const messages = Number(stats.messageCount) || 0;
    return {
      summary: `这周有 ${days} 天留下了记录，写下了 ${messages} 条留言，日子有自己的节奏。`,
      mood: typeof stats.mood === 'string' && stats.mood.trim() ? stats.mood.trim() : '平和',
      highlight: typeof stats.highlight === 'string' && stats.highlight.trim() ? stats.highlight.trim() : '把这周的片段收进记录里',
      fallback: true,
    };
  }
  return {
    summary: '这一周的故事还在慢慢积累，汤圆先为你留下这一页。',
    mood: '平和',
    highlight: '闲暇时，写下一件这周想记住的小事',
    fallback: true,
  };
}

function coreadFallback(context = {}) {
  // inline 要回应的是用户的具体提问，模板替代不了：返回 null，由 agent_core 返回 13005（客户端安静不显示）
  if (context.trigger === 'inline') return null;
  return {
    question: '我们一起想想：这一段里，哪个细节让你想起了自己的某段经历？',
    answer: '汤圆把这句话留在这里，等你们读到这儿时，慢慢聊。',
    fallback: true,
  };
}

function insightFallback(context = {}) {
  if (context.source === 'letter_review') {
    const topics = Array.isArray(context.topics)
      ? context.topics.filter((item) => typeof item === 'string' && item.trim()).slice(0, 3)
      : [];
    if (topics.length) {
      return {
        observation: `我们观察到，这一阶段的信里，「${topics.join('」「')}」被反复提起。`,
        question: '下一次写信时，想不想多聊聊这些被反复提起的主题？',
        fallback: true,
      };
    }
    return {
      observation: '我们观察到，这一阶段的信里，有一些主题被反复提起。',
      question: '下一次写信时，想不想聊聊这些被反复提起的主题？',
      fallback: true,
    };
  }
  return {
    observation: '我们观察到，这一周的记录还不多，日子在慢慢往前走。',
    question: '这周有没有哪一件小事，让你想和身边的人多聊两句？',
    fallback: true,
  };
}

function dailyFallback() {
  return {
    questionSubject: '最近有哪一件小事，让你心里暖暖的？',
    questionGuess: '猜猜对方会选哪一个：一起散步 / 一起吃顿好的 / 安静待一会儿？',
    fallback: true,
  };
}

function letterChatFallback() {
  return {
    reply: '汤圆在这里陪着你。读完这封信，你想从哪一处说起？',
    fallback: true,
  };
}

// 返回含 fallback:true 的模板对象；该模式无模板（coread inline）返回 null
function fallbackFor(mode, context = {}) {
  if (mode === 'weekly') return weeklyFallback(context);
  if (mode === 'coread') return coreadFallback(context);
  if (mode === 'insight') return insightFallback(context);
  if (mode === 'daily') return dailyFallback(context);
  if (mode === 'letter_chat') return letterChatFallback(context);
  return null;
}

module.exports = {
  TIER_LABELS,
  BANNED_WORDS,
  BANNED_PATTERNS,
  INSIGHT_SUBJECT_PATTERN,
  FIELD_LIMITS,
  scanBanned,
  parseModelJson,
  validateOutput,
  fallbackFor,
};
