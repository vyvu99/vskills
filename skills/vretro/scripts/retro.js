#!/usr/bin/env node
// retro.js run    --from 7d [--to D] [--project P] [--repo DIR] [--out DIR] [--no-model] [--no-memory] [--no-history]
// retro.js finish --out DIR [--lang en|vi]
// `run` measures; Claude reads the small packets it writes and proposes changes; `finish` checks every proposal against the real files and the real turns, then writes the report.
// Node built-ins only.
'use strict';

const fs = require('fs');
const os = require('os');
const path = require('path');
const { spawnSync } = require('child_process');
const { collect } = require('./collect.js');
const { readAllTurns } = require('./turns.js');
const { react, FRICTION } = require('./react.js');
const { buildIndex, attributeAll } = require('./attribute.js');
const { catalogue, link, fit, themes } = require('./infer.js');
const { harvest } = require('./harvest.js');
const { falsePass } = require('./false-pass.js');
const { scoreFiles, scoreOutside, repeats, loadHistory, compareHistory, JUDGED } = require('./score.js');

const { env } = process;
const REPO_ROOT = path.resolve(__dirname, '..', '..', '..');
const PACKET_TURNS = 6;
const PER_SESSION = 2;
const clip = (s, n) => String(s || '').replace(/\s+/g, ' ').trim().slice(0, n);
const cell = s => clip(s, 160).replace(/\|/g, '/');

function parseArgs(argv) {
  const a = { cmd: argv[2], project: '', memory: true, model: true, history: true };
  for (let i = 3; i < argv.length; i++) {
    const k = argv[i];
    if (k === '--from') a.from = argv[++i];
    else if (k === '--to') a.to = argv[++i];
    else if (k === '--project') a.project = argv[++i];
    else if (k === '--repo') a.repo = path.resolve(argv[++i]);
    else if (k === '--out') a.out = path.resolve(argv[++i]);
    else if (k === '--lang') a.lang = argv[++i];
    else if (k === '--no-model') a.model = false;
    else if (k === '--no-memory') a.memory = false;
    else if (k === '--no-history') a.history = false;
    else throw new Error(`Unknown argument: ${k}`);
  }
  return a;
}

const LABELS = {
  en: { cov: 'Coverage', suspects: 'Files with the most friction', file: 'File', judged: 'Judged turns', bad: 'Friction', corr: 'Corrections', intr: 'Interrupts', rep: 'Repeats', blocks: 'Blocks', tok: 'Tokens/turn', prev: 'Last retro', healthy: 'Files that worked (no friction)', outside: 'Friction from outside the repo', key: 'Source', turns: 'Turns', repeats: 'Instructions typed in three or more sessions', phrase: 'Words', sessions: 'Sessions', proposals: 'Proposals', problem: 'Problem', change: 'Change', evidence: 'Evidence', effort: 'Effort', risk: 'Risk', before: 'Before', after: 'After', nochange: 'No change', reason: 'Reason', where: 'Where', baseRate: 'Overall friction rate', themes: 'Complaints no file claims, by theme', theme: 'Theme', scripts: 'Scripts run in other projects that look generic', falsePass: 'Work declared done while the user still saw the problem', aimed: 'With an aimed check', mentioned: 'Files that mention it', script: 'Script', projects: 'Projects', runs: 'Runs', covers: 'Toolkit file that does the same', inferred: 'Inferred', cost: 'Where the tokens go', own: 'File size (tokens)', calls: 'Calls/turn', vsMean: 'x mean', missed: 'Requests that fit a skill that was not used', skill: 'Skill', withFriction: 'Of which with friction', corrections: 'Corrections with no toolkit file involved', instructions: 'Standing instructions given', message: 'Message' },
  vi: { cov: 'Phạm vi', suspects: 'File gây nhiều vướng nhất', file: 'File', judged: 'Lượt đã xét', bad: 'Vướng', corr: 'Bị sửa', intr: 'Bị ngắt', rep: 'Phải nhắc lại', blocks: 'Bị chặn', tok: 'Token mỗi lượt', prev: 'Lần trước', healthy: 'File chạy tốt (không vướng)', outside: 'Vướng do thứ ngoài repo', key: 'Nguồn', turns: 'Lượt', repeats: 'Chỉ dẫn gõ lại ở từ ba phiên trở lên', phrase: 'Cụm từ', sessions: 'Phiên', proposals: 'Đề xuất', problem: 'Vấn đề', change: 'Thay đổi', evidence: 'Bằng chứng', effort: 'Công sức', risk: 'Rủi ro', before: 'Trước', after: 'Sau', nochange: 'Không đổi', reason: 'Lý do', where: 'Chỗ', baseRate: 'Tỉ lệ vướng chung', themes: 'Lời phàn nàn không file nào nhận, theo chủ đề', theme: 'Chủ đề', scripts: 'Script chạy ở dự án khác trông có tính chung', falsePass: 'Việc báo xong mà người dùng vẫn thấy lỗi', aimed: 'Có phép kiểm nhắm đúng', mentioned: 'File đã nhắc tới', script: 'Script', projects: 'Dự án', runs: 'Lần chạy', covers: 'File vskills đã làm việc này', inferred: 'Suy ra', cost: 'Token đi đâu', own: 'Cỡ file (token)', calls: 'Lần gọi/lượt', vsMean: 'x trung bình', missed: 'Yêu cầu hợp với một skill mà skill không được dùng', skill: 'Skill', withFriction: 'Trong đó có vướng', corrections: 'Lần bị sửa không dính file nào của bộ công cụ', instructions: 'Chỉ dẫn lâu dài bạn đã đưa ra', message: 'Tin nhắn' },
};

