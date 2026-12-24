// E7.1 红线用例（起笔）：agent_guard 三档禁词、输出结构、兜底模板合规。
// 后续 W/Q/M/R 各阶段在对应测试文件补行为红线；本文件只守「说出什么」这条底线。
const { test } = require('node:test');
const assert = require('node:assert/strict');
const guard = require('../functions/agent_guard');

const { TIER_LABELS, scanBanned, parseModelJson, validateOutput, fallbackFor } = guard;

test('红线·三档禁词表各自能命中（判决 / 意图解读 / 人格判定）', () => {
  const cases = [
    ['这周 TA 忽视了你。', 'judgment'],
    ['你们这段关系迟早走不远。', 'judgment'],
    ['TA 其实是在意你的。', 'intent'],
    ['这说明对方很难过。', 'intent'],
    ['TA 总是把话藏在心里。', 'personality'],
    ['你从来不做家务。', 'personality'],
    ['TA 是回避型人格。', 'personality'],
    ['ta 骨子里就是这样的人。', 'personality'],
    ['她最近有点像 infp。', 'personality'],
  ];
  for (const [text, tier] of cases) {
    const hits = scanBanned(text);
    assert.ok(hits.length > 0, `应当命中禁词：${text}`);
    assert.ok(hits.some((hit) => hit.tier === tier), `应命中 ${tier} 档：${text} -> ${JSON.stringify(hits)}`);
    for (const hit of hits) assert.equal(hit.label, TIER_LABELS[hit.tier]);
  }
  assert.deepEqual(scanBanned('这一周一起散了步，风很轻。'), []);
  assert.deepEqual(scanBanned(''), []);
});

test('红线·三档禁词在 validateOutput 中逐档阻断并标出字段', () => {
  const cases = [
    [{ observation: '我们观察到你忽视了自己的感受。', question: '要不要一起聊聊这周的事？' }, 'observation:judgment'],
    [{ observation: '我们观察到，这一周留下了三条记录。', question: 'TA 其实想和你和好？' }, 'question:intent'],
    [{ observation: '我们观察到，你总是先照顾别人的感受。', question: '这周想不想试试说出自己的需要？' }, 'observation:personality'],
  ];
  for (const [value, prefix] of cases) {
    const result = validateOutput('insight', value);
    assert.equal(result.ok, false);
    assert.ok(result.errors.some((item) => item.startsWith(prefix)), `${prefix} 未命中：${JSON.stringify(result.errors)}`);
  }
  const weekly = validateOutput('weekly', { summary: '这周你们之间有问题。', mood: '平静', highlight: '散步' });
  assert.equal(weekly.ok, false);
  assert.ok(weekly.errors.some((item) => item.startsWith('summary:judgment')));
});

test('红线·insight 主语不得是 TA / 他 / 她（「其他」不误伤）', () => {
  const bad = validateOutput('insight', { observation: 'TA 这周没有留言。', question: '周末要不要一起出门？' });
  assert.equal(bad.ok, false);
  assert.ok(bad.errors.includes('observation:insight_subject'));
  const badHe = validateOutput('insight', { observation: '我们观察到，他这周只写了一封。', question: '这周有没有想聊的小事？' });
  assert.ok(badHe.errors.includes('observation:insight_subject'));
  const badShe = validateOutput('insight', { observation: '我们观察到，这一周有三次记录。', question: '她最近是不是很忙？' });
  assert.ok(badShe.errors.includes('question:insight_subject'));
  const good = validateOutput('insight', { observation: '我们观察到，其他主题也有记录。', question: '这周想不想聊聊其他小事？' });
  assert.equal(good.ok, true);
});

