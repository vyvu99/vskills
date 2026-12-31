// Run: node --test skills/vretro/scripts/retro.test.js
// Every test builds a fake HOME and a fake repo in a temp folder; real chats and the real repo are never touched.
'use strict';

const test = require('node:test');
const assert = require('node:assert');
const { spawnSync } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { toMs } = require('./collect.js');
const { jaccard, reactionOf } = require('./react.js');
const { humanText } = require('./collect.js');
const { repeats } = require('./score.js');
const { scriptsIn } = require('./turns.js');
const { eachLine } = require('./lines.js');

const SCRIPT = path.join(__dirname, 'retro.js');
const WIN = ['--from', '2026-12-01', '--to', '2026-12-31'];

function repoFixture() {
  const repo = fs.mkdtempSync(path.join(os.tmpdir(), 'retro-repo-'));
  const put = (rel, text) => { fs.mkdirSync(path.dirname(path.join(repo, rel)), { recursive: true }); fs.writeFileSync(path.join(repo, rel), text); };
  put('skills/vfoo/SKILL.md', '# vfoo\n\nDo the foo thing.\n');
  put('tools/foo-guard', '#!/bin/sh\necho "BLOCKED once: related things were not checked before this commit, answer the questions"\n');
  put('claude-md/CLAUDE.md', '# Rules\n\n- Be brief.\n');
  return repo;
}

const stamp = (n) => `2026-12-10T10:${String(n).padStart(2, '0')}:00.000Z`;
const user = (text, n) => JSON.stringify({ type: 'user', timestamp: stamp(n), message: { content: text } });
const use = (id, name, input, n) => JSON.stringify({ type: 'assistant', timestamp: stamp(n), message: { id: `m${id}`, usage: { input_tokens: 10, output_tokens: 5 }, content: [{ type: 'tool_use', id, name, input }, { type: 'text', text: `done ${id}` }] } });
const result = (id, content, n, isError = true) => JSON.stringify({ type: 'user', timestamp: stamp(n), message: { content: [{ type: 'tool_result', tool_use_id: id, is_error: isError, content }] } });

// Three sessions: a skill turn the user corrects, then two calm turns, so the skill's rate is above the overall rate.
function homeFixture(extra = []) {
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'retro-home-'));
  const dir = path.join(home, '.claude', 'projects', '-p');
  fs.mkdirSync(dir, { recursive: true });
  ['aaaa1111', 'bbbb2222', 'cccc3333'].forEach((sid, i) => {
    fs.writeFileSync(path.join(dir, `${sid}.jsonl`), [
      user('hãy viết phần giới thiệu cho trang chủ', 1),
      use(`s${i}`, 'Skill', { skill: 'vfoo' }, 2),
      result(`s${i}`, 'ok', 3, false),
      user('sai rồi, làm lại', 4),
      use(`b${i}`, 'Bash', { command: 'ls' }, 5),
      result(`b${i}`, 'Exit code 1\nREADME.md', 6),
      user('cảm ơn', 7),
      user('oke', 8),
    ].join('\n'));
  });
  extra.forEach(([name, lines]) => fs.writeFileSync(path.join(dir, name), lines.join('\n')));
  return { home, dir };
}

function run(home, repo, out, ...args) {
  const env = { ...process.env, RETRO_HOME: home, RETRO_MEMORY_DB: '/nonexistent' };
  return spawnSync('node', [SCRIPT, 'run', ...WIN, '--repo', repo, '--out', out, '--no-model', '--no-history', ...args], { encoding: 'utf8', env });
}
const readJson = (out, name) => JSON.parse(fs.readFileSync(path.join(out, name), 'utf8'));

test('a correction after a skill turn counts against the skill file, and a plain exit 1 is not a block', () => {
  const { home } = homeFixture();
  const repo = repoFixture();
  const out = path.join(home, 'out');
  const r = run(home, repo, out);
  assert.strictEqual(r.status, 0, r.stderr);
  const sc = readJson(out, 'scorecard.json');
  const foo = sc.files.files.find(f => f.file === 'skills/vfoo/SKILL.md');
  assert.strictEqual(foo.bad, 3);
  assert.strictEqual(foo.correction, 3);
  assert.strictEqual(sc.files.suspects[0].file, 'skills/vfoo/SKILL.md');
  assert.ok(readJson(out, 'turns.json').every(t => t.blocks === 0));
  assert.ok(fs.existsSync(path.join(out, 'packets', 'skills_vfoo_SKILL.md.md')));
});

