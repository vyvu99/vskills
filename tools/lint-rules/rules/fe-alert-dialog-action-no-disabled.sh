#!/usr/bin/env bash

## RULE: fe-alert-dialog-action-no-disabled
## PROBLEM: <AlertDialogAction onClick=...> without disabled prop — double-submit risk during async mutations
## FIX: add disabled={isPending} to AlertDialogAction
## HARVESTED FROM: .code-review/ — W11: NoteTemplateEditWarningDialog confirm button not protected

## SCOPE: *.tsx

## EXAMPLES:
## ❌ <AlertDialogAction onClick={handleDelete}>
## ✅ <AlertDialogAction onClick={handleDelete} disabled={isPending}>

RULE_ID="fe-alert-dialog-action-no-disabled"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.tsx$ ]] || continue
  [[ -f "$file" ]] || continue
  # Read the whole opening tag because attributes may be on later lines
  strip keep "$file" | TAG=AlertDialogAction LC_ALL=C awk -f "$LIB/tags.awk" \
    | LC_ALL=C awk '/[ \t:]onClick=/ && !/[ \t:]disabled([= \t\/>]|$)/' \
    | emit "$RULE_ID" "$file"
done
