#!/usr/bin/env node
// Reads chat sessions, prompt history and saved memory for a time window into a flat list of events with ids. Library only: retro.js is the entry point.
// Node built-ins only; memory is read with `sqlite3` when the machine has it, otherwise skipped and said so.
'use strict';

const fs = require('fs');
const os = require('os');
const path = require('path');
const { spawnSync } = require('child_process');

const { env } = process;
const { RETRO_HOME, RETRO_MEMORY_DB } = env;
const HOME = RETRO_HOME || os.homedir();
const PROJECTS_DIR = path.join(HOME, '.claude', 'projects');
const MEMORY_DB = RETRO_MEMORY_DB || path.join(HOME, '.claude-memory', 'memory.db');

// A plain non-zero exit (grep with no match, diff finding a difference) whose output holds no error word is a normal result, not a failure.
const BENIGN_EXIT = /^Exit code [12]\b(?![\s\S]*(?:error|fail|not found|denied|Traceback|BLOCKED|no such|cannot|unable|timed out|hook))/i;
const BLOCK_TEXT = /BLOCKED|hook error|PreToolUse|PostToolUse|denied|permission|not allowed/i;

// "7d", "36h" count back from now; anything else is an ISO date or time (a bare date = 00:00 local time).
// new Date("2026-12-01") is 00:00 UTC, off by the machine's time zone, so a bare date is built in local time.
// end=true (the --to bound): a bare date includes that whole day.
function die(msg) { throw new Error(msg); }

function toMs(v, now, end = 0) {
  const rel = /^(\d+)([dh])$/.exec(v || '');
  if (rel) return now - Number(rel[1]) * (rel[2] === 'd' ? 864e5 : 36e5);
  // Anything else must be ISO: Date accepts "7" as a year 2001 date and rolls 2026-13-45 over, which would scan the whole history.
  const iso = /^(\d{4})-(\d{2})-(\d{2})([T ]\d{2}:\d{2}(:\d{2}(\.\d+)?)?(Z|[+-]\d{2}:?\d{2})?)?$/.exec(v || '');
  const real = iso && new Date(Date.UTC(iso[1], iso[2] - 1, iso[3])).toISOString().startsWith(v.slice(0, 10));
  const t = !real ? NaN : iso[4] ? new Date(v).getTime() : new Date(Number(iso[1]), Number(iso[2]) - 1, Number(iso[3]) + end).getTime() - end;
  if (Number.isNaN(t)) die(`Unrecognised time: ${v} (use 7d, 36h or YYYY-MM-DD)`);
  return t;
}

// Claude Code names a chat folder after the project path with every other character turned into "-", so both sides are compared in that form.
const slug = s => s.normalize('NFC').toLowerCase().replace(/[^a-z0-9]/g, '-');
const inProject = (dir, project) => !project || slug(dir).includes(slug(project));

function textOf(content) {
  if (typeof content === 'string') return content;
  if (!Array.isArray(content)) return '';
  return content.filter(b => b && b.type === 'text').map(b => b.text).join('\n');
}

// Strips what the system injected so only what the user typed remains.
function humanText(raw) {
  return raw
    .replace(/<system-reminder>[\s\S]*?<\/system-reminder>/g, '')
    .replace(/<pasted_content[\s\S]*?<\/pasted_content[^>]*>/g, '[pasted text]')
    .replace(/<command-(?:name|message|args|contents)>[\s\S]*?<\/command-(?:name|message|args|contents)>/g, '')
    .trim()
    .normalize('NFC'); // Vietnamese typed as combining marks would otherwise match no rule
}

function classifyArea(text) {
  const hook = /([\w.-]+)\.(?:cjs|mjs|sh|js)\b/.exec(text.match(/hook[^\n]{0,120}/i)?.[0] || '');
  if (hook) return `hook:${hook[1]}`;
  // Lint and jobq tags only count when a hook or the linter itself spoke; the same words inside ordinary command output (a file listing, a diff) are not a rule firing.
  if (/hook error|lint-rules|^BLOCKED/m.test(text)) {
    const lint = /\b(ts-[a-z0-9-]+)\b/.exec(text);
    if (lint) return `lint:${lint[1]}`;
    if (/jobq/i.test(text)) return 'script:jobq';
  }
  if (/CLAUDE\.md|AGENTS\.md/.test(text)) return 'claude-md';
  return 'other';
}

