#!/bin/bash
# CANDIDATE: Arrow function with an explicit `: Promise<T>` return type annotation
# when TS can usually infer it from the callee — remove the annotation and let TS infer
# Only flag arrow functions (`=> `), not regular function declarations
RULE_ID="ts-arrow-explicit-promise-return-candidate"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | grep -nE "\): Promise<[^>]*> =>" | emit "$RULE_ID" "$file"
done
