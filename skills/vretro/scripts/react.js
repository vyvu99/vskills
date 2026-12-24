// Decides how the user reacted to each turn, by reading the prompt that followed it.
// Clear cases are decided by rules; every other short reply goes to a small model, and every answer is cached by content so a rerun costs nothing.
'use strict';

const crypto = require('crypto');
const { classify } = require('./model.js');

const MAX_REACTION_LEN = 300; // a long message is a new task, not a reaction
const LABELS = ['correction', 'redirect', 'instruction', 'question', 'continue'];

const STRONG = new RegExp([
  "that'?s (?:wrong|not right)", 'that is (?:wrong|not right)', 'not what i (?:asked|meant|wanted)', 'you (?:missed|forgot|ignored)',
  'why did you', 'why again', 'redo (?:it|this|that)', '(?:do|fix) (?:it|this|that) again', 'still (?:broken|failing|wrong|not working)',
  "(?:not|isn't) (?:done|fixed|working|right) yet", '\\brevert',
  'không phải ý', 'ko phải ý', 'sai rồi', 'bị sai', 'không đúng', 'ko đúng', 'chưa đúng', 'làm lại', 'lại nữa', 'ý mình là', 'ý tôi là',
  'vẫn lỗi', 'vẫn chưa', 'chưa được', 'chưa xong',
].join('|'), 'i');
const WEAK = /(?:đừng|\bsai\b|\blại\b|chưa|\bko\b|không|nhầm|thiếu|sao lại|\bbut\b|\bstill\b|\bwhy\b|wrong|\binstead\b|\bagain\b|\bdon'?t\b)/i;
// The whole reply must be agreement words: "ok nhưng…", "được không?" or "go back, …" start with one and are complaints or questions.
const APPROVE = /^(?:(?:ok|oke|okay|ổn|được|tốt|đúng|chuẩn|hay|làm|theo|đề xuất|go ahead|go|yes|thanks|thank you|cảm ơn|tiếp|xong|đi|rồi|luôn|nhé|nha|ạ|bạn|please)(?![\p{L}\p{M}])[\s,.!]*)+$/iu;

const words = s => s.toLowerCase().replace(/[^\p{L}\p{N}\s]/gu, ' ').split(/\s+/).filter(Boolean);

function jaccard(a, b) {
  const x = new Set(words(a)), y = new Set(words(b));
  if (x.size < 4 || y.size < 4) return 0;
  let both = 0;
  x.forEach(w => { if (y.has(w)) both++; });
  return both / (x.size + y.size - both);
}

// label: interrupt | repeat | correction | approve | continue | ambiguous | end
function reactionOf(t) {
  if (t.interrupted) return 'interrupt';
  const n = t.next?.text;
  if (n === undefined || n === null) return 'end';
  if (n.startsWith('/') || n.length > MAX_REACTION_LEN) return 'continue';
  if (jaccard(t.prompt, n) >= 0.6) return 'repeat';
  if (STRONG.test(n)) return 'correction';
  if (n.length <= 60 && APPROVE.test(n.trim())) return 'approve';
  return 'ambiguous'; // a complaint often has no telltale word ("where is it?"), so the model reads every other short reply
}

const keyOf = t => crypto.createHash('sha1').update(`v2|${t.finalText.slice(-200)}|${t.next.text.slice(0, 240)}`).digest('hex').slice(0, 12);

function react(turns, { model = true, cachePath } = {}) {
  const cov = { rules: 0, model: 0, cached: 0, unclassified: 0, modelStatus: '' };
  const pending = [];
  for (const t of turns) {
    t.reaction = reactionOf(t);
    t.reactionBy = 'rules';
    if (t.reaction !== 'ambiguous') { cov.rules++; continue; }
    pending.push({ t, k: t.id, ck: keyOf(t), a: t.finalText.slice(-200), u: t.next.text.slice(0, 240) });
  }
  const build = (batch) => [
    'Each item is the end of an assistant reply ("a") and the next message from the user ("u").',
    `Label u as one of: ${LABELS.join(', ')}.`,
    'correction = u says or implies the reply was wrong, incomplete or not what they asked, including when phrased as a request or a question (asking where a promised result is, restating how it should have been done, asking to put back what was dropped); redirect = u changes the plan without complaint; instruction = u states a standing preference for how to work; question = u asks something; continue = anything else.',
    'Answer with one JSON object mapping each key to its label and nothing else.',
    JSON.stringify(batch.map(i => ({ k: i.k, a: i.a, u: i.u }))),
  ].join('\n');
  const { got, stat } = classify(pending, { build, valid: v => LABELS.includes(v), cachePath, on: model });
  Object.assign(cov, { model: stat.model, cached: stat.cached, modelStatus: stat.status });
  for (const p of pending) {
    if (got.has(p.k)) { p.t.reaction = got.get(p.k); p.t.reactionBy = 'model'; } else { // With no answer, only wording that hints at a complaint is left unjudged.
      p.t.reaction = WEAK.test(p.t.next.text) ? 'unclassified' : 'continue'; if (p.t.reaction === 'unclassified') cov.unclassified++; }
  }
  return cov;
}

// What counts against the artifact that produced the turn.
const FRICTION = new Set(['correction', 'interrupt', 'repeat']);

module.exports = { react, reactionOf, jaccard, FRICTION };
