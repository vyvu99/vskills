#!/bin/bash
# URL/host env var with an empty string default → '' is an invalid URL, a silent failure instead of a startup error
# FIX: z.string().url() or z.string().min(1) to fail fast when it is not set
# EXAMPLES:
#   ❌ STORAGE_URL: z.string().default(''),
#   ❌ API_BASE_URL: z.string().optional().default(''),
#   ✅ STORAGE_URL: z.string().url(),
RULE_ID="backend-env-url-empty-default"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|mjs|js)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Only canonical env config files
  [[ "$file" =~ (^|/)env\.(ts|mjs|js)$ ]] || continue
  strip keep "$file" | grep -nE "[A-Z_]*(URL|HOST|ENDPOINT|BASE|ORIGIN|DOMAIN)[A-Z_]*.*z\.string\(\)(\.optional\(\))?\.default[[:space:]]*\((''|\"\")\)" | emit "$RULE_ID" "$file"
done
