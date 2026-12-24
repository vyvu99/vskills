#!/bin/bash
RULE_ID="ts-inline-type-in-service-route-repo"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ [-.](service|route|repository|repo|handler|controller)\.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  [[ "$file" =~ (^|/)(constants|components|hooks)/ ]] && continue # a file with "-service" in its name here is a constant/UI file, not a service layer class
  # interface/type defined inline — should be in shared schemas; a z.infer alias already derives from one
  strip blank "$file" | grep -nE "^(export )?(interface [A-Z]|type [A-Z][a-zA-Z0-9]*[[:space:]]*(<.*>)?[[:space:]]*=)" \
    | grep -vE "=[[:space:]]*z\.(infer|input|output)<" | emit "$RULE_ID" "$file"
done
