// Ties each turn to the files of the toolkit that took part in it, using only explicit traces: a skill that was called,
// a file that was read, a script named in a command, or a hook or tool message that names or quotes a file.
// What cannot be tied to a file stays unattributed rather than guessed.
'use strict';

const fs = require('fs');
const path = require('path');

const SKIP_DIRS = new Set(['.git', 'node_modules', 'plans', 'fixtures']); // fixtures are sample projects for evals, not toolkit files
const TEXT_LIMIT = 512 * 1024;
const REPO_PATH = /(?:skills|tools|dev|claude-md)\/[\w./@-]+/g;
const esc = s => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
// 80 characters, so a personal hook that opens like a repo hook but words the rest differently is not mistaken for it.
const fingerprint = s => s.replace(/^\[[^\]]*\]:\s*/, '').replace(/\d+/g, '').replace(/\s+/g, ' ').trim().slice(0, 80).toLowerCase();

function walk(dir, root, out) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    if (SKIP_DIRS.has(e.name)) continue;
    const full = path.join(dir, e.name);
    if (e.isDirectory()) walk(full, root, out);
    // A link to a folder or to nothing is not a file, and reading it would end the run.
    else if (e.isFile() || (e.isSymbolicLink() && fs.statSync(full, { throwIfNoEntry: false })?.isFile())) out.push(path.relative(root, full));
  }
}

function buildIndex(root) {
  const list = [];
  walk(root, root, list);
  const files = new Set(list);
  // A name only counts as a mention when it cannot be an ordinary word: it holds a hyphen or underscore, or it is a script without an extension under tools/.
  // A file with an extension is also matched by its full name (install.sh), never by the bare word.
  const count = new Map();
  const bump = (k, f) => count.set(k, (count.get(k) || []).concat(f));
  for (const f of list) {
    const full = path.basename(f);
    const b = full.replace(/\.[^.]+$/, '');
    if (/^(readme|license|skill|claude)/i.test(b)) continue;
    if (b.length >= 5 && (/[-_]/.test(b) || (b === full && f.startsWith('tools/')))) bump(b, f);
    if (full.includes('.') && full.length >= 8 && !/^(readme|license|skill|claude)/i.test(full)) bump(full, f);
  }
  const base = new Map([...count].filter(([, v]) => v.length === 1).map(([k, v]) => [k, v[0]]));
  // Hook messages are quoted from the scripts that print them, so tools/ is searchable by text.
  const toolText = list.filter(f => f.startsWith('tools/')).map(f => {
    const p = path.join(root, f);
    return fs.statSync(p).size < TEXT_LIMIT ? { f, t: fs.readFileSync(p, 'utf8').replace(/\\\(.*?\)/g, '').replace(/\d+/g, '').replace(/\s+/g, ' ').toLowerCase() } : null;
  }).filter(Boolean);
  const baseRe = base.size ? new RegExp(`(?<![\\w-])(${[...base.keys()].map(esc).join('|')})(?![\\w-])`, 'g') : null;
  return { root, files, base, toolText, baseRe };
}

// True when the word at `at` starts a command: first in the line or after ; & | ( or a backtick, past any VAR=value prefixes and a "jobq run --" wrapper.
const runs = (cmd, at) => /(?:^|[;&|(`]\s*|\$\(\s*)(?:\w+=\S+\s+)*(?:jobq\s+run\s+(?:-\S+\s+)*--\s+)?(?:sh\s+|bash\s+)?$/.test(cmd.slice(0, at));
function attributeTurn(t, idx) {
  const repo = new Map(); // file -> how it was tied
  const outside = new Set();
  const add = (f, via) => { if (f && !repo.has(f)) repo.set(f, via); };
  const byPath = (s, via) => { for (const m of s.match(REPO_PATH) || []) if (idx.files.has(m)) add(m, via); };
  const byName = (s, via) => { if (idx.baseRe) for (const m of s.matchAll(idx.baseRe)) add(idx.base.get(m[1]), via); };
  // A bare word such as "stepper" is also a UI component or a library, so in a command it counts only when it is the program being run, not an argument to grep or ls.
  const byRun = (cmd) => { if (idx.baseRe) for (const m of cmd.matchAll(idx.baseRe)) if (/[-_.]/.test(m[1]) || runs(cmd, m.index)) add(idx.base.get(m[1]), 'command'); };

  for (const s of t.skills) {
    const name = s.replace(/^\//, '');
    if (idx.files.has(`skills/${name}/SKILL.md`)) add(`skills/${name}/SKILL.md`, 'skill');
  }
  for (const r of t.reads) byPath(r, 'read');
  for (const c of t.cmds) { byPath(c, 'command'); byRun(c); }
  for (const b of t.blocks) {
    b.files = [];
    const tie = (f, via) => { if (f) { add(f, via); if (!b.files.includes(f)) b.files.push(f); } };
    const named = /\[([^\]]+)\]:/.exec(b.text);
    const hookBase = named ? path.basename(named[1]).replace(/\.[^.]+$/, '') : '';
    if (hookBase && idx.base.has(hookBase)) { tie(idx.base.get(hookBase), 'hook'); continue; }
    for (const m of b.text.match(REPO_PATH) || []) if (idx.files.has(m)) tie(m, 'block');
    if (idx.baseRe) for (const m of b.text.matchAll(idx.baseRe)) tie(idx.base.get(m[1]), 'block');
    if (b.src !== 'hook' || b.files.length) continue;
    const fp = fingerprint(b.text);
    const hit = fp.length >= 40 ? idx.toolText.find(x => x.t.includes(fp)) : null;
    if (hit) tie(hit.f, 'hook-text');
    else outside.add(`${hookBase || b.hook}: ${fingerprint(b.text).slice(0, 50)}`);
  }
  return { repo: [...repo].map(([file, via]) => ({ file, via })), outside: [...outside] };
}

function attributeAll(turns, idx) {
  let tied = 0;
  for (const t of turns) {
    const a = attributeTurn(t, idx);
    t.repo = a.repo;
    t.outside = a.outside;
    if (a.repo.length) tied++;
  }
  return { turns: turns.length, tied };
}

module.exports = { buildIndex, attributeTurn, attributeAll };
