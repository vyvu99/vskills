#!/bin/bash
RULE_ID="jsx-hardcode-color"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(tsx|ts|css)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Hardcoded hex/rgb/hsl; rgb(var(--x)) reads a design token and is fine
  strip keep "$file" | grep -nE "\[#[0-9a-fA-F]{3,8}\]|(rgb|rgba|hsl|hsla)[[:space:]]*\([[:space:]]*[0-9.]|(color|background|backgroundColor|borderColor|fill|stroke)[[:space:]]*:[[:space:]]*[\"']#[0-9a-fA-F]{3,8}[\"']" | emit "$RULE_ID" "$file"
done
