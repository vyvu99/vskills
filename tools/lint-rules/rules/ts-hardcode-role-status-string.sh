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
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # skip Promise.allSettled results and chat message roles: they are not business statuses
  grep -nE "[!=]==\s*\(?\s*['\"](admin|user|member|owner|manager|guest|viewer|editor|moderator|active|inactive|pending|draft|published|archived|deleted|approved|rejected|completed|failed|cancelled|processing|paid|unpaid|free|pro|enterprise)['\"]" "$file" 2>/dev/null \
    | grep -vE "\.status [!=]== ['\"]rejected['\"]|message\.role" \
    | while IFS= read -r hit; do
        printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "${hit%%:*}" "${hit#*:}"
      done
done
