#!/usr/bin/env bash
# Failure paths of run-evals.sh, with a fake `claude` on PATH: nothing is billed. Usage: dev/test-run-evals.sh
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export HOME="$T/home"; mkdir -p "$HOME" "$T/bin"
# run on a committed copy so the runner's "repo changed" check is deterministic
R="$T/repo"; mkdir "$R" && cp -R "$ROOT/dev" "$ROOT/tools" "$ROOT/skills" "$R/"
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
  edit) echo more >>"$FAKE_REPO/dev/check-skills.sh"; result "done" ;;
  killed) # one call takes down its whole case: climb to the child of the runner
    if mkdir "$FAKE_LOG.killed" 2>/dev/null; then
      up() { ps -o ppid= -p "$1" | tr -d ' '; }
      p=$PPID; while ps -o args= -p "$(up "$(up "$p")")" | grep -q 'dev/run-evals\.sh'; do p=$(up "$p"); done
      kill -9 "$p"
    fi
    result "done" ;;
  count) mkdir "$FAKE_LOG.run.$$"; ls -d "$FAKE_LOG".run.* | grep -c . >>"$FAKE_LOG.max"; sleep 1; rmdir "$FAKE_LOG.run.$$"; result "done" ;;
  hang) echo $$ >>"$FAKE_LOG.pids"; exec sleep 30 ;;
esac
FAKE
chmod +x "$T/bin/claude"
export PATH="$T/bin:$PATH" FAKE_LOG="$T/log" FAKE_REPO="$R" ANTHROPIC_API_KEY=fake
ev() { FAKE_MODE=$1; export FAKE_MODE; shift; bash "$R/dev/run-evals.sh" "$@" >"$T/out" 2>&1; }

# vrollback only has "must not invoke" cases: every broken call used to pass them
for mode in crash silent iserror; do
  ev "$mode" vrollback; [ $? -eq 1 ] && grep -q 'TOTAL: 0 passed' "$T/out" || fail "$mode must fail every case"
done
ev quiet vrollback || fail "a working call with no skill must pass"
grep -q "^$HOME\$" "$T/log.home" && fail "claude ran with the caller's HOME"
[ ! -e "$T/log.link" ] || fail "skills must be copied, not linked"
ev dirty vrollback; [ $? -eq 1 ] && grep -q 'EVAL_JOBS=1' "$T/out" || fail "a change to the repo must fail the case and say how to find the cause"
[ -e "$R/leak" ] || fail "the runner must not revert anything"
rm "$R/leak"
echo already >>"$R/dev/check-skills.sh"
ev edit vrollback; [ $? -eq 1 ] && grep -q 'changed during the call' "$T/out" || fail "editing an already modified file must fail the case"
git -C "$R" checkout -q dev/check-skills.sh
cp "$R/dev/evals/trigger/vrollback.json" "$T/vrollback.json"
for broken in '[{},]' '[]'; do
  echo "$broken" >"$R/dev/evals/trigger/vrollback.json"
  ev quiet vrollback; [ $? -eq 2 ] || fail "eval file $broken must exit 2"
done
cp "$T/vrollback.json" "$R/dev/evals/trigger/vrollback.json"
mkdir "$R/dev/evals/behavior/vrollback"
ev quiet vrollback; [ $? -eq 2 ] && grep -q 'no runner' "$T/out" || fail "a behavior eval without a runner must exit 2"
rmdir "$R/dev/evals/behavior/vrollback"
ev killed vrollback; [ $? -eq 1 ] && grep -q 'ended without a result' "$T/out" && grep -q 'TOTAL: 3 passed, 1 failed' "$T/out" || fail "a killed case must count as a failure"
for n in 1 2; do
  : >"$T/log.max"; EVAL_JOBS=$n ev count vrollback || fail "EVAL_JOBS=$n run"
  [ "$(sort -n "$T/log.max" | tail -n 1)" -eq "$n" ] || fail "EVAL_JOBS=$n must run $n cases at once"
done
FAKE_MODE=hang bash "$R/dev/run-evals.sh" vrollback >"$T/out" 2>&1 & runner=$!
for _ in $(seq 100); do [ "$(grep -c . "$T/log.pids" 2>/dev/null)" = 3 ] && break; sleep 0.1; done
kill "$runner"; wait "$runner"; sleep 0.5
for p in $(cat "$T/log.pids"); do kill -0 "$p" 2>/dev/null && { kill $(cat "$T/log.pids") 2>/dev/null; fail "stopping the runner left claude running"; }; done

# `ev report vreview` also runs the vreview trigger cases, so assert on the behavior line only
FAKE_TEXT='orgId is mentioned here, nothing else' ev report vreview; grep -q '\[FAIL\] behavior/vreview.*matched 0/3' "$T/out" || fail "one loose word must not pass vreview"
FAKE_TEXT=$'`after/src/orders-service.ts:7` SQL injection\n\n\n\n\n\n\n\n\n\n\n\nafter/src/orders-service.ts:23 N+1 query' ev report vreview; grep -q '\[PASS\] behavior/vreview.*matched 2/3' "$T/out" || fail "two located findings must pass"

ev quiet nosuchskill; [ $? -eq 2 ] || fail "unknown skill name must exit 2"
env -u ANTHROPIC_API_KEY -u CLAUDE_CODE_OAUTH_TOKEN -u CLAUDE_CODE_USE_BEDROCK -u CLAUDE_CODE_USE_VERTEX bash "$R/dev/run-evals.sh" vrollback >"$T/out" 2>&1
[ $? -eq 2 ] || fail "missing credentials must exit 2"
mkdir "$T/nojq" && for c in bash dirname git claude; do ln -s "$(command -v $c)" "$T/nojq/$c"; done
PATH="$T/nojq" bash "$R/dev/run-evals.sh" vrollback >"$T/out" 2>&1; [ $? -eq 2 ] && grep -q 'jq not found' "$T/out" || fail "missing jq must exit 2"
echo "PASS test-run-evals"
