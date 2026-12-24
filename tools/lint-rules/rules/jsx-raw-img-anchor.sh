#!/bin/bash
RULE_ID="jsx-raw-img-anchor"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
LONE='<a[[:space:]]*$'
for file in "$@"; do
  [[ "$file" =~ \.tsx$ ]] || continue
  [[ -f "$file" ]] || continue
  # <img> → next/image <Image>; internal <a href> → next/link <Link>. External, mail, phone and in-page links stay <a>.
  {
    strip blank "$file" | grep -nE "<img(\s|>|/|$)"
    strip keep "$file" | TAG=a LC_ALL=C awk -f "$LIB/tags.awk" \
      | grep -E "[[:space:]]href=" | grep -vE "[[:space:]]href=\{?[\"'\`](https?:|mailto:|tel:|#|//)"
  } | emit "$RULE_ID" "$file"
done
