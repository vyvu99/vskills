#!/bin/bash
# z.string() for a field named status/type/role/kind/state/mode is too loose
# Use z.enum([...]) for type safety and to catch unrecognized values at parse time
# SCOPE: Schema files — where Zod schemas are defined
# EXAMPLES:
#   ❌ status: z.string()   → silent accept 'invalid-status'
#   ✅ status: z.enum(['active', 'archived', 'pending'])
RULE_ID="ts-zod-status-type-should-enum"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Scope: only scan schema files (Zod schemas should live there per project convention)
  [[ "$file" =~ (-schema|schemas?|Schema)\.(ts)$ ]] || continue
  # whole word or camelCase/snake_case suffix, so that e.g. "prototype" is not read as "type"
  strip keep "$file" | grep -nE "((^|[^A-Za-z0-9_])(status|type|role|kind|state|mode|category)|[A-Za-z0-9]_(status|type|role|kind|state|mode|category)|[a-z0-9](Status|Type|Role|Kind|State|Mode|Category))[[:space:]]*:[[:space:]]*z\.string\([[:space:]]*\)" | emit "$RULE_ID" "$file"
done
