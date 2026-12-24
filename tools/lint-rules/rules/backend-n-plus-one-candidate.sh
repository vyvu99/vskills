#!/bin/bash
# CANDIDATE: awaited DB call inside .map(async/.forEach(async — N+1 query pattern
RULE_ID="backend-n-plus-one-candidate"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | HIT='\.(map|forEach|filter|reduce)[ \t]*\([ \t]*async' NEED='await (db|drizzle)\.|\.from\(|\.findBy|repository\.|service\.' NEED_TO=9 near | emit "$RULE_ID" "$file"
done
