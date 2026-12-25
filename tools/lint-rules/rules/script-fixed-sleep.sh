#!/bin/bash
# A check script that sleeps a fixed time is slower than it needs on a fast run and flaky on a slow one: wait for the condition.
# A line that really measures elapsed time says so with a trailing "sleep-ok: <why>" comment.
RULE_ID="script-fixed-sleep"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ (^|/)scripts/.*\.(ts|js|mjs|cjs)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | grep -nE "waitForTimeout\(|await (new Promise\(.*setTimeout|sleep\()" |
    while IFS=: read -r n _; do sed -n "${n}p" "$file" | grep -q "sleep-ok:" || echo "$n"; done | emit "$RULE_ID" "$file"
done
