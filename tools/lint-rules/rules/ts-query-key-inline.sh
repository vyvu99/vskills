#!/bin/bash
# useQuery/useSuspenseQuery/useInfiniteQuery with an inline string literal queryKey
# Rule: the query key factory lives in a shared file — NEVER an inline string in a hook
RULE_ID="ts-query-key-inline"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip keep "$file" | HIT='(useQuery|useSuspenseQuery|useInfiniteQuery)[ \t]*\(' NEED="queryKey[ \t]*:[ \t]*\\[[\"']" NEED_TO=20 STOP=1 near | emit "$RULE_ID" "$file"
done
