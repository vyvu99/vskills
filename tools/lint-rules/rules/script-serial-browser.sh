#!/bin/bash
# A script that drives a browser and walks its cases one by one leaves cores idle: run the cases in a pool.
RULE_ID="script-serial-browser"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ (^|/)scripts/.*\.(ts|js|mjs|cjs)$ ]] || continue
  [[ -f "$file" ]] || continue
  code=$(strip blank "$file")
  grep -qE "chromium\.(launch|connect)" <<<"$code" || continue
  grep -qE "Promise\.(all|allSettled)\(|JOBQ_WORKERS|availableParallelism" <<<"$code" && continue
  grep -qE "for \((const|let) [^)]* (of|in) " <<<"$code" || continue
  grep -nE "chromium\.(launch|connect)" <<<"$code" | head -1 | emit "$RULE_ID" "$file"
done
