#!/usr/bin/env node
// Collects evidence from chat sessions and saved memory in a time window, without guessing or skipping:
// every event has an id, is written to dossier.json, and `--verify` checks that the final report handled them all.
// Node built-ins only; memory is read with `sqlite3` when the machine has it, otherwise skipped and said so.
'use strict';

const crypto = require('crypto');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { spawnSync } = require('child_process');

const { env } = process;
const { RETRO_HOME, RETRO_MEMORY_DB } = env;
const HOME = RETRO_HOME || os.homedir();
const PROJECTS_DIR = path.join(HOME, '.claude', 'projects');
const MEMORY_DB = RETRO_MEMORY_DB || path.join(HOME, '.claude-memory', 'memory.db');

// User corrections: only a signal for the reader to look again, not a conclusion.
const CORRECTION = /(that'?s (?:wrong|not right)|that is (?:wrong|not right)|not what i (?:asked|meant|wanted)|you (?:missed|forgot|ignored)|why did you|why again|redo (?:it|this|that)|do (?:it|this|that) again|fix (?:it|this|that) again|still (?:broken|failing|wrong|not working)|(?:not|isn't) (?:done|fixed|working|right) yet|revert)/i;
const MAX_CORRECTION_LEN = 300; // a long message is a task, not a correction
const BLOCK_TEXT = /BLOCKED|hook error|PreToolUse|PostToolUse|denied|permission|not allowed/i;

function parseArgs(argv) {
  const a = { project: '', out: path.join(process.cwd(), 'plans', 'reports'), memory: true, verify: '' };
  for (let i = 2; i < argv.length; i++) {
    const k = argv[i];
    if (k === '--from') a.from = argv[++i];
    else if (k === '--to') a.to = argv[++i];
    else if (k === '--project') a.project = argv[++i];
    else if (k === '--out') a.out = path.resolve(argv[++i]);
    else if (k === '--no-memory') a.memory = false;
    else if (k === '--verify') a.verify = argv[++i];
    else die(`Unknown argument: ${k}`);
  }
  return a;
}

function out(msg) { process.stdout.write(`${msg}\n`); }
function die(msg) { process.stderr.write(`ERROR: ${msg}\n`); process.exit(2); }

// "7d", "36h" count back from now; anything else is an ISO date or time (a bare date = 00:00 local time).
// new Date("2026-12-01") is 00:00 UTC, off by the machine's time zone, so a bare date is built in local time.
// end=true (the --to bound): a bare date includes that whole day.
function toMs(v, now, end = 0) {
  const rel = /^(\d+)([dh])$/.exec(v || '');
  if (rel) return now - Number(rel[1]) * (rel[2] === 'd' ? 864e5 : 36e5);
  const day = /^(\d{4})-(\d{2})-(\d{2})$/.exec(v || '');
  const t = day ? new Date(Number(day[1]), Number(day[2]) - 1, Number(day[3]) + end).getTime() - end : new Date(v).getTime();
  if (Number.isNaN(t)) die(`Unrecognised time: ${v}`);
  return t;
}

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
    .trim();
}

function classifyArea(text) {
  const hook = /([\w.-]+)\.(?:cjs|mjs|sh|js)\b/.exec(text.match(/hook[^\n]{0,120}/i)?.[0] || '');
  if (hook) return `hook:${hook[1]}`;
  const lint = /\b(ts-[a-z0-9-]+)\b/.exec(text);
  if (lint) return `lint:${lint[1]}`;
  if (/jobq/i.test(text)) return 'script:jobq';
  if (/CLAUDE\.md|AGENTS\.md/.test(text)) return 'claude-md';
  return 'other';
}

