#!/usr/bin/env node
// Gom bằng chứng từ các phiên chat và ghi nhớ trong một khoảng thời gian, không đoán và không bỏ sót:
// mọi sự kiện đều có id, đều được ghi vào dossier.json, và `--verify` kiểm tra báo cáo cuối đã xử lý hết.
// Chỉ dùng built-in của Node; ghi nhớ đọc bằng `sqlite3` nếu máy có, không có thì bỏ qua và nói rõ.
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

// Lời sửa của người dùng: chỉ là tín hiệu để người đọc xem lại, không phải kết luận.
const CORRECTION = /\b(sai rồi|không phải|đừng|không được|sao lại|tại sao lại|lại bị|vẫn (?:bị|lỗi|sai)|chưa (?:đúng|xong|được)|làm lại|sửa lại|revert|undo|that's wrong|not what i|don't|stop|again\b)/i;
const BLOCK_TEXT = /BLOCKED|hook error|PreToolUse|PostToolUse|denied|permission|không được phép/i;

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
    else die(`Đối số lạ: ${k}`);
  }
  return a;
}

function out(msg) { process.stdout.write(`${msg}\n`); }
function die(msg) { process.stderr.write(`LỖI: ${msg}\n`); process.exit(2); }

// "7d", "36h" tính lùi từ bây giờ; còn lại là ngày hoặc giờ ISO (ngày trần = 00:00 giờ máy).
function toMs(v, now) {
  const rel = /^(\d+)([dh])$/.exec(v || '');
  if (rel) return now - Number(rel[1]) * (rel[2] === 'd' ? 864e5 : 36e5);
  const t = new Date(v).getTime();
  if (Number.isNaN(t)) die(`Không hiểu mốc thời gian: ${v}`);
  return t;
}

function textOf(content) {
  if (typeof content === 'string') return content;
  if (!Array.isArray(content)) return '';
  return content.filter(b => b && b.type === 'text').map(b => b.text).join('\n');
}

// Bỏ phần hệ thống chèn vào để chỉ còn lời người dùng gõ.
function humanText(raw) {
  return raw
    .replace(/<system-reminder>[\s\S]*?<\/system-reminder>/g, '')
    .replace(/<pasted_content[\s\S]*?<\/pasted_content[^>]*>/g, '[đoạn dán]')
    .replace(/<command-(?:name|message|args|contents)>[\s\S]*?<\/command-(?:name|message|args|contents)>/g, '')
    .trim();
}

function classifyArea(text) {
  const hook = /([\w.-]+)\.(?:cjs|mjs|sh|js)\b/.exec(text.match(/hook[^\n]{0,120}/i)?.[0] || '');
  if (hook) return `hook:${hook[1]}`;
  const lint = /\b(ts-[a-z0-9-]+)\b/.exec(text);
  if (lint) return `lint:${lint[1]}`;
  if (/jobq/i.test(text)) return 'script:jobq';
  return 'khác';
}

