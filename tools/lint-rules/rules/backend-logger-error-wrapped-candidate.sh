#!/bin/bash
# CANDIDATE: logger.error/warn gets the Error object wrapped in an object literal — the stack trace is lost
# Rule: logger.error(err, 'msg') or logger.error({ ctx }, 'msg') — do NOT wrap err in an object
RULE_ID="backend-logger-error-wrapped-candidate"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  grep -nE "logger\.(error|warn)\s*\(\s*\{[^}]*(error|err)\s*:" "$file" 2>/dev/null \
    | while IFS= read -r hit; do
        printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "${hit%%:*}" "${hit#*:}"
      done
done
