#!/usr/bin/env bash
# measure-noise: run the medium-confidence lint rules on a sample of a repo's files and count the hits, to see which rules rarely misfire. Usage: measure-noise.sh --scope <repo> [--level medium|high] [--sample N]
# Prints one "hits  rule  files" line per rule plus 2 sample lines; rules with no hits are only counted in the last line.
set -euo pipefail

ARGS=("$@")
usage() { sed -n '2p' "$0" | sed 's/^# //'; }
SCOPE=""; LEVEL=medium; SAMPLE=800
while [ $# -gt 0 ]; do
  case "$1" in
    --scope) SCOPE=${2:?missing value for --scope}; shift 2 ;;
    --level) LEVEL=${2:?missing value for --level}; shift 2 ;;
    --sample) SAMPLE=${2:?missing value for --sample}; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "FAIL: unknown argument $1" >&2; usage >&2; exit 2 ;;
  esac
done
[ -d "$SCOPE" ] || { echo "FAIL: --scope <repo directory> is required" >&2; exit 2; }

[ -n "${JOBQ_ACTIVE:-}" ] || exec "${JOBQ_BIN:-jobq}" run -- "$0" ${ARGS[@]+"${ARGS[@]}"}

HERE="$(cd "$(dirname "$0")" && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
(cd "$SCOPE" && git ls-files -z '*.ts' '*.tsx' | tr '\0' '\n' | grep -vE 'node_modules|/dist/|\.next/|\.d\.ts$|generated' | DIR="$SCOPE" awk '{ print ENVIRON["DIR"] "/" $0 }') > "$TMP/files"
# Fixed random sample (seed 7) so a measuring run fits the jobq time limit while the false-positive count can still be estimated
all=$(wc -l < "$TMP/files" | tr -d ' ')
[ "$all" -le "$SAMPLE" ] || { awk -v n="$SAMPLE" -v t="$all" 'BEGIN{srand(7)} rand() < n/t' "$TMP/files" > "$TMP/s" && mv "$TMP/s" "$TMP/files"; }
total=$(wc -l < "$TMP/files" | tr -d ' ')
node -e '
  const r = require(process.argv[1] + "/config/rule-registry.json");
  for (const id in r) if ((r[id].confidence||"") === process.argv[2]) console.log(id + "\t" + (r[id].scope||""));
' "$HERE" "$LEVEL" > "$TMP/rules"

silent=0; failed=0
while IFS=$'\t' read -r id scope; do
  [ -f "$HERE/rules/$id.sh" ] || continue
  if [ -n "$scope" ]; then grep -E -- "$scope" "$TMP/files" > "$TMP/sel" || true; else cp "$TMP/files" "$TMP/sel"; fi
  [ -s "$TMP/sel" ] || { silent=$((silent+1)); continue; }
  # alarm caps each rule at 60 seconds so one slow rule does not stall the whole measuring run
  tr '\n' '\0' < "$TMP/sel" | xargs -0 -n 300 perl -e 'alarm 60; exec @ARGV' bash "$HERE/rules/$id.sh" > "$TMP/raw" 2>/dev/null \
    || { echo "error: rule $id failed or ran longer than 60 seconds"; failed=1; }
  grep "^$id	" "$TMP/raw" > "$TMP/hits" || true
  n=$(wc -l < "$TMP/hits" | tr -d ' ')
  if [ "$n" -eq 0 ]; then silent=$((silent+1)); continue; fi
  printf '%6d  %s  (%s file)\n' "$n" "$id" "$(cut -f2 "$TMP/hits" | sort -u | wc -l | tr -d ' ')"
  head -n 2 "$TMP/hits" | cut -f2-4 | DIR="$SCOPE/" awk '{ i = index($0, ENVIRON["DIR"]); if (i) $0 = substr($0, 1, i - 1) substr($0, i + length(ENVIRON["DIR"])); print "          " $0 }'
done < "$TMP/rules"

echo "scanned $total files; $silent $LEVEL-level rules reported nothing"
[ "$failed" -eq 0 ] || { echo "FAIL: measure-noise ($SCOPE)"; exit 1; }
echo "PASS: measure-noise ($SCOPE)"
