#!/bin/bash
# CONFIRMED: hardcoded role/status/type string in a comparison
# CONFIDENCE: High — almost no false positives
# FIX: Use the Zod schema enum value — NOT a string constant or satisfies
#   ❌ clientStatus === 'archived'
#   ❌ clientStatus === ('archived' satisfies ClientStatus)  ← satisfies is still hardcoding
#   ✅ clientStatus === clientStatusSchema.enum.archived
#   ✅ clientStatus === MemberRoles.OWNER  ← if using a TS enum instead of Zod
# NOTE: also grep the satisfies pattern to catch the false-safe case
RULE_ID="ts-hardcode-role-status-string"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # skip Promise.allSettled results, chat message roles and React Query states: they are not business statuses
  S="['\"](admin|user|member|owner|manager|guest|viewer|editor|moderator|active|inactive|pending|draft|published|archived|deleted|approved|rejected|completed|failed|cancelled|processing|paid|unpaid|free|pro|enterprise)['\"]"
  strip keep "$file" | grep -nE "[!=]==[[:space:]]*\(?[[:space:]]*$S|$S[[:space:]]*[!=]==|^[[:space:]]*case[[:space:]]+$S[[:space:]]*:" \
    | grep -vE "\.status [!=]== ['\"]rejected['\"]|message\.role|([Qq]uery|[Mm]utation)[A-Za-z0-9_]*\??\.status [!=]==" | emit "$RULE_ID" "$file"
done
