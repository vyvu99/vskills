#!/bin/bash
RULE_ID="ts-zod-schema-in-route-file"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ -(route|handler|controller|router)\.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | grep -nE "z\.(object|string|number|boolean|array|enum|union|intersection)\s*\(" | emit "$RULE_ID" "$file"
done
