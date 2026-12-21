#!/bin/bash
# useQuery/useSuspenseQuery/useInfiniteQuery with an inline string literal queryKey
# Rule: the query key factory lives in a shared file — NEVER an inline string in a hook
RULE_ID="ts-query-key-inline"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  grep -nE "(useQuery|useSuspenseQuery|useInfiniteQuery)\s*\(" "$file" 2>/dev/null | while IFS= read -r hit; do
    line_num="${hit%%:*}"
    context=$(sed -n "${line_num},$((line_num + 5))p" "$file" 2>/dev/null)
    # Flag if queryKey contains a string literal (not a variable reference)
    if echo "$context" | grep -qE "queryKey\s*:\s*\[['\"]"; then
      printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "$line_num" "${hit#*:}"
    fi
  done
done