test('a background-job notice is not a turn, and an interrupted tool call is an interrupt', () => {
  const { home } = homeFixture([['dddd4444.jsonl', [
    user('chạy bài kiểm tra giúp mình', 1),
    use('x1', 'Bash', { command: 'sleep 9' }, 2),
    result('x1', "The user doesn't want to proceed with this tool use.", 3),
    user('<task-notification> job finished </task-notification>', 4),
    user('thôi bỏ đi', 5),
  ]]]);
  const out = path.join(home, 'out');
  assert.strictEqual(run(home, repoFixture(), out).status, 0);
  const t = readJson(out, 'turns.json').filter(x => x.session === 'dddd4444');
  assert.strictEqual(t.length, 2);
  assert.strictEqual(t[0].reaction, 'interrupt');
});

test('a hook message that names a repo script is tied to it; an unknown hook is listed as outside the repo', () => {
  const { home } = homeFixture([['eeee5555.jsonl', [
    user('hãy commit giúp mình', 1),
    use('c1', 'Bash', { command: 'git commit -m x' }, 2),
    result('c1', 'PreToolUse:Bash hook error: [/home/u/.claude/scripts/foo-guard]: BLOCKED once: related things were not checked', 3),
    JSON.stringify({ type: 'attachment', timestamp: stamp(4), attachment: { type: 'hook_blocking_error', hookName: 'Stop', hookEvent: 'Stop', blockingError: { blockingError: 'an unrelated personal hook that stopped the reply for its own reasons entirely' } } }),
    user('ok', 5),
  ]]]);
  const out = path.join(home, 'out');
  assert.strictEqual(run(home, repoFixture(), out).status, 0);
  const sc = readJson(out, 'scorecard.json');
  assert.strictEqual(sc.files.files.find(f => f.file === 'tools/foo-guard').blocks, 1);
  assert.ok(sc.outside.some(o => o.key.startsWith('Stop:')));
});

test('words that appear in ordinary commands do not tie a turn to a file', () => {
  const repo = repoFixture();
  fs.writeFileSync(path.join(repo, 'install.sh'), '#!/bin/sh\n');
  fs.mkdirSync(path.join(repo, 'tools'), { recursive: true });
  fs.writeFileSync(path.join(repo, 'tools', 'config.yml'), 'a: 1\n');
  const { home } = homeFixture([['ffff6666.jsonl', [
    user('cài thư viện giúp mình', 1),
    use('i1', 'Bash', { command: 'pnpm install && cat config' }, 2),
    result('i1', 'ok', 3, false),
    user('ok', 4),
  ]]]);
  const out = path.join(home, 'out');
  assert.strictEqual(run(home, repo, out).status, 0);
  const t = readJson(out, 'turns.json').find(x => x.session === 'ffff6666');
  assert.deepStrictEqual(t.repo, []);
});

test('the same words typed in three sessions come back as a repeated instruction', () => {
  const { home } = homeFixture();
  const out = path.join(home, 'out');
  assert.strictEqual(run(home, repoFixture(), out).status, 0);
  assert.ok(readJson(out, 'scorecard.json').repeats.some(r => r.phrase.includes('hãy viết phần giới thiệu')));
});

test('a model label decides an ambiguous reply, and a rerun reads it from the cache', () => {
  const { home } = homeFixture([['gggg7777.jsonl', [
    user('đổi màu nút thành xanh', 1),
    use('g1', 'Bash', { command: 'ls' }, 2),
    result('g1', 'ok', 3, false),
    user('nhưng nút này chưa hợp lắm', 4),
    user('ok', 5),
  ]]]);
  const fake = path.join(home, 'fake-model.js');
  fs.writeFileSync(fake, "const s=require('fs').readFileSync(0,'utf8');const a=JSON.parse(s.slice(s.lastIndexOf('\\n[')));const o={};a.forEach(i=>{o[i.k]='correction'});process.stdout.write(JSON.stringify(o));");
  const env = { ...process.env, RETRO_HOME: home, RETRO_MEMORY_DB: '/nonexistent', RETRO_CLASSIFY_CMD: `node ${fake}` };
  const go = (out) => spawnSync('node', [SCRIPT, 'run', ...WIN, '--repo', repoFixture(), '--out', out, '--no-history'], { encoding: 'utf8', env });
  assert.strictEqual(go(path.join(home, 'o1')).status, 0);
  const t = readJson(path.join(home, 'o1'), 'turns.json').find(x => x.session === 'gggg7777');
  assert.strictEqual(t.reaction, 'correction');
  fs.rmSync(fake);
  assert.strictEqual(go(path.join(home, 'o2')).status, 0);
  assert.match(readJson(path.join(home, 'o2'), 'scorecard.json').coverage.join('\n'), /[1-9]\d* cached/);
});

