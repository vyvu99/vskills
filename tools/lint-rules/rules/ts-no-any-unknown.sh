#!/bin/bash
# catch(err: unknown) is idiomatic TypeScript 4.0+ — not a violation
# Only flag: parameter/variable declarations, function return types, cast expressions
RULE_ID="ts-no-any-unknown"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  {
    # catch clauses and type guards need unknown; "as unknown as" is reported by ts-no-unsafe-type-cast
    strip blank "$file" \
      | sed -E -e 's/catch[[:space:]]*\(+[[:space:]]*[A-Za-z_0-9]+[[:space:]]*:[[:space:]]*(any|unknown)/catch(/g' \
          -e 's/[A-Za-z_0-9]+[[:space:]]*:[[:space:]]*unknown([[:space:]]*\)[[:space:]]*:[[:space:]]*(asserts )?[A-Za-z_0-9]+ is )/\1/g' \
          -e 's/as unknown as/as/g' \
      | grep -nE ": any([^A-Za-z_0-9]|$)|: unknown([^A-Za-z_0-9]|$)| as any([^A-Za-z_0-9]|$)| as unknown([^A-Za-z_0-9]|$)|<\s*any(\[\])?\s*[,>]|,\s*any(\[\])?\s*>|(^|[[:space:]])type [A-Za-z_0-9]+(<[^=]*>)?[[:space:]]*=[[:space:]]*(any|unknown)([^A-Za-z_0-9.(]|$)"
    strip comments "$file" | grep -nE "^[[:space:]]*(//|/\*+)[[:space:]]*@ts-(ignore|expect-error)"
  } | emit "$RULE_ID" "$file"
done
