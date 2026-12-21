#!/bin/bash
RULE_ID="jsx-raw-img-anchor"
LONE='<a[[:space:]]*$'
for file in "$@"; do
  [[ "$file" =~ \.tsx$ ]] || continue
  [[ -f "$file" ]] || continue
  # <img> → use next/image <Image>
  # <a href> internal link → use next/link <Link>
  grep -nE "<img(\s|>|/|$)|<a\s+href=|<a\s*$" "$file" 2>/dev/null \
    | grep -vE "^[0-9]+:\s*(//|\*|\{/\*)" \
    | while IFS= read -r hit; do
        # A multi-line formatted tag leaves `<a` alone at the end of a line: only count it when href appears before the closing bracket
        if [[ "$hit" =~ $LONE ]]; then
          awk -v s="${hit%%:*}" 'NR > s { if ($0 ~ /^[ \t]*href=/) { f = 1; exit } if ($0 ~ /^[ \t]*\/?>/) exit } END { exit !f }' "$file" || continue
        fi
        printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "${hit%%:*}" "${hit#*:}"
      done
done
