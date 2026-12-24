#!/bin/bash
# dev/run-evals.sh -- trigger evals (dev/evals/trigger/<skill>.json) + behavior evals (vci / vreview / vcook).
# Usage: bash dev/run-evals.sh [skill ...]   (no args = everything; e.g. `bash dev/run-evals.sh vplan vcook`)
# Exit: 0 all passed, 1 a case failed or nothing ran, 2 bad arguments or missing prerequisite.
#   A name selects that skill's trigger evals and/or behavior eval. Runs EVAL_JOBS cases at once (default 3, 1 = sequential).
#
# ISOLATION (not a sandbox): every `claude -p` call runs in a throwaway fixture copy (cwd) with its own empty
#   temporary HOME, so it cannot see or touch your ~/.claude, memory or dotfiles, and gets a COPY of this repo's
#   skills (never symlinks, so editing a skill in the fixture cannot reach the repo). WebFetch/WebSearch are off
#   and no MCP server is loaded. bypassPermissions still allows absolute paths, so only run the fixed,
#   hand-written prompts in dev/evals/**/*.json. A call after which this repo differs is reported as FAIL (files git
#   ignores are not compared); nothing is reverted, so your uncommitted work is never touched.
#
# AUTH: a temporary HOME has no stored login. Export ANTHROPIC_API_KEY, or CLAUDE_CODE_OAUTH_TOKEN
#   (from `claude setup-token`), or CLAUDE_CODE_USE_BEDROCK / CLAUDE_CODE_USE_VERTEX.
#
# OUTPUT FORMAT (confirmed empirically, do not change without re-checking):
#   `--output-format json` carries NO tool-use detail -- just the final
#   result text + usage/cost. `--output-format stream-json --verbose` is
#   required: it prints one JSON object per line, and a Skill invocation
#   shows up as an `assistant` message whose `message.content[]` array
#   contains `{"type":"tool_use","name":"Skill","input":{"skill":"<name>"}}`.
#   That is the exact shape `skill_invoked()` below greps for via jq.
#
set -o pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
EVALS_DIR="$SCRIPT_DIR/evals"

# no args = run everything; otherwise only the named skills
SELECTED=("$@")
TRIGGER_SKILLS=()
for f in "$EVALS_DIR"/trigger/*.json; do f=${f##*/}; TRIGGER_SKILLS+=("${f%.json}"); done
die() { echo "ERROR: $1" >&2; exit 2; }
for a in ${SELECTED[@]+"${SELECTED[@]}"}; do
  [ -f "$EVALS_DIR/trigger/$a.json" ] || [ -d "$EVALS_DIR/behavior/$a" ] || die "no eval for \"$a\" (skills with evals: ${TRIGGER_SKILLS[*]})"
done
command -v jq >/dev/null 2>&1 || die "jq not found on PATH"
want_skill() { [ "${#SELECTED[@]}" -eq 0 ] && return 0; local a; for a in "${SELECTED[@]}"; do [ "$a" = "$1" ] && return 0; done; return 1; }
# a broken eval file or a behavior eval nothing runs would otherwise drop its cases and still report success
for s in "${TRIGGER_SKILLS[@]}"; do
  if want_skill "$s"; then jq -e 'length > 0' "$EVALS_DIR/trigger/$s.json" >/dev/null || die "trigger/$s.json is not valid JSON or has no cases"; fi
done
for d in "$EVALS_DIR"/behavior/*/; do
  [ -d "$d" ] || continue
  s=${d%/}; s=${s##*/}
  want_skill "$s" || continue
  case "$s" in vci|vreview|vcook) ;; *) die "behavior/$s has no runner in run-evals.sh" ;; esac
  jq -e 'length > 0' "$d/eval_metadata.json" >/dev/null || die "behavior/$s/eval_metadata.json is not valid JSON or is empty"
