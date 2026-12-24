// Collects the scripts the user's sessions ran or wrote in other projects, then asks the small model which of them do a job any project has
// and whether the toolkit already has a script for that job. A generic script with no toolkit counterpart is a candidate for the toolkit.
// The model sees a script's name, one command that ran it and the first comment line of the file; it never sees chat text.
'use strict';

const crypto = require('crypto');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { classify } = require('./model.js');

const MIN_SESSIONS = 3; // a script run in 3+ sessions of one project, or in 2+ projects, is a habit rather than a one-off
const MAX_CANDIDATES = 40;
const MAX_REPORTED = 12;
const HEADER_LIMIT = 200 * 1024;
const clip = (s, n) => String(s || '').replace(/\s+/g, ' ').trim().slice(0, n);
const sha = s => crypto.createHash('sha1').update(s).digest('hex').slice(0, 16);

// The first comment line of a script that can be found on disk; relative references cannot be resolved, so they give none.
function headerOf(ref) {
  const abs = ref.startsWith('~/') ? path.join(os.homedir(), ref.slice(2)) : ref;
  if (!path.isAbsolute(abs) || /(^|\/)\.env/.test(abs)) return '';
  try {
    if (fs.statSync(abs).size > HEADER_LIMIT) return '';
    const line = fs.readFileSync(abs, 'utf8').split('\n').slice(0, 8).find(l => /^\s*(#|\/\/|\/\*+|""")\s*\S/.test(l) && !l.startsWith('#!'));
    return line ? clip(line.replace(/^\s*(#|\/\/|\/\*+|""")\s*/, ''), 140) : '';
  } catch { return ''; }
}

function gather(turns, idx) {
  const inRepo = new Set([...idx.files].map(f => path.basename(f)));
  const by = new Map();
  const note = (name, t, kind, ref, sample) => {
    if (inRepo.has(name)) return; // a toolkit script is scored with its own turns
    if (!/[-_]/.test(name) || /\.(test|spec)\./.test(name)) return; // app.ts, build.sh, page.ts are one product's own entry points; a test file belongs to the code it tests
    const e = by.get(name) || { name, sessions: new Set(), projects: new Set(), runs: 0, wrote: 0, ids: [], ref, sample };
    e.sessions.add(t.session); e.projects.add(t.project);
    if (kind === 'ran') e.runs++; else e.wrote++;
    if (e.ids.length < 3 && !e.ids.includes(t.id)) e.ids.push(t.id);
    if (!e.header && ref) e.header = headerOf(ref);
    by.set(name, e);
  };
  for (const t of turns) {
    for (const [name, v] of Object.entries(t.ran || {})) note(name, t, 'ran', v.ref, v.sample);
    for (const f of t.wrote || []) note(path.basename(f), t, 'wrote', f, '');
  }
  return [...by.values()]
    .filter(e => e.projects.size >= 2 || e.sessions.size >= MIN_SESSIONS)
    .sort((a, b) => b.projects.size - a.projects.size || b.sessions.size - a.sessions.size || b.runs - a.runs)
    .slice(0, MAX_CANDIDATES);
}

function harvest(turns, cat, idx, { model, cachePath }) {
  const cands = gather(turns, idx);
  const known = new Set(cat.map(c => c.id));
  const hash = sha(cat.map(c => c.line).join('\n'));
  const items = cands.map(e => ({ e, k: e.name, ck: `h|${hash}|${sha(e.name + e.sample + e.header)}`, sample: clip(e.sample, 140), header: e.header || '' }));
  const build = batch => [
    'Below is what a toolkit for AI coding assistants already offers (id — what it is for), then scripts that a user ran in their own projects.',
    'For each script (name, one command that ran it, first comment line of the file when known) answer with kind: "generic" when the job could be useful in any software project (checking, measuring, installing, linting, reporting, cleaning up, running things safely), "project" when it builds, loads or serves one product\'s own content or data, or "temp" when it looks like a one-off experiment or scratch file. Controlling a device, the app code of a product, tests or build steps are "project", even when the file name sounds general.',
    'For a generic script also give covers: the toolkit id that already does the same job, or null.',
    'Answer with one JSON object: name -> {"kind": ..., "covers": id or null} and nothing else.',
    [...cat.filter(c => !/^claude-md|^skills\/_vskills-shared/.test(c.id)).map(c => `${c.id} — ${c.line}`)].join('\n'),
    JSON.stringify(batch.map(i => ({ k: i.k, cmd: i.sample, header: i.header }))),
  ].join('\n\n');
  const { got, stat } = classify(items, { build, valid: v => v && ['generic', 'project', 'temp'].includes(v.kind), cachePath, on: model });
  const out = [];
  for (const it of items) {
    const v = got.get(it.k);
    if (!v || v.kind !== 'generic') continue;
    const covers = known.has(v.covers) ? v.covers : null;
    out.push({ name: it.e.name, sessions: it.e.sessions.size, projects: it.e.projects.size, runs: it.e.runs, wrote: it.e.wrote, covers, sample: it.sample, header: it.header, ids: it.e.ids });
  }
  out.sort((a, b) => Number(!!a.covers) - Number(!!b.covers) || b.projects - a.projects || b.sessions - a.sessions);
  return { stat: { ...stat, candidates: cands.length }, scripts: out.slice(0, MAX_REPORTED).map((s, i) => ({ id: `S${i + 1}`, ...s })) };
}

module.exports = { harvest, gather };
