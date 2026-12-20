#!/usr/bin/env node
// Reads TSV from stdin: RULE_ID\tFILE\tLINE\tMATCH
// Groups by rule, outputs JSON report
// Usage: bash run.sh <files...> | node merge-reports.js

const fs = require('fs');
const path = require('path');
const readline = require('readline');
const { execFileSync } = require('child_process');

const HISTORY_FILE = path.join(__dirname, 'violation-history.jsonl');

// KNOWN LIMITATION: mọi `message` field trong rule-registry.json hardcode tiếng
// Việt — không resolve theo pr_language. repo-profile.md §4 chỉ định nghĩa
// resolution order cho prose do skill/LLM viết (đọc CLAUDE.md, chọn ngôn ngữ khi
// viết PR/issue body), không phải cơ chế lập trình mà script Node.js này gọi
// được để dịch message tại read-time. Bilingual registry message là scope của
// 1 phase i18n riêng, không phải cleanup nhỏ ở đây.
const registryPath = path.join(__dirname, 'config', 'rule-registry.json');
const registry = JSON.parse(fs.readFileSync(registryPath, 'utf8'));
const localRegistry = path.join(__dirname, 'local', 'rule-registry.json');
if (fs.existsSync(localRegistry)) Object.assign(registry, JSON.parse(fs.readFileSync(localRegistry, 'utf8')));

function getBlame(file, line) {
  if (!line || line <= 0) return null;
  try {
    // no shell: a file name from the diff under review must never be executed
    const out = execFileSync('git', ['blame', '--porcelain', '-L', `${line},${line}`, '--', file], {
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'ignore'],
    });
    const author = (out.match(/^author (.+)$/m) || [])[1];
    const ts = (out.match(/^author-time (\d+)$/m) || [])[1];
    if (!author || !ts) return null;
    // ISO-8601 UTC (offset "Z") thay vì hardcode vi-VN/Asia/Ho_Chi_Minh — không
    // phụ thuộc locale máy chạy, không ambiguous; không có cơ chế locale-detection
    // nào tái dùng được ở đây (repo-profile.md §4 chỉ resolve pr_language cho prose
    // do skill/LLM viết, không phải cho code Node.js).
    const date = new Date(parseInt(ts, 10) * 1000).toISOString();
    return { author, date };
  } catch {
    return null;
  }
}

const grouped = {};
const ran = new Set();
const errors = [];

const rl = readline.createInterface({ input: process.stdin, terminal: false });

rl.on('line', (line) => {
  if (!line.trim()) return;
  const parts = line.split('\t');
  if (parts[0] === '__RAN__') return ran.add(parts[1]);
  if (parts[0] === '__ERROR__') return errors.push(parts.slice(1).join(' '));
  if (parts.length < 4) return;

  const [ruleId, file, lineNum, ...matchParts] = parts;
  const match = matchParts.join('\t').trim();

  if (!grouped[ruleId]) grouped[ruleId] = [];
  const parsedLine = parseInt(lineNum, 10) || 0;
  grouped[ruleId].push({
    file,
    line: parsedLine,
    blame: getBlame(file, parsedLine),
    match: match.slice(0, 200), // cap length to avoid noise
  });
});

rl.on('close', () => {
  const violatedRuleIds = Object.keys(grouped);
  const passedRuleIds = [...ran].filter((id) => !violatedRuleIds.includes(id));

  const violations = violatedRuleIds.map((ruleId) => {
    const meta = registry[ruleId] || { category: 'unknown', severity: 'warning', confidence: 'medium', message: ruleId };
    return {
      rule: ruleId,
      category: meta.category,
      severity: meta.severity,
      confidence: meta.confidence,
      message: meta.message,
      count: grouped[ruleId].length,
      violations: grouped[ruleId],
    };
  });

  const report = {
    timestamp: new Date().toISOString(),
    summary: {
      total_violations: violations.reduce((sum, r) => sum + r.count, 0),
      rules_violated: violatedRuleIds.length,
      rules_passed: passedRuleIds.length,
    },
    violations,
    passed_rules: passedRuleIds,
    errors,
  };

  process.stdout.write(JSON.stringify(report, null, 2) + '\n');
  for (const e of errors) process.stderr.write(`WARN: ${e}\n`);
  // run.sh maps 3 and 4 back to 0 unless LINT_STRICT is set
  process.exitCode = errors.length ? 4 : report.summary.total_violations ? 3 : 0;

  // Append compact summary to violation-history.jsonl for trending
  const historyEntry = {
    timestamp: report.timestamp,
    total_violations: report.summary.total_violations,
    rules_violated: report.summary.rules_violated,
    top: violations
      .sort((a, b) => b.count - a.count)
      .slice(0, 5)
      .map((v) => ({ rule: v.rule, count: v.count, severity: v.severity })),
  };
  try {
    fs.appendFileSync(HISTORY_FILE, JSON.stringify(historyEntry) + '\n');
  } catch {
    // history write failure must not block the scan output
  }
});
