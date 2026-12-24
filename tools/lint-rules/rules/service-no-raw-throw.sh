#!/bin/bash
RULE_ID="service-no-raw-throw"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ [-.](service|use-case)\.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Service layer must throw AppError subclasses only, not raw Error or HTTPException
  strip blank "$file" | grep -nE "throw new (Error|TypeError|RangeError|HTTPException)\s*\(" | emit "$RULE_ID" "$file"
done
