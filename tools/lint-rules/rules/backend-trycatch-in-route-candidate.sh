#!/bin/bash
# CANDIDATE: try/catch in a route/handler file — unnecessary because the global error handler deals with it
# Rule: Route/Controller only calls the service and returns the response; the global handler catches every exception
RULE_ID="backend-trycatch-in-route-candidate"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ -(route|handler|controller|router)\.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | grep -nE "^\s+try\s*\{" | emit "$RULE_ID" "$file"
done
