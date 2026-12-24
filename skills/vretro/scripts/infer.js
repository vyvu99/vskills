// Links turns to the toolkit when the user never named it. Two questions go to the small model, each answered only from a short catalogue of what every file says it is for:
// 1. a message that corrected, repeated or set a rule: which file's rule was it about, or should have prevented it?
// 2. a request that used no skill: did it clearly fit one?
// Answers are cached, checked against the catalogue, and kept apart from the traced links so a report always says which is which.
'use strict';

const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const { classify } = require('./model.js');
const { FRICTION } = require('./react.js');

const MAX_ENTRIES = 80;
const MIN_FIT_LEN = 25;
const clip = (s, n) => String(s || '').replace(/\s+/g, ' ').trim().slice(0, n);
const sha = s => crypto.createHash('sha1').update(s).digest('hex').slice(0, 16);

const front = (text, key) => {
  const m = new RegExp(`^${key}:\\s*"?(.*?)"?\\s*$`, 'm').exec(text.split('---')[1] || '');
  return m ? m[1] : '';
};
const headerLine = (text) => (text.split('\n').slice(0, 6).find(l => /^(#|\/\/)\s*\S/.test(l) && !l.startsWith('#!')) || '').replace(/^(#|\/\/)\s*/, '');
const read = (root, f) => fs.readFileSync(path.join(root, f), 'utf8');

function catalogue(root, idx) {
  const out = [];
  const files = [...idx.files].sort();
  for (const f of files) {
    if (out.length >= MAX_ENTRIES) break;
    if (/^skills\/[^/]+\/SKILL\.md$/.test(f)) {
      const t = read(root, f);
      out.push({ id: f, skill: f.split('/')[1], line: `skill ${f.split('/')[1]}: ${clip(front(t, 'description'), 170)} | use when: ${clip(front(t, 'when_to_use'), 120)}` });
    } else if (/^skills\/_vskills-shared\/[^/]+\.md$/.test(f)) {
      out.push({ id: f, line: `shared doc: ${clip(read(root, f).split('\n').find(l => l.trim()), 110)}` });
    } else if (f === 'claude-md/CLAUDE.md') {
      for (const sec of read(root, f).split(/^## /m).slice(1)) {
        const [title, ...rest] = sec.split('\n');
        out.push({ id: `${f}#${title.trim()}`, line: `starter rules, section "${title.trim()}": ${clip(rest.find(l => l.startsWith('- ')), 110)}` });
      }
    } else if (/^(tools\/[^/]+\/[^/]+|skills\/[^/]+\/scripts\/[^/]+|dev\/[^/]+|install\.sh)$/.test(f) && !/(README|\.test\.|\.json$|\.md$)/.test(f)) {
      const h = headerLine(read(root, f));
      if (h) out.push({ id: f, line: `${path.basename(f)}: ${clip(h, 130)}` });
    }
  }
  return out;
}

function link(turns, cat, { model, cachePath }) {
  const ids = new Set(cat.map(c => c.id));
  const catHash = sha(cat.map(c => c.line).join('\n'));
  const items = turns.filter(t => (FRICTION.has(t.reaction) || t.reaction === 'instruction') && (t.next || t.interrupted)).map(t => {
    const u = clip(t.reaction === 'interrupt' ? t.prompt : t.next.text, 240);
    const a = clip(t.finalText.slice(-160), 160);
    return { t, k: t.id, ck: `i|${catHash}|${sha(u + a)}`, u, a };
  });
  const build = batch => [
    'Below is a catalogue of the files of a toolkit that guides an AI coding assistant (id — what it is for), then items.',
    'Each item is a user message ("u") that corrected the assistant, repeated a request, interrupted it or set a working rule, and the end of the assistant reply it followed ("a").',
    'For each item give up to 2 catalogue ids whose rules or behavior the message is about, or that should have prevented the problem. Use [] when the message is only about the project the user is working on, their own setup, or taste in content.',
    'Answer with one JSON object: key -> {"f": [ids], "c": "high" or "low"} and nothing else. Use ids exactly as written.',
    cat.map(c => `${c.id} — ${c.line}`).join('\n'),
    JSON.stringify(batch.map(i => ({ k: i.k, u: i.u, a: i.a }))),
  ].join('\n\n');
  const { got, stat } = classify(items, { build, valid: v => v && Array.isArray(v.f), cachePath, on: model });
  for (const it of items) {
    const v = got.get(it.k);
    it.t.inferred = v ? v.f.filter(f => ids.has(f)).slice(0, 2).map(file => ({ file, conf: v.c === 'high' ? 'high' : 'low' })) : [];
  }
  turns.filter(t => !t.inferred).forEach(t => { t.inferred = []; });
  return stat;
}

function fit(turns, cat, { model, cachePath }) {
  const skills = cat.filter(c => c.skill);
  const names = new Set(skills.map(s => s.skill));
  const hash = sha(skills.map(s => s.line).join('\n'));
  const items = turns.filter(t => !t.skills.length && t.prompt.length >= MIN_FIT_LEN && !t.prompt.startsWith('/')).map(t => ({ t, k: t.id, ck: `f|${hash}|${sha(clip(t.prompt, 240))}`, u: clip(t.prompt, 240) }));
  const build = batch => [
    'Below are the skills of a toolkit (name: description | when to use), then user requests.',
    'For each request name the one skill a careful user would expect to handle it, but only when the request clearly matches that skill\'s description. Otherwise null. Answer with one JSON object mapping each key to a skill name or null and nothing else.',
    skills.map(s => s.line).join('\n'),
    JSON.stringify(batch.map(i => ({ k: i.k, u: i.u }))),
  ].join('\n\n');
  const { got, stat } = classify(items, { build, valid: v => v === null || typeof v === 'string', cachePath, on: model });
  const missed = new Map();
  for (const it of items) {
    const v = got.get(it.k);
    it.t.fit = names.has(v) ? v : null;
    if (!it.t.fit) continue;
    const m = missed.get(v) || { skill: v, turns: 0, withFriction: 0, ids: [] };
    m.turns++; if (FRICTION.has(it.t.reaction)) m.withFriction++; if (m.ids.length < 3) m.ids.push(it.t.id);
    missed.set(v, m);
  }
  return { stat, missed: [...missed.values()].sort((a, b) => b.turns - a.turns) };
}

// Fixed list so the same complaint gets the same name in every session and every run; "other" is for anything that fits none.
const THEMES = {
  'ui-layout': 'what is on screen is placed, grouped or aligned so it is hard to read or find',
  'ui-interaction': 'scrolling, popups, hover, click, focus, sticky parts or animation behave wrongly',
  'ui-visual': 'color, font, icon, size or spacing look wrong',
  'ui-text': 'the words shown on screen are unclear, wrong or in the wrong place',
  'wrong-scope': 'the assistant did more, less or something else than was asked',
  'wrong-result': 'the output or data is wrong, missing or not verified',
  'ask-too-much': 'the assistant asked or waited when it should have just done it',
  'tool-failure': 'a command, tool, hook or environment failed or was misused',
  'style-format': 'the reply is too long, badly formatted or in the wrong language',
  other: 'none of the above',
};

// Friction no file claims is grouped by theme. A theme seen in two or more sessions is a pattern; "no file covers this" is the finding.
function themes(turns, { model, cachePath }) {
  const open = turns.filter(t => (FRICTION.has(t.reaction) || t.reaction === 'instruction') && t.next && !t.repo.length && !t.inferred.some(i => i.conf === 'high'));
  const items = open.map(t => ({ t, k: t.id, ck: `t|${sha(clip(t.next.text, 240) + clip(t.prompt, 100))}`, u: clip(t.next.text, 240), p: clip(t.prompt, 100) }));
  const build = batch => [
    'Each item is a user message ("u") that complained about, corrected or steered an AI assistant, and the request ("p") it answered.',
    `Name the main problem with one of these themes: ${Object.entries(THEMES).map(([k, v]) => `${k} (${v})`).join('; ')}.`,
    'Answer with one JSON object mapping each key to a theme name and nothing else.',
    JSON.stringify(batch.map(i => ({ k: i.k, u: i.u, p: i.p }))),
  ].join('\n\n');
  const { got, stat } = classify(items, { build, valid: v => Object.hasOwn(THEMES, v), cachePath, on: model });
  const by = new Map();
  for (const it of items) {
    const v = got.get(it.k);
    if (!v || v === 'other') continue;
    it.t.theme = v;
    const g = by.get(v) || { theme: v, meaning: THEMES[v], turns: 0, sessions: new Set(), ids: [] };
    g.turns++; g.sessions.add(it.t.session); if (g.ids.length < 4) g.ids.push(it.t.id);
    by.set(v, g);
  }
  const groups = [...by.values()].map(g => ({ ...g, sessions: g.sessions.size })).sort((a, b) => b.sessions - a.sessions || b.turns - a.turns);
  return { stat, groups };
}

module.exports = { catalogue, link, fit, themes, THEMES };
