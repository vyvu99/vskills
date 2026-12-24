#!/bin/bash
# CANDIDATE: INSERT/UPDATE without a RETURNING clause — requires a re-query to get the DB-authoritative value
# FIX: Raise the lookahead from 5 to 15 lines to catch long Drizzle chains
# Drizzle-specific: only flag when the line or the 2 lines before it contain db./tx. (confirms a DB call)
RULE_ID="backend-upsert-insert-no-returning-candidate"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ -(repository|repo|service)\.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | HIT='\.(insert|update|upsert)[ \t]*\(' NEED='(db|tx|database|trx)\.[a-zA-Z]' NEED_FROM=-3 DENY='\.returning[ \t]*\(|returning:' DENY_TO=15 near | emit "$RULE_ID" "$file"
done
