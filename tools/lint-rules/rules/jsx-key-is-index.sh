#!/bin/bash
RULE_ID="jsx-key-is-index"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.tsx$ ]] || continue
  [[ -f "$file" ]] || continue
  # key={index}, or a template whose only variable part is the index — not stable for reorderable lists
  strip keep "$file" | grep -nE "key=\{(index|i|idx|_index)\}|key=\{\`[^\`\$]*\\\$\{(index|i|idx|_index)\}[^\`\$]*\`\}" | emit "$RULE_ID" "$file"
done