// sub=true: a subagent file, where every line is a sidechain so none may be dropped; the id is prefixed to avoid clashing with the main session.
function scanFile(file, project, win, out, cov, sub = false) {
  const sid = (sub ? 'sub-' : '') + path.basename(file, '.jsonl').slice(0, 8);
  const lines = fs.readFileSync(file, 'utf8').split('\n');
  const toolNames = new Map();
  let prompts = 0;
  lines.forEach((line, idx) => {
    if (!line) return;
    cov.lines++;
    let o;
    try { o = JSON.parse(line); } catch { cov.badLines++; return; }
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
          if (b.is_error || /^(?:BLOCKED|PreToolUse|PostToolUse)/m.test(txt)) push('tool_block', { tool, area: classifyArea(txt), text: txt.slice(0, 400) });
        }
      }
      return;
    }

    const raw = textOf(content);
    const cmd = /<command-name>\/?([^<\s]+)<\/command-name>/.exec(raw);
    if (cmd) push('skill', { skill: cmd[1], args: '', via: 'slash' });
    if (/^\[Request interrupted by user/.test(raw.trim())) { push('refused', { tool: '-', text: raw.slice(0, 120) }); return; }
    const text = humanText(raw);
    if (!text || o.isMeta) return;
    const typed = /^\/([a-z][\w:-]*)(?:\s|$)/.exec(text); // a hand-typed /skill; the chat file has no command-name tag for it
    if (typed) push('skill', { skill: typed[1], args: text.slice(typed[0].length, typed[0].length + 200), via: 'typed' });
    prompts++;
    push('prompt', { n: prompts, text: text.slice(0, 600), correction: text.length <= MAX_CORRECTION_LEN && CORRECTION.test(text) });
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
    files++;
    const sid = String(j.sessionId || f).slice(0, 8);
    let n = 0;
    (j.timeline || []).forEach((t, idx) => {
      const ts = Date.parse(t.timestamp);
      if (Number.isNaN(ts) || ts < win.from || ts > win.to) return;
      const base = { id: `cop-${sid}:${idx + 1}`, ts: t.timestamp, project: 'copilot', session: `cop-${sid}`, tool: 'copilot-cli' };
      if (t.type === 'user') { n++; const text = String(t.text || '').slice(0, 600); events.push({ ...base, kind: 'prompt', n, text, correction: text.length <= MAX_CORRECTION_LEN && CORRECTION.test(text) }); }
      else if (t.type === 'error') events.push({ ...base, kind: 'tool_block', tool_name: '-', area: classifyArea(String(t.text || '')), text: String(t.text || '').slice(0, 400) });
    });
  }
  return { events, status: `read ${files} files in the time window` };
}

