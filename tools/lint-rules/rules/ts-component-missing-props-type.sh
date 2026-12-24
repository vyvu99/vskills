#!/bin/bash
RULE_ID="ts-component-missing-props-type"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.tsx$ ]] || continue
  [[ -f "$file" ]] || continue
  # Destructured props with no type, for function and arrow components, also when the props span lines
  strip blank "$file" | HIT='^(export (default )?)?(function [A-Z][a-zA-Z0-9]*[ \t]*\([ \t]*\{[^{}]*\}[ \t]*,?[ \t]*\)|const [A-Z][a-zA-Z0-9]*[ \t]*=[ \t]*\([ \t]*\{[^{}]*\}[ \t]*,?[ \t]*\)[ \t]*=>)' JOIN=12 near | emit "$RULE_ID" "$file"
done
