#!/usr/bin/env node
// Deterministic lint over skills/*/SKILL.md — no Claude invocation.
// Plain Node built-ins only (no js-yaml dep) — frontmatter here is flat scalar
// `key: value` lines plus one nested `metadata:` block, so a hand-rolled
// line-based parser is sufficient (see phase-01-skill-structure-lint.md §Architecture).
'use strict';

const fs = require('fs');
const path = require('path');

// An argument points the checker at another tree (used by test-check-skills.sh).
const ROOT = process.argv[2] ? path.resolve(process.argv[2]) : path.join(__dirname, '..');
const SKILLS_DIR = path.join(ROOT, 'skills');

// Source of truth: code.claude.com/docs/en/skills + /slash-commands, verified
// against these exact 20 top-level fields on 2026-09-09 (batch2 phase1 report,
// re-verified 2026-09-10) — re-check this list if Claude Code adds new
// frontmatter fields upstream.
const ALLOWED_FIELDS = [
  'name', 'description', 'when_to_use', 'argument-hint', 'arguments',
  'disable-model-invocation', 'user-invocable', 'allowed-tools', 'disallowed-tools',
  'model', 'effort', 'context', 'agent', 'background', 'hooks', 'paths', 'shell',
  'metadata', 'license', 'compatibility',
];

const violations = []; // { skill, check, detail, advisory }

function addViolation(skill, check, detail, advisory = false) {
  violations.push({ skill, check, detail, advisory });
}

function splitLines(content) {
  const lines = content.split('\n');
  if (lines.length && lines[lines.length - 1] === '') lines.pop();
  return lines;
}

function stripQuotes(s) {
  if ((s.startsWith('"') && s.endsWith('"')) || (s.startsWith("'") && s.endsWith("'"))) {
    return s.slice(1, -1);
  }
  return s;
}

