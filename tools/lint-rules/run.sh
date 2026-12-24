#!/bin/bash
# Entry point for the lint-rules scanner
# Usage: bash run.sh [file1 file2 ...]
# Output: SCRIPT_SCAN.json (with git blame) + stdout
# No args → scan files modified against HEAD and new files not yet git added (in the current directory)
# Exit: 0 scanned (even with violations), 2 nothing could be scanned. LINT_STRICT=1: 1 on violations, 2 on any error.
# Project-specific rules: put them in local/rules/ + local/rule-registry.json (ignored by git)
set -o pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MERGER="$SCRIPT_DIR/merge-reports.js"
OUTPUT_FILE="${SCRIPT_SCAN_OUTPUT:-SCRIPT_SCAN.json}"

die() { echo "ERROR: $1" >&2; exit 2; }
[[ -f "$MERGER" ]] || die "merge-reports.js not found at $MERGER"
command -v node &>/dev/null || { echo '{"error":"node not installed"}' > "$OUTPUT_FILE"; die "node not installed"; }

errors=()
files=()
if [[ $# -gt 0 ]]; then
  for f in "$@"; do
    if [[ -f "$f" ]]; then files+=("$f"); else errors+=("file not found: $f"); fi
  done
else
  git rev-parse --is-inside-work-tree &>/dev/null || die "not a git repository: pass the files to scan as arguments"
  while IFS= read -r line; do
    [[ -f "$line" ]] && files+=("$line")
  done < <({ git diff -z --name-only --relative HEAD 2>/dev/null || git ls-files -z; git ls-files -z -o --exclude-standard; } | tr '\0' '\n' | grep -E '\.(ts|tsx|js|jsx)$' | grep -v node_modules | sort -u)
fi

# per rule batch; deadline.pl rather than timeout(1), which stock macOS does not ship
RULE_TIMEOUT="${LINT_RULE_TIMEOUT:-30}"
[[ "$RULE_TIMEOUT" =~ ^[1-9][0-9]*$ ]] || RULE_TIMEOUT=30
# a perl locale warning on stderr would be read as a broken rule
export PERL_BADLANG=0

# Read the registry only once → temp file "rule_id<TAB>scope<TAB>confidence" (no
# declare -A because the stock bash 3.2 on macOS has no associative arrays)
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
node -e '
  const fs = require("fs");
  for (const file of process.argv.slice(1)) {
    if (!fs.existsSync(file)) continue;
    const r = JSON.parse(fs.readFileSync(file, "utf8"));
    for (const id in r) console.log([id, r[id].scope || "", r[id].confidence || ""].join("\t"));
  }
' "$SCRIPT_DIR/config/rule-registry.json" "$SCRIPT_DIR/local/rule-registry.json" > "$TMP_DIR/map" || die "cannot read rule-registry.json"

SCOPE_MAP=$'\n'"$(<"$TMP_DIR/map")"$'\n'
JOBS="${LINT_JOBS:-4}"
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || JOBS=4

run_rule() { # script
  local script="$1" rule_id row scope="" confidence="" f rc scoped_files=()
  rule_id="${script##*/}"; rule_id="${rule_id%.sh}"
  if [[ "$SCOPE_MAP" == *$'\n'"$rule_id"$'\t'* ]]; then
    row="${SCOPE_MAP#*$'\n'"$rule_id"$'\t'}"; row="${row%%$'\n'*}"
    scope="${row%%$'\t'*}"; confidence="${row#*$'\t'}"
  fi
  # LINT_MIN_CONFIDENCE=high: the automatic hook runs only high-confidence rules, to stay light and misfire less
  [[ -z "${LINT_MIN_CONFIDENCE:-}" || "$confidence" == "$LINT_MIN_CONFIDENCE" ]] || return 0
  for f in "${files[@]}"; do
    if [[ -z "$scope" ]]; then scoped_files+=("$f"); continue; fi
    [[ "$f" =~ $scope ]]; rc=$?
    [[ $rc -eq 0 ]] && scoped_files+=("$f")
    [[ $rc -gt 1 ]] && { printf '__ERROR__\t%s: invalid scope regex\n' "$rule_id"; break; }
  done
  [[ ${#scoped_files[@]} -eq 0 ]] && return 0
  # the time limit is per batch, so that when scanning many files one slow rule does not lose all its results
  rc=0
  for ((f = 0; f < ${#scoped_files[@]}; f += 50)); do
    perl "$SCRIPT_DIR/lib/deadline.pl" "$RULE_TIMEOUT" bash "$script" "${scoped_files[@]:f:50}" 2>>"$TMP_DIR/$rule_id.err" || rc=1
  done
  # a grep or awk that fails inside a pipeline leaves exit 0, so anything on stderr counts as a failure too
  if [[ -s "$TMP_DIR/$rule_id.err" ]]; then
    printf '__ERROR__\t%s: %s\n' "$rule_id" "$(head -n 1 "$TMP_DIR/$rule_id.err" | tr '\t' ' ')"
  elif [[ $rc -eq 0 ]]; then
    printf '__RAN__\t%s\n' "$rule_id"
  else
    printf '__ERROR__\t%s: timed out or failed\n' "$rule_id"
  fi
}

# Each rule prints violations as TSV; the __RAN__/__ERROR__ marker lines keep the merger from recording "passed" for a rule that did not run
scan() {
  local e script rules=() w i
  for e in ${errors[@]+"${errors[@]}"}; do printf '__ERROR__\t%s\n' "$e"; done
  [[ ${#files[@]} -gt 0 ]] || return 0
  for script in "$SCRIPT_DIR"/rules/*.sh "$SCRIPT_DIR"/local/rules/*.sh; do
    [[ -f "$script" ]] && rules+=("$script")
  done
  # worker w takes rules w, w+JOBS, ...; each writes its own output file so lines do not interleave and order is kept
  for ((w = 0; w < JOBS; w++)); do
    for ((i = w; i < ${#rules[@]}; i += JOBS)); do
      run_rule "${rules[i]}" > "$TMP_DIR/$((10000 + i)).tsv"
    done &
  done
  wait
  cat "$TMP_DIR"/*.tsv 2>/dev/null
}

scan | node "$MERGER" | tee "$OUTPUT_FILE"
rc=${PIPESTATUS[1]}
# merger: 3 = violations found, 4 = scan errors; any other non-zero code means the merger itself failed
case $rc in
  3) rc=0; [[ -n "${LINT_STRICT:-}" ]] && rc=1 ;;
  4) rc=0; [[ -n "${LINT_STRICT:-}" ]] && rc=2 ;;
esac
# every requested file is missing → nothing could be scanned
[[ ${#files[@]} -eq 0 && ${#errors[@]} -gt 0 ]] && rc=2
exit "$rc"
