#!/bin/bash
RULE_ID="frontend-no-console-log"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.tsx$ ]] || continue
  [[ -f "$file" ]] || continue
  # Skip server-side files
  [[ "$file" =~ (^|/)(server|api)/ ]] && continue
  strip blank "$file" | grep -nE "console\.log\s*\(" | emit "$RULE_ID" "$file"
done
