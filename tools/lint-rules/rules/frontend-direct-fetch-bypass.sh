#!/bin/bash
RULE_ID="frontend-direct-fetch-bypass"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.tsx$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | grep -nE "\bfetch\s*\(|axios\.(get|post|put|patch|delete)\s*\(" | emit "$RULE_ID" "$file"
done
