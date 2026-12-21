#!/bin/bash
# CANDIDATE: RHF component uses field.value as T[] but has no generic constraint on TName
# CONFIDENCE: Medium — false positive when the cast is already safe because the caller guarantees it
# FALSE POSITIVES: ~30% — component has the constraint in another form
# FIX: Add the generic constraint: TName extends FieldPath<T> & string
#   so that TName points at T[field] = the expected array type
# EXAMPLES:
#   ❌ function Field<T, TName>(...) { const val = field.value as Foo[]; }
#   ✅ function Field<T extends FieldValues, TName extends FieldPath<T>>(...)
#      — with the constraint, field.value is guaranteed the right type and no cast is needed
RULE_ID="ts-rhf-generic-constraint-candidate"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Detect: field.value cast (with or without ?? [])
  grep -nE "field\.value(\s*\?\?\s*\[\])?\s+as\s+[A-Z][a-zA-Z]*(\[\])?" "$file" 2>/dev/null \
    | grep -vE "^[0-9]+:.*[/][/]" \
    | while IFS= read -r hit; do
        printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "${hit%%:*}" "${hit#*:}"
      done
done
