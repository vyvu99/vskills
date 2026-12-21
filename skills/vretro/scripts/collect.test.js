// Run: node --test skills/vretro/scripts/collect.test.js
// Uses a fake HOME with a small chat file; real data is never touched.
'use strict';

const test = require('node:test');
const assert = require('node:assert');
const { spawnSync } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const SCRIPT = path.join(__dirname, 'collect.js');
const { clusters } = require('./collect.js');

function fixture() {
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'retro-'));
  const dir = path.join(home, '.claude', 'projects', '-p');
  fs.mkdirSync(dir, { recursive: true });
  const row = (o) => JSON.stringify({ timestamp: '2026-12-10T10:00:00.000Z', ...o });
  fs.writeFileSync(path.join(dir, 'abcd1234.jsonl'), [
    row({ type: 'user', message: { content: '<command-name>/vreview</command-name>' } }),
    row({ type: 'user', message: { content: "that's wrong, redo it" } }),
    row({ type: 'user', message: { content: '/vsweep --until 06:00' } }),
    row({ type: 'assistant', message: { content: [{ type: 'tool_use', id: 't1', name: 'Bash', input: {} }] } }),
    row({ type: 'user', message: { content: [{ type: 'tool_result', tool_use_id: 't1', is_error: true, content: 'BLOCKED: node_modules' }] } }),
    'not json',
    row({ type: 'user', timestamp: '2026-01-01T00:00:00.000Z', message: { content: 'outside the window' } }),
  ].join('\n'));
  return { home, out: path.join(home, 'out') };
}

function run(home, ...args) {
  return spawnSync('node', [SCRIPT, ...args], { encoding: 'utf8', env: { ...process.env, RETRO_HOME: home, RETRO_MEMORY_DB: '/nonexistent' } });
}

test('collects every event, counts bad lines, drops those outside the window', () => {
  const { home, out } = fixture();
  const r = run(home, '--from', '2026-12-01', '--to', '2026-12-31', '--out', out);
  assert.strictEqual(r.status, 0, r.stderr);
  const d = JSON.parse(fs.readFileSync(path.join(out, 'retro-dossier.json'), 'utf8'));
  const kinds = d.events.map(e => e.kind).sort();
  assert.deepStrictEqual(kinds, ['prompt', 'prompt', 'skill', 'skill', 'tool_block']);
  assert.strictEqual(d.cov.badLines, 1);
  assert.ok(d.events.find(e => e.kind === 'prompt').correction);
});

test('--verify fails on missing ids and passes once all are covered', () => {
  const { home, out } = fixture();
  run(home, '--from', '2026-12-01', '--to', '2026-12-31', '--out', out);
  const final = path.join(out, 'final.md');
  fs.writeFileSync(final, 'nothing mentioned');
  assert.strictEqual(run(home, '--verify', final).status, 1);
  const d = JSON.parse(fs.readFileSync(path.join(out, 'retro-dossier.json'), 'utf8'));
  fs.writeFileSync(final, clusters(d.events).map(c => c.id).join('\n'));
  assert.strictEqual(run(home, '--verify', final).status, 1, 'an id alone does not count as handled');
  fs.writeFileSync(final, clusters(d.events).map(c => `| ${c.id} | No change | the user changed what they asked for here |`).join('\n'));
  assert.strictEqual(run(home, '--verify', final).status, 0);
});

test('toMs: a bare date is 00:00 local time, not UTC', () => {
  const { toMs } = require('./collect.js');
  assert.strictEqual(toMs('2026-12-01', 0), new Date(2026, 11, 1).getTime());
  assert.strictEqual(toMs('2026-12-01T10:00:00Z', 0), Date.UTC(2026, 11, 1, 10));
  assert.strictEqual(toMs('7d', 864e5 * 7), 0);
});

function collectIn(home, ...args) {
  const out = path.join(home, 'out');
  const r = run(home, ...args, '--out', out);
  assert.strictEqual(r.status, 0, r.stderr);
  return { d: JSON.parse(fs.readFileSync(path.join(out, 'retro-dossier.json'), 'utf8')), raw: fs.readFileSync(path.join(out, 'retro-raw.md'), 'utf8') };
}

test('a bare --to date includes that whole day', () => {
  const { home } = fixture();
  assert.ok(collectIn(home, '--from', '2026-12-01', '--to', '2026-12-10').d.events.length);
});

test('reads workflow subagents and skips journal.jsonl', () => {
  const { home } = fixture();
  const dir = path.join(home, '.claude', 'projects', '-p', 's1', 'subagents', 'workflows', 'w1');
  fs.mkdirSync(dir, { recursive: true });
  const row = JSON.stringify({ timestamp: '2026-12-10T10:00:00.000Z', isSidechain: true, type: 'user', message: { content: 'inside workflow' } });
  fs.writeFileSync(path.join(dir, 'agent-1.jsonl'), row);
  fs.writeFileSync(path.join(dir, 'journal.jsonl'), '{}');
  const { d } = collectIn(home, '--from', '2026-12-01', '--to', '2026-12-31');
  assert.strictEqual(d.cov.subagentFiles, 1);
  assert.ok(d.events.some(e => e.text === 'inside workflow'));
});

test('a correction in another project in history does not count against a skill', () => {
  const { home } = fixture();
  const at = (day, display, project) => JSON.stringify({ timestamp: Date.UTC(2026, 11, day), display, project });
  fs.writeFileSync(path.join(home, '.claude', 'history.jsonl'), [at(2, '/vplan', '/one'), at(3, "that's wrong", '/two')].join('\n'));
  const { raw } = collectIn(home, '--from', '2026-12-01', '--to', '2026-12-31');
  assert.match(raw, /\| vplan \| 1 \| 1 \| 0 \| - \|/);
});

test('a broken symlink does not stop the collection', () => {
  const { home } = fixture();
  for (const dir of ['.codex/sessions', '.claude/projects/-p', '.claude/projects', '.copilot/history-session-state']) {
    fs.mkdirSync(path.join(home, dir), { recursive: true });
    fs.symlinkSync('/nonexistent', path.join(home, dir, 'broken.json' + (dir.endsWith('-p') ? 'l' : '')));
  }
  collectIn(home, '--from', '2026-12-01', '--to', '2026-12-31');
});
