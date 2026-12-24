#!/bin/bash
# `as` cast on a JSONB field that already has .$type<T>() in the Drizzle schema → masks union branches
# FIX: Remove the cast and use it directly — Drizzle infers the correct type from .$type<T>()
# EXAMPLES:
#   ❌ const family = profile.familyData as StudentFamilyData | null;
#   ✅ const family = profile.familyData;  // Drizzle infer: FamilyData = Student | Professional
RULE_ID="ts-jsonb-field-as-cast"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # schema files are where these types are declared
  [[ "$file" =~ [Ss]chemas?\.(ts|tsx)$ ]] && continue
  # Known JSONB field names in the project schema
  strip blank "$file" | grep -nE "\.($JSONB_FIELDS)\s+as\s+[A-Z]" | emit "$RULE_ID" "$file"
done