test('window edges, unreadable lines, subagent files and broken symlinks do not break a run', () => {
  const { home, dir } = homeFixture([['hhhh8888.jsonl', ['not json', user('trước cửa sổ', 1).replace('2026-12-10', '2026-01-01')]]]);
  fs.symlinkSync('/nonexistent/target', path.join(dir, 'broken.jsonl'));
  fs.mkdirSync(path.join(dir, 'aaaa1111', 'subagents'), { recursive: true });
  fs.writeFileSync(path.join(dir, 'aaaa1111', 'subagents', 'agent-x.jsonl'), user('subagent task', 1));
  const out = path.join(home, 'out');
  const r = run(home, repoFixture(), out);
  assert.strictEqual(r.status, 0, r.stderr);
  const turns = readJson(out, 'turns.json');
  assert.ok(!turns.some(t => t.session === 'hhhh8888'));
  assert.ok(!turns.some(t => t.prompt === 'subagent task'));
});

test('toMs: a bare date is local midnight and a bare --to date includes the whole day', () => {
  const now = Date.now();
  assert.strictEqual(toMs('7d', now), now - 7 * 864e5);
  const from = toMs('2026-12-01', now);
  assert.strictEqual(new Date(from).getHours(), 0);
  const day = toMs('2026-12-01', now, 1) - from;
  assert.ok(day >= 23 * 36e5 && day <= 25 * 36e5);
});

test('jaccard: a retyped request is similar, an unrelated one is not', () => {
  assert.ok(jaccard('add a save button to the page', 'add a save button to this page') >= 0.6);
  assert.ok(jaccard('add a save button to the page', 'why is the build failing again') < 0.3);
});

test('finish rejects a made-up "before" text and a missing no-change reason, and passes once the files agree with the live repo', () => {
  const { home } = homeFixture();
  const repo = repoFixture();
  const out = path.join(home, 'out');
  assert.strictEqual(run(home, repo, out).status, 0);
  const turns = readJson(out, 'turns.json');
  const ev = turns.find(t => t.repo.includes('skills/vfoo/SKILL.md')).id;
  const finish = (...a) => spawnSync('node', [SCRIPT, 'finish', '--out', out, ...a], { encoding: 'utf8' });
  const write = (name, v) => fs.writeFileSync(path.join(out, name), JSON.stringify(v));
  const good = { id: 'P1', file: 'skills/vfoo/SKILL.md', problem: 'The skill does not say who the page is for, so the intro is rewritten.', before: 'Do the foo thing.', after: 'Do the foo thing for the visitor named in the request.', evidence: [ev], effort: 'small', risk: 'low' };
  write('proposals.json', [{ ...good, before: 'text that is not in the file' }]);
  write('nochange.json', []);
  let r = finish();
  assert.strictEqual(r.status, 1);
  assert.match(r.stdout, /"before" text is not in/);
  write('proposals.json', [{ ...good, evidence: ['zzzz9999:1'] }]);
  r = finish();
  assert.match(r.stdout, /does not exist in this window/);
  write('proposals.json', [good]);
  r = finish('--lang', 'vi');
  assert.strictEqual(r.status, 0, r.stdout);
  const md = fs.readFileSync(path.join(out, 'retro-report.md'), 'utf8');
  assert.match(md, /File gây nhiều vướng nhất/);
  assert.match(md, /P1/);
});

test('finish requires every high-friction file to have a proposal or a reason', () => {
  const { home } = homeFixture();
  const out = path.join(home, 'out');
  assert.strictEqual(run(home, repoFixture(), out).status, 0);
  fs.writeFileSync(path.join(out, 'proposals.json'), '[]');
  fs.writeFileSync(path.join(out, 'nochange.json'), '[]');
  const r = spawnSync('node', [SCRIPT, 'finish', '--out', out], { encoding: 'utf8' });
  assert.strictEqual(r.status, 1);
  assert.match(r.stdout, /skills\/vfoo\/SKILL\.md is a high-friction file/);
  fs.writeFileSync(path.join(out, 'nochange.json'), JSON.stringify([{ artifact: 'skills/vfoo/SKILL.md', reason: 'The corrections were about the page copy, not about how the skill works.' }]));
  assert.strictEqual(spawnSync('node', [SCRIPT, 'finish', '--out', out], { encoding: 'utf8' }).status, 0);
});

