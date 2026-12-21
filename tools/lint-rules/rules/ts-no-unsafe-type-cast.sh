#!/bin/bash
RULE_ID="ts-no-unsafe-type-cast"
CAST='(\)|\]|[a-zA-Z0-9_]) as [A-Z][a-zA-Z]+([^A-Za-z(]|$)|as (string|number|boolean|object)([^A-Za-z_]|$)|as unknown as'
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Catches: ) as Type, ] as Type, someVar as Type, as primitive — excludes import/export as aliases
  grep -nE "$CAST" "$file" 2>/dev/null \
    | grep -vE "^[0-9]+:\s*/?\*|^[0-9]+:.*// |^[0-9]+:\s*(import[ {*]|export\s+(type\s+)?[{*])" \
    | while IFS= read -r hit; do
        # an export line can still contain a cast, but the word "as" inside its string is not one
        code="${hit#*:}"
        if [[ "$code" =~ ^[[:space:]]*export[[:space:]] ]]; then
          while [[ "$code" =~ \"[^\"]*\"|\'[^\']*\' ]]; do code="${code/"${BASH_REMATCH[0]}"/_}"; done
          [[ "$code" =~ $CAST ]] || continue
        fi
        printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "${hit%%:*}" "${hit#*:}"
      done
done
