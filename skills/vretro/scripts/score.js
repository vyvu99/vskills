// Turns attributed turns into numbers: friction per toolkit file, friction by hooks that live outside the repo,
// and instructions the user keeps repeating. Everything here is computed, so no figure in a report is typed by hand.
'use strict';

const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const { spawnSync } = require('child_process');
const { FRICTION } = require('./react.js');

const MAX_SUSPECTS = 12;
const MIN_FRICTION_TURNS = 2;
const MIN_SIDE = 5; // turns needed on each side of a file's last change before before/after is shown
const MIN_COST_TURNS = 5;
const SHINGLE = 4;
const MIN_SESSIONS = 3;
const JUDGED = t => !['end', 'unclassified'].includes(t.reaction);
const sha = s => crypto.createHash('sha1').update(s).digest('hex').slice(0, 12);

function lastChange(root, file) {
  const r = spawnSync('git', ['-C', root, 'log', '-1', '--format=%ct', '--', file], { encoding: 'utf8' });
  const n = Number((r.stdout || '').trim());
  return r.status === 0 && n ? n * 1000 : 0;
}

function ownTokens(root, file) {
  const p = path.join(root, file.split('#')[0]);
  return fs.existsSync(p) && fs.statSync(p).isFile() ? Math.round(fs.statSync(p).size / 4) : 0; // about 4 characters per token
}

function rate(bad, judged) { return judged ? bad / judged : 0; }

function scoreFiles(turns, root) {
  const by = new Map();
  const get = f => { if (!by.has(f)) by.set(f, { file: f, turns: 0, judged: 0, bad: 0, correction: 0, interrupt: 0, repeat: 0, blocks: 0, tok: 0, calls: 0, inferred: 0, sessions: new Set(), turnIds: [] }); return by.get(f); };
  for (const t of turns) {
    for (const { file } of t.repo) {
      const s = get(file);
      s.turns++; s.tok += t.tok; s.calls += t.calls; s.sessions.add(t.session); s.turnIds.push(t.id);
      if (JUDGED(t)) { s.judged++; if (FRICTION.has(t.reaction)) { s.bad++; s[t.reaction]++; } }
    }
    for (const b of t.blocks) for (const f of b.files || []) get(f).blocks++;
    // A friction turn the model tied to a file that took no visible part in it: counted apart, never as a traced turn.
    for (const { file, conf } of t.inferred || []) if (conf === 'high' && !t.repo.some(r => r.file === file)) get(file).inferred++;
  }
  const judged = turns.filter(JUDGED);
  const base = rate(judged.filter(t => FRICTION.has(t.reaction)).length, judged.length);
  const meanTok = judged.length ? judged.reduce((n, t) => n + t.tok, 0) / judged.length : 0;
  const out = [...by.values()].map(s => {
    const p = path.join(root, s.file.split('#')[0]);
    const changedAt = lastChange(root, s.file.split('#')[0]);
    const mine = turns.filter(t => t.repo.some(r => r.file === s.file) && JUDGED(t));
    const split = (arr) => ({ judged: arr.length, bad: arr.filter(t => FRICTION.has(t.reaction)).length });
    const before = split(mine.filter(t => Date.parse(t.ts) < changedAt));
    const after = split(mine.filter(t => Date.parse(t.ts) >= changedAt));
    return {
      file: s.file, turns: s.turns, judged: s.judged, bad: s.bad, correction: s.correction, interrupt: s.interrupt, repeat: s.repeat,
      blocks: s.blocks, inferred: s.inferred, sessions: s.sessions.size, tokPerTurn: s.turns ? Math.round(s.tok / s.turns) : 0, callsPerTurn: s.turns ? Math.round(s.calls / s.turns) : 0,
      ownTok: ownTokens(root, s.file),
      excess: Math.round((s.bad - s.judged * base) * 10) / 10,
      hash: fs.existsSync(p) && fs.statSync(p).isFile() ? sha(fs.readFileSync(p, 'utf8')) : '',
      changedAt: changedAt ? new Date(changedAt).toISOString().slice(0, 10) : '',
      beforeAfter: before.judged >= MIN_SIDE && after.judged >= MIN_SIDE ? { before, after } : null,
    };
  });
  const signal = s => s.excess + s.inferred * 0.5 + s.blocks * 0.2;
  const suspects = out
    .filter(s => (s.bad + s.inferred >= MIN_FRICTION_TURNS && s.excess + s.inferred * 0.5 > 0) || s.blocks >= 5)
    .sort((a, b) => signal(b) - signal(a))
    .slice(0, MAX_SUSPECTS);
  // Where the tokens go: files whose turns cost far more than the average turn. Cost is not friction, so it is its own list.
  const costly = out.filter(s => s.turns >= MIN_COST_TURNS && s.tokPerTurn > meanTok * 1.5)
    .sort((a, b) => (b.tokPerTurn - meanTok) * b.turns - (a.tokPerTurn - meanTok) * a.turns).slice(0, 8);
  const healthy = out.filter(s => s.judged >= 8 && s.bad === 0).sort((a, b) => b.judged - a.judged).slice(0, 5);
  return { base: Math.round(base * 1000) / 10, meanTok: Math.round(meanTok), files: out.sort((a, b) => b.turns - a.turns), suspects, healthy, costly };
}

