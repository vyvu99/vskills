#!/usr/bin/env bash
# Tests for run.sh and merge-reports.js, run on a throwaway copy so local rules and history stay untouched.
set -uo pipefail
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
L="$T/it's here/lint-rules" # a quote in the install path must not break the scope lookup
mkdir -p "$L" && cp -R "$SRC/measure-noise.sh" "$SRC/run.sh" "$SRC/merge-reports.js" "$SRC/rules" "$SRC/lib" "$SRC/config" "$L/"
fail() { echo "FAIL  run.sh: $1"; exit 1; }
git init -q "$T/repo" && cd "$T/repo" || fail "git init"
export SCRIPT_SCAN_OUTPUT="$T/scan.json" LINT_MIN_CONFIDENCE=""
q() { node -e 'const r=require(process.argv[1]);process.exit(eval(process.argv[2])?0:1)' "$T/scan.json" "$1"; }
scan() { bash "$L/run.sh" "$@" >/dev/null 2>"$T/err"; }

printf '  mailer.sendEmail(user)\n' > user-service.ts # untracked, and its rule has a scope starting with "-"
scan || fail "violations must not change the exit code by default: $(cat "$T/err")"
q 'r.violations.some(v=>v.rule==="backend-fire-forget-no-catch")' || fail "untracked file or '-' scope not scanned"
q 'r.passed_rules.includes("jsx-inline-style")' || fail "a rule that ran clean must be listed as passed"
q '!r.passed_rules.includes("ts-zod-status-type-should-enum")' || fail "a rule that never ran is listed as passed"
grep -q . "$T/err" && fail "unexpected stderr: $(cat "$T/err")"
LINT_STRICT=1 scan; [ $? -eq 1 ] || fail "LINT_STRICT=1 must exit 1 on violations"

scan missing.ts; [ $? -eq 2 ] || fail "a missing file must exit 2"
grep -q 'missing.ts' "$T/err" || fail "missing file not reported"
scan missing.ts user-service.ts || fail "one missing file must not discard the rest"
q 'r.errors.length===1 && r.summary.total_violations>0' || fail "errors[] not filled"

printf 'sleep 0\nexit 3\n' > "$L/rules/zz-broken.sh"; chmod +x "$L/rules/zz-broken.sh"
scan user-service.ts
q 'r.errors.some(e=>e.includes("zz-broken")) && !r.passed_rules.includes("zz-broken")' || fail "a crashed rule must be an error, not passed"
rm "$L/rules/zz-broken.sh"

mkdir -p "$L/local/rules"; printf 'printf "my-rule\\t%%s\\t1\\tx\\n" "$1"\n' > "$L/local/rules/my-rule.sh"; chmod +x "$L/local/rules/my-rule.sh"
echo '{"my-rule":{"severity":"warning","message":"local"}}' > "$L/local/rule-registry.json"
scan user-service.ts
q 'r.violations.some(v=>v.rule==="my-rule" && v.message==="local")' || fail "local rules not loaded"

name='$(touch PWNED).ts'; printf 'const a: any = 1\n' > "$name"
git add -A && git -c user.name=t -c user.email=t@t commit -qm x
scan "$name"
[ ! -e PWNED ] || fail "file name executed by git blame"
q 'r.violations.some(v=>v.violations.some(x=>x.blame))' || fail "blame missing"

printf 'const a: any = 1\n' > "café-order.ts"
scan; q 'r.violations.some(v=>v.violations.some(x=>x.file==="café-order.ts"))' || fail "non-ASCII file name skipped in diff mode"

mkdir -p components api
printf 'function A() {\n  const apiClient = new ApiClient();\n}\n' > components/a.tsx
printf 'console.log(1)\n' > api/og.tsx
scan components/a.tsx api/og.tsx
q 'r.violations.some(v=>v.rule==="frontend-api-client-in-component-body")' || fail "relative components/ path not scanned"
q '!r.violations.some(v=>v.rule==="frontend-no-console-log")' || fail "relative api/ path not excluded"

mkdir -p packages/shared/src
printf 'export const OLD_ONE = 1\n' > packages/shared/src/c.ts; printf 'const NEW_ONE = 2\n' > app.ts
scan app.ts
printf 'export const NEW_ONE = 2\n' >> packages/shared/src/c.ts
scan app.ts; q 'r.violations.some(v=>v.rule==="shared-constant-maybe-redefined-candidate")' || fail "a newly exported shared constant is not seen"

# a rule that cannot take every file in one run stands in for one that hits the time limit
printf '[ $# -le 50 ]\n' > "$L/rules/zz-batch.sh" # also not executable: it must run anyway
many=(); for ((i = 0; i < 120; i++)); do : > "m$i.ts"; many+=("m$i.ts"); done
scan "${many[@]}"
q 'r.passed_rules.includes("zz-batch")' || fail "files not split into batches, or a rule without the exec bit skipped"
rm "$L/rules/zz-batch.sh"

mkdir "$T/my repo" && cp user-service.ts "$T/my repo/" && printf 'const a: any = 1\n' > "$T/my repo/a b.ts"
git -C "$T/my repo" init -q && git -C "$T/my repo" add .
JOBQ_ACTIVE=1 bash "$L/measure-noise.sh" --scope "$T/my repo" --level high > "$T/noise" 2>&1 || fail "measure-noise failed: $(cat "$T/noise")"
grep -q ts-no-any-unknown "$T/noise" || fail "measure-noise loses paths with spaces"

cd "$T" && rm -rf .git; mkdir nogit && cd nogit || fail cd
GIT_CEILING_DIRECTORIES="$T" scan; [ $? -eq 2 ] || fail "no git and no arguments must exit 2"
echo "PASS  run.sh"
