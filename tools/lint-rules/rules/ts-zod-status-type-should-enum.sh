#!/bin/bash
# z.string() for a field named status/type/role/kind/state/mode is too loose
# Use z.enum([...]) for type safety and to catch unrecognized values at parse time
# SCOPE: Schema files — where Zod schemas are defined
# EXAMPLES:
#   ❌ status: z.string()   → silent accept 'invalid-status'
#   ✅ status: z.enum(['active', 'archived', 'pending'])
RULE_ID="ts-zod-status-type-should-enum"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Scope: only scan schema files (Zod schemas should live there per project convention)
  [[ "$file" =~ (-schema|schemas?|Schema)\.(ts)$ ]] || continue
  grep -nE '(status|type|role|kind|state|mode|category)\s*:\s*z\.string\(\s*\)' "$file" 2>/dev/null \
    | grep -vE "^[0-9]+:\s*//" \
    | while IFS= read -r hit; do
        printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "${hit%%:*}" "${hit#*:}"
      done
done
