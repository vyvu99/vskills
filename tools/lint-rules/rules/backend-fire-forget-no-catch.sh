#!/bin/bash
# Fire-and-forget async call without .catch() → silent failure, HIPAA audit gap
# Pattern: method call with no await on the same line → the caller does not handle the rejection
# FIX: Add .catch((err) => logAsyncFailure('context', err, { metadata }))
# EXAMPLES:
#   ❌ activityLog.logHistory(...)                        ← no await, no .catch()
#   ✅ activityLog.logHistory(...).catch((err) => logAsyncFailure('audit', err))
RULE_ID="backend-fire-forget-no-catch"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Scope: service, route, handler files — where fire-and-forget usually happens
  [[ "$file" =~ -(service|route|handler|controller)\.(ts|tsx)$ ]] || continue
  strip blank "$file" | grep -nE "\.(logHistory|logEvent|logAccess|logCreate|logUpdate|logDelete|sendEmail|sendPushNotification|sendNotification|notifyUser|dispatchEvent)\s*\(" \
    | grep -vE "^[0-9]+:\s*await\s+|^[0-9]+:\s*\w.*=\s*await|\.catch\s*\(" | emit "$RULE_ID" "$file"
done
