#!/usr/bin/env bash
# check-rules: check that each lint rule catches its bad fixtures (tests/<rule>/bad) and stays silent on its good ones (tests/<rule>/good). Usage: check-rules.sh [--scope <rule-name>] [--help]
# Prints one line per broken rule; the last line is PASS/FAIL. Rules without fixtures are only counted and do not cause a FAIL.
set -euo pipefail

ARGS=("$@")
usage() { sed -n '2p' "$0" | sed 's/^# //'; }
SCOPE=""
while [ $# -gt 0 ]; do
  case "$1" in
    --scope) SCOPE=${2:?missing value for --scope}; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "FAIL: unknown argument $1" >&2; usage >&2; exit 2 ;;
  esac
done

[ -n "${JOBQ_ACTIVE:-}" ] || exec "${JOBQ_BIN:-jobq}" run -- "$0" ${ARGS[@]+"${ARGS[@]}"}

HERE="$(cd "$(dirname "$0")" && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
missed=0; noisy=0; bare=0; checked=0

check_one() { # rule id
  local rule="$1" id="$2" dir="$HERE/tests/$2" hits
  # Each rule runs on exactly its own fixture set; count violation lines by rule id.
  if [ -d "$dir/bad" ]; then
    find "$dir/bad" -type f -print0 | xargs -0 bash "$rule" > "$TMP/$id.out" 2>/dev/null || true; hits=$(grep -c "^$id	" "$TMP/$id.out" || true)
    [ "$hits" -gt 0 ] || echo "MISS  $id: did not catch the bad fixture"
  fi
  if [ -d "$dir/good" ]; then
    find "$dir/good" -type f -print0 | xargs -0 bash "$rule" > "$TMP/$id.out" 2>/dev/null || true; hits=$(grep -c "^$id	" "$TMP/$id.out" || true)
    [ "$hits" -eq 0 ] || echo "NOISY $id: $hits false positives on the good fixtures"
  fi
}

todo=()
for rule in "$HERE"/rules/*.sh; do
  id=$(basename "$rule" .sh)
  [ -z "$SCOPE" ] || [ "$SCOPE" = "$id" ] || continue
  dir="$HERE/tests/$id"
  if [ ! -d "$dir/bad" ] && [ ! -d "$dir/good" ]; then bare=$((bare+1)); continue; fi
  checked=$((checked+1)); todo+=("$rule")
done

JOBS="${LINT_JOBS:-4}"
for ((w = 0; w < JOBS; w++)); do
  for ((i = w; i < checked; i += JOBS)); do
    id=$(basename "${todo[i]}" .sh)
    check_one "${todo[i]}" "$id" > "$TMP/$id.res"
  done &
done
wait
if [ "$checked" -gt 0 ]; then
  cat "$TMP"/*.res > "$TMP/all"; cat "$TMP/all"
  missed=$(grep -c '^MISS ' "$TMP/all" || true); noisy=$(grep -c '^NOISY ' "$TMP/all" || true)
fi

echo "rules checked: $checked · without fixtures: $bare · missed: $missed · false positives: $noisy"
[ $((missed + noisy)) -eq 0 ] || { echo "FAIL: check-rules"; exit 1; }
echo "PASS: check-rules"