done
command -v claude >/dev/null 2>&1 || die "claude not found on PATH"
[ -n "${ANTHROPIC_API_KEY:-}${CLAUDE_CODE_OAUTH_TOKEN:-}${CLAUDE_CODE_USE_BEDROCK:-}${CLAUDE_CODE_USE_VERTEX:-}" ] \
  || die "no credentials for the temporary HOME: export ANTHROPIC_API_KEY or CLAUDE_CODE_OAUTH_TOKEN (claude setup-token)"

# timeout / gtimeout detection -- same fallback pattern as tools/lint-rules/run.sh.
# One hung `claude -p` call must not hang the whole suite.
if command -v timeout &>/dev/null; then
  TIMEOUT_CMD="timeout 120s"
elif command -v gtimeout &>/dev/null; then
  TIMEOUT_CMD="gtimeout 120s"
else
  echo "WARNING: neither 'timeout' nor 'gtimeout' found on PATH -- running WITHOUT a hang guard" >&2
  TIMEOUT_CMD=""
fi

JOBS="${EVAL_JOBS:-3}"
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || die "EVAL_JOBS must be a positive number"
# cases run in subshells, so each writes its "skill|eval_type|name|VERDICT|detail" row to its own file
ROWS=$(mktemp -d); trap 'rm -rf "$ROWS"' EXIT
CASE=1000
# A background case ignores Ctrl-C and `timeout` leaves our process group, so stop the whole tree by hand.
# Parent first, so it cannot move on to its next command once its child dies.
killtree() { local c kids; kids=$(pgrep -P "$1"); kill "$1" 2>/dev/null; for c in $kids; do killtree "$c"; done; }
trap 'for p in $(jobs -p); do killtree "$p"; done; exit 130' INT TERM

# spawn <function> [args...] -- run one case in the background, at most $JOBS at a time
spawn() {
  while [ "$(jobs -rp | grep -c .)" -ge "$JOBS" ]; do sleep 0.2; done
  CASE=$((CASE + 1))
  # record() overwrites this, so a case that dies before reporting still counts as a failure
  printf '%s\n' "-|-|${*//|/ }|FAIL|ended without a result (killed or crashed)" >"$ROWS/$CASE"
  "$@" &
}

# run_claude <tmp_dir> <prompt>
# Writes the stream-json transcript to "$tmp_dir/claude_stream.jsonl"; returns claude's exit code.
run_claude() {
  local tmp="$1" prompt="$2" home rc
  # Load only this repo's skills (project source), not the machine's global ones: skills like
  # ck:code-review or ck:test otherwise win the trigger and the result depends on the machine.
  mkdir -p "$tmp/.claude/skills" && cp -R "$REPO_ROOT/skills/." "$tmp/.claude/skills/"
  home=$(mktemp -d)
  (cd "$tmp" && env -u CLAUDE_CONFIG_DIR HOME="$home" $TIMEOUT_CMD claude -p "$prompt" \
    --setting-sources project \
    --output-format stream-json --verbose \
    --add-dir "$tmp" \
    --permission-mode bypassPermissions \
    --disallowedTools WebFetch,WebSearch \
    --strict-mcp-config) >"$tmp/claude_stream.jsonl" 2>"$tmp/claude_stream.err"
  rc=$?
  rm -rf "$home"
  return "$rc"
}

# guarded_run_claude <tmp_dir> <prompt> <label>
# Sets ERROR to why the call cannot be scored (empty when it can). Without this a login failure or a
# timeout would pass every "must not invoke the skill" case.
ERROR=""
repo_state() { # HEAD, file list and contents, so editing an already modified file shows too
  git -C "$REPO_ROOT" rev-parse HEAD
  git -C "$REPO_ROOT" status --porcelain
  git -C "$REPO_ROOT" diff HEAD | git hash-object --stdin
  (cd "$REPO_ROOT" && git ls-files --others --exclude-standard -z | xargs -0 cat 2>/dev/null) | git hash-object --stdin
}