test('红线·问句类输出必须带问号；coread inline 的 question 不由模型产出', () => {
  const daily = validateOutput('daily', { questionSubject: '最近哪件小事让你开心', questionGuess: '猜猜对方会选哪一个？' });
  assert.equal(daily.ok, false);
  assert.ok(daily.errors.includes('questionSubject:not_question'));
  const finish = validateOutput('coread', { question: '读到这一段想到了什么', answer: '把这句话留在这里。' }, { trigger: 'finish' });
  assert.equal(finish.ok, false);
  assert.ok(finish.errors.includes('question:not_question'));
  const insight = validateOutput('insight', { observation: '我们观察到，这一周有一次记录。', question: '周末想不想一起散步' });
  assert.ok(insight.errors.includes('question:not_question'));
  const inline = validateOutput('coread', { question: '模型可以乱写也不是问句', answer: '这一段很安静，适合一起读。' }, { trigger: 'inline' });
  assert.equal(inline.ok, true);
  assert.deepEqual(Object.keys(inline.value), ['answer']);
});

test('红线·兜底模板全部通过口径校验（无禁词、结构合规、不判人格）', () => {
  const scenarios = [
    ['weekly', { stats: null }, {}],
    ['weekly', { stats: { hasActivity: true, daysWithRecords: 3, messageCount: 5, mood: '轻快', highlight: '周末散步' } }, {}],
    ['coread', { trigger: 'finish' }, { trigger: 'finish' }],
    ['insight', { source: 'weekly' }, {}],
    ['insight', { source: 'letter_review', topics: [] }, {}],
    ['insight', { source: 'letter_review', topics: ['旅行', '晚饭'] }, {}],
    ['daily', {}, {}],
    ['letter_chat', {}, {}],
  ];
  for (const [mode, context, meta] of scenarios) {
    const template = fallbackFor(mode, context);
    assert.ok(template, `${mode} 应有兜底模板`);
    assert.equal(template.fallback, true);
    const { fallback, ...fields } = template;
    const checked = validateOutput(mode, fields, meta);
    assert.equal(checked.ok, true, `${mode} 模板未过闸：${JSON.stringify(checked.errors)}`);
  }
  assert.equal(fallbackFor('coread', { trigger: 'inline' }), null);
  const stats = fallbackFor('weekly', { stats: { hasActivity: true, daysWithRecords: 3, messageCount: 5, mood: '轻快', highlight: '周末散步' } });
  assert.ok(stats.summary.includes('3') && stats.summary.includes('5'));
  assert.equal(stats.mood, '轻快');
  assert.equal(stats.highlight, '周末散步');
  assert.equal(guard.fallbackFor('unknown', {}), null);
});

test('红线·模型输出解析容忍围栏与夹带解释，非对象一律拒绝', () => {
  assert.deepEqual(parseModelJson('```json\n{"summary":"好"}\n```'), { summary: '好' });
  assert.deepEqual(parseModelJson('好的：{"mood":"平静"} 以上'), { mood: '平静' });
  assert.equal(parseModelJson('[1,2,3]'), null);
  assert.equal(parseModelJson('不是 JSON'), null);
  assert.equal(parseModelJson(''), null);
  assert.equal(parseModelJson(undefined), null);
});

test('红线·validateOutput 结构校验：非对象 / 未知模式 / 缺字段 / 空串 / 超长 / 多余字段丢弃', () => {
  assert.deepEqual(validateOutput('weekly', null), { ok: false, errors: ['output_not_object'] });
  assert.deepEqual(validateOutput('unknown', {}), { ok: false, errors: ['unknown_mode'] });
  const missing = validateOutput('weekly', { summary: '还行', mood: '平静' });
  assert.equal(missing.ok, false);
  assert.ok(missing.errors.includes('highlight:not_string'));
  const empty = validateOutput('weekly', { summary: '   ', mood: '平静', highlight: '散步' });
  assert.ok(empty.errors.includes('summary:empty'));
  const tooLong = validateOutput('weekly', { summary: 'x'.repeat(201), mood: '平静', highlight: '散步' });
  assert.ok(tooLong.errors.includes('summary:too_long'));
  const extra = validateOutput('weekly', { summary: '这一周一切都好。', mood: '平静', highlight: '周六一起散步', debug: '不应外泄' });
  assert.equal(extra.ok, true);
  assert.deepEqual(Object.keys(extra.value).sort(), ['highlight', 'mood', 'summary']);
});
