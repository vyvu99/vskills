#!/bin/bash
# CANDIDATE: SELECT query on an entity without a deletedAt filter — a soft-delete check may be missing
RULE_ID="backend-soft-delete-no-filter-candidate"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ -(repository|repo)\.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip keep "$file" | HIT='db\.select\(\)|\.from[ \t]*\(' DENY='deletedAt|deleted_at|isNull|is null' DENY_TO=8 near | emit "$RULE_ID" "$file"
done
