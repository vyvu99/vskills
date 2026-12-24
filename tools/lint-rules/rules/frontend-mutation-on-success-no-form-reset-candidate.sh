#!/bin/bash
# CANDIDATE: useMutation onSuccess without form.reset() — the form may reopen with stale data
RULE_ID="frontend-mutation-on-success-no-form-reset-candidate"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.tsx$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | HIT='(^|[^A-Za-z0-9_])onSuccess[ \t]*:' NEED='useMutation' NEED_FROM=-20 NEED_TO=-1 DENY='\.reset[ \t]*\(' DENY_TO=8 near | emit "$RULE_ID" "$file"
done
