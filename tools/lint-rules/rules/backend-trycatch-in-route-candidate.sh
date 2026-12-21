#!/bin/bash
# CANDIDATE: try/catch in a route/handler file — unnecessary because the global error handler deals with it
# Rule: Route/Controller only calls the service and returns the response; the global handler catches every exception
RULE_ID="backend-trycatch-in-route-candidate"
for file in "$@"; do
  [[ "$file" =~ -(route|handler|controller|router)\.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  grep -nE "^\s+try\s*\{" "$file" 2>/dev/null \
    | while IFS= read -r hit; do
        printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "${hit%%:*}" "${hit#*:}"
      done
done
