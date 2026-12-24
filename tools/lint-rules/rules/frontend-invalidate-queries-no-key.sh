#!/bin/bash
RULE_ID="frontend-invalidate-queries-no-key"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | HIT='invalidateQueries[ \t]*\([ \t]*(\{[ \t]*\}[ \t]*)?\)' JOIN=3 near | emit "$RULE_ID" "$file"
done