// Returns { fields: Map<key,string>, bodyStartIndex } or null if no frontmatter.
function parseFrontmatter(lines) {
  if (lines[0] !== '---') return null;
  let closeIdx = -1;
  for (let i = 1; i < lines.length; i++) {
    if (lines[i] === '---') { closeIdx = i; break; }
  }
  if (closeIdx === -1) return null;

  const fmLines = lines.slice(1, closeIdx);
  const fields = new Map();
  const unquoted = new Map(); // plain values as written, which YAML may misread

  let i = 0;
  while (i < fmLines.length) {
    const line = fmLines[i];
    if (line.trim() === '' || /^\s/.test(line)) { i++; continue; } // stray/indented — not a top-level key
    const m = line.match(/^([A-Za-z0-9_-]+):(.*)$/);
    if (!m) { i++; continue; }
    const key = m[1];
    const rest = m[2].trim();

    // Collect continuation lines (blank or indented) that follow this key.
    const continuation = [];
    let j = i + 1;
    while (j < fmLines.length && (fmLines[j] === '' || /^\s/.test(fmLines[j]))) {
      continuation.push(fmLines[j]);
      j++;
    }

    if (key !== 'metadata') {
      let value;
      if (rest === '' || /^[>|][+-]?\d*$/.test(rest)) {
        // Block scalar (`>` folded or `|` literal) — join continuation lines
        // before counting, per phase spec (real YAML folding rules not needed here).
        value = continuation.map((l) => l.trim()).filter((l) => l !== '').join(' ');
      } else {
        value = stripQuotes(rest);
        if (!/^["']/.test(rest)) unquoted.set(key, rest);
      }
      fields.set(key, value);
    }
    i = j;
  }

  return { fields, unquoted, bodyStartIndex: closeIdx + 1 };
}

function checkSkill(skillName, skillDir) {
  const mdPath = path.join(skillDir, 'SKILL.md');
  const lines = splitLines(fs.readFileSync(mdPath, 'utf8'));

  const fm = parseFrontmatter(lines);
  if (!fm) {
    addViolation(skillName, 'frontmatter-missing', 'SKILL.md has no valid frontmatter (missing the opening --- pair)');
    return;
  }

  const bodyLineCount = lines.length - fm.bodyStartIndex;
  if (bodyLineCount >= 500) {
    addViolation(skillName, 'body-length', `${bodyLineCount} lines (>= 500)`);
  }

  for (const key of fm.fields.keys()) {
    if (!ALLOWED_FIELDS.includes(key)) {
      addViolation(skillName, 'frontmatter-field', `field "${key}" is not in the allowlist`);
    }
  }

  for (const key of ['name', 'description']) {
    if (!(fm.fields.get(key) || '').trim()) addViolation(skillName, 'frontmatter-required', `missing field "${key}"`);
  }

  const name = (fm.fields.get('name') || '').trim();
  if (name && name !== skillName) addViolation(skillName, 'name-mismatch', `name "${name}" differs from the folder name`);

  for (const [key, value] of fm.unquoted) {
    if (/: | #/.test(value)) addViolation(skillName, 'frontmatter-yaml', `unquoted "${key}" holds ": " or " #", which YAML rejects or cuts off; quote it`);
  }

  // The intake block is the bare fence above the first section; without $ARGUMENTS what the user typed never reaches the skill.
  if (fm.fields.has('argument-hint')) {
    const intro = lines.slice(fm.bodyStartIndex).join('\n').split(/^## /m)[0];
    const bare = [...intro.matchAll(/^```(.*)\n([\s\S]*?)^```$/gm)].filter(([, lang]) => lang.trim() === '');
    if (bare.length && !bare.some(([, , block]) => block.includes('$ARGUMENTS'))) {
      addViolation(skillName, 'arguments-missing', 'argument-hint is set but the argument block holds no $ARGUMENTS');
    }
  }

  const description = fm.fields.get('description');
  const whenToUse = fm.fields.get('when_to_use') || '';

  if (description !== undefined) {
    if (description.length > 1024) {
      addViolation(skillName, 'description-length', `${description.length} characters (> 1024)`);
    }
    const combinedLength = description.length + whenToUse.length;
    if (combinedLength > 1536) {
      addViolation(skillName, 'description-combined-length', `description+when_to_use ${combinedLength} characters (> 1536)`);
    }
    // Block scalars normally collapse to a single line during parsing above —
    // a literal "\n" surviving in the joined value means it was hardcoded raw.
    if (description.includes('\\n')) {
      addViolation(skillName, 'description-format', 'description holds a literal "\\n" instead of real single-line text');
    }
    // Advisory only — regex-based first-person detection is unreliable.
    if (/^(you\b|i\s|we\s)/i.test(description.trim())) {
      addViolation(skillName, 'description-person', 'description may be written in first/second person (you/I/we) instead of third person', true);
    }
  }
}

// Skills depend on each other through shared files and `§N` section numbers; renaming
// either one breaks the others silently, so every pointer must resolve.
function checkReferences(skillName, skillDir) {
  const profilePath = path.join(SKILLS_DIR, '_vskills-shared', 'repo-profile.md');
  const profile = fs.existsSync(profilePath) ? fs.readFileSync(profilePath, 'utf8') : '';
  const sections = new Set([...profile.matchAll(/^## (§\d+)/gm)].map((m) => m[1]));
  const refsDir = path.join(skillDir, 'references');
  const shared = skillName.startsWith('_');
  const files = shared ? fs.readdirSync(skillDir).map((f) => path.join(skillDir, f)) : [path.join(skillDir, 'SKILL.md')];
  if (fs.existsSync(refsDir)) files.push(...fs.readdirSync(refsDir).map((f) => path.join(refsDir, f)));

  for (const file of files.filter((f) => f.endsWith('.md') && fs.existsSync(f))) {
    const text = fs.readFileSync(file, 'utf8');
    const where = path.relative(skillDir, file);
    // A path prefixed with another skill's name resolves inside that skill.
    for (const [, other, ref] of text.matchAll(/(?:\b(v[a-z]+)\/)?\b((?:_vskills-shared|references)\/[\w-]+\.md)/g)) {
      // a shared doc's bare "references/x.md" means a file of whichever skill reads it
      if (shared && !other && !ref.startsWith('_')) continue;
      const base = ref.startsWith('_') ? SKILLS_DIR : other ? path.join(SKILLS_DIR, other) : skillDir;
      if (!fs.existsSync(path.join(base, ref))) {
        addViolation(skillName, 'broken-reference', `${where} points to "${ref}", which does not exist`);
      }
    }
    // Script pointers of this repo's skills; other `x/scripts/...` paths belong to the user's project.
    for (const [, prefix, script] of text.matchAll(/([^\s`"'()]*?)\bscripts\/([\w-]+(?:\.[\w-]+)*)(?![\w*/-])/g)) {
      const other = prefix.match(/^(?:\.\.\/)?(v[a-z]+)\/$/);
      const own = (prefix === '' && !shared && /\.(js|py|sh|ts)$/.test(script)) || /(\$\{CLAUDE_SKILL_DIR\}|>)\/$/.test(prefix);
      if (!other && !own) continue;
      const base = other ? path.join(SKILLS_DIR, other[1]) : skillDir;
      if (!fs.existsSync(path.join(base, 'scripts', script))) {
        addViolation(skillName, 'broken-reference', `${where} points to "${prefix}scripts/${script}", which does not exist`);
      }
    }
    // Only `repo-profile.md §N` style pointers: a bare §N may mean a section of another file.
    for (const [, list] of text.matchAll(/repo-profile(?:\.md)?`? ((?:§\d+(?:, | and )?)+)/g)) {
      for (const section of list.match(/§\d+/g)) {
        if (!sections.has(section)) {
          addViolation(skillName, 'broken-section', `${where} points to repo-profile ${section}, which does not exist`);
        }
      }
    }
  }
}

// An eval left behind by a removed skill still bills model calls, and its "must not trigger" cases always pass.
function checkEvals() {
  for (const kind of ['trigger', 'behavior']) {
    const dir = path.join(ROOT, 'dev', 'evals', kind);
    if (!fs.existsSync(dir)) continue;
    for (const entry of fs.readdirSync(dir)) {
      if (kind === 'trigger' ? !entry.endsWith('.json') : entry.startsWith('.')) continue;
      const name = entry.replace(/\.json$/, '');
      if (!fs.existsSync(path.join(SKILLS_DIR, name))) addViolation(name, 'orphan-eval', `dev/evals/${kind}/${entry} has no matching skill`);
    }
  }
}

// A JSON file with a syntax error would silently drop its eval cases.
function checkEvalFiles() {
  const trigger = path.join(ROOT, 'dev', 'evals', 'trigger');
  const behavior = path.join(ROOT, 'dev', 'evals', 'behavior');
  const files = [];
  if (fs.existsSync(trigger)) files.push(...fs.readdirSync(trigger).filter((f) => f.endsWith('.json')).map((f) => path.join(trigger, f)));
  if (fs.existsSync(behavior)) files.push(...fs.readdirSync(behavior).map((d) => path.join(behavior, d, 'eval_metadata.json')).filter((f) => fs.existsSync(f)));
  for (const file of files) {
    try {
      JSON.parse(fs.readFileSync(file, 'utf8'));
    } catch (error) {
      addViolation('evals', 'eval-json', `${path.relative(ROOT, file)} is not valid JSON: ${error.message}`);
    }
  }
}

// CONTRIBUTING.md tells contributors what CI runs, so every CI command must be listed there.
function checkContributing() {
  const ciPath = path.join(ROOT, '.github', 'workflows', 'ci.yml');
  const docPath = path.join(ROOT, 'CONTRIBUTING.md');
  if (!fs.existsSync(ciPath) || !fs.existsSync(docPath)) return;
  const doc = fs.readFileSync(docPath, 'utf8');
  const lines = splitLines(fs.readFileSync(ciPath, 'utf8'));
  const commands = [];
  for (let i = 0; i < lines.length; i++) {
    const run = lines[i].match(/^(\s*(?:- )?)run:\s*(.*)$/);
    if (!run) continue;
    if (!/^[|>]/.test(run[2])) { commands.push(run[2]); continue; }
    // block form: every following line indented deeper than the "run" key
    while (i + 1 < lines.length && (lines[i + 1].trim() === '' || lines[i + 1].search(/\S/) > run[1].length)) commands.push(lines[++i]);
  }
  for (const command of commands) {
    const script = command.trim().split(/\s+/).pop();
    if (script && !doc.includes(script)) addViolation('CONTRIBUTING', 'ci-undocumented', `missing CI command "${script}"`);
  }
}

function checkLintRules() {
  const rulesDir = path.join(ROOT, 'tools', 'lint-rules', 'rules');
  const registryPath = path.join(ROOT, 'tools', 'lint-rules', 'config', 'rule-registry.json');
  if (!fs.existsSync(rulesDir) || !fs.existsSync(registryPath)) return;

  const registryIds = new Set(Object.keys(JSON.parse(fs.readFileSync(registryPath, 'utf8'))));
  const scriptIds = new Set();

  for (const entry of fs.readdirSync(rulesDir)) {
    if (!entry.endsWith('.sh')) continue;
    const fullPath = path.join(rulesDir, entry);
    const id = entry.slice(0, -'.sh'.length);
    scriptIds.add(id);

    if (!(fs.statSync(fullPath).mode & 0o111)) {
      addViolation('lint-rules', 'rule-executable', `"${entry}" is not executable (chmod +x)`);
    }
    if (!registryIds.has(id)) {
      addViolation('lint-rules', 'rule-registry-mismatch', `script "${id}" has no entry in rule-registry.json`);
    }
  }

  for (const id of registryIds) {
    if (!scriptIds.has(id)) {
      addViolation('lint-rules', 'rule-registry-mismatch', `registry entry "${id}" has no matching script in rules/`);
    }
  }
}

function main() {
  const skillNames = fs.readdirSync(SKILLS_DIR).filter((name) => {
    if (name.startsWith('_')) return false; // shared reference folders, not skills
    const full = path.join(SKILLS_DIR, name);
    if (!fs.statSync(full).isDirectory()) return false;
    if (fs.existsSync(path.join(full, 'SKILL.md'))) return true;
    addViolation(name, 'skill-md-missing', 'skill folder has no SKILL.md');
    return false;
  });
  if (skillNames.length === 0) addViolation('skills', 'no-skills', `no skills found in ${SKILLS_DIR}`);

  for (const name of skillNames) {
    checkSkill(name, path.join(SKILLS_DIR, name));
    checkReferences(name, path.join(SKILLS_DIR, name));
  }
  const sharedDir = path.join(SKILLS_DIR, '_vskills-shared');
  if (fs.existsSync(sharedDir)) checkReferences('_vskills-shared', sharedDir);
  checkLintRules();
  checkEvals();
  checkEvalFiles();
  checkContributing();

  const skillsSeen = new Set(violations.map((v) => v.skill));
  for (const v of violations) {
    console.log(`${v.skill}: ${v.check}${v.advisory ? ' [advisory]' : ''} — ${v.detail}`);
  }
  console.log(`checked ${skillNames.length} skills: ${violations.length} violations in ${skillsSeen.size} of them`);

  const blockingCount = violations.filter((v) => !v.advisory).length;
  process.exit(blockingCount > 0 ? 1 : 0);
}

main();
