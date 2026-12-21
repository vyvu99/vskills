#!/bin/bash
# catch(err: unknown) is idiomatic TypeScript 4.0+ — not a violation
# Only flag: parameter/variable declarations, function return types, cast expressions
RULE_ID="ts-no-any-unknown"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  grep -nE ": any([^A-Za-z_0-9]|$)|: unknown([^A-Za-z_0-9]|$)|@ts-ignore|@ts-expect-error| as any([^A-Za-z_0-9]|$)| as unknown([^A-Za-z_0-9]|$)|<\s*any(\[\])?\s*[,>]|,\s*any(\[\])?\s*>" "$file" 2>/dev/null \
    | grep -vE "catch\s*\(\s*\w+\s*:\s*(any|unknown)\s*\)" \
    | while IFS= read -r hit; do
        printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "${hit%%:*}" "${hit#*:}"
      done
done
