#!/bin/bash
# Raw <FormField render={...}><FormControl><Input> boilerplate in JSX
# Rule: use the Form* wrappers from the UI component library — NEVER write raw FormField + FormControl + Input
RULE_ID="jsx-raw-form-field-boilerplate"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.tsx$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | HIT='<FormField([ \t]|$)' NEED='<FormControl>' NEED_TO=8 near | emit "$RULE_ID" "$file"
done
