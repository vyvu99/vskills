#!/usr/bin/env bash
# check-skills.js must fail on the broken trees it used to pass. Usage: scripts/test-check-skills.sh
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fail() { echo "FAIL: $*"; cat "$T/out"; exit 1; }
run() { node "$ROOT/scripts/check-skills.js" "$T" >"$T/out" 2>&1; }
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
echo "PASS test-check-skills"
