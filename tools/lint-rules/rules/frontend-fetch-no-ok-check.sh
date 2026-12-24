#!/bin/bash
# fetch() response without a res.ok check → an HTML error page is treated like a valid response
# FIX: if (!res.ok) throw new Error(`fetch failed: ${res.status}`)
# EXAMPLES:
#   ❌ const res = await fetch(url); const blob = await res.blob();
#   ✅ const res = await fetch(url); if (!res.ok) throw new Error(...); const blob = await res.blob();
RULE_ID="frontend-fetch-no-ok-check"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | HIT='await fetch[ \t]*\(|=[ \t]*fetch[ \t]*\(|return[ \t]+fetch[ \t]*\(.*\.then' JOIN=2 DENY='\.ok([^A-Za-z0-9_]|$)|\.status([^A-Za-z0-9_]|$)|if.*ok' DENY_TO=5 near | emit "$RULE_ID" "$file"
done