// Other tools: no reader yet, but say whether they hold data so nobody assumes they were scanned.
// These are where the tools usually keep sessions; to really read one, add a reader like readCopilot.
const UNREAD_TOOLS = {
  'codex': '.codex/sessions', 'gemini-cli': '.gemini/tmp', 'opencode': '.local/share/opencode/storage',
  'kiro': '.kiro/sessions', 'command-code': '.commandcode/sessions',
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
    if (o.timestamp < win.from || o.timestamp > win.to || o.timestamp >= firstChat) return;
    const text = humanText(String(o.display || '')).slice(0, 600);
    if (!text) return;
    const typed = /^\/([a-z][\w:-]*)(?:\s|$)/.exec(text);
    // Each session (or project, for old lines without a sessionId) stays separate, so a correction there does not count against a skill here.
    const session = `hist:${o.sessionId || o.project || ''}`;
    if (typed) out.push({ id: `hist:${i + 1}`, ts: new Date(o.timestamp).toISOString(), project: String(o.project || ''), session, tool: 'claude-history', kind: 'skill', skill: typed[1], args: '', via: 'typed' });
    out.push({ id: `hist:${i + 1}`, ts: new Date(o.timestamp).toISOString(), project: String(o.project || ''), session, tool: 'claude-history', kind: 'prompt', n: 0, text, correction: text.length <= MAX_CORRECTION_LEN && CORRECTION.test(text) });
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

function clusterKey(e) {
  const t = String(e.text || '').replace(/\/[\w./@-]+/g, '/P').replace(/[0-9a-f]{8,}|\d+/g, 'N').replace(/\s+/g, ' ').slice(0, 70);
  return [e.kind, e.mkind || '', e.area || '', e.tool_name || '', t].join('|');
}
// Similar events (same kind, area and opening text with numbers and paths removed) share one cluster id.
function clusterId(e) {
  return 'K' + crypto.createHash('sha1').update(clusterKey(e)).digest('hex').slice(0, 6);
}
function clusters(events) {
  const m = new Map();
  for (const e of events.filter(reviewable)) {
    const id = clusterId(e);
    if (!m.has(id)) m.set(id, { id, kind: e.kind, mkind: e.mkind, area: e.area, text: e.text, events: [] });
    m.get(id).events.push(e);
  }
  return [...m.values()].sort((a, b) => b.events.length - a.events.length);
}

// Every event worth reviewing: the final report must mention each of these ids.
function reviewable(e) {
  return ['tool_block', 'hook_signal', 'refused'].includes(e.kind)
    || (e.kind === 'prompt' && e.correction)
    || (e.kind === 'memory' && ['bugfix', 'deadend', 'preference'].includes(e.mkind));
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
    if (a.project && !dir.toLowerCase().includes(a.project.toLowerCase())) continue;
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

function report(d, a) {
  const { events, cov, win } = d;
  const byKind = {};
  events.forEach(e => { byKind[e.kind] = (byKind[e.kind] || 0) + 1; });
  const sessions = new Set(events.filter(e => e.session).map(e => e.session));
  const L = [];
  L.push(`# Raw data: ${new Date(win.from).toISOString()} → ${new Date(win.to).toISOString()}`, '');
  L.push('## Coverage (read before trusting the numbers)', '');
  L.push(`- Chat files read: ${cov.files} (skipped ${cov.skippedByMtime} files older than the window), ${cov.lines} lines, ${cov.badLines} unreadable lines, ${cov.subagentFiles} subagent files`);
  L.push('- Tools:', ...Object.entries(cov.tools).map(([k, v]) => `  - ${k}: ${v}`));
  L.push(`- Sessions with activity: ${sessions.size}; memory: ${cov.memory}`);
  L.push(`- Events: ${Object.entries(byKind).map(([k, v]) => `${k}=${v}`).join(', ') || 'none'}`, '');

  // Each skill call with the next 3 user messages: this is where a skill that missed shows up.
  const skills = {};
  events.forEach((e, i) => {
    if (e.kind !== 'skill') return;
    const s = (skills[e.skill] ||= { n: 0, followUps: 0, corrections: [], sessions: new Set() });
    s.n++; s.sessions.add(e.session);
    const next = events.slice(i + 1).filter(x => x.session === e.session && x.kind === 'prompt').slice(0, 3);
    s.followUps += next.length;
    next.filter(x => x.correction).forEach(x => s.corrections.push(x.id));
  });
  L.push('## Skills used', '', '| Skill | Calls | Sessions | Corrections right after | Correction ids |', '|---|---:|---:|---:|---|');
  Object.entries(skills).sort((x, y) => y[1].n - x[1].n).forEach(([k, s]) =>
    L.push(`| ${k} | ${s.n} | ${s.sessions.size} | ${s.corrections.length} | ${s.corrections.join(' ') || '-'} |`));
  if (!Object.keys(skills).length) L.push('| (none) | | | | |');

  const areas = {};
  events.filter(e => ['tool_block', 'hook_signal'].includes(e.kind)).forEach(e => { (areas[e.area || 'other'] ||= []).push(e.id); });
  L.push('', '## Hooks, lint rules and scripts that blocked or errored', '', '| Area | Count | Ids |', '|---|---:|---|');
  Object.entries(areas).sort((x, y) => y[1].length - x[1].length).forEach(([k, ids]) => L.push(`| ${k} | ${ids.length} | ${ids.slice(0, 8).join(' ')}${ids.length > 8 ? ' …' : ''} |`));
  if (!Object.keys(areas).length) L.push('| (none) | | |');

  const todo = clusters(events);
  L.push('', `## Items to handle: ${todo.length} clusters (${todo.reduce((n, c) => n + c.events.length, 0)} events). The final report must mention every cluster id`, '');
  todo.forEach(c => {
    const tools = [...new Set(c.events.map(e => e.tool))].join(',');
    const ids = c.events.slice(0, 3).map(e => e.id).join(' ');
    L.push(`- \`${c.id}\` ×${c.events.length} [${c.kind}${c.mkind ? '/' + c.mkind : ''}${c.area ? ' ' + c.area : ''}] ${tools} ${c.events[0].ts.slice(0, 10)}→${c.events[c.events.length - 1].ts.slice(0, 10)} e.g. ${ids} | ${(c.text || '').replace(/\s+/g, ' ').slice(0, 160)}`);
  });
  return { text: L.join('\n') + '\n', todo };
}

function verify(a) {
  const dossierPath = path.join(path.dirname(path.resolve(a.verify)), 'retro-dossier.json');
  if (!fs.existsSync(dossierPath)) die(`${dossierPath} not found; run collect first and keep the final report in the same folder as the dossier`);
  const d = JSON.parse(fs.readFileSync(dossierPath, 'utf8'));
  const final = fs.readFileSync(a.verify, 'utf8');
  const all = clusters(d.events);
  // A cluster counts as handled only when a line names its id with other text (a proposal or a reason), not the id alone.
  const idRe = new RegExp(all.map(c => c.id.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).join('|'), 'g');
  const lines = final.split('\n');
  const handled = c => lines.some(l => l.includes(c.id) && l.replace(idRe, '').replace(/[\s|*#>_`,;:\-]+/g, '').length >= 12);
  const missing = all.filter(c => !handled(c));
  if (missing.length) {
    out(`FAIL: ${missing.length} clusters not handled by the report (id missing, or an id alone with no proposal or reason):`);
    missing.forEach(c => out(`  ${c.id} ×${c.events.length} [${c.kind}${c.area ? ' ' + c.area : ''}] ${(c.text || '').replace(/\s+/g, ' ').slice(0, 100)}`));
    process.exit(1);
  }
  out(`PASS: the report covers all ${all.length} clusters`);
}

function main() {
  const a = parseArgs(process.argv);
  if (a.verify) return verify(a);
  const d = collect(a);
  fs.mkdirSync(a.out, { recursive: true });
  const { text } = report(d, a);
  fs.writeFileSync(path.join(a.out, 'retro-dossier.json'), JSON.stringify(d, null, 1));
  fs.writeFileSync(path.join(a.out, 'retro-raw.md'), text);
  out(`OK: ${d.events.length} events → ${a.out}/retro-raw.md, retro-dossier.json`);
}

if (require.main === module) main();
module.exports = { collect, reviewable, toMs, clusters };