test('finish fills summary numbers from the scorecard and refuses a number it does not have', () => {
  const { home } = homeFixture();
  const out = path.join(home, 'out');
  assert.strictEqual(run(home, repoFixture(), out).status, 0);
  fs.writeFileSync(path.join(out, 'proposals.json'), '[]');
  fs.writeFileSync(path.join(out, 'nochange.json'), JSON.stringify([{ artifact: 'skills/vfoo/SKILL.md', reason: 'The corrections were about the page copy, not about how the skill works.' }]));
  fs.writeFileSync(path.join(out, 'summary.md'), '{{judged}} judged, rate {{rate}}, vfoo {{file:skills/vfoo/SKILL.md:bad}} corrected');
  const r = spawnSync('node', [SCRIPT, 'finish', '--out', out], { encoding: 'utf8' });
  assert.strictEqual(r.status, 0, r.stdout);
  assert.match(fs.readFileSync(path.join(out, 'retro-report.md'), 'utf8'), /\d+ judged, rate [\d.]+%, vfoo 3 corrected/);
  fs.writeFileSync(path.join(out, 'summary.md'), '{{file:skills/none/SKILL.md:bad}}');
  assert.strictEqual(spawnSync('node', [SCRIPT, 'finish', '--out', out], { encoding: 'utf8' }).status, 1);
});

test('a forked session that copies its parent lines is counted once', () => {
  const { home, dir } = homeFixture();
  const withUuid = (lines, p) => lines.map((l, i) => JSON.stringify({ ...JSON.parse(l), uuid: `${p}-${i}` }));
  const parent = withUuid([user('hãy viết phần giới thiệu cho trang chủ', 1), use('p1', 'Bash', { command: 'ls' }, 2), result('p1', 'ok', 3, false), user('cảm ơn', 4)], 'u');
  fs.writeFileSync(path.join(dir, 'pppp0001.jsonl'), parent.join('\n'));
  fs.writeFileSync(path.join(dir, 'ffff0002.jsonl'), [...parent, JSON.stringify({ ...JSON.parse(user('thêm phần liên hệ vào cuối trang', 9)), uuid: 'f-9' })].join('\n'));
  const out = path.join(home, 'out');
  assert.strictEqual(run(home, repoFixture(), out).status, 0);
  const turns = readJson(out, 'turns.json');
  assert.strictEqual(turns.filter(t => t.prompt === 'hãy viết phần giới thiệu cho trang chủ' && ['pppp0001', 'ffff0002'].includes(t.session)).length, 1);
  assert.match(readJson(out, 'scorecard.json').coverage.join('\n'), /[1-9]\d* lines copied from forked sessions/);
});

test('a correction that never names the toolkit is linked to a file by the model, apart from traced links', () => {
  const { home } = homeFixture([['iiii9999.jsonl', [
    user('viết lời giới thiệu cho trang chủ của cửa hàng nhé', 1),
    use('i1', 'Bash', { command: 'ls' }, 2),
    result('i1', 'ok', 3, false),
    user('sai rồi, phải viết ngắn hơn nữa', 4),
    user('ok', 5),
  ]]]);
  const fake = path.join(home, 'fake-infer.js');
  fs.writeFileSync(fake, [
    "const s=require('fs').readFileSync(0,'utf8');",
    "const a=JSON.parse(s.slice(s.lastIndexOf('\\n[')));const o={};",
    "const link=s.includes('Each item is a user message');const fit=s.includes('name the one skill');",
    "a.forEach(i=>{o[i.k]=link?{f:['skills/vfoo/SKILL.md','not/in/catalogue.md'],c:'high'}:fit?'vfoo':'continue'});",
    "process.stdout.write(JSON.stringify(o));",
  ].join(''));
  const out = path.join(home, 'out');
  const r = spawnSync('node', [SCRIPT, 'run', ...WIN, '--repo', repoFixture(), '--out', out, '--no-history'], { encoding: 'utf8', env: { ...process.env, RETRO_HOME: home, RETRO_MEMORY_DB: '/nonexistent', RETRO_CLASSIFY_CMD: `node ${fake}` } });
  assert.strictEqual(r.status, 0, r.stderr);
  const t = readJson(out, 'turns.json').find(x => x.session === 'iiii9999' && x.prompt.startsWith('viết'));
  assert.deepStrictEqual(t.repo, []);
  assert.deepStrictEqual(t.inferred, ['skills/vfoo/SKILL.md']);
  const sc = readJson(out, 'scorecard.json');
  assert.strictEqual(sc.files.files.find(f => f.file === 'skills/vfoo/SKILL.md').inferred, 1);
  assert.ok(sc.missed.some(m => m.skill === 'vfoo'));
  assert.match(fs.readFileSync(path.join(out, 'retro-brief.md'), 'utf8'), /inferred/);
});

