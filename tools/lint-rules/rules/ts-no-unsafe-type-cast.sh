#!/bin/bash
RULE_ID="ts-no-unsafe-type-cast"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
CAST='(\)|\]|[a-zA-Z0-9_]) as [A-Z][a-zA-Z]+([^A-Za-z(]|$)|as (string|number|boolean|object)([^A-Za-z_]|$)|as unknown as'
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Catches: ) as Type, ] as Type, someVar as Type, object/keyof types, primitives.
  # Import/export aliases (also multi-line ones) are not casts; JSONB columns have their own rule.
  strip blank "$file" \
    | LC_ALL=C awk '
        braces { if (/\}/) braces = 0; print ""; next }
        /^[ \t]*(import|export)([ \t]+type)?[ \t]*\{[^}]*$/ { braces = 1; print ""; next }
        /^[ \t]*(import[ {*]|export[ \t]+(type[ \t]+)?[{*])/ { print ""; next }
        { print }' \
    | sed -E "s/\.($JSONB_FIELDS)[[:space:]]+as[[:space:]]+[A-Z]/./g" \
    | grep -nE "(\)|\]|[a-zA-Z0-9_]) as [A-Z][a-zA-Z]+([^A-Za-z(]|$)|(\)|\]|\}|[a-zA-Z0-9_]) as (\{|keyof |typeof )|as (string|number|boolean|object)([^A-Za-z_]|$)|as unknown as" \
    | emit "$RULE_ID" "$file"
done
