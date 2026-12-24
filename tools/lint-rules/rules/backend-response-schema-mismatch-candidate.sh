#!/bin/bash
# CANDIDATE: c.json(rawVariable) in a route file — may expose DB fields that are not in the response schema
# CONFIDENCE: Medium — false positive when the variable was already schema-filtered on an earlier line
# FALSE POSITIVES: ~30% — variable already parsed by a schema but the pattern cannot detect it
# EXAMPLES:
#   ❌ c.json(plan, 200)              — plan is a raw DB entity, leaks clientSignedIp etc.
#   ✅ c.json(responseSchema.parse(plan), 200)
#   ✅ c.json({ id: plan.id, title: plan.title }, 200)
RULE_ID="backend-response-schema-mismatch-candidate"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  [[ "$file" =~ [-.](route|routes|handler|controller|router)\.(ts|tsx)$ ]] || continue
  strip blank "$file" | grep -nE "c\.json\s*\(\s*(\{[^}]*(data|result|record|item):\s*[a-z][a-zA-Z0-9_]+|[a-z][a-zA-Z0-9_]+)\s*[,)]" \
    | grep -vE "\.(parse|safeParse|omit|pick|strip|select)\s*\(|c\.json\s*\(\s*(null|true|false|undefined|0|1|\"|\[)" | emit "$RULE_ID" "$file"
done
