#!/bin/bash
# React key from a non-unique field (icon, emoji, color, label) → duplicate keys when the list has repeats
# FIX: key={item.id} or key={i} for static lists
# EXAMPLES:
#   ❌ <g key={item.icon}>     // '📝' can appear twice
#   ❌ <div key={item.color}>  // '#3b82f6' used many times
#   ✅ <g key={i}>             // static list, no reorder → index is safe
RULE_ID="jsx-key-non-unique-field"
for file in "$@"; do
  [[ "$file" =~ \.tsx$ ]] || continue
  [[ -f "$file" ]] || continue
  # icon/emoji/color are display-only fields that commonly duplicate → key collision
  # name/label/id/slug are excluded — usually unique identifiers within a list
  grep -nE 'key=\{[a-zA-Z_$][a-zA-Z0-9_$.]*\.(icon|emoji|color)\}' "$file" 2>/dev/null \
    | grep -vE "^[0-9]+:\s*//" \
    | while IFS= read -r hit; do
        printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "${hit%%:*}" "${hit#*:}"
      done
done
