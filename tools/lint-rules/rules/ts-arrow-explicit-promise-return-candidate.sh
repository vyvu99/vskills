#!/bin/bash
# CANDIDATE: Arrow function with an explicit `: Promise<T>` return type annotation
# when TS can usually infer it from the callee — remove the annotation and let TS infer
# Only flag arrow functions (`=> `), not regular function declarations
RULE_ID="ts-arrow-explicit-promise-return-candidate"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  grep -nE "\): Promise<[^>]*> =>" "$file" 2>/dev/null \
    | while IFS= read -r hit; do
        printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "${hit%%:*}" "${hit#*:}"
      done
done