function scanFile(file, project, win, out, cov) {
  const sid = path.basename(file, '.jsonl').slice(0, 8);
  const lines = fs.readFileSync(file, 'utf8').split('\n');
  const toolNames = new Map();
  let prompts = 0;
  lines.forEach((line, idx) => {
    if (!line) return;
    cov.lines++;
    let o;
    try { o = JSON.parse(line); } catch { cov.badLines++; return; }
    if (o.isSidechain) { cov.sidechain++; return; }
    const ts = o.timestamp ? Date.parse(o.timestamp) : NaN;
    if (Number.isNaN(ts) || ts < win.from || ts > win.to) return;
    const id = `${sid}:${idx + 1}`;
    const push = (kind, extra) => out.push({ id, ts: o.timestamp, project, session: sid, kind, ...extra });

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
        if (/The user doesn't want to proceed|Request interrupted/.test(txt)) push('refused', { tool, text: txt.slice(0, 300) });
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
    prompts++;
    push('prompt', { n: prompts, text: text.slice(0, 600), correction: CORRECTION.test(text) });
  });
}

function readMemory(win, projectFilter, cov) {
  if (!fs.existsSync(MEMORY_DB)) { cov.memory = 'không có file ghi nhớ'; return []; }
  const probe = spawnSync('sqlite3', ['-version']);
  if (probe.error || probe.status !== 0) { cov.memory = 'máy không có sqlite3'; return []; }
  const sql = `select id,kind,project,created_at,title,substr(body,1,500) from observations where created_at>=${win.from} and created_at<=${win.to} order by created_at`;
  const r = spawnSync('sqlite3', ['-json', '-readonly', MEMORY_DB, sql], { encoding: 'utf8', maxBuffer: 1 << 28 });
  if (r.status !== 0) { cov.memory = `sqlite3 lỗi: ${(r.stderr || '').trim().slice(0, 120)}`; return []; }
  const rows = r.stdout.trim() ? JSON.parse(r.stdout) : [];
  const f = projectFilter.toLowerCase();
  return rows
    .filter(x => !f || x.project.toLowerCase().includes(f))
    .map(x => ({ id: `mem:${x.id}`, ts: new Date(x.created_at).toISOString(), project: x.project, kind: 'memory', mkind: x.kind, text: `${x.title}\n${x['substr(body,1,500)']}` }));
}

// Mọi sự kiện đáng xem lại: bản báo cáo cuối phải nhắc đến từng id này.
function reviewable(e) {
  return ['tool_block', 'hook_signal', 'refused'].includes(e.kind)
    || (e.kind === 'prompt' && e.correction)
    || (e.kind === 'memory' && ['bugfix', 'deadend', 'preference'].includes(e.mkind));
}

function collect(a) {
  const now = Date.now();
  const win = { from: toMs(a.from, now), to: a.to ? toMs(a.to, now) : now };
  if (!a.from) die('Thiếu --from (vd. --from 7d hoặc --from 2026-12-01)');
  if (win.from >= win.to) die('--from phải trước --to');
  if (!fs.existsSync(PROJECTS_DIR)) die(`Không thấy ${PROJECTS_DIR}`);
  const cov = { files: 0, skippedByMtime: 0, lines: 0, badLines: 0, sidechain: 0, memory: 'ok' };
  const events = [];
  for (const dir of fs.readdirSync(PROJECTS_DIR)) {
    if (a.project && !dir.toLowerCase().includes(a.project.toLowerCase())) continue;
    const full = path.join(PROJECTS_DIR, dir);
    if (!fs.statSync(full).isDirectory()) continue;
    for (const f of fs.readdirSync(full).filter(n => n.endsWith('.jsonl'))) {
      const fp = path.join(full, f);
      if (fs.statSync(fp).mtimeMs < win.from) { cov.skippedByMtime++; continue; }
      cov.files++;
      scanFile(fp, dir, win, events, cov);
    }
  }
  events.push(...(a.memory ? readMemory(win, a.project, cov) : (cov.memory = 'tắt bằng --no-memory', [])));
  events.sort((x, y) => x.ts.localeCompare(y.ts));
  return { win, cov, events };
}

function report(d, a) {
  const { events, cov, win } = d;
  const byKind = {};
  events.forEach(e => { byKind[e.kind] = (byKind[e.kind] || 0) + 1; });
  const sessions = new Set(events.filter(e => e.session).map(e => e.session));
  const L = [];
  L.push(`# Dữ liệu thô: ${new Date(win.from).toISOString()} → ${new Date(win.to).toISOString()}`, '');
  L.push('## Độ phủ (đọc trước khi tin các con số)', '');
  L.push(`- File chat đã đọc: ${cov.files} (bỏ qua ${cov.skippedByMtime} file cũ hơn khoảng thời gian), ${cov.lines} dòng, ${cov.badLines} dòng không đọc được, ${cov.sidechain} dòng của subagent bị bỏ`);
  L.push(`- Phiên có hoạt động: ${sessions.size}; ghi nhớ: ${cov.memory}`);
  L.push(`- Sự kiện: ${Object.entries(byKind).map(([k, v]) => `${k}=${v}`).join(', ') || 'không có'}`, '');

  // Mỗi lần gọi skill kèm 3 lời nhắn kế tiếp của người dùng: đây là chỗ thấy skill chạy trượt.
  const skills = {};
  events.forEach((e, i) => {
    if (e.kind !== 'skill') return;
    const s = (skills[e.skill] ||= { n: 0, followUps: 0, corrections: [], sessions: new Set() });
    s.n++; s.sessions.add(e.session);
    const next = events.slice(i + 1).filter(x => x.session === e.session && x.kind === 'prompt').slice(0, 3);
    s.followUps += next.length;
    next.filter(x => x.correction).forEach(x => s.corrections.push(x.id));
  });
  L.push('## Skill đã dùng', '', '| Skill | Lần gọi | Phiên | Lời sửa ngay sau đó | Id lời sửa |', '|---|---:|---:|---:|---|');
  Object.entries(skills).sort((x, y) => y[1].n - x[1].n).forEach(([k, s]) =>
    L.push(`| ${k} | ${s.n} | ${s.sessions.size} | ${s.corrections.length} | ${s.corrections.join(' ') || '-'} |`));
  if (!Object.keys(skills).length) L.push('| (không có) | | | | |');

  const areas = {};
  events.filter(e => ['tool_block', 'hook_signal'].includes(e.kind)).forEach(e => { (areas[e.area || 'khác'] ||= []).push(e.id); });
  L.push('', '## Hook, lint và script đã chặn hoặc báo lỗi', '', '| Khu vực | Số lần | Id |', '|---|---:|---|');
  Object.entries(areas).sort((x, y) => y[1].length - x[1].length).forEach(([k, ids]) => L.push(`| ${k} | ${ids.length} | ${ids.slice(0, 8).join(' ')}${ids.length > 8 ? ' …' : ''} |`));
  if (!Object.keys(areas).length) L.push('| (không có) | | |');

  const todo = events.filter(reviewable);
  L.push('', `## Mục phải xử lý (${todo.length}): báo cáo cuối phải nhắc từng id`, '');
  todo.forEach(e => L.push(`- \`${e.id}\` ${e.ts.slice(0, 16)} [${e.kind}${e.mkind ? '/' + e.mkind : ''}${e.area ? ' ' + e.area : ''}] ${(e.text || '').replace(/\s+/g, ' ').slice(0, 220)}`));
  return { text: L.join('\n') + '\n', todo };
}

function verify(a) {
  const dossierPath = path.join(path.dirname(path.resolve(a.verify)), 'retro-dossier.json');
  if (!fs.existsSync(dossierPath)) die(`Không thấy ${dossierPath}; chạy collect trước, để báo cáo cuối cùng thư mục với dossier`);
  const d = JSON.parse(fs.readFileSync(dossierPath, 'utf8'));
  const final = fs.readFileSync(a.verify, 'utf8');
  const missing = d.events.filter(reviewable).filter(e => !final.includes(e.id));
  if (missing.length) {
    out(`FAIL: ${missing.length} mục chưa được báo cáo nhắc tới:`);
    missing.forEach(e => out(`  ${e.id} [${e.kind}] ${(e.text || '').replace(/\s+/g, ' ').slice(0, 100)}`));
    process.exit(1);
  }
  out(`PASS: báo cáo nhắc đủ ${d.events.filter(reviewable).length} mục`);
}

function main() {
  const a = parseArgs(process.argv);
  if (a.verify) return verify(a);
  const d = collect(a);
  fs.mkdirSync(a.out, { recursive: true });
  const { text } = report(d, a);
  fs.writeFileSync(path.join(a.out, 'retro-dossier.json'), JSON.stringify(d, null, 1));
  fs.writeFileSync(path.join(a.out, 'retro-raw.md'), text);
  out(`OK: ${d.events.length} sự kiện → ${a.out}/retro-raw.md, retro-dossier.json`);
}

if (require.main === module) main();
module.exports = { collect, reviewable, toMs };
