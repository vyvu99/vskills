#!/bin/bash
RULE_ID="ts-no-nonnull-assertion"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Catches: foo!, arr[0]!, fn()!, ?.field!, let a!: T — the != operators are removed first
  strip blank "$file" | sed -E 's/!==?/ = /g' \
    | grep -nE "[]a-zA-Z0-9_)]!([].,):;[:space:]]|$)|\?\.[a-zA-Z_]+!" \
    | emit "$RULE_ID" "$file"
done
