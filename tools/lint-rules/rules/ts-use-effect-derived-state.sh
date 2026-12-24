#!/bin/bash
RULE_ID="ts-use-effect-derived-state"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(tsx|ts)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | HIT='useEffect[ \t]*\([ \t]*\([ \t]*\)' NEED='set[A-Z][a-zA-Z]+\(' NEED_TO=7 near | emit "$RULE_ID" "$file"
done