const table = (head, rows) => [`| ${head.join(' | ')} |`, `|${head.map(() => '---').join('|')}|`, ...rows.map(r => `| ${r.join(' | ')} |`)].join('\n');

function renderData(sc, lang) {
  const L = LABELS[lang] || LABELS.en;
  const out = [];
  out.push(`### ${L.cov}`, '', ...sc.coverage.map(c => `- ${c}`), '', `${L.baseRate}: ${sc.files.base}%`, '');
  const prev = sc.history?.delta || {};
  out.push(`### ${L.suspects}`, '', table([L.file, L.judged, L.bad, L.corr, L.intr, L.rep, L.inferred, L.blocks, L.tok, L.prev],
    sc.files.suspects.map(s => [`\`${s.file}\``, s.judged, s.bad, s.correction, s.interrupt, s.repeat, s.inferred, s.blocks, s.tokPerTurn,
      prev[s.file] ? `${prev[s.file].prevBad}/${prev[s.file].prevJudged} (${prev[s.file].prevRate}%)${prev[s.file].fileChanged ? ' *' : ''}` : '-'])), '');
  if (sc.files.costly.length) out.push(`### ${L.cost}`, '', table([L.file, L.turns, L.tok, L.vsMean, L.calls, L.own], sc.files.costly.map(c => [`\`${c.file}\``, c.turns, c.tokPerTurn, (c.tokPerTurn / sc.files.meanTok).toFixed(1), c.callsPerTurn, c.ownTok])), '');
  if (sc.missed.length) out.push(`### ${L.missed}`, '', table([L.skill, L.turns, L.withFriction, 'Ids'], sc.missed.map(m => [m.skill, m.turns, m.withFriction, m.ids.join(' ')])), '');
  if (sc.files.healthy.length) out.push(`### ${L.healthy}`, '', sc.files.healthy.map(h => `- \`${h.file}\`: ${h.judged}`).join('\n'), '');
  if (sc.outside.length) out.push(`### ${L.outside}`, '', table(['Id', L.key, L.turns, L.blocks, L.bad, L.sessions], sc.outside.map(o => [o.id, `\`${o.key}\``, o.turns, o.blocks, o.bad, o.sessions])), '');
  if (sc.repeats.length) out.push(`### ${L.repeats}`, '', table(['Id', L.phrase, L.sessions], sc.repeats.map(r => [r.id, cell(r.phrase), r.sessions])), '');
  if (sc.falsePass.length) out.push(`### ${L.falsePass}`, '', table([L.theme, L.turns, L.aimed, L.sessions, L.mentioned, 'Ids'], sc.falsePass.map(g => [g.topic, g.turns, g.aimed, g.sessions, g.mentioned.length ? g.mentioned.map(m => `\`${m.file}\``).join(', ') : '-', g.ids.join(' ')])), '');
  if (sc.scripts.length) out.push(`### ${L.scripts}`, '', table(['Id', L.script, L.projects, L.sessions, L.runs, L.covers], sc.scripts.map(x => [x.id, `\`${x.name}\``, x.projects, x.sessions, x.runs, x.covers ? `\`${x.covers}\`` : '-'])), '');
  if (sc.themes.length) out.push(`### ${L.themes}`, '', table([L.theme, L.turns, L.sessions, 'Ids'], sc.themes.map(g => [g.theme, g.turns, g.sessions, g.ids.join(' ')])), '');
  if (sc.corrections.length) out.push(`### ${L.corrections}`, '', table(['Id', L.message], sc.corrections.map(c => [c.id, cell(c.text)])), '');
  if (sc.instructions.length) out.push(`### ${L.instructions}`, '', table(['Id', L.message], sc.instructions.map(c => [c.id, cell(c.text)])), '');
  return out.join('\n');
}

