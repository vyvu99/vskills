#!/bin/bash
# CANDIDATE: repository layer throws — a repository must return null/undefined, not throw
# Rule: Service throws AppError; Repository returns null and lets DB errors bubble up naturally
RULE_ID="backend-repository-throws-candidate"
for file in "$@"; do
  [[ "$file" =~ -(repository|repo)\.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  grep -nE "^\s+throw new" "$file" 2>/dev/null \
    | while IFS= read -r hit; do
        printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "${hit%%:*}" "${hit#*:}"
      done
done
