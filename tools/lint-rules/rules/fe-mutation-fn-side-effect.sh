#!/usr/bin/env bash

## RULE: fe-mutation-fn-side-effect
## PROBLEM: setState call inside mutationFn body — side effects belong in onMutate/onSuccess/onSettled
## FIX: move setState to onMutate (set) / onSettled (clear)
## HARVESTED FROM: .code-review/ — C7: setCopyingId inside mutationFn gets stuck on retry/unmount

## SCOPE: *.ts, *.tsx (hooks, components with useMutation)

## EXAMPLES:
## ❌ mutationFn: async (x) => { setLoading(true); await api.call(x) }
## ✅ onMutate: (x) => { setLoading(true) }, onSettled: () => { setLoading(false) }

RULE_ID="fe-mutation-fn-side-effect"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | HIT='mutationFn[ \t]*:[ \t]*async' NEED='(^|[^A-Za-z0-9_])set[A-Z][a-zA-Z]+\(' NEED_FROM=1 NEED_TO=8 near | emit "$RULE_ID" "$file"
done
