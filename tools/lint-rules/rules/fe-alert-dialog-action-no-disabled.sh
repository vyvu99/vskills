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
for file in "$@"; do
  [[ "$file" =~ \.tsx$ ]] || continue
  [[ -f "$file" ]] || continue
  # Read the whole opening tag because attributes may be on later lines; a > inside {…} or a string does not close the tag
  awk '
    function scan(s,   i, c) {
      for (i = 1; i <= length(s); i++) {
        c = substr(s, i, 1)
        if (q != "") { if (c == q) q = "" }
        else if (c == "\"" || c == "\047" || c == "`") q = c
        else if (c == "{") depth++
        else if (c == "}") depth--
        else if (c == ">" && depth == 0) { tag = tag substr(s, 1, i); return 1 }
      }
      tag = tag s " "; return 0
    }
    !open && match($0, /<AlertDialogAction([ \t\r>\/]|$)/) { open = 1; line = NR; text = $0; tag = ""; q = ""; depth = 0; rest = substr($0, RSTART + 18) }
    open { if (scan(line == NR ? rest : $0)) { open = 0
      if (tag ~ /(^|[ \t])onClick=/ && tag !~ /(^|[ \t])disabled([= \t\/>]|$)/) print line ":" text } }
  ' "$file" 2>/dev/null \
    | while IFS= read -r hit; do
        printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "${hit%%:*}" "${hit#*:}"
      done
done