test('complaints no file claims are grouped by theme, and a theme id counts as evidence', () => {
  const sess = (n, a, b) => [`th${n}.jsonl`, [user(a, 1), use(`t${n}`, 'Bash', { command: 'ls' }, 2), result(`t${n}`, 'ok', 3, false), user(b, 4), user('ok', 5)]];
  const { home } = homeFixture([sess(1, 'làm trang tìm kiếm', 'sai rồi, ô tìm kiếm để rời khó nhìn'), sess(2, 'làm trang đơn hàng', 'sai rồi, nút để rời khó nhìn quá')]);
  const fake = path.join(home, 'fake-theme.js');
  fs.writeFileSync(fake, "const s=require('fs').readFileSync(0,'utf8');const a=JSON.parse(s.slice(s.lastIndexOf('\\n[')));const o={};a.forEach(i=>{o[i.k]=s.includes('Name the main problem')?'ui-layout':'continue'});process.stdout.write(JSON.stringify(o));");
  const out = path.join(home, 'out');
  const r = spawnSync('node', [SCRIPT, 'run', ...WIN, '--repo', repoFixture(), '--out', out, '--no-history'], { encoding: 'utf8', env: { ...process.env, RETRO_HOME: home, RETRO_MEMORY_DB: '/nonexistent', RETRO_CLASSIFY_CMD: `node ${fake}` } });
  assert.strictEqual(r.status, 0, r.stderr);
  const g = readJson(out, 'scorecard.json').themes.find(x => x.theme === 'ui-layout');
  assert.strictEqual(g.sessions, 2);
  assert.match(fs.readFileSync(path.join(out, 'retro-brief.md'), 'utf8'), /Complaints no toolkit file claims/);
});

test('a Command Code chat is read like a Claude Code chat', () => {
  const { home } = homeFixture();
  const dir = path.join(home, '.commandcode', 'projects', 'proj-x');
  fs.mkdirSync(dir, { recursive: true });
  const line = (id, ts, role, content) => JSON.stringify({ type: 'message', id, timestamp: ts, message: { role, content } });
  fs.writeFileSync(path.join(dir, 'ffff6666-0000.jsonl'), [
    line('u1', stamp(1), 'user', [{ type: 'text', text: 'kiểm tra các liên kết trong tài liệu' }]),
    line('a1', stamp(2), 'assistant', [{ type: 'tool_use', id: 'c1', name: 'shell_command', input: { command: 'node check-links.js docs' } }]),
    line('r1', stamp(3), 'user', [{ type: 'tool_result', tool_use_id: 'c1', content: [{ type: 'text', text: 'ok' }] }]),
    line('u2', stamp(4), 'user', [{ type: 'text', text: 'cảm ơn' }]),
  ].join('\n'));
  fs.writeFileSync(path.join(dir, 'ffff6666-0000.checkpoints.jsonl'), line('x', stamp(1), 'user', [{ type: 'text', text: 'snapshot, not chat' }]));
  const out = path.join(home, 'out');
  const r = run(home, repoFixture(), out);
  assert.strictEqual(r.status, 0, r.stderr);
  const turns = readJson(out, 'turns.json').filter(t => t.session === 'ffff6666');
  assert.strictEqual(turns.length, 2);
  assert.strictEqual(turns[0].prompt, 'kiểm tra các liên kết trong tài liệu');
  assert.ok(readJson(out, 'scorecard.json').coverage.some(c => /command-code: read/.test(c)));
});

test('calls a subagent made are added to the turn that was open, and tie it to the files they read', () => {
  const { home, dir } = homeFixture([['dddd4444.jsonl', [user('chạy việc kiểm tra', 1), use('d1', 'Bash', { command: 'ls' }, 2), result('d1', 'ok', 3, false), user('xong', 30)]]]);
  const sub = path.join(dir, 'dddd4444-aaaa', 'subagents');
  fs.mkdirSync(sub, { recursive: true });
  fs.writeFileSync(path.join(sub, 'agent-1.jsonl'), JSON.stringify({ isSidechain: true, type: 'assistant', timestamp: stamp(10), message: { id: 'sm1', usage: { input_tokens: 700, output_tokens: 50 }, content: [{ type: 'tool_use', id: 'sr1', name: 'Read', input: { file_path: 'skills/vfoo/SKILL.md' } }] } }));
  const out = path.join(home, 'out');
  const r = run(home, repoFixture(), out);
  assert.strictEqual(r.status, 0, r.stderr);
  const t = readJson(out, 'turns.json').find(x => x.session === 'dddd4444' && x.prompt.startsWith('chạy'));
  assert.ok(t.tok >= 750);
  assert.ok(t.repo.includes('skills/vfoo/SKILL.md'));
  assert.ok(readJson(out, 'scorecard.json').coverage.some(c => /^1 calls made by subagents/.test(c)));
});

