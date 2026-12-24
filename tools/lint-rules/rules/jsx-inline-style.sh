#!/bin/bash
RULE_ID="jsx-inline-style"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(tsx|ts)$ ]] || continue
  [[ -f "$file" ]] || continue
  # A style object with any runtime value cannot be written as Tailwind classes, so only all-literal ones are reported
  strip blank "$file" | LC_ALL=C awk '
    /style=\{styles\.|<style([ \t>]|$)/ { print NR }
    !open && (i = index($0, "style={{")) { open = NR; body = ""; $0 = substr($0, i + 8) }
    open {
      j = index($0, "}}")
      body = body " " (j ? substr($0, 1, j - 1) : $0)
      if (j || NR - open > 30) {
        if (body ~ /^([ \t]*([A-Za-z_][A-Za-z0-9_]*|"")[ \t]*:[ \t]*(""|``|-?[0-9.]+)[ \t]*,?)*[ \t]*$/) print open
        open = 0
      }
    }' | emit "$RULE_ID" "$file"
done
