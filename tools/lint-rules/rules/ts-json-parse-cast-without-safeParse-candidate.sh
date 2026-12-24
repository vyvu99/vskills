#!/bin/bash
# CANDIDATE: JSON.parse() in a file without safeParse — the result is likely cast as T without validating its shape
# CONFIDENCE: Medium — false positive when the file uses a manual type guard instead of Zod
# FALSE POSITIVES: ~20% — file has manual validation (enough typeof checks on the fields)
# FIX: Use schema.safeParse(JSON.parse(raw)) instead of JSON.parse + as T
# EXAMPLES:
#   ❌ const data = JSON.parse(raw) as MyType;
#   ❌ const data: unknown = JSON.parse(raw); return data as MyType;  ← no safeParse
#   ✅ const result = mySchema.safeParse(JSON.parse(raw));
#      if (!result.success) return null;
#      return result.data;
RULE_ID="ts-json-parse-cast-without-safeParse-candidate"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Only flag if the file has JSON.parse but no safeParse or Zod validation
  strip blank "$file" | grep -qE "safeParse\s*\(" && continue
  strip blank "$file" | grep -nE "\bJSON\.parse\s*\(" | emit "$RULE_ID" "$file"
done
