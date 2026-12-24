#!/bin/bash
RULE_ID="server-no-console-log"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx|js)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Command-line scripts must print to the screen and read env vars directly; they are not server code
  head -1 "$file" | grep -q '^#!.*node' && continue
  [[ "$file" =~ \.(test|spec)\.(ts|tsx|js)$ ]] && continue
  # Only server-side files
  [[ "$file" =~ (^|/)(server|api|services|handlers|middleware|workers|jobs)/ ]] || \
  [[ "$file" =~ -(service|repository|repo|handler|controller|middleware|worker|job)\.(ts|js)$ ]] || continue
  strip blank "$file" | grep -nE "console\.(log|warn|error|info|debug)\s*\(" | emit "$RULE_ID" "$file"
done
