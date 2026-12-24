// One place that talks to the small model: batches questions, parses the JSON answer and remembers every answer by content,
// so a rerun over the same chats costs nothing and a changed repo only re-asks what changed.
'use strict';

const fs = require('fs');
const path = require('path');
const { spawnSync } = require('child_process');

const { env } = process;
const BATCH = 30;
// RETRO_CLASSIFY_CMD (a shell command that reads the prompt on stdin) replaces the default small model; tests use it.
const DEFAULT_CMD = ['claude', '-p', '--model', 'haiku', '--setting-sources', '', '--strict-mcp-config', '--tools', '', '--no-session-persistence'];

function ask(prompt) {
  const cmd = env.RETRO_CLASSIFY_CMD || DEFAULT_CMD;
  const opts = { input: prompt, encoding: 'utf8', timeout: 180000, maxBuffer: 1 << 24 };
  const r = Array.isArray(cmd) ? spawnSync(cmd[0], cmd.slice(1), opts) : spawnSync('sh', ['-c', cmd], opts);
  if (r.status !== 0) return null;
  const m = /\{[\s\S]*\}/.exec(r.stdout || '');
  try { return m ? JSON.parse(m[0]) : null; } catch { return null; }
}

const loadCache = (file) => { try { return JSON.parse(fs.readFileSync(file, 'utf8')); } catch { return {}; } };

// items: [{ k, ck, ...payload }]; k is the key the answer comes back under, ck the cache key (content only, so it survives a rerun).
// build(batch) returns the prompt; valid(answer) says whether an answer may be kept.
function classify(items, { build, valid, cachePath, on = true }) {
  const cache = cachePath ? loadCache(cachePath) : {};
  const got = new Map();
  const stat = { cached: 0, model: 0, failed: 0, status: on ? 'on' : 'off (--no-model)' };
  const pending = [];
  for (const it of items) {
    if (cache[it.ck] !== undefined) { got.set(it.k, cache[it.ck]); stat.cached++; } else pending.push(it);
  }
  for (let i = 0; on && i < pending.length; i += BATCH) {
    const batch = pending.slice(i, i + BATCH);
    const ans = ask(build(batch));
    if (!ans) { stat.failed += batch.length; stat.status = 'a model call failed; those items stay unanswered'; continue; }
    for (const it of batch) {
      if (!valid(ans[it.k])) continue;
      got.set(it.k, ans[it.k]); cache[it.ck] = ans[it.k]; stat.model++;
    }
  }
  if (cachePath && stat.model) { fs.mkdirSync(path.dirname(cachePath), { recursive: true }); fs.writeFileSync(cachePath, JSON.stringify(cache)); }
  return { got, stat };
}

module.exports = { classify };
