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
FAIL=0; CHECKED=0

fail() { echo "FAIL  $1"; FAIL=1; }

run_set() { # rules_dir tests_dir registry
  local rules_dir="$1" tests_dir="$2" registry="$3" script rule dir f hits bad scope root sandbox
  local scopes
  scopes=$(node -e 'const r=require(process.argv[1]);for(const k in r)console.log(k+"\t"+(r[k].scope||""))' "$registry") || { fail "cannot read $registry"; return; }
  for script in "$rules_dir"/*.sh; do
    rule="$(basename "$script" .sh)"; dir="$tests_dir/$rule"; bad=0; CHECKED=$((CHECKED + 1))
    scope=$(awk -F'\t' -v id="$rule" '$1 == id { print $2 }' <<< "$scopes")
    [ -d "$dir" ] || { fail "$rule: no fixtures in $dir"; continue; }
    root="$dir"; sandbox=""
    if [ "$rule" = shared-constant-maybe-redefined-candidate ]; then
      # this rule reads packages/shared from the git toplevel, so it needs a throwaway repo
      sandbox=$(mktemp -d); git -C "$sandbox" init -q; mkdir -p "$sandbox/packages/shared/src"
      cp "$dir/shared-constants.ts" "$sandbox/packages/shared/src/constants.ts"
      cp "$dir"/bad* "$dir"/good* "$sandbox/"; root="$sandbox"
    fi
    while IFS= read -r f; do
      f="${f#./}"
      hits=$(cd "$root" && bash "$script" "$f") || fail "$rule: exit $? on $f"
      hits=$(grep -c . <<< "$hits")
      case "$f" in
        bad*) bad=1
          [ "$hits" -ge 1 ] || fail "$rule: no hit on $f"
          [ -z "$scope" ] || grep -qE -- "$scope" <<< "/$f" || fail "$rule: registry scope $scope drops $f" ;;
        good*) [ "$hits" -eq 0 ] || fail "$rule: $hits hit(s) on $f" ;;
      esac
    done < <(cd "$root" && find . -type f)
    [ "$bad" -eq 1 ] || fail "$rule: no bad fixture"
    [ -z "$sandbox" ] || rm -rf "$sandbox"
  done
}

run_set "$ROOT/rules" "$SCRIPT_DIR" "$ROOT/config/rule-registry.json"
[ -d "$ROOT/local/rules" ] && run_set "$ROOT/local/rules" "$ROOT/local/tests" "$ROOT/local/rule-registry.json"

# the runner itself (scope, missing files, untracked files, exit codes)
bash "$SCRIPT_DIR/runner.sh" || FAIL=1

[ "$FAIL" -eq 0 ] && echo "PASS: lint-rules ($CHECKED rules)"
exit $FAIL
