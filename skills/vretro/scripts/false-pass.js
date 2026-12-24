// Finds turns where Claude ran a check on its own work, said it was fine, and the user then said the problem was still there.
// That is a different failure from a missing rule: the toolkit may already tell Claude to check, yet the check measured the wrong thing.
// The small model says whether the check was aimed at the defect and names the kind of defect in a few words; a plain search of the repo for those words
// then shows which files already mention it, so the report can say "nothing teaches this" or "this exists and still did not work".
'use strict';

const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const { classify } = require('./model.js');
const { FRICTION } = require('./react.js');

const CHECKY = /\b(?:check|verify|measure|audit|assert|validate|selftest|probe|diag|test|vitest|jest|pytest|playwright|lint|tsc)\b|(?:check|verify|measure|audit|test)[-_.][\w-]+/i;
const VAGUE = new Set(['wrong', 'bug', 'error', 'issue', 'problem', 'broken', 'fail', 'failed', 'still', 'again', 'bad', 'fix']); // too common to say what kind of defect it was
const TEXT_LIMIT = 512 * 1024;
const MAX_ITEMS = 60;
const MAX_FILES = 3;
const clip = (s, n) => String(s || '').replace(/\s+/g, ' ').trim().slice(0, n);
const sha = s => crypto.createHash('sha1').update(s).digest('hex').slice(0, 16);
const esc = s => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

// What a command does, past a leading cd, rtk or jobq wrapper. Reading files (grep, cat, ls) is exploring, not checking.
const bare = cmd => cmd.replace(/^(?:\s*cd\s+[^;&|]+(?:&&|;)\s*)+/, '').replace(/^(?:rtk\s+bypass\s+|jobq\s+run\s+(?:-\S+\s+)*--\s+)+/, '').trim();
const READS = /^(?:grep|rg|git|cat|sed|awk|ls|head|tail|find|echo|wc|sort|cut|tr|jq|file|stat|mkdir|cp|mv|rm|python3?\s+-\s|python3?\s+<<)\b/;
const isCheck = cmd => { const c = bare(cmd); return CHECKY.test(c) && !READS.test(c); };
// A script the assistant wrote to check something, or a command that runs a check, or a tool that evaluates the live page.
const PAGE_TOOL = /javascript_tool|browser_exec|playwright|puppeteer/i;
function candidates(turns) {
  return turns.filter(t => FRICTION.has(t.reaction) && t.next).map(t => {
    const cmd = t.cmds.find(isCheck) || t.wrote.find(f => CHECKY.test(path.basename(f))) || Object.keys(t.tools).find(n => PAGE_TOOL.test(n));
    return cmd ? { t, cmd: clip(cmd, 140) } : null;
  }).filter(Boolean).slice(0, MAX_ITEMS);
}

// Which files of the repo mention a word: any line of a markdown file, or a comment line in the first lines of a script. Fixtures and tests are skipped: they hold sample bugs, not guidance.
function mentions(words, idx, root) {
  const re = new RegExp(`\\b(?:${words.map(esc).join('|')})`, 'i');
  const out = [];
  for (const f of idx.files) {
    if (f.startsWith('skills/vretro/') || /(^|\/)(fixtures?|tests?|evals?)\//.test(f) || /\.(?:test|selftest)\./.test(f) || !/\.(?:md|js|mjs|sh|py)$|^tools\/[^.]+$/.test(f)) continue;
    const p = path.join(root, f);
    if (fs.statSync(p).size > TEXT_LIMIT) continue;
    const isDoc = f.endsWith('.md');
    const lines = fs.readFileSync(p, 'utf8').split('\n').slice(0, isDoc ? undefined : 12); // code bodies share words with any defect; a script's own header says what it checks
    const hit = lines.filter(l => re.test(l) && (isDoc || /^\s*(#|\/\/|\*|\/\*)/.test(l)));
    if (hit.length) out.push({ file: f, hits: hit.length, line: clip(hit[0], 150) });
  }
  return out.sort((a, b) => b.hits - a.hits).slice(0, MAX_FILES);
}

function falsePass(turns, idx, root, { model, cachePath }) {
  const items = candidates(turns).map(({ t, cmd }) => ({ t, k: t.id, ck: `p2|${sha(cmd + clip(t.finalText.slice(-160), 160) + clip(t.next.text, 240))}`, cmd, a: clip(t.finalText.slice(-160), 160), u: clip(t.next.text, 240) }));
  const build = batch => [
    'Each item: a command or tool the AI assistant used while working to check its work ("cmd"; a tool name means it ran code in the live page), the end of its reply ("a"), and the user\'s next message ("u"), which says something was still wrong.',
    'Answer per key with {"aimed": true or false, "topic": [up to 3 lowercase English words]}.',
    'aimed is true when the command was meant to check the very thing "u" complains about, so the check ran but missed it or measured something else. It is false when the command could not have seen that complaint (type check, lint, build, a unit test of other code).',
    'topic names the kind of defect the user sees, in specific plain words such as ["scroll","popup"] or ["total","mismatch"], never a vague word such as wrong, bug, error or broken; use [] when "u" does not complain about a defect.',
    'Answer with one JSON object mapping each key to that value and nothing else.',
    JSON.stringify(batch.map(i => ({ k: i.k, cmd: i.cmd, a: i.a, u: i.u }))),
  ].join('\n\n');
  const { got, stat } = classify(items, { build, valid: v => v && typeof v.aimed === 'boolean' && Array.isArray(v.topic), cachePath, on: model });
  const by = new Map();
  for (const it of items) {
    const v = got.get(it.k);
    if (!v) continue;
    const words = v.topic.map(w => String(w).toLowerCase().replace(/[^a-z0-9 -]/g, '').trim()).filter(w => w && !VAGUE.has(w)).slice(0, 3);
    if (!words.length) continue;
    it.t.falsePass = words[0];
    const g = by.get(words[0]) || { topic: words[0], words: new Set(), turns: 0, aimed: 0, sessions: new Set(), ids: [], example: clip(it.u, 140), check: it.cmd };
    words.forEach(w => g.words.add(w));
    g.turns++; if (v.aimed) g.aimed++; g.sessions.add(it.t.session); if (g.ids.length < 4) g.ids.push(it.t.id);
    by.set(words[0], g);
  }
  const groups = [...by.values()].map(g => ({ topic: g.topic, turns: g.turns, aimed: g.aimed, sessions: g.sessions.size, ids: g.ids, example: g.example, check: g.check, mentioned: mentions([...g.words], idx, root) }))
    .sort((a, b) => b.sessions - a.sessions || b.turns - a.turns);
  return { stat: { ...stat, asked: items.length }, groups };
}

module.exports = { falsePass, candidates };
