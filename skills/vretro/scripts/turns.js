// Splits Claude Code chat files into turns: one user prompt, everything Claude did in answer, and the prompt that followed.
// A turn is the unit retro scores, because "what the user did next" is the only signal of whether the answer worked.
'use strict';

const fs = require('fs');
const path = require('path');
const { humanText, textOf, classifyArea, BENIGN_EXIT, PROJECTS_DIR, HOME, NO_THROW, inProject } = require('./collect.js');

const REFUSED = /^(?:The user doesn't want to proceed|\[?Request interrupted)/;
const MAX_LIST = 30;
const CC_DIR = path.join(HOME, '.commandcode', 'projects');
// Command Code writes the same content blocks as Claude Code under other names; map them so one reader serves both.
const CC_TOOLS = { shell_command: 'Bash', read_file: 'Read', write_file: 'Write', edit_file: 'Edit', activate_skill: 'Skill' };
const SCRIPT_EXT = /\.(?:sh|bash|zsh|js|mjs|cjs|py|ts|rb)$/;
// A script named in a command: a path-like word ending in a script extension, taken from every Bash call, not only the first few kept for the packet.
// A quoted word may hold spaces only when it starts like a path, or a quoted command such as "bash a.sh" would be read as one file name.
const SCRIPT_IN_CMD = /(?:(["'])((?:~\/|\/|\.{1,2}\/)[^"'\n]*?\.(?:sh|bash|js|mjs|cjs|py|ts|rb))\1|(?:^|[\s;&|(="'])((?:~\/|\/|\.{1,2}\/)?[\p{L}\p{M}\p{N}_.@~/-]*[\p{L}\p{M}\p{N}_-]\.(?:sh|bash|js|mjs|cjs|py|ts|rb)))(?=[\s;&|)'"]|$)/gu;
function scriptsIn(cmd) {
  const out = new Map();
  let m;
  SCRIPT_IN_CMD.lastIndex = 0;
  while ((m = SCRIPT_IN_CMD.exec(cmd))) {
    const ref = m[2] || m[3];
    const name = path.basename(ref);
    if (/^(?:package|tsconfig|vite\.config|next\.config)/.test(name) || ref.includes('node_modules')) continue;
    if (!out.has(name)) out.set(name, ref);
  }
  return out;
}
// Command Code lines look like {type:'message', message:{role, content}}; present them as Claude Code lines.
function adapt(o) {
  if (o.type !== 'message' || !o.message) return o;
  const content = Array.isArray(o.message.content) ? o.message.content.map(b => (b.type === 'tool_use' ? { ...b, name: CC_TOOLS[b.name] || b.name, input: b.name === 'activate_skill' ? { skill: b.input?.name } : b.input } : b)) : o.message.content;
  return { type: o.message.role, uuid: o.id, timestamp: o.timestamp, message: { ...o.message, content } };
}

function newTurn(sid, idx, project, ts, prompt) {
  return {
    id: `${sid}:${idx + 1}`, session: sid, project, ts, prompt: prompt.slice(0, 600),
    skills: [], tools: {}, reads: [], cmds: [], ran: {}, wrote: [], sub: 0, blocks: [], stopBlocks: 0, interrupted: false,
    finalText: '', calls: 0, tok: 0, cacheRead: 0, next: null, _u: new Map(),
  };
}

// One tool call, from the main chat or from a subagent: counts it and notes the files, commands and scripts it touched.
function addCall(t, b, names) {
  t.calls++;
  if (names) names.set(b.id, b.name);
  t.tools[b.name] = (t.tools[b.name] || 0) + 1;
  const inp = b.input || {};
  const file = inp.file_path || inp.path;
  if (b.name === 'Skill' && inp.skill) t.skills.push(String(inp.skill));
  if (b.name === 'Read' && file && t.reads.length < MAX_LIST) t.reads.push(String(file));
  if ((b.name === 'Write' || b.name === 'Edit') && file && SCRIPT_EXT.test(file) && t.wrote.length < MAX_LIST) t.wrote.push(String(file));
  if (b.name === 'Bash' && inp.command) {
    const cmd = String(inp.command);
    if (t.cmds.length < MAX_LIST) t.cmds.push(cmd.slice(0, 200));
    for (const [name, ref] of scriptsIn(cmd)) if (!t.ran[name]) t.ran[name] = { ref, sample: cmd.slice(0, 200) };
  }
}
function finish(t) {
  for (const u of t._u.values()) {
    t.tok += (u.input_tokens || 0) + (u.output_tokens || 0) + (u.cache_creation_input_tokens || 0);
    t.cacheRead += u.cache_read_input_tokens || 0;
  }
  delete t._u;
  return t;
}

// Main-session files only: a subagent has no user prompts, so its blocks stay in the raw event list instead.
// seen: uuids of lines already read from other files. A forked or resumed session starts with a copy of its parent's lines, so a shared uuid is read once, in whichever file comes first.
function readTurns(file, project, win, seen = new Set(), stat = { dup: 0 }) {
  const sid = path.basename(file, '.jsonl').slice(0, 8);
  const done = [];
  const names = new Map();
  let t = null;
  const close = () => { if (t) done.push(finish(t)); t = null; };
  fs.readFileSync(file, 'utf8').split('\n').forEach((line, idx) => {
    if (!line) return;
    let o;
    try { o = adapt(JSON.parse(line)); } catch { return; }
    if (o.isSidechain) return;
    if (o.uuid) { if (seen.has(o.uuid)) { stat.dup++; return; } seen.add(o.uuid); }
    if (o.type === 'assistant') {
      if (!t) return;
      const m = o.message || {};
      if (m.id && m.usage) t._u.set(m.id, m.usage); // one message is logged once per content block with the same usage
      for (const b of m.content || []) {
        if (b.type === 'text' && b.text?.trim()) t.finalText = b.text.split('\n📚')[0].trim().slice(-500); // a footer opened by a book emoji is a language-learning card, not the answer
        if (b.type !== 'tool_use') continue;
        addCall(t, b, names);
      }
      return;
    }
    if (o.type === 'attachment') {
      const a = o.attachment || {};
      if (!t || a.type !== 'hook_blocking_error') return;
      const text = String(a.blockingError?.blockingError || a.blockingError || a.stderr || '').trim();
      t.blocks.push({ src: 'hook', hook: String(a.hookName || ''), text: text.slice(0, 300), area: classifyArea(text) });
      if (/^stop/i.test(String(a.hookEvent || a.hookName))) t.stopBlocks++;
      return;
    }
    if (o.type !== 'user') return;
    const content = o.message?.content;
    if (Array.isArray(content) && content.some(b => b.type === 'tool_result')) {
      if (!t) return;
      for (const b of content.filter(x => x.type === 'tool_result')) {
        const txt = textOf(b.content);
        const tool = names.get(b.tool_use_id) || '?';
        if (REFUSED.test(txt.trim())) t.interrupted = true;
        else if ((b.is_error && !BENIGN_EXIT.test(txt)) || /^(?:BLOCKED|PreToolUse|PostToolUse)/m.test(txt)) {
          t.blocks.push({ src: 'tool', tool, text: txt.slice(0, 300), area: classifyArea(txt) });
        }
      }
      return;
    }
    const raw = textOf(content);
    if (/^\[Request interrupted by user/.test(raw.trim())) { if (t) t.interrupted = true; return; }
    if (o.isMeta || o.isCompactSummary) return; // a compaction summary is written by the model, not typed by the user
    const cmd = /<command-name>\/?([^<\s]+)<\/command-name>/.exec(raw);
    const args = /<command-args>([\s\S]*?)<\/command-args>/.exec(raw);
    const text = humanText(raw);
    if (!text && !cmd) return;
    if (/^<task-notification>/.test(text)) return; // a background job reporting back is the system talking, and Claude's reply to it belongs to the turn that started the job
    close();
    const ts = o.timestamp ? Date.parse(o.timestamp) : NaN;
    if (Number.isNaN(ts) || ts < win.from || ts > win.to) return;
    t = newTurn(sid, idx, project, o.timestamp, text || (args ? args[1].trim() : '') || `/${cmd[1]}`);
    if (cmd) t.skills.push(cmd[1]);
    const typed = /^\/([a-z][\w:-]*)(?:\s|$)/.exec(text);
    if (typed) t.skills.push(typed[1]);
  });
  close();
  done.forEach((x, i) => { const n = done[i + 1]; x.next = n ? { id: n.id, text: n.prompt } : null; });
  return done;
}

// A subagent runs in its own file, so its calls belong to no prompt. Each call is added to the turn of the same session that was open at that moment,
// which gives the turn its true cost and lets reads and commands inside the subagent tie the turn to the toolkit files they touched.
function readSubagents(files, turns, win, seen, stat) {
  const bySession = new Map();
  for (const t of turns) { const k = t.fullSession || t.session; (bySession.get(k) || bySession.set(k, []).get(k)).push(t); }
  for (const list of bySession.values()) list.sort((a, b) => a.ts.localeCompare(b.ts));
  for (const f of files) {
    const usage = new Map();
    fs.readFileSync(f.fp, 'utf8').split('\n').forEach(line => {
      if (!line) return;
      let o;
      try { o = JSON.parse(line); } catch { return; }
      if (!o) return;
      if (o.uuid) { if (seen.has(o.uuid)) { stat.dup++; return; } seen.add(o.uuid); }
      const ts = Date.parse(o.timestamp);
      if (o.type !== 'assistant' || Number.isNaN(ts) || ts < win.from || ts > win.to) return;
      const owner = [...(bySession.get(f.session) || [])].reverse().find(t => Date.parse(t.ts) <= ts);
      if (!owner) return;
      const m = o.message || {};
      if (m.id && m.usage && !usage.has(m.id)) {
        usage.set(m.id, 1);
        owner.tok += (m.usage.input_tokens || 0) + (m.usage.output_tokens || 0) + (m.usage.cache_creation_input_tokens || 0);
        owner.cacheRead += m.usage.cache_read_input_tokens || 0;
      }
      for (const b of m.content || []) if (b.type === 'tool_use') { addCall(owner, b); owner.sub++; }
    });
  }
}
function readAllTurns(a, win) {
  const turns = [];
  const files = [];
  const subs = [];
  const seen = new Set();
  const stat = { dup: 0 };
  for (const dir of fs.existsSync(PROJECTS_DIR) ? fs.readdirSync(PROJECTS_DIR) : []) {
    if (!inProject(dir, a.project)) continue;
    const full = path.join(PROJECTS_DIR, dir);
    if (!fs.statSync(full, NO_THROW)?.isDirectory()) continue;
    for (const f of fs.readdirSync(full)) {
      const fp = path.join(full, f);
      const st = fs.statSync(fp, NO_THROW);
      if (f.endsWith('.jsonl') && st?.mtimeMs >= win.from) files.push({ fp, dir, size: st.size });
      else if (st?.isDirectory() && fs.existsSync(path.join(fp, 'subagents'))) {
        // Recursive like collect.js: workflow agents sit deeper.
        for (const n of fs.readdirSync(path.join(fp, 'subagents'), { recursive: true }).filter(x => x.endsWith('.jsonl') && path.basename(x) !== 'journal.jsonl')) {
          const sp = path.join(fp, 'subagents', n);
          if (fs.statSync(sp, NO_THROW)?.mtimeMs >= win.from) subs.push({ fp: sp, session: f.slice(0, 8) });
        }
      }
    }
  }
  // Command Code keeps its chats in the same block format; its checkpoint files hold file snapshots, not chat.
  let cc = 0;
  for (const dir of fs.existsSync(CC_DIR) ? fs.readdirSync(CC_DIR) : []) {
    if (!inProject(dir, a.project)) continue;
    const full = path.join(CC_DIR, dir);
    if (!fs.statSync(full, NO_THROW)?.isDirectory()) continue;
    for (const f of fs.readdirSync(full).filter(n => n.endsWith('.jsonl') && !n.endsWith('.checkpoints.jsonl'))) {
      const fp = path.join(full, f);
      const st = fs.statSync(fp, NO_THROW);
      if (st?.mtimeMs >= win.from) { files.push({ fp, dir: `cc:${dir}`, size: st.size }); cc++; }
    }
  }
  for (const f of files.sort((x, y) => y.size - x.size)) turns.push(...readTurns(f.fp, f.dir, win, seen, stat));
  readSubagents(subs, turns, win, seen, stat);
  turns.dupLines = stat.dup;
  turns.ccFiles = cc;
  turns.subCalls = turns.reduce((n, t) => n + t.sub, 0);
  return turns.sort((x, y) => x.ts.localeCompare(y.ts));
}
module.exports = { readTurns, readAllTurns, scriptsIn };
