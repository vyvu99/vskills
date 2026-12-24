#!/bin/bash
# React key from a non-unique field (icon, emoji, color, label) → duplicate keys when the list has repeats
# FIX: key={item.id} or key={i} for static lists
# EXAMPLES:
#   ❌ <g key={item.icon}>     // '📝' can appear twice
#   ❌ <div key={item.color}>  // '#3b82f6' used many times
#   ✅ <g key={i}>             // static list, no reorder → index is safe
RULE_ID="jsx-key-non-unique-field"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.tsx$ ]] || continue
  [[ -f "$file" ]] || continue
  # icon/emoji/color/label are display-only fields that commonly duplicate → key collision
  strip blank "$file" | grep -nE 'key=\{[a-zA-Z_$][a-zA-Z0-9_$.]*\.(icon|emoji|color|label)\}' | emit "$RULE_ID" "$file"
done
