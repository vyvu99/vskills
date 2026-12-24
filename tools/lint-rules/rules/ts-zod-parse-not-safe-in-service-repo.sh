#!/bin/bash
RULE_ID="ts-zod-parse-not-safe-in-service-repo"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ -(service|repository|repo)\.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | grep -nE "\bparse\s*\(" | grep -vE "safeParse|JSON\.parse" | emit "$RULE_ID" "$file"
done
