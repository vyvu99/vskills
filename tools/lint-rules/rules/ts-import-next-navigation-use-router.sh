#!/bin/bash
RULE_ID="ts-import-next-navigation-use-router"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # useRouter from next/navigation is forbidden — use nextjs-toploader/app
  strip keep "$file" | HIT="useRouter[^'\"]*from[ \t]*['\"]next/navigation['\"]|from ['\"]next/navigation['\"].*useRouter" JOIN=12 near | emit "$RULE_ID" "$file"
done
