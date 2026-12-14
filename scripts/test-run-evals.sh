#!/usr/bin/env bash
# Failure paths of run-evals.sh, with a fake `claude` on PATH: nothing is billed. Usage: scripts/test-run-evals.sh
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export HOME="$T/home"; mkdir -p "$HOME" "$T/bin"
# run on a committed copy so the runner's "repo changed" check is deterministic
R="$T/repo"; mkdir "$R" && cp -R "$ROOT/scripts" "$ROOT/evals" "$ROOT/skills" "$R/"
git -C "$R" init -q && git -C "$R" add -A && git -C "$R" -c user.name=t -c user.email=t@t commit -qm x
fail() { echo "FAIL: $*"; tail -n 8 "$T/out"; exit 1; }
cat > "$T/bin/claude" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$HOME" >> "$FAKE_LOG.home"
[ -L .claude/skills/vcook ] && echo symlink >> "$FAKE_LOG.link"
skill() { printf '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Skill","input":{"skill":"%s"}}]}}\n' "$1"; }
result() { jq -nc --arg r "$1" --argjson e "${2:-false}" '{type:"result",result:$r,is_error:$e}'; }
case "$FAKE_MODE" in
  crash) echo "not logged in" >&2; exit 1 ;;
  silent) : ;;
  iserror) result "rate limited" true ;;
  quiet) result "done" ;;
  report) skill vreview; result "$FAKE_TEXT" ;;
  dirty) touch "$FAKE_REPO/leak"; result "done" ;;
esac
FAKE
chmod +x "$T/bin/claude"
export PATH="$T/bin:$PATH" FAKE_LOG="$T/log" FAKE_REPO="$R" ANTHROPIC_API_KEY=fake
ev() { FAKE_MODE=$1; export FAKE_MODE; shift; bash "$R/scripts/run-evals.sh" "$@" >"$T/out" 2>&1; }

# vrollback only has "must not invoke" cases: every broken call used to pass them
for mode in crash silent iserror; do
  ev "$mode" vrollback; [ $? -eq 1 ] && grep -q 'TOTAL: 0 passed' "$T/out" || fail "$mode must fail every case"
done
ev quiet vrollback || fail "a working call with no skill must pass"
grep -q "^$HOME\$" "$T/log.home" && fail "claude ran with the caller's HOME"
[ ! -e "$T/log.link" ] || fail "skills must be copied, not linked"
ev dirty vrollback; [ $? -eq 1 ] || fail "a change to the repo must fail the case"
[ -e "$R/leak" ] || fail "the runner must not revert anything"
rm "$R/leak"

# `ev report vreview` also runs the vreview trigger cases, so assert on the behavior line only
FAKE_TEXT='orgId is mentioned here, nothing else' ev report vreview; grep -q '\[FAIL\] behavior/vreview.*matched 0/3' "$T/out" || fail "one loose word must not pass vreview"
FAKE_TEXT=$'`after/src/orders-service.ts:7` SQL injection\n\n\n\n\n\n\n\n\n\n\n\nafter/src/orders-service.ts:23 N+1 query' ev report vreview; grep -q '\[PASS\] behavior/vreview.*matched 2/3' "$T/out" || fail "two located findings must pass"

ev quiet nosuchskill; [ $? -eq 2 ] || fail "unknown skill name must exit 2"
env -u ANTHROPIC_API_KEY -u CLAUDE_CODE_OAUTH_TOKEN -u CLAUDE_CODE_USE_BEDROCK -u CLAUDE_CODE_USE_VERTEX bash "$R/scripts/run-evals.sh" vrollback >"$T/out" 2>&1
[ $? -eq 2 ] || fail "missing credentials must exit 2"
mkdir "$T/nojq" && for c in bash dirname git claude; do ln -s "$(command -v $c)" "$T/nojq/$c"; done
PATH="$T/nojq" bash "$R/scripts/run-evals.sh" vrollback >"$T/out" 2>&1; [ $? -eq 2 ] && grep -q 'jq not found' "$T/out" || fail "missing jq must exit 2"
echo "PASS test-run-evals"
