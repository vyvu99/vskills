#!/bin/bash
RULE_ID="misc-eslint-disable-no-reason"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx|js|jsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # eslint-disable without a WHY, written as "-- reason", "// reason", "why" or "because"
  strip comments "$file" \
    | grep -nE "^[[:space:]]*(//|/\*+)[[:space:]]*eslint-disable(-next-line|-line)?([[:space:]]|\*|$)" \
    | grep -viE " -- | why | because |NOSONAR" \
    | grep -vE "[a-z/@-]+[[:space:]]+//[[:space:]]*.+" \
    | emit "$RULE_ID" "$file"
done
