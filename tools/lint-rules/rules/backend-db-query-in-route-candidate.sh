#!/bin/bash
# CANDIDATE: DB query directly in a route/handler file — business logic belongs in the service
RULE_ID="backend-db-query-in-route-candidate"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ -(route|handler|controller|router)\.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | grep -nE "await (db|drizzle)\.|\.from\(tables\.|\.select\(|\.insert\(|\.update\(|\.delete\(" | emit "$RULE_ID" "$file"
done