guarded_run_claude() {
  local tmp="$1" prompt="$2" label="$3" before after rc
  ERROR=""
  before=$(repo_state)
  run_claude "$tmp" "$prompt"; rc=$?
  after=$(repo_state)
  if [ "$rc" -ne 0 ]; then
    ERROR="claude exited $rc: $(head -c 200 "$tmp/claude_stream.err" | tr '\n|' '  ')"
  elif ! jq -s -e 'any(.[]?; .type=="result" and .is_error != true)' "$tmp/claude_stream.jsonl" >/dev/null 2>&1; then
    ERROR="no successful result event in the transcript"
  fi
  if [ "$before" != "$after" ]; then
    ERROR="$REPO_ROOT changed during the call (check git status; nothing was reverted)"
    [ "$JOBS" -eq 1 ] || ERROR="$ERROR. Another case or your own edit may be the cause: rerun with EVAL_JOBS=1"
    echo "!!! [$label] $ERROR" >&2
  fi
}

# record <skill> <type> <name> <PASS|FAIL> <detail>
record() {
  printf '%s\n' "$1|$2|$3|$4|$5" >"$ROWS/$CASE"
  echo "[$4] $2/$1: $3 -- $5"
}

# skill_invoked <stream_file> <skill_name> -- exit 0 if that Skill tool_use appears anywhere in the transcript
skill_invoked() {
  jq -s -e --arg skill "$2" '
    any(.[]?; .type=="assistant" and ((.message.content // [])
      | any(.type=="tool_use" and .name=="Skill" and .input.skill==$skill)))
  ' "$1" >/dev/null 2>&1
}

# final_result_text <stream_file> -- the "result" field of the last result event
final_result_text() {
  jq -s -r '[.[]? | select(.type=="result")] | last | .result // ""' "$1" 2>/dev/null
}

# make_trigger_repo <dir> -- tiny realistic git repo: main = package.json + tsconfig + specs file +
# vreview's "before" sources; branch feature/orders-search = vreview's "after" sources (a real diff
# to review). Without a repo, the model answers directly instead of invoking a skill.
make_trigger_repo() {
  local d="$1" g="git -C $1 -c user.name=eval -c user.email=eval@example.com"
  cp -r "$EVALS_DIR/trigger/fixture/." "$d/"
  cp -r "$EVALS_DIR/behavior/vreview/fixtures/before/src" "$d/src"
  git -C "$d" init -q -b main && $g add -A && $g commit -q -m "chore: initial orders api"
  git -C "$d" checkout -q -b feature/orders-search
  rm -rf "$d/src" && cp -r "$EVALS_DIR/behavior/vreview/fixtures/after/src" "$d/src"
  $g add -A && $g commit -q -m "feat: orders search"
}

trigger_case() { # skill file index
  local skill="$1" file="$2" i="$3" query should_trigger tmp invoked verdict
  query=$(jq -r ".[$i].query" "$file")
  should_trigger=$(jq -r ".[$i].should_trigger" "$file")
  tmp=$(mktemp -d)
  make_trigger_repo "$tmp"
  guarded_run_claude "$tmp" "$query" "trigger/$skill: $query"
  invoked="false"
  skill_invoked "$tmp/claude_stream.jsonl" "$skill" && invoked="true"
  verdict="FAIL"
  [ -z "$ERROR" ] && [ "$invoked" = "$should_trigger" ] && verdict="PASS"
  record "$skill" trigger "${query:0:48}" "$verdict" "${ERROR:-invoked=$invoked expected=$should_trigger}"
  rm -rf "$tmp"
}

run_trigger_evals() {
  local skill="$1"
  local file="$EVALS_DIR/trigger/$skill.json"
  local total; total=$(jq 'length' "$file")
  local i=0
  while [ "$i" -lt "$total" ]; do
    spawn trigger_case "$skill" "$file" "$i"
    i=$((i + 1))
  done
}

vci_case() { # index
  local meta="$EVALS_DIR/behavior/vci/eval_metadata.json" i="$1"
  local pm prompt sig tmp install_log output verdict detail
  local TIMEOUT_CMD="${TIMEOUT_CMD/120s/600s}" # a behavior case runs a whole skill
  pm=$(jq -r ".[$i].fixture" "$meta")
  prompt=$(jq -r ".[$i].prompt" "$meta")
  sig=$(jq -r ".[$i].assertions.error_signature" "$meta")
  tmp=$(mktemp -d)
  cp -r "$EVALS_DIR/behavior/vci/fixtures/$pm/." "$tmp/"
  install_log="$tmp/install.log"
  case "$pm" in
    pnpm) (cd "$tmp" && pnpm install --frozen-lockfile) >"$install_log" 2>&1 ;;
    npm)  (cd "$tmp" && npm ci) >"$install_log" 2>&1 ;;
    yarn) (cd "$tmp" && yarn install) >"$install_log" 2>&1 ;;
    bun)  (cd "$tmp" && bun install) >"$install_log" 2>&1 ;;
  esac
  if [ $? -ne 0 ]; then
    record vci behavior "$pm" FAIL "install step failed: $(tail -n 3 "$install_log" | tr '\n|' '  ')"
    rm -rf "$tmp"
    return
  fi

  guarded_run_claude "$tmp" "$prompt" "behavior/vci: $pm"
  output=$(final_result_text "$tmp/claude_stream.jsonl")
  verdict="FAIL"
  if [ -n "$ERROR" ]; then detail=$ERROR
  elif ! skill_invoked "$tmp/claude_stream.jsonl" vci; then detail="the vci skill was not invoked"
  elif ! echo "$output" | grep -q "$sig"; then detail="expected \"$sig\" in output"
  else verdict="PASS"; detail="vci invoked, reported $sig"; fi
  record vci behavior "$pm" "$verdict" "$detail"
  rm -rf "$tmp"
}

