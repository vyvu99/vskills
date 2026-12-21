#!/bin/bash
RULE_ID="ts-no-nonnull-assertion"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Catches: foo!, arr[0]!, fn()!, ?.field! — excludes !=, !==, "string!", comment lines
  grep -nE "[]a-zA-Z0-9_)]!(\.|,|\)|\]|\s|;|$)|\?\.[a-zA-Z_]+!" "$file" 2>/dev/null \
    | awk '
      # Match against a copy with strings, comments and the != operator removed so they do not hide a real ! on the same line
      { code = $0; sub(/^[0-9]+:/, "", code)
        if (code ~ /^[ \t]*(\/\/|\/?\*)/) next
        gsub(/"([^"\\]|\\.)*"|\047([^\047\\]|\\.)*\047|`[^`$]*`/, "\"\"", code)
        gsub(/\/\*([^*]|\*+[^*\/])*\*+\//, " ", code); sub(/\/\/.*$/, "", code); gsub(/!==?/, " = ", code)
        if (code ~ /[a-zA-Z0-9_)\]]!([.,) \t\r;]|\]|$)|\?\.[a-zA-Z_]+!/) print }' \
    | while IFS= read -r hit; do
        printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "${hit%%:*}" "${hit#*:}"
      done
done