test('a generic script run in two projects is listed, and a proposal for a new toolkit script may cite it', () => {
  const { home } = homeFixture();
  ['proj-a', 'proj-b'].forEach((p, i) => {
    const d = path.join(home, '.claude', 'projects', p);
    fs.mkdirSync(d, { recursive: true });
    fs.writeFileSync(path.join(d, `ss${i}${i}${i}${i}aaaa.jsonl`), [user('kiểm tra liên kết', 1), use(`k${i}`, 'Bash', { command: 'node /work/tools/check-links.js docs' }, 2), result(`k${i}`, 'ok', 3, false), user('ok', 4)].join('\n'));
    fs.writeFileSync(path.join(d, `tt${i}${i}${i}${i}bbbb.jsonl`), [user('chạy lại', 1), use(`m${i}`, 'Bash', { command: 'node /work/tools/build-site.js' }, 2), result(`m${i}`, 'ok', 3, false), user('ok', 4)].join('\n'));
  });
  const fake = path.join(home, 'fake-harvest.js');
  fs.writeFileSync(fake, "const s=require('fs').readFileSync(0,'utf8');const a=JSON.parse(s.slice(s.lastIndexOf('\\n[')));const o={};a.forEach(i=>{o[i.k]=s.includes('Below is what a toolkit')?{kind:/check-links/.test(i.k)?'generic':'project',covers:null}:'continue'});process.stdout.write(JSON.stringify(o));");
  const out = path.join(home, 'out');
  const env = { ...process.env, RETRO_HOME: home, RETRO_MEMORY_DB: '/nonexistent', RETRO_CLASSIFY_CMD: `node ${fake}` };
  const r = spawnSync('node', [SCRIPT, 'run', ...WIN, '--repo', repoFixture(), '--out', out, '--no-history'], { encoding: 'utf8', env });
  assert.strictEqual(r.status, 0, r.stderr);
  const sc = readJson(out, 'scorecard.json');
  assert.deepStrictEqual(sc.scripts.map(s => [s.id, s.name, s.projects, s.covers]), [['S1', 'check-links.js', 2, null]]);
  assert.match(fs.readFileSync(path.join(out, 'retro-brief.md'), 'utf8'), /Scripts run in other projects/);
  fs.writeFileSync(path.join(out, 'proposals.json'), JSON.stringify([{ id: 'P1', file: 'tools/check-links.js', new: true, problem: 'A link check was run by hand in two projects with no toolkit script for it.', after: 'A script that lists broken links in a folder of docs.', effort: 'small', risk: 'low', evidence: ['S1'], pattern: true }]));
  fs.writeFileSync(path.join(out, 'nochange.json'), JSON.stringify([{ artifact: 'skills/vfoo/SKILL.md', reason: 'The corrections in this window were about the content asked for, not the skill.' }]));
  const f = spawnSync('node', [SCRIPT, 'finish', '--out', out], { encoding: 'utf8', env });
  assert.strictEqual(f.status, 0, f.stdout + f.stderr);
});

test('a bare tool name in a command ties the turn only when it is the program being run', () => {
  const repo = repoFixture();
  fs.writeFileSync(path.join(repo, 'tools', 'stepper'), '#!/bin/sh\necho step\n');
  const mk = (n, cmd) => [`st${n}${n}${n}${n}aaaa.jsonl`, [user('đổi thanh chặng', 1), use(`q${n}`, 'Bash', { command: cmd }, 2), result(`q${n}`, 'ok', 3, false), user('ok', 4)]];
  const { home } = homeFixture([mk(1, 'grep -rn stepper src/components'), mk(2, 'cd app && stepper ./steps --from 02')]);
  const out = path.join(home, 'out');
  const r = run(home, repo, out);
  assert.strictEqual(r.status, 0, r.stderr);
  const turns = readJson(out, 'turns.json');
  assert.deepStrictEqual(turns.find(t => t.session === 'st1111aa').repo, []);
  assert.deepStrictEqual(turns.find(t => t.session === 'st2222aa').repo, ['tools/stepper']);
});

