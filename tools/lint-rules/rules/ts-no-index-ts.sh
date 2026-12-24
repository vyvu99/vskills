#!/bin/bash
RULE_ID="ts-no-index-ts"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  # Expo Router and Next require app/index.tsx; an empty file declares no barrel
  [[ -e "$file" && ! -s "$file" ]] && continue
  [[ "$file" =~ (^|/)(app|pages)/(.*/)?index\.tsx$ ]] && continue
  # Flag any file named index.ts or index.tsx
  basename=$(basename "$file")
  if [[ "$basename" == "index.ts" || "$basename" == "index.tsx" ]]; then
    printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "1" "index.ts creation is forbidden"
  fi
done
