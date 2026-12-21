#!/usr/bin/env bash
# check-skills.js must fail on the broken trees it used to pass. Usage: dev/test-check-skills.sh
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fail() { echo "FAIL: $*"; cat "$T/out"; exit 1; }
run() { node "$ROOT/dev/check-skills.js" "$T" >"$T/out" 2>&1; }
mkdir -p "$T/skills"
run && fail "an empty skills/ must fail"
mkdir "$T/skills/good"; printf -- '---\nname: good\ndescription: Does a thing.\n---\n' >"$T/skills/good/SKILL.md"
run && grep -q 'checked 1 skills' "$T/out" || fail "a valid skill must pass and be counted"
mkdir "$T/skills/bare"; printf -- '---\nlicense: MIT\n---\n' >"$T/skills/bare/SKILL.md"
run && fail "missing name and description must fail"
[ "$(grep -c 'frontmatter-required' "$T/out")" -eq 2 ] || fail "both fields must be reported"
rm "$T/skills/bare/SKILL.md"
run && fail "a folder without SKILL.md must fail"
grep -q 'skill-md-missing' "$T/out" || fail "missing SKILL.md not reported"
rmdir "$T/skills/bare"
mkdir -p "$T/tools/lint-rules/rules" "$T/tools/lint-rules/config"; echo '{}' >"$T/tools/lint-rules/config/rule-registry.json"; echo x >"$T/tools/lint-rules/rules/orphan.sh"
run && fail "a lint rule that is not executable or registered must fail"
grep -q 'rule-registry-mismatch' "$T/out" || fail "unregistered lint rule not reported"
rm -rf "$T/tools"
mkdir -p "$T/dev/evals/trigger"; echo '[]' >"$T/dev/evals/trigger/gone.json"
run && fail "an eval of a removed skill must fail"
grep -q 'orphan-eval' "$T/out" || fail "orphan eval not reported"
rm -rf "$T/dev"
mkdir -p "$T/.github/workflows"; printf '      - run: node ./x-test.js\n' >"$T/.github/workflows/ci.yml"; : >"$T/CONTRIBUTING.md"
run && fail "a CI command missing from CONTRIBUTING.md must fail"
echo './x-test.js' >"$T/CONTRIBUTING.md"
run || fail "a documented CI command must pass"
echo "PASS test-check-skills"
