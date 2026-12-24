#!/bin/bash
# CANDIDATE: logger.error/warn gets the Error object wrapped in an object literal — the stack trace is lost
# Rule: logger.error(err, 'msg') or logger.error({ ctx }, 'msg') — do NOT wrap err in an object
RULE_ID="backend-logger-error-wrapped-candidate"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | grep -nE "logger\.(error|warn)\s*\(\s*\{[^}]*(error|err)\s*:" | emit "$RULE_ID" "$file"
done
