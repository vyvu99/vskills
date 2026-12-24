#!/usr/bin/env bash

## RULE: fe-json-stringify-memo-deps
## PROBLEM: JSON.stringify(array/object) inside useMemo/useCallback/useEffect dependency array
##   creates a new string on every render — defeats memoization purpose
## FIX: Use stable reference, individual fields, or join() of primitive IDs as deps
## HARVESTED FROM: .code-review/ — W8: JSON.stringify deps in notes-container.tsx

## SCOPE: *.tsx, *.ts (React components and hooks)

## EXAMPLES:
## ❌ useMemo(() => ..., [JSON.stringify(list)])
## ❌ useCallback(() => ..., [JSON.stringify(ids)])
## ✅ useMemo(() => ..., [list.length, list[0]?.id])
## ✅ useMemo(() => ..., [ids.join(',')])

RULE_ID="fe-json-stringify-memo-deps"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | HIT='(useMemo|useCallback|useEffect)[ \t]*\(' NEED='JSON\.stringify' NEED_TO=10 near | emit "$RULE_ID" "$file"
done
