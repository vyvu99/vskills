#!/bin/bash
RULE_ID="jsx-raw-html-elements"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.tsx$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | grep -nE "<(button|input|select|textarea|dialog)(\s|>|/|$)" | emit "$RULE_ID" "$file"
done
