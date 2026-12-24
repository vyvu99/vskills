#!/usr/bin/env bash

## RULE: fe-dialog-finally-close
## PROBLEM: setOpen(false) inside finally block — dialog closes even on error, user loses entered input
## FIX: move setOpen(false) to onSuccess callback only
## HARVESTED FROM: .code-review/ — W9: setOpen(false) in finally closes the dialog on error

## SCOPE: *.ts, *.tsx (dialogs, modals with mutation handlers)

## EXAMPLES:
## ❌ } finally { setOpen(false) }
## ✅ onSuccess: () => { setOpen(false) }

RULE_ID="fe-dialog-finally-close"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | HIT='^[ \t]*\}[ \t]*finally[ \t]*\{' NEED='set(Open|IsOpen|Visible|Show)\(false\)' NEED_TO=15 BLOCK=1 near | emit "$RULE_ID" "$file"
done
