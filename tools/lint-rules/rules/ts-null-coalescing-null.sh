#!/bin/bash
RULE_ID="ts-null-coalescing-null"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # ?? null — prefer T | undefined over T | null unless DB/API requires null
  strip blank "$file" | grep -nE "\?\?[[:space:]]*null([^a-zA-Z_0-9]|$)" | emit "$RULE_ID" "$file"
done