// sub=true: a subagent file, where every line is a sidechain so none may be dropped; the id is prefixed to avoid clashing with the main session.
function scanFile(file, project, win, out, cov, sub = false) {
  const name = path.basename(file, '.jsonl');
  // Agent file names share their first characters ("agent-a1…"), so a cut name would give two agents the same ids.
  const sid = sub ? `sub-${name}` : name.slice(0, 8);
  const lines = fs.readFileSync(file, 'utf8').split('\n');
  const toolNames = new Map();
  let prompts = 0;
  lines.forEach((line, idx) => {
    if (!line) return;
    cov.lines++;
    let o;
    try { o = JSON.parse(line); } catch { cov.badLines++; return; }
    if (!o) { cov.badLines++; return; }
    if (o.isSidechain && !sub) { cov.sidechain++; return; }
    const ts = o.timestamp ? Date.parse(o.timestamp) : NaN;
    if (Number.isNaN(ts) || ts < win.from || ts > win.to) return;
    const id = `${sid}:${idx + 1}`;
    const push = (kind, extra) => out.push({ id, ts: o.timestamp, project, session: sid, tool: 'claude-code', kind, ...extra });

    if (o.type === 'assistant') {
      for (const b of o.message?.content || []) {
        if (b.type !== 'tool_use') continue;
        toolNames.set(b.id, b.name);
        if (b.name === 'Skill') push('skill', { skill: String(b.input?.skill || '?'), args: String(b.input?.args || '').slice(0, 200), via: 'tool' });
      }
      return;
    }
    if (o.type === 'attachment') {
      const t = o.attachment?.type || '';
      if (t === 'hook_blocking_error') {
        const hook = o.attachment.hookName || t;
        const text = String(o.attachment.blockingError?.blockingError || o.attachment.stderr || '').trim();
        push('hook_signal', { hook, type: t, text: text.slice(0, 400), area: `hook:${hook.replace(/^.*:/, '')}` });
      }
      return;
    }
    if (o.type !== 'user') return;

    const content = o.message?.content;
    if (Array.isArray(content) && content.some(b => b.type === 'tool_result')) {
      for (const b of content.filter(x => x.type === 'tool_result')) {
        const txt = textOf(b.content);
        const tool = toolNames.get(b.tool_use_id) || '?';
        if (/^(?:The user doesn't want to proceed|\[?Request interrupted)/.test(txt.trim())) push('refused', { tool, text: txt.slice(0, 300) });
        else if (b.is_error || BLOCK_TEXT.test(txt.slice(0, 300))) {
          if ((b.is_error && !BENIGN_EXIT.test(txt)) || /^(?:BLOCKED|PreToolUse|PostToolUse)/m.test(txt)) push('tool_block', { tool, area: classifyArea(txt), text: txt.slice(0, 400) });
        }
      }
      return;
    }

    const raw = textOf(content);
    const cmd = /<command-name>\/?([^<\s]+)<\/command-name>/.exec(raw);
    if (cmd) push('skill', { skill: cmd[1], args: '', via: 'slash' });
    if (/^\[Request interrupted by user/.test(raw.trim())) { push('refused', { tool: '-', text: raw.slice(0, 120) }); return; }
    const text = humanText(raw);
    if (!text || o.isMeta || o.isCompactSummary) return;
    const typed = /^\/([a-z][\w:-]*)(?:\s|$)/.exec(text); // a hand-typed /skill; the chat file has no command-name tag for it
    if (typed) push('skill', { skill: typed[1], args: text.slice(typed[0].length, typed[0].length + 200), via: 'typed' });
    prompts++;
    push('prompt', { n: prompts, text: text.slice(0, 600) });
  });
}

// Copilot CLI: one JSON file per session, with a timeline that already types its events (user, error...).
function readCopilot(win, cov) {
  const dir = path.join(HOME, '.copilot', 'history-session-state');
  if (!fs.existsSync(dir)) return { events: [], status: 'no data' };
  const events = [];
  let files = 0;
  for (const f of fs.readdirSync(dir).filter(n => n.endsWith('.json'))) {
    const fp = path.join(dir, f);
    if (!(fs.statSync(fp, NO_THROW)?.mtimeMs >= win.from)) continue;
    let j;
    try { j = JSON.parse(fs.readFileSync(fp, 'utf8')); } catch { cov.badLines++; continue; }
    if (!j) { cov.badLines++; continue; }
    files++;
    const sid = String(j.sessionId || f).slice(0, 8);
    let n = 0;
    (j.timeline || []).forEach((t, idx) => {
      const ts = Date.parse(t?.timestamp);
      if (Number.isNaN(ts) || ts < win.from || ts > win.to) return;
      const base = { id: `cop-${sid}:${idx + 1}`, ts: t.timestamp, project: 'copilot', session: `cop-${sid}`, tool: 'copilot-cli' };
      if (t.type === 'user') { n++; const text = String(t.text || '').slice(0, 600); events.push({ ...base, kind: 'prompt', n, text }); }
      else if (t.type === 'error') events.push({ ...base, kind: 'tool_block', tool_name: '-', area: classifyArea(String(t.text || '')), text: String(t.text || '').slice(0, 400) });
    });
  }
  return { events, status: `read ${files} files in the time window` };
}

// Other tools: no reader yet, but say whether they hold data so nobody assumes they were scanned.
// These are where the tools usually keep sessions; to really read one, add a reader like readCopilot.
const UNREAD_TOOLS = {
  'codex': '.codex/sessions', 'gemini-cli': '.gemini/tmp', 'opencode': '.local/share/opencode/storage',
  'kiro': '.kiro/sessions',
};

const NO_THROW = { throwIfNoEntry: false };

function hasRecentFiles(dir, from, depth = 0) {
  if (depth > 5 || !fs.existsSync(dir)) return false;
  for (const n of fs.readdirSync(dir)) {
    const p = path.join(dir, n);
    const st = fs.statSync(p, NO_THROW);
    if (!st) continue; // broken symlink
    if (st.isDirectory() ? hasRecentFiles(p, from, depth + 1) : st.mtimeMs >= from) return true;
  }
  return false;
}

function readPromptHistory(win, events, cov) {
  const file = path.join(HOME, '.claude', 'history.jsonl');
  if (!fs.existsSync(file)) return { events: [], status: 'no data' };
  const firstChat = Math.min(...events.filter(e => e.tool === 'claude-code' && e.kind === 'prompt').map(e => Date.parse(e.ts)), Infinity);
  const out = [];
  fs.readFileSync(file, 'utf8').split('\n').forEach((line, i) => {
    if (!line) return;
    let o;
    try { o = JSON.parse(line); } catch { cov.badLines++; return; }
    if (!Number.isFinite(o?.timestamp)) { cov.badLines++; return; }
    if (o.timestamp < win.from || o.timestamp > win.to || o.timestamp >= firstChat) return;
    const text = humanText(String(o.display || '')).slice(0, 600);
    if (!text) return;
    const typed = /^\/([a-z][\w:-]*)(?:\s|$)/.exec(text);
    // Each session (or project, for old lines without a sessionId) stays separate, so a correction there does not count against a skill here.
    const session = `hist:${o.sessionId || o.project || ''}`;
    if (typed) out.push({ id: `hist:${i + 1}`, ts: new Date(o.timestamp).toISOString(), project: String(o.project || ''), session, tool: 'claude-history', kind: 'skill', skill: typed[1], args: '', via: 'typed' });
    out.push({ id: `hist:${i + 1}`, ts: new Date(o.timestamp).toISOString(), project: String(o.project || ''), session, tool: 'claude-history', kind: 'prompt', n: 0, text });
  });
  return { events: out, status: `read ${out.length} prompts older than every kept chat file` };
}

function readMemory(win, projectFilter, cov) {
  if (!fs.existsSync(MEMORY_DB)) { cov.memory = 'no memory file'; return []; }
  const probe = spawnSync('sqlite3', ['-version']);
  if (probe.error || probe.status !== 0) { cov.memory = 'sqlite3 is not installed'; return []; }
  const sql = `select id,kind,project,created_at,title,substr(body,1,500) from observations where created_at>=${win.from} and created_at<=${win.to} order by created_at`;
  const r = spawnSync('sqlite3', ['-json', '-readonly', MEMORY_DB, sql], { encoding: 'utf8', maxBuffer: 1 << 28 });
  if (r.status !== 0) { cov.memory = `sqlite3 error: ${(r.stderr || '').trim().slice(0, 120)}`; return []; }
  const rows = r.stdout.trim() ? JSON.parse(r.stdout) : [];
  const f = projectFilter.toLowerCase();
  return rows
    .filter(x => !f || x.project.toLowerCase().includes(f))
    .map(x => ({ id: `mem:${x.id}`, ts: new Date(x.created_at).toISOString(), project: x.project, kind: 'memory', mkind: x.kind, text: `${x.title}\n${x['substr(body,1,500)']}` }));
}

function collect(a) {
  const now = Date.now();
  const win = { from: toMs(a.from, now), to: a.to ? toMs(a.to, now, 1) : now };
  if (!a.from) die('Missing --from (e.g. --from 7d or --from 2026-12-01)');
  if (win.from >= win.to) die('--from must be before --to');
  const cov = { files: 0, skippedByMtime: 0, lines: 0, badLines: 0, sidechain: 0, subagentFiles: 0, memory: 'ok', tools: {} };
  const events = [];
  cov.tools['claude-code'] = fs.existsSync(PROJECTS_DIR) ? 'read' : 'no data';
  for (const dir of fs.existsSync(PROJECTS_DIR) ? fs.readdirSync(PROJECTS_DIR) : []) {
    if (!inProject(dir, a.project)) continue;
    const full = path.join(PROJECTS_DIR, dir);
    if (!fs.statSync(full, NO_THROW)?.isDirectory()) continue;
    for (const f of fs.readdirSync(full).filter(n => n.endsWith('.jsonl'))) {
      const fp = path.join(full, f);
      const st = fs.statSync(fp, NO_THROW);
      if (!st) continue;
      if (st.mtimeMs < win.from) { cov.skippedByMtime++; continue; }
      cov.files++;
      scanFile(fp, dir, win, events, cov);
    }
    for (const sd of fs.readdirSync(full)) {
      const subDir = path.join(full, sd, 'subagents');
      if (!fs.existsSync(subDir)) continue;
      // Recursive because workflow agents sit deeper; journal.jsonl is the orchestration log, not a chat.
      for (const f of fs.readdirSync(subDir, { recursive: true }).filter(n => n.endsWith('.jsonl') && path.basename(n) !== 'journal.jsonl')) {
        const fp = path.join(subDir, f);
        const st = fs.statSync(fp, NO_THROW);
        if (!st) continue;
        if (st.mtimeMs < win.from) { cov.skippedByMtime++; continue; }
        cov.subagentFiles++;
        scanFile(fp, dir, win, events, cov, true);
      }
    }
  }
  if (a.project) cov.tools['copilot-cli'] = 'skipped because of --project (Copilot sessions record no project name)';
  else { const c = readCopilot(win, cov); events.push(...c.events); cov.tools['copilot-cli'] = c.status; }
  const h = readPromptHistory(win, events, cov);
  if (a.project) { cov.tools['claude-history'] = 'skipped because of --project'; }
  else { events.push(...h.events); cov.tools['claude-history'] = h.status; }
  for (const [name, rel] of Object.entries(UNREAD_TOOLS)) {
    cov.tools[name] = hasRecentFiles(path.join(HOME, rel), win.from) ? 'HAS data in the time window but NO reader yet: not reviewed' : 'no data';
  }
  events.push(...(a.memory ? readMemory(win, a.project, cov) : (cov.memory = 'off (--no-memory)', [])));
  events.sort((x, y) => x.ts.localeCompare(y.ts));
  return { win, cov, events };
}

module.exports = { collect, inProject, toMs, humanText, textOf, classifyArea, BENIGN_EXIT, PROJECTS_DIR, HOME, NO_THROW };
