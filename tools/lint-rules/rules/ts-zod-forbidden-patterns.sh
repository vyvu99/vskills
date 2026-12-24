#!/bin/bash
RULE_ID="ts-zod-forbidden-patterns"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # z.any(), z.unknown(), deprecated z.string().datetime(), z.record(z.string(), z.unknown()), also when the chain wraps
  {
    strip blank "$file" | grep -nE "z\.any\(\)|z\.unknown\(\)|\.string\(\)\.datetime\(|z\.record\(z\.string\(\), z\.unknown\(\)\)"
    strip blank "$file" | HIT='^[ \t]*\.(any|unknown)\(\)' NEED='(^|[^A-Za-z0-9_])z[ \t]*$' NEED_FROM=-1 NEED_TO=-1 near
    strip blank "$file" | HIT='^[ \t]*\.datetime\(' NEED='string\(\)[ \t]*$' NEED_FROM=-1 NEED_TO=-1 near
  } | emit "$RULE_ID" "$file"
done
