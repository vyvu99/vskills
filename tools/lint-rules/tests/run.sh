#!/usr/bin/env bash
# Fixture tests for every rule in rules/ (and local/rules/ when present).
#
# tests/<rule-id>/ holds fixtures whose path relative to that folder starts with
# "bad" (each must give >=1 hit) or "good" (each must give 0 hits). A rule with
# no bad fixture fails the run: a rule that can never fire looks exactly like a
# passing one. The registry scope is checked against the bad paths too, because
# run.sh drops files that do not match it before the rule ever sees them.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$SCRIPT_DIR/.."
FAIL=0; CHECKED=0; JOBS="${LINT_JOBS:-4}"
OUT=$(mktemp -d); trap 'rm -rf "$OUT" "$OUT".err.*' EXIT

fail() { echo "FAIL  $1"; FAIL=1; }

# Commented-out code must never be reported. The listed rules are exempt: they judge the path,
# or are security rules that still match raw lines.
check_commented() { # script root file rule
  local copy hits
  case "$4" in ts-no-index-ts|be-*|backend-email-header-template-injection|dev-bypass-no-prod-guard) return ;; esac
  copy=$(mktemp -d); cp -R "$2/." "$copy/"
  sed 's|^|// |' "$2/$3" > "$copy/$3"
  hits=$(cd "$copy" && bash "$1" "$3")
  [ -z "$hits" ] || fail "$4: hit on commented-out $3"
  if ! grep -qF '*/' "$2/$3"; then
    { echo '/*'; cat "$2/$3"; echo '*/'; } > "$copy/$3"
    hits=$(cd "$copy" && bash "$1" "$3")
    [ -z "$hits" ] || fail "$4: hit on block-commented $3"
  fi
  rm -rf "$copy"
}

check_rule() { # script tests_dir scopes
  local script="$1" tests_dir="$2" scopes="$3" rule dir f hits bad=0 scope root sandbox=""
  rule="$(basename "$script" .sh)"; dir="$tests_dir/$rule"
  scope=$(awk -F'\t' -v id="$rule" '$1 == id { print $2 }' <<< "$scopes")
  [ -d "$dir" ] || { fail "$rule: no fixtures in $dir"; return; }
  root="$dir"; sandbox_err="$OUT.err.$rule"
    if [ "$rule" = shared-constant-maybe-redefined-candidate ]; then
      # this rule reads packages/shared from the git toplevel, so it needs a throwaway repo
      sandbox=$(mktemp -d); git -C "$sandbox" init -q; mkdir -p "$sandbox/packages/shared/src"
      cp "$dir/shared-constants.ts" "$sandbox/packages/shared/src/constants.ts"
      cp "$dir"/bad* "$dir"/good* "$sandbox/"; root="$sandbox"
    fi
    while IFS= read -r f; do
      f="${f#./}"
      hits=$(cd "$root" && bash "$script" "$f" 2>"$sandbox_err") || fail "$rule: exit $? on $f"
      [ -s "$sandbox_err" ] && fail "$rule: stderr on $f: $(head -n 1 "$sandbox_err")"
      hits=$(grep -c . <<< "$hits")
      case "$f" in
        bad*) bad=1
          [ "$hits" -ge 1 ] || fail "$rule: no hit on $f"
          [ -z "$scope" ] || grep -qE -- "$scope" <<< "$f" || fail "$rule: registry scope $scope drops $f"
          check_commented "$script" "$root" "$f" "$rule" ;;
        good*) [ "$hits" -eq 0 ] || fail "$rule: $hits hit(s) on $f" ;;
      esac
    done < <(cd "$root" && find . -type f)
    [ "$bad" -eq 1 ] || fail "$rule: no bad fixture"
    [ -z "$sandbox" ] || rm -rf "$sandbox"
}

run_set() { # rules_dir tests_dir registry
  local rules_dir="$1" tests_dir="$2" registry="$3" scopes scripts i w
  scopes=$(node -e 'const r=require(process.argv[1]);for(const k in r)console.log(k+"\t"+(r[k].scope||""))' "$registry") || { fail "cannot read $registry"; return; }
  scripts=("$rules_dir"/*.sh)
  for ((w = 0; w < JOBS; w++)); do
    for ((i = w; i < ${#scripts[@]}; i += JOBS)); do
      check_rule "${scripts[i]}" "$tests_dir" "$scopes" > "$OUT/$((10000 + i))"
    done &
  done
  wait
  CHECKED=$((CHECKED + ${#scripts[@]}))
  # fail() runs in a child process, so read the result from a file
  for f in "$OUT"/*; do [ -s "$f" ] && { cat "$f"; FAIL=1; }; done
  rm -f "$OUT"/*
}

run_set "$ROOT/rules" "$SCRIPT_DIR" "$ROOT/config/rule-registry.json"
[ -d "$ROOT/local/rules" ] && run_set "$ROOT/local/rules" "$ROOT/local/tests" "$ROOT/local/rule-registry.json"

# the runner itself (scope, missing files, untracked files, exit codes)
bash "$SCRIPT_DIR/runner.sh" || FAIL=1

[ "$FAIL" -eq 0 ] && echo "PASS: lint-rules ($CHECKED rules)"
exit $FAIL