test('a check that passed while the user still saw the problem is grouped by topic, with the files that already mention it', () => {
  const repo = repoFixture();
  fs.appendFileSync(path.join(repo, 'skills', 'vfoo', 'SKILL.md'), '\nAfter a popup opens, check the scroll position.\n');
  const mk = n => [`fp${n}${n}${n}${n}aaaa.jsonl`, [user('sửa lỗi cuộn trang', 1), use(`f${n}`, 'Bash', { command: 'node check-scroll.js' }, 2), result(`f${n}`, 'ok', 3, false), user('sai rồi, vẫn bị nhảy lên đầu khi cuộn', 4), user('ok', 5)]];
  const { home } = homeFixture([mk(1), mk(2)]);
  const fake = path.join(home, 'fake-fp.js');
  fs.writeFileSync(fake, "const s=require('fs').readFileSync(0,'utf8');const a=JSON.parse(s.slice(s.lastIndexOf('\\n[')));const o={};a.forEach(i=>{o[i.k]=s.includes('to check its work')?{aimed:true,topic:['scroll']}:'continue'});process.stdout.write(JSON.stringify(o));");
  const out = path.join(home, 'out');
  const r = spawnSync('node', [SCRIPT, 'run', ...WIN, '--repo', repo, '--out', out, '--no-history'], { encoding: 'utf8', env: { ...process.env, RETRO_HOME: home, RETRO_MEMORY_DB: '/nonexistent', RETRO_CLASSIFY_CMD: `node ${fake}` } });
  assert.strictEqual(r.status, 0, r.stderr);
  const g = readJson(out, 'scorecard.json').falsePass[0];
  assert.strictEqual(g.topic, 'scroll');
  assert.strictEqual(g.sessions, 2);
  assert.strictEqual(g.aimed, 2);
  assert.deepStrictEqual(g.mentioned.map(m => m.file), ['skills/vfoo/SKILL.md']);
  assert.match(fs.readFileSync(path.join(out, 'retro-brief.md'), 'utf8'), /Work declared done while the user still saw the problem/);
});

test('a compaction summary is not a user turn', () => {
  const summary = JSON.stringify({ type: 'user', timestamp: stamp(3), isCompactSummary: true, message: { content: 'This session is being continued from a previous conversation. sai rồi' } });
  const { home } = homeFixture([['eeee5555.jsonl', [user('chạy bài kiểm tra giúp mình', 1), use('z', 'Bash', { command: 'ls' }, 2), summary, user('cảm ơn', 4)]]]);
  const out = path.join(home, 'out');
  const r = run(home, repoFixture(), out);
  assert.strictEqual(r.status, 0, r.stderr);
  const mine = readJson(out, 'turns.json').filter(t => t.session.startsWith('eeee'));
  assert.strictEqual(mine.length, 2);
  assert.ok(mine.every(t => !t.prompt.startsWith('This session')));
});

test('only a reply made of agreement words approves; one that starts with them is left to the model', () => {
  const of = text => reactionOf({ prompt: 'x', next: { text } });
  for (const t of ['ok', 'Ok, làm đi!', 'theo đề xuất nhé', 'đúng rồi', 'thank you']) assert.strictEqual(of(t), 'approve', t);
  for (const t of ['ok nhưng nút lưu vẫn bị lệch', 'được không? mình thấy nó bị mất chữ', 'làm sao mà nút biến mất rồi', 'hay là bỏ cột đó đi', 'go back, the header is gone']) assert.strictEqual(of(t), 'ambiguous', t);
  assert.strictEqual(of(humanText('sai rồi'.normalize('NFD'))), 'correction');
});

test('repeated instructions stay fast when very many prompts repeat', () => {
  const prompts = [0, 1, 2].flatMap(s => Array.from({ length: 600 }, (_, i) => ({ id: `${s}:${i}`, session: `s${s}`, text: `a${i} b${i} c${i} d${i} e${i}` })));
  const start = Date.now();
  assert.strictEqual(repeats(prompts).length, 15);
  assert.ok(Date.now() - start < 3000, `${Date.now() - start}ms`);
});

test('toMs refuses a bare number and a date that does not exist', () => {
  for (const bad of ['7', '2026-13-45', '2026-02-30', '2026-12-01T99:00', 'yesterday']) assert.throws(() => toMs(bad, Date.now()), /Unrecognised time/, bad);
  assert.ok(toMs('2026-12-01T10:00:00Z', Date.now()));
});

