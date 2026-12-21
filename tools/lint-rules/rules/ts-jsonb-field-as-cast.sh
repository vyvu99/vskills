#!/bin/bash
# `as` cast on a JSONB field that already has .$type<T>() in the Drizzle schema → masks union branches
# FIX: Remove the cast and use it directly — Drizzle infers the correct type from .$type<T>()
# EXAMPLES:
#   ❌ const family = profile.familyData as StudentFamilyData | null;
#   ✅ const family = profile.familyData;  // Drizzle infer: FamilyData = Student | Professional
RULE_ID="ts-jsonb-field-as-cast"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Known JSONB field names in the project schema
  grep -nE "\.(academicData|healthData|familyData|aspirationData|answers|scores|recommendations|settings|content|metadata|resultData|quizData)\s+as\s+[A-Z]" "$file" 2>/dev/null \
    | grep -vE "^[0-9]+:\s*//" \
    | grep -vE "(schema|schemas?|Schema)\.(ts|tsx)$" \
    | while IFS= read -r hit; do
        printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "${hit%%:*}" "${hit#*:}"
      done
done
