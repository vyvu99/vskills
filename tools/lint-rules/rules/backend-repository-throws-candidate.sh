#!/bin/bash
# CANDIDATE: repository layer throws — a repository must return null/undefined, not throw
# Rule: Service throws AppError; Repository returns null and lets DB errors bubble up naturally
RULE_ID="backend-repository-throws-candidate"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ -(repository|repo)\.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | grep -nE "^\s+throw new" | emit "$RULE_ID" "$file"
done