test('a quoted or non-ASCII script name is seen, and a quoted path keeps its spaces', () => {
  assert.deepStrictEqual([...scriptsIn('bash "scripts/check-a.sh"; sh kiểm-tra.sh && node "./my dir/b.js"')].map(([, ref]) => ref), ['scripts/check-a.sh', 'kiểm-tra.sh', './my dir/b.js']);
});

test('null and undated lines are counted as unreadable, and agent ids do not collide', () => {
  const { home, dir } = homeFixture([['nnnn0000.jsonl', ['null', user('một yêu cầu', 1)]]]);
  const deep = path.join(dir, 'aaaa1111', 'subagents', 'workflows', 'w1');
  fs.mkdirSync(deep, { recursive: true });
  fs.writeFileSync(path.join(deep, 'agent-a1aaaa.jsonl'), use('d1', 'Read', { file_path: '/x/deep.md' }, 2));
  fs.writeFileSync(path.join(deep, '..', '..', 'agent-a1bbbb.jsonl'), user('subagent task', 2));
  fs.writeFileSync(path.join(deep, '..', '..', 'agent-a1cccc.jsonl'), user('other task', 2));
  fs.writeFileSync(path.join(home, '.claude', 'history.jsonl'), ['null', '{"display":"no time"}'].join('\n'));
  const out = path.join(home, 'out');
  const r = run(home, repoFixture(), out);
  assert.strictEqual(r.status, 0, r.stderr);
  assert.match(readJson(out, 'scorecard.json').coverage[0], /3 unreadable lines/);
  const ids = readJson(out, 'retro-dossier.json').events.map(e => e.id);
  assert.strictEqual(new Set(ids.filter(i => i.startsWith('sub-'))).size, 2);
  assert.match(readJson(out, 'scorecard.json').coverage.join('\n'), /1 calls made by subagents/);
});

test('--project matches the folder form of a path, and an unknown one is an error', () => {
  const { home, dir } = homeFixture();
  fs.renameSync(dir, path.join(path.dirname(dir), '-Users-me-my-app'));
  const out = path.join(home, 'out');
  const r = run(home, repoFixture(), out, '--project', 'my_app');
  assert.strictEqual(r.status, 0, r.stderr);
  assert.ok(readJson(out, 'turns.json').length > 0);
  const none = run(home, repoFixture(), out, '--project', 'nothing-like-it');
  assert.notStrictEqual(none.status, 0);
  assert.match(none.stderr + none.stdout, /matched no chat file/);
});

test('a link to a folder under tools does not end the run', () => {
  const { home } = homeFixture();
  const repo = repoFixture();
  fs.mkdirSync(path.join(repo, 'skills', 'shared'), { recursive: true });
  fs.symlinkSync(path.join(repo, 'skills', 'shared'), path.join(repo, 'tools', 'linked-dir'));
  const r = run(home, repo, path.join(home, 'out'));
  assert.strictEqual(r.status, 0, r.stderr);
});

test('a repeated instruction backs a general rule file but not an unrelated one', () => {
  const { home } = homeFixture();
  const repo = repoFixture();
  fs.writeFileSync(path.join(repo, 'skills', 'other.md'), '# other\n');
  const out = path.join(home, 'out');
  assert.strictEqual(run(home, repo, out).status, 0);
  const id = readJson(out, 'scorecard.json').repeats[0].id;
  const finish = file => {
    fs.writeFileSync(path.join(out, 'proposals.json'), JSON.stringify([{ id: 'P1', file, problem: 'the same instruction is typed again and again', after: 'a rule', change: 'add', evidence: [id], effort: 'small', risk: 'low' }]));
    fs.writeFileSync(path.join(out, 'nochange.json'), '[]');
    const r = spawnSync('node', [SCRIPT, 'finish', '--out', out], { encoding: 'utf8' });
    return r.stdout + r.stderr;
  };
  assert.match(finish('skills/other.md'), /none of the cited turns is tied to/);
  assert.doesNotMatch(finish('claude-md/CLAUDE.md'), /none of the cited turns/);
});

test('a file read in blocks gives the same lines as reading it whole', () => {
  const file = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'retro-lines-')), 'chat.jsonl');
  // longer than two blocks, with multi-byte letters across every block edge, an empty line and no last newline
  const text = `${'ế日😀'.repeat(300000)}\n\nshort\r\n${'x'.repeat(1 << 20)}\nlast`;
  fs.writeFileSync(file, text);
  const got = [];
  eachLine(file, (line, i) => { got[i] = line; });
  assert.ok(got.length === 5 && got.join('\n') === text);
});
