#!/bin/bash
# CANDIDATE: <Image> or <img> without an alt prop — accessibility violation
# Rule: Alt text is required on every image element
RULE_ID="jsx-missing-alt-text-candidate"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.tsx$ ]] || continue
  [[ -f "$file" ]] || continue
  strip keep "$file" | grep -nE "<(Image|img)(\s[^>]*)?(/>|>)" | grep -vE "alt=" | emit "$RULE_ID" "$file"
done
