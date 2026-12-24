#!/bin/bash
# CANDIDATE: 2 consecutive awaited DB calls — Promise.all may be used if they are independent
RULE_ID="backend-sequential-await-candidate"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | LC_ALL=C awk '
    /^[ \t]*const [a-zA-Z_]+ = await / {
      if ($0 ~ /= await (db|.*repository\.|.*service\.|.*Repository\.|.*Service\.)/) {
        if (prev && NR - prev <= 2) { print prev; print NR }
        prev = NR
      } else prev = 0
    }' | emit "$RULE_ID" "$file"
done