function turnMd(t, file) {
  const tools = Object.entries(t.tools).map(([k, v]) => `${k}×${v}`).join(' ');
  const blocks = t.blocks.filter(b => !file || !b.files?.length || b.files.includes(file));
  return [
    `### ${t.id} · ${t.ts.slice(0, 10)} · reaction: ${t.reaction} (${t.reactionBy})`,
    `User asked: "${clip(t.prompt, 220)}"`,
    `Files in play: ${t.repo.map(r => r.file).join(', ') || 'none'}${t.inferred?.length ? `; linked by inference (not traced): ${t.inferred.map(i => `${i.file} (${i.conf})`).join(', ')}` : ''}`,
    `Claude did: ${t.skills.length ? `skills ${t.skills.join(',')}; ` : ''}${tools || 'no tools'}${blocks.length ? `; blocked ${blocks.length}× (${clip(blocks[0].text, 140)})` : ''}; ${t.tok} tokens`,
    `Claude ended: "${clip(t.finalText, 220)}"`,
    `User then: "${clip(t.next?.text, 220) || '(nothing)'}"`,
  ].join('\n');
}

function pick(turns, file) {
  const weight = t => ({ repeat: 4, correction: 3, interrupt: 2, instruction: 2 }[t.reaction] || (t.blocks.some(b => b.files?.includes(file)) ? 1 : 0));
  const perSession = new Map();
  const chosen = [];
  for (const t of turns.filter(x => x.repo.some(r => r.file === file) || x.inferred.some(i => i.file === file)).sort((x, y) => weight(y) - weight(x) || x.ts.localeCompare(y.ts))) {
    if (!weight(t) || chosen.length >= PACKET_TURNS) continue;
    if ((perSession.get(t.session) || 0) >= PER_SESSION) continue;
    perSession.set(t.session, (perSession.get(t.session) || 0) + 1);
    chosen.push(t);
  }
  return chosen;
}