function scoreOutside(turns) {
  const by = new Map();
  for (const t of turns) {
    for (const k of t.outside) {
      if (!by.has(k)) by.set(k, { key: k, turns: 0, blocks: 0, bad: 0, sessions: new Set(), turnIds: [] });
      const s = by.get(k);
      s.turns++; s.sessions.add(t.session); if (s.turnIds.length < 3) s.turnIds.push(t.id);
      s.blocks += t.blocks.filter(b => b.src === 'hook' && !b.files?.length).length;
      if (JUDGED(t) && FRICTION.has(t.reaction)) s.bad++;
    }
  }
  return [...by.values()].map(s => ({ ...s, sessions: s.sessions.size })).sort((a, b) => b.blocks - a.blocks).slice(0, 10);
}

const wordsOf = s => s.toLowerCase().replace(/[^\p{L}\p{N}\s]/gu, ' ').split(/\s+/).filter(Boolean);

// The same few words typed in three or more different sessions: an instruction the toolkit did not make stick.
function repeats(prompts) {
  const seen = new Map(); // shingle -> { sessions:Set, ids:[] }
  for (const p of prompts) {
    if (p.text.startsWith('/') || p.text.length > 400) continue;
    const w = wordsOf(p.text);
    const own = new Set();
    for (let i = 0; i + SHINGLE <= w.length; i++) {
      const sh = w.slice(i, i + SHINGLE).join(' ');
      if (own.has(sh)) continue;
      own.add(sh);
      if (!seen.has(sh)) seen.set(sh, { sessions: new Set(), ids: [] });
      const e = seen.get(sh);
      e.sessions.add(p.session);
      if (e.ids.length < 3) e.ids.push(p.id);
    }
  }
  const good = new Map([...seen].filter(([, v]) => v.sessions.size >= MIN_SESSIONS));
  // Looked up by leading words: comparing every pair takes minutes once many prompts repeat.
  const byHead = new Map();
  for (const sh of good.keys()) {
    const head = sh.split(' ').slice(0, SHINGLE - 1).join(' ');
    (byHead.get(head) || byHead.set(head, []).get(head)).push(sh);
  }
  const next = new Map();
  for (const sh of good.keys()) {
    const o = byHead.get(sh.split(' ').slice(1).join(' '))?.findLast(x => x !== sh);
    if (o) next.set(sh, o);
  }
  const followed = new Set(next.values());
  const out = [];
  for (const sh of good.keys()) {
    if (followed.has(sh)) continue;
    let phrase = sh.split(' ');
    let cur = sh;
    while (next.has(cur)) { cur = next.get(cur); phrase = phrase.concat(cur.split(' ').slice(-1)); if (phrase.length > 40) break; }
    const e = good.get(sh);
    out.push({ phrase: phrase.join(' '), sessions: e.sessions.size, turnIds: e.ids });
  }
  return out.sort((a, b) => b.sessions * b.phrase.length - a.sessions * a.phrase.length).slice(0, 15).map((r, i) => ({ id: `R${i + 1}`, ...r }));
}

function loadHistory(file) { try { return JSON.parse(fs.readFileSync(file, 'utf8')); } catch { return []; } }

function compareHistory(history, files, to) {
  const prev = [...history].reverse().find(h => h.to !== to);
  if (!prev) return null;
  const delta = {};
  for (const f of files) {
    const p = prev.files[f.file];
    if (!p) continue;
    delta[f.file] = { prevJudged: p.judged, prevBad: p.bad, prevRate: Math.round(rate(p.bad, p.judged) * 1000) / 10, fileChanged: Boolean(p.hash && f.hash && p.hash !== f.hash) };
  }
  return { prevTo: prev.to, delta };
}

module.exports = { scoreFiles, scoreOutside, repeats, loadHistory, compareHistory, rate, JUDGED };
