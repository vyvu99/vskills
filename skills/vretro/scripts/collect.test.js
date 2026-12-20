// Run: node --test skills/vretro/scripts/collect.test.js
// Dùng HOME giả với một file chat nhỏ, không đụng dữ liệu thật.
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
    row({ type: 'user', message: { content: 'sai rồi, làm lại' } }),
    row({ type: 'user', message: { content: '/vsweep --until 06:00' } }),
    row({ type: 'assistant', message: { content: [{ type: 'tool_use', id: 't1', name: 'Bash', input: {} }] } }),
    row({ type: 'user', message: { content: [{ type: 'tool_result', tool_use_id: 't1', is_error: true, content: 'BLOCKED: node_modules' }] } }),
    'không phải json',
    row({ type: 'user', timestamp: '2026-01-01T00:00:00.000Z', message: { content: 'ngoài khoảng' } }),
  ].join('\n'));
  return { home, out: path.join(home, 'out') };
}

function run(home, ...args) {
  return spawnSync('node', [SCRIPT, ...args], { encoding: 'utf8', env: { ...process.env, RETRO_HOME: home, RETRO_MEMORY_DB: '/nonexistent' } });
}

test('gom đủ sự kiện, đếm dòng hỏng, bỏ ngoài khoảng', () => {
  const { home, out } = fixture();
  const r = run(home, '--from', '2026-12-01', '--to', '2026-12-31', '--out', out);
  assert.strictEqual(r.status, 0, r.stderr);
  const d = JSON.parse(fs.readFileSync(path.join(out, 'retro-dossier.json'), 'utf8'));
  const kinds = d.events.map(e => e.kind).sort();
  assert.deepStrictEqual(kinds, ['prompt', 'prompt', 'skill', 'skill', 'tool_block']);
  assert.strictEqual(d.cov.badLines, 1);
  assert.ok(d.events.find(e => e.kind === 'prompt').correction);
});

test('--verify báo thiếu id rồi qua khi đã nhắc đủ', () => {
  const { home, out } = fixture();
  run(home, '--from', '2026-12-01', '--to', '2026-12-31', '--out', out);
  const final = path.join(out, 'final.md');
  fs.writeFileSync(final, 'chưa nhắc gì');
  assert.strictEqual(run(home, '--verify', final).status, 1);
  const d = JSON.parse(fs.readFileSync(path.join(out, 'retro-dossier.json'), 'utf8'));
  fs.writeFileSync(final, clusters(d.events).map(c => c.id).join('\n'));
  assert.strictEqual(run(home, '--verify', final).status, 1, 'id đứng một mình chưa phải là đã xử lý');
  fs.writeFileSync(final, clusters(d.events).map(c => `| ${c.id} | Giữ nguyên | cụm này do yêu cầu của người dùng đổi |`).join('\n'));
  assert.strictEqual(run(home, '--verify', final).status, 0);
});

test('toMs: ngày trần là 00:00 giờ máy, không phải UTC', () => {
  const { toMs } = require('./collect.js');
  assert.strictEqual(toMs('2026-12-01', 0), new Date(2026, 11, 1).getTime());
  assert.strictEqual(toMs('2026-12-01T10:00:00Z', 0), Date.UTC(2026, 11, 1, 10));
  assert.strictEqual(toMs('7d', 864e5 * 7), 0);
});