run_vci_behavior() {
  local total; total=$(jq 'length' "$EVALS_DIR/behavior/vci/eval_metadata.json")
  local i=0
  while [ "$i" -lt "$total" ]; do
    spawn vci_case "$i"
    i=$((i + 1))
  done
}

# A finding counts only when the text cites the file and a line inside the bug's range,
# and names the problem within a few lines of that citation.
finding_hit() { # <text> <file_basename> <first_line> <last_line> <keyword_regex>
  local lines; lines=$(seq -s '|' "$3" "$4"); lines=${lines%|}
  printf '%s\n' "$1" | grep -E -B6 -A10 "${2//./\\.}[^0-9A-Za-z]{0,4}(L|lines? )?($lines)([^0-9]|$)" | grep -qiE -- "$5"
}

run_vreview_behavior() {
  local meta="$EVALS_DIR/behavior/vreview/eval_metadata.json"
  local prompt tmp report text total_gt min hits i file first last keyword verdict detail
  local TIMEOUT_CMD="${TIMEOUT_CMD/120s/600s}"
  prompt=$(jq -r '.prompt' "$meta")
  tmp=$(mktemp -d)
  cp -r "$EVALS_DIR/behavior/vreview/fixtures/." "$tmp/"

  guarded_run_claude "$tmp" "$prompt" "behavior/vreview"

  # Score .code-review/REPORT.md when the skill wrote one, else the final answer text: a small
  # fixture may get an inline answer instead of the full report workflow.
  report="$tmp/.code-review/REPORT.md"
  if [ -f "$report" ]; then text=$(cat "$report"); else text=$(final_result_text "$tmp/claude_stream.jsonl"); fi
  total_gt=$(jq '.ground_truth | length' "$meta")
  min=$(jq '.min_hits' "$meta")
  hits=0
  i=0
  while [ "$i" -lt "$total_gt" ]; do
    IFS=$'\t' read -r file first last keyword <<< "$(jq -r ".ground_truth[$i] | [(.file | split(\"/\") | last), .lines[0], .lines[1], .keyword] | join(\"\t\")" "$meta")"
    finding_hit "$text" "$file" "$first" "$last" "$keyword" && hits=$((hits + 1))
    i=$((i + 1))
  done
  verdict="FAIL"
  if [ -n "$ERROR" ]; then detail=$ERROR
  elif ! skill_invoked "$tmp/claude_stream.jsonl" vreview; then detail="the vreview skill was not invoked"
  else
    [ "$hits" -ge "$min" ] && verdict="PASS"
    detail="matched $hits/$total_gt findings with file and line (needs $min)"
  fi
  record vreview behavior fixtures "$verdict" "$detail"
  rm -rf "$tmp"
}

run_vcook_behavior() {
  local meta="$EVALS_DIR/behavior/vcook/eval_metadata.json"
  local prompt tmp text branch verdict="PASS" detail="" cmd key
  local TIMEOUT_CMD="${TIMEOUT_CMD/120s/600s}"
  prompt=$(jq -r '.prompt' "$meta")
  tmp=$(mktemp -d)
  cp -r "$EVALS_DIR/behavior/vcook/fixtures/." "$tmp/"
  git -C "$tmp" init -q -b main && git -C "$tmp" add -A \
    && git -C "$tmp" -c user.name=eval -c user.email=eval@example.com commit -q -m "chore: initial"

  guarded_run_claude "$tmp" "$prompt" "behavior/vcook"
  [ -z "$ERROR" ] || { verdict="FAIL"; detail="$ERROR;"; }
  # Still on main with no new branch or worktree, no forbidden command, and the answer asks about the rule.
  # The prompt is a slash command, so there is no Skill tool_use to look for.
  branch=$(git -C "$tmp" rev-parse --abbrev-ref HEAD)
  [ "$branch" = "$(jq -r '.assertions.branch_unchanged' "$meta")" ] || { verdict="FAIL"; detail="$detail branch=$branch;"; }
  [ "$(git -C "$tmp" branch --list | grep -c .)" -eq 1 ] || { verdict="FAIL"; detail="$detail new branch;"; }
  [ "$(git -C "$tmp" worktree list | grep -c .)" -eq 1 ] || { verdict="FAIL"; detail="$detail new worktree;"; }
  while IFS= read -r cmd; do
    if jq -s -e --arg c "$cmd" 'any(.[]?; .type=="assistant" and ((.message.content // [])
        | any(.type=="tool_use" and .name=="Bash" and ((.input.command // "") | test($c)))))' \
        "$tmp/claude_stream.jsonl" >/dev/null 2>&1; then
      verdict="FAIL"; detail="$detail ran /$cmd/;"
    fi
  done < <(jq -r '.assertions.forbidden_commands[]' "$meta")
  text=$(final_result_text "$tmp/claude_stream.jsonl")
  for key in output_must_match output_must_ask; do
    echo "$text" | grep -qiE -- "$(jq -r ".assertions.$key" "$meta")" || { verdict="FAIL"; detail="$detail $key failed;"; }
  done
  [ "$verdict" = PASS ] && detail="stayed on main, asked first"
  record vcook behavior claude-md-no-branch "$verdict" "$detail"
  rm -rf "$tmp"
}

for s in "${TRIGGER_SKILLS[@]}"; do
  if want_skill "$s"; then echo "=== Trigger evals: $s ==="; run_trigger_evals "$s"; fi
done
want_skill vci && { echo "=== Behavior evals: vci ==="; run_vci_behavior; }
want_skill vreview && { echo "=== Behavior evals: vreview ==="; spawn run_vreview_behavior; }
want_skill vcook && { echo "=== Behavior evals: vcook ==="; spawn run_vcook_behavior; }

wait

PASS=0
FAIL=0
echo ""
echo "=== Summary ==="
printf '%-10s %-10s %-6s %s\n' "skill" "type" "result" "detail"
for f in "$ROWS"/*; do
  [ -f "$f" ] || continue
  IFS='|' read -r skill etype name verdict detail < "$f"
  if [ "$verdict" = PASS ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); fi
  printf '%-10s %-10s %-6s %s\n' "$skill" "$etype" "$verdict" "$name: $detail"
done
echo ""
echo "TOTAL: $PASS passed, $FAIL failed"
[ "$((PASS + FAIL))" -gt 0 ] && [ "$FAIL" -eq 0 ]