function writePackets(dir, sc, turns, root) {
  const pdir = path.join(dir, 'packets');
  fs.rmSync(pdir, { recursive: true, force: true });
  fs.mkdirSync(pdir, { recursive: true });
  const names = {};
  for (const s of sc.files.suspects) {
    const abs = path.join(root, s.file.split('#')[0]);
    const text = fs.existsSync(abs) ? fs.readFileSync(abs, 'utf8') : '';
    const heads = text.split('\n').filter(l => /^#{1,3} /.test(l)).slice(0, 12).join(' | ');
    const name = `${s.file.replace(/[^\w.-]+/g, '_')}.md`;
    names[s.file] = `packets/${name}`;
    fs.writeFileSync(path.join(pdir, name), [
      `# ${s.file}`,
      `${text.split('\n').length} lines; last changed ${s.changedAt || 'unknown'}; ${s.judged} judged turns, ${s.bad} with friction (${s.correction} corrections, ${s.interrupt} interrupts, ${s.repeat} repeats), ${s.blocks} blocks, ${s.inferred} more friction turns linked by inference; ${s.tokPerTurn} tokens/turn, file is about ${s.ownTok} tokens`,
      heads ? `Sections: ${heads}` : '',
      s.beforeAfter ? `Before its last change: ${s.beforeAfter.before.bad}/${s.beforeAfter.before.judged}; after: ${s.beforeAfter.after.bad}/${s.beforeAfter.after.judged}` : '',
      '', ...pick(turns, s.file).map(t => `${turnMd(t, s.file)}\n`),
    ].filter(l => l !== '').join('\n'));
  }
  return names;
}

function brief(dir, sc, packets) {
  const L = [`# Retro brief ${sc.window.from.slice(0, 10)} → ${sc.window.to.slice(0, 10)}`, '', ...sc.coverage.map(c => `- ${c}`), '', `Overall friction rate ${sc.files.base}%.`, ''];
  L.push('## Read these packets (largest excess friction first)', '', ...sc.files.suspects.map(s => `- \`${s.file}\` · ${s.bad}/${s.judged} traced turns with friction${s.inferred ? ` + ${s.inferred} inferred` : ''}, ${s.blocks} blocks → ${packets[s.file]}`));
  if (!sc.files.suspects.length) L.push('- none: no file passed the threshold; say so in the summary and stop.');
  if (sc.files.costly.length) L.push('', `## Where the tokens go (mean turn ${sc.files.meanTok}; high cost is not friction: look for what a script could do instead of the model)`, '', ...sc.files.costly.map(c => `- \`${c.file}\` · ${c.turns} turns × ${c.tokPerTurn} tokens (${(c.tokPerTurn / sc.files.meanTok).toFixed(1)}× mean), ${c.callsPerTurn} calls per turn, file itself about ${c.ownTok} tokens`));
  if (sc.missed.length) L.push('', '## Requests that fit a skill which was not used (model judgement, low trust: read the example before acting)', '', ...sc.missed.map(m => `- ${m.skill}: ${m.turns} requests, ${m.withFriction} with friction, e.g. ${m.ids.join(' ')}`));
  if (sc.falsePass.length) L.push('', '## Work declared done while the user still saw the problem (aimed = a check meant for that problem ran and missed it; the rest ran only checks that could not see it, such as type, lint or unit tests; for each topic read the files that mention it: none means the toolkit never teaches the right check, a file means it exists and did not work or was not followed: propose the generic fix to that file or to the file that teaches how to check; cite the ids)', '', ...sc.falsePass.map(g => `- ${g.topic}: ${g.turns} turns (${g.aimed} with an aimed check) in ${g.sessions} sessions, e.g. ${g.ids.join(' ')} · check run: \`${g.check}\` · user then: "${g.example}" · files that mention it: ${g.mentioned.length ? g.mentioned.map(m => `${m.file} (${m.hits}×: "${m.line}")`).join('; ') : 'none'}`));
  if (sc.scripts.length) L.push('', '## Scripts run in other projects that look generic (S ids; covers = the toolkit file that already does the job; with none, a new toolkit script may be worth proposing: use new:true, say what it does, cite the S id)', '', ...sc.scripts.map(x => `- ${x.id} \`${x.name}\` · ${x.projects} projects, ${x.sessions} sessions, ${x.runs} runs${x.wrote ? `, written ${x.wrote}×` : ''} · covers: ${x.covers || 'none'}${x.header ? ` · "${x.header}"` : ''} · e.g. ${x.ids.join(' ')}`));
  if (sc.outside.length) L.push('', '## Outside the repo (list under Outside, not as proposals)', '', ...sc.outside.map(o => `- ${o.id} ${o.key}: ${o.blocks} blocks in ${o.sessions} sessions, e.g. ${o.turnIds.join(' ')}`));
  if (sc.repeats.length) L.push('', '## Repeated instructions (check whether the repo already says it; if not, propose the rule or say it is personal)', '', ...sc.repeats.map(r => `- ${r.id} (${r.sessions} sessions): ${clip(r.phrase, 120)}`));
  if (sc.themes.length) L.push('', '## Complaints no toolkit file claims, grouped by theme (a theme in 2+ sessions is a pattern: does a file already cover it? if none does, the gap is the finding; cite the ids)', '', ...sc.themes.map(g => `- ${g.theme} (${g.meaning}): ${g.turns} turns in ${g.sessions} sessions, e.g. ${g.ids.join(' ')}`));
  if (sc.corrections.length) L.push('', '## Corrections where no toolkit file took part (a missing or too weak general rule? cite the id)', '', ...sc.corrections.map(c => `- ${c.id}: ${clip(c.text, 130)}`));
  if (sc.instructions.length) L.push('', '## Standing instructions the user gave (already in the repo? if not and it is general, propose the rule)', '', ...sc.instructions.map(c => `- ${c.id}: ${clip(c.text, 130)}`));
  if (sc.preferences.length) L.push('', '## Preferences saved this window', '', ...sc.preferences.map(p => `- ${p.id}: ${clip(p.title, 110)}`));
  L.push('', '## Then', '', `Write ${path.join(dir, 'proposals.json')}, nochange.json and summary.md (see SKILL.md), then run \`retro.js finish --out ${dir}\`.`);
  fs.writeFileSync(path.join(dir, 'retro-brief.md'), L.join('\n') + '\n');
}

function run(a) {
  if (!a.from) throw new Error('Missing --from (e.g. --from 7d or --from 2026-12-01)');
  const root = a.repo || REPO_ROOT;
  const d = collect(a);
  const turns = readAllTurns(a, d.win);
  // A mistyped --project would otherwise report a clean window.
  if (a.project && !d.cov.files && !d.cov.subagentFiles && !turns.ccFiles) throw new Error(`--project ${a.project} matched no chat file in this window`);
  const now = Date.now();
  const dir = a.out || path.join(process.cwd(), 'plans', 'reports', `retro-${new Date(now).toISOString().slice(0, 10)}`);
  fs.mkdirSync(dir, { recursive: true });
  const home = env.RETRO_HOME || os.homedir();
  const rc = react(turns, { model: a.model, cachePath: path.join(home, '.cache', 'vretro', 'classify.json') });
  const idx = buildIndex(root);
  const at = attributeAll(turns, idx);
  const cachePath = path.join(home, '.cache', 'vretro', 'classify.json');
  const cat = catalogue(root, idx);
  const lk = link(turns, cat, { model: a.model, cachePath });
  const ft = fit(turns, cat, { model: a.model, cachePath });
  const th = themes(turns, { model: a.model, cachePath });
  const hv = harvest(turns, cat, idx, { model: a.model, cachePath });
  const fp = falsePass(turns, idx, root, { model: a.model, cachePath });
  d.cov.tools['command-code'] = turns.ccFiles ? `read ${turns.ccFiles} chat files` : 'no data';
  const files = scoreFiles(turns, root);
  const prompts = [...turns.map(t => ({ id: t.id, session: t.session, text: t.prompt })),
    ...d.events.filter(e => e.kind === 'prompt' && e.tool === 'claude-history').map(e => ({ id: e.id, session: e.session, text: e.text }))];
  const histFile = path.join(dir, '..', 'retro-history.json');
  const history = loadHistory(histFile);
  const head = spawnSync('git', ['-C', root, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).stdout.trim();
  const judged = turns.filter(JUDGED).length;
  const sc = {
    window: { from: new Date(d.win.from).toISOString(), to: new Date(d.win.to).toISOString() }, repo: root, head,
    coverage: [
      `${d.cov.files} chat files (${d.cov.subagentFiles} subagent files, ${d.cov.skippedByMtime} older ones skipped), ${d.cov.badLines} unreadable lines`,
      `${turns.dupLines} lines copied from forked sessions were counted once`,
      `${turns.length} turns, ${judged} judged (the last turn of each session has no reaction yet); ${at.tied} tied to a file of the toolkit`,
      `Reactions: ${rc.rules} by rules, ${rc.cached} cached, ${rc.model} by model (${rc.modelStatus}), ${rc.unclassified} left unclassified`,
      `Tools: ${Object.entries(d.cov.tools).map(([k, v]) => `${k}: ${String(v).split(':')[0]}`).join('; ')}; memory: ${d.cov.memory}`,
      `Inference: ${cat.length} catalogue entries; ${th.stat.cached + th.stat.model} unclaimed complaints sorted into themes (${th.stat.failed} failed); ${lk.cached + lk.model} friction turns linked to files by the model (${lk.cached} cached, ${lk.failed} failed); ${ft.stat.cached + ft.stat.model} requests checked for a missed skill (${ft.stat.failed} failed)`,
      `${turns.subCalls} calls made by subagents were added to the turn that started them (cost, files read, commands)`,
      `Scripts: ${hv.stat.candidates} run in other projects often enough to judge; ${hv.scripts.length} look generic (${hv.stat.cached + hv.stat.model} judged by the model, ${hv.stat.failed} failed)`,
      `False passes: ${fp.stat.asked} turns where a check ran, Claude said it was fine and the user disagreed; ${fp.groups.reduce((n, g) => n + g.aimed, 0)} of them had a check aimed at the very problem and ${fp.groups.reduce((n, g) => n + g.turns - g.aimed, 0)} only ran checks that could not see it (${fp.stat.failed} failed)`,
      'Hook blocks inside subagents are not tied to a turn; work outside the chat tools above is invisible',
    ],
    files, missed: ft.missed, themes: th.groups, scripts: hv.scripts, falsePass: fp.groups, counts: { turns: turns.length, judged, tied: at.tied }, outside: scoreOutside(turns).map((o, i) => ({ id: `X${i + 1}`, ...o })), repeats: repeats(prompts),
    corrections: turns.filter(t => FRICTION.has(t.reaction) && !t.repo.length && t.next).slice(-12).map(t => ({ id: t.id, text: clip(t.next.text, 200) })),
    instructions: [...new Map(turns.filter(t => t.reaction === 'instruction').map(t => [clip(t.next.text, 80), { id: t.next.id, text: clip(t.next.text, 200) }])).values()].slice(-15),
    preferences: d.events.filter(e => e.kind === 'memory' && e.mkind === 'preference').slice(0, 25).map(e => ({ id: e.id, title: String(e.text).split('\n')[0] })),
  };
  sc.history = compareHistory(history, files.files, sc.window.to);
  const packets = writePackets(dir, sc, turns, root);
  const slim = turns.map(t => ({ id: t.id, session: t.session, ts: t.ts, reaction: t.reaction, tok: t.tok, repo: t.repo.map(r => r.file), inferred: t.inferred.map(i => i.file), outside: t.outside, blocks: t.blocks.length, prompt: clip(t.prompt, 160) }));
  fs.writeFileSync(path.join(dir, 'turns.json'), JSON.stringify(slim));
  fs.writeFileSync(path.join(dir, 'scorecard.json'), JSON.stringify(sc, null, 1));
  fs.writeFileSync(path.join(dir, 'retro-dossier.json'), JSON.stringify({ win: d.win, cov: d.cov, events: d.events }));
  brief(dir, sc, packets);
  if (a.history) {
    history.push({ at: new Date(now).toISOString(), to: sc.window.to, head, files: Object.fromEntries(files.files.map(f => [f.file, { judged: f.judged, bad: f.bad, blocks: f.blocks, hash: f.hash }])) });
    fs.writeFileSync(histFile, JSON.stringify(history.slice(-30)));
  }
  process.stdout.write(`OK: ${turns.length} turns (${judged} judged), ${files.suspects.length} files to review, ${sc.outside.length} outside sources, ${sc.repeats.length} repeated instructions\nNext: read ${path.join(dir, 'retro-brief.md')}\n`);
}

const EFFORT = ['small', 'medium', 'large'];
const RISK = ['low', 'medium', 'high'];

function validate(dir, sc) {
  const err = [];
  const read = (n) => { try { return JSON.parse(fs.readFileSync(path.join(dir, n), 'utf8')); } catch (e) { err.push(`${n}: ${e.message}`); return []; } };
  const proposals = read('proposals.json');
  const nochange = read('nochange.json');
  const turns = new Map(read('turns.json').map(t => [t.id, t]));
  const eventIds = new Set(read('retro-dossier.json').events?.map(e => e.id));
  const rep = new Map([...sc.repeats, ...(sc.scripts || [])].map(r => [r.id, r]));
  const root = sc.repo;
  const signals = new Set([...sc.corrections, ...sc.instructions].map(c => c.id).concat(sc.themes.flatMap(g => g.ids), (sc.falsePass || []).flatMap(g => g.ids))); // rules that apply everywhere cannot be tied to a file by a trace, so a user message that shows the gap counts
  const seen = new Set();
  const sessionsOf = (ids) => new Set(ids.flatMap(i => turns.has(i) ? [turns.get(i).session] : rep.has(i) ? Array(rep.get(i).sessions).fill(0).map((_, n) => `${i}#${n}`) : []));
  proposals.forEach((p, n) => {
    const at = `proposals[${n}] ${p.id || ''}`;
    if (!p.id || seen.has(p.id)) err.push(`${at}: missing or repeated id`);
    seen.add(p.id);
    if (typeof p.problem !== 'string' || p.problem.length < 20) err.push(`${at}: problem must say what went wrong (20+ characters)`);
    if (typeof p.after !== 'string' || !p.after) err.push(`${at}: after (the new text, or the action for an outside item) is required`);
    if (!EFFORT.includes(p.effort) || !RISK.includes(p.risk)) err.push(`${at}: effort must be one of ${EFFORT} and risk one of ${RISK}`);
    const ev = Array.isArray(p.evidence) ? p.evidence : [];
    if (!ev.length) err.push(`${at}: evidence needs at least one turn id`);
    ev.forEach(i => { if (!turns.has(i) && !rep.has(i) && !eventIds.has(i)) err.push(`${at}: evidence id ${i} does not exist in this window`); });
    if (p.pattern && sessionsOf(ev).size < 2) err.push(`${at}: marked as a pattern but the evidence comes from one session`);
    if (p.outside) { if (!p.where) err.push(`${at}: an outside item needs where`); return; }
    const filePath = String(p.file || '').split('#')[0];
    const abs = path.join(root, filePath);
    if (!p.file || !abs.startsWith(root + path.sep)) { err.push(`${at}: file must be a path inside the repo`); return; }
    if (p.new) { if (fs.existsSync(abs)) err.push(`${at}: new file already exists`); return; }
    if (!fs.existsSync(abs)) { err.push(`${at}: ${p.file} does not exist`); return; }
    if (p.before && !fs.readFileSync(abs, 'utf8').includes(p.before)) err.push(`${at}: the "before" text is not in ${p.file} as written (check it against the live file)`);
    const general = /^(claude-md\/|skills\/_vskills-shared\/)/.test(filePath);
    const sameFile = f => f?.split('#')[0] === filePath;
    const turnTied = i => turns.get(i)?.repo.some(sameFile) || turns.get(i)?.inferred.some(sameFile);
    // A repeated instruction or script backs a general rule file, the file that already does the job, or a file tied to the turns it came from.
    const repTied = r => r && (general || sameFile(r.covers) || (r.turnIds || r.ids || []).some(turnTied));
    const tied = ev.some(i => repTied(rep.get(i)) || turnTied(i) || signals.has(i));
    if (!tied) err.push(`${at}: none of the cited turns is tied to ${p.file}`);
  });
  const named = new Set([...proposals.map(p => String(p.file || '').split('#')[0]), ...nochange.map(c => String(c.artifact).split('#')[0])]);
  nochange.forEach((c, n) => {
    if (!sc.files.files.some(f => f.file.split('#')[0] === String(c.artifact).split('#')[0])) err.push(`nochange[${n}]: ${c.artifact} was not scored in this window`);
    if (typeof c.reason !== 'string' || c.reason.length < 20) err.push(`nochange[${n}]: reason must explain why the evidence does not call for a change (20+ characters)`);
  });
  sc.files.suspects.filter(s => !named.has(s.file.split('#')[0])).forEach(s => err.push(`${s.file} is a high-friction file but has neither a proposal nor a no-change reason`));
  return { err, proposals, nochange };
}

function renderProposals(proposals, L) {
  const inRepo = proposals.filter(p => !p.outside);
  const out = proposals.filter(p => p.outside);
  const row = p => [p.id, `\`${p.file || p.where}\``, cell(p.problem), cell(p.change || p.after), (p.evidence || []).join(' '), p.effort, p.risk];
  const parts = [`### ${L.proposals}`, '', table(['Id', L.file, L.problem, L.change, L.evidence, L.effort, L.risk], inRepo.map(row)), ''];
  if (out.length) parts.push(`### ${L.outside}`, '', table(['Id', L.where, L.problem, L.change, L.evidence, L.effort, L.risk], out.map(row)), '');
  for (const p of proposals) {
    parts.push(`#### ${p.id}: ${p.file || p.where}`, '', p.problem, '');
    if (p.before) parts.push(`${L.before}:`, '', '```', p.before, '```', '');
    parts.push(`${L.after}:`, '', '```', p.after, '```', '', `${L.evidence}: ${(p.evidence || []).join(', ')}`, '');
  }
  return parts.join('\n');
}

// Numbers in the summary come from the scorecard, never from memory: {{rate}} {{turns}} {{judged}} {{tied}} {{file:<path>:<field>}} {{X1:<field>}}.
function fill(text, sc) {
  const miss = [];
  const out = text.replace(/\{\{([^}]+)\}\}/g, (m, k) => {
    const [head, ...rest] = k.split(':');
    let v;
    if (head === 'rate') v = `${sc.files.base}%`;
    else if (sc.counts[head] !== undefined) v = sc.counts[head];
    else if (head === 'file') v = sc.files.files.find(f => f.file === rest.slice(0, -1).join(':'))?.[rest.at(-1)];
    else v = sc.outside.find(o => o.id === head)?.[rest[0]];
    if (v === undefined) miss.push(m);
    return String(v);
  });
  return { out, miss };
}

function finish(a) {
  const dir = a.out;
  if (!dir) throw new Error('Missing --out');
  const sc = JSON.parse(fs.readFileSync(path.join(dir, 'scorecard.json'), 'utf8'));
  const { err, proposals, nochange } = validate(dir, sc);
  if (err.length) { process.stdout.write(`FAIL: ${err.length} problems; fix the json files and run finish again\n${err.map(e => `  ${e}`).join('\n')}\n`); process.exit(1); }
  const lang = a.lang || 'en';
  const L = LABELS[lang] || LABELS.en;
  const summaryFile = path.join(dir, 'summary.md');
  const filled = fill(fs.existsSync(summaryFile) ? fs.readFileSync(summaryFile, 'utf8').trim() : '', sc);
  if (filled.miss.length) { process.stdout.write(`FAIL: summary.md uses numbers the scorecard does not have: ${filled.miss.join(' ')}\n`); process.exit(1); }
  const summary = filled.out;
  const md = [
    `# Retro ${sc.window.from.slice(0, 10)} → ${sc.window.to.slice(0, 10)}`, '', summary, '',
    renderData(sc, lang), renderProposals(proposals, L),
    ...(nochange.length ? [`### ${L.nochange}`, '', table([L.file, L.reason], nochange.map(c => [`\`${c.artifact}\``, cell(c.reason)])), ''] : []),
  ].join('\n');
  fs.writeFileSync(path.join(dir, 'retro-report.md'), md);
  process.stdout.write(`PASS: ${proposals.length} proposals checked against the live files and turns → ${path.join(dir, 'retro-report.md')}\n`);
}

if (require.main === module) {
  try {
    const a = parseArgs(process.argv);
    if (a.cmd === 'run') run(a);
    else if (a.cmd === 'finish') finish(a);
    else throw new Error('Usage: retro.js run|finish ... (see SKILL.md)');
  } catch (e) { process.stderr.write(`ERROR: ${e.message}\n`); process.exit(2); }
}
module.exports = { run, finish, validate, parseArgs };
