#!/bin/bash
# CANDIDATE: INSERT/UPDATE without a RETURNING clause — requires a re-query to get the DB-authoritative value
# FIX: Raise the lookahead from 5 to 15 lines to catch long Drizzle chains
# Drizzle-specific: only flag when the line or the 2 lines before it contain db./tx. (confirms a DB call)
RULE_ID="backend-upsert-insert-no-returning-candidate"
for file in "$@"; do
  [[ "$file" =~ -(repository|repo|service)\.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  grep -nE "\.(insert|update|upsert)\s*\(" "$file" 2>/dev/null | while IFS= read -r hit; do
    line_num="${hit%%:*}"
    # Verify it's a Drizzle DB call: db./tx./database. must appear within 3 lines before
    context_before=$(sed -n "$((line_num > 3 ? line_num - 3 : 1)),$((line_num))p" "$file" 2>/dev/null)
    if ! echo "$context_before" | grep -qE "(db|tx|database|trx)\.[a-zA-Z]"; then
      continue
    fi
    # Check next 15 lines for .returning() — Drizzle chains are often 5-12 lines long
    context_after=$(sed -n "${line_num},$((line_num + 15))p" "$file" 2>/dev/null)
    if ! echo "$context_after" | grep -qE "\.returning\s*\(|returning:"; then
      printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "$line_num" "${hit#*:}"
    fi
  done
done
