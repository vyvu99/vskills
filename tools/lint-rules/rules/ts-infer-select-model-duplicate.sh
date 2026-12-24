#!/bin/bash
# CONFIRMED: InferSelectModel<typeof X> appears more than once for the same table in a schema file
# CONFIDENCE: High — almost no false positives
# FIX: Use InferSelectModel only once and export it — every other place imports that type
# EXAMPLES:
#   ❌ export type User = InferSelectModel<typeof users>;  (line 10)
#      type UserModel = InferSelectModel<typeof users>;   (line 45) — duplicate
#   ✅ export type User = InferSelectModel<typeof users>;  (only once)
RULE_ID="ts-infer-select-model-duplicate"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Find all table names passed to InferSelectModel, detect duplicates
  code=$(strip blank "$file")
  grep -oE "InferSelectModel<typeof [a-zA-Z_0-9]+>" <<< "$code" | sort | uniq -d \
    | while IFS= read -r pattern; do grep -nF "$pattern" <<< "$code"; done \
    | emit "$RULE_ID" "$file"
done
