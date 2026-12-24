#!/bin/bash
# process.env.X direct access outside canonical env config files
# FIX: Read it through the central config object (env.ts / config.ts)
# EXAMPLES:
#   ❌ const region = process.env.AWS_REGION;
#   ✅ const region = env.AWS_REGION;  // via env.ts
RULE_ID="ts-process-env-direct-access"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx|js|mjs)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Command-line scripts must print to the screen and read env vars directly; they are not server code
  head -1 "$file" | grep -q '^#!.*node' && continue
  # Skip canonical config files — these ARE the allowed access points
  [[ "$file" =~ (^|/)env\.(ts|mjs|js)$ ]] && continue
  [[ "$file" =~ (^|/)config\.(ts|mjs|js)$ ]] && continue
  # Skip build tooling
  [[ "$file" =~ \.(config\.ts|config\.js|config\.mjs|config\.cjs)$ ]] && continue
  # Skip test files
  [[ "$file" =~ \.(test|spec)\.(ts|tsx|js)$ ]] && continue
  strip blank "$file" \
    | sed -E -e 's/process\.env(\.NODE_ENV|\["NODE_ENV"\]|\[.NODE_ENV.\])//g' -e 's/\{[[:space:]]*NODE_ENV[[:space:]]*\}[[:space:]]*=[[:space:]]*process\.env//g' \
    | grep -nE "process\.env\.[A-Za-z_]|process\.env\[|\}[[:space:]]*=[[:space:]]*process\.env([^.A-Za-z_[]|$)" \
    | emit "$RULE_ID" "$file"
done
