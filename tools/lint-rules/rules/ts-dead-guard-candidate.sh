#!/bin/bash
# CANDIDATE: if (!x) return/throw — check that x is used after the guard, if not → remove the guard
RULE_ID="ts-dead-guard-candidate"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Report only guards whose variable is never mentioned again in the enclosing block
  strip blank "$file" | LC_ALL=C awk '
    { L[NR] = $0 }
    END {
      for (n = 1; n <= NR; n++) {
        if (!match(L[n], /if[ \t]*\([ \t]*![a-zA-Z_][a-zA-Z0-9_.]*[ \t]*\)[ \t]*(return|throw)/)) continue
        name = substr(L[n], RSTART, RLENGTH); rest = substr(L[n], RSTART + RLENGTH)
        sub(/^[^!]*!/, "", name); sub(/[^a-zA-Z0-9_].*$/, "", name)
        word = "(^|[^A-Za-z0-9_])" name "([^A-Za-z0-9_]|$)"
        used = 0; d = 0
        for (k = n; k <= NR && !used; k++) {
          t = k == n ? rest : L[k]
          if (t ~ word) used = 1
          d += gsub(/\{/, "{", t) - gsub(/\}/, "}", t)
          if (d < 0) break
        }
        if (!used) print n
      }
    }' | emit "$RULE_ID" "$file"
done
