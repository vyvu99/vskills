#!/bin/bash
# CANDIDATE: HTTP/API client created inside a function/component body instead of at module level
# CONFIDENCE: Medium — false positive when the client needs per-request dynamic config
# FIX: Move it to module level (singleton) — avoids re-allocating on every render/request
# SCOPE: Frontend files only — avoids false positives on backend Map/Set constructors
# EXAMPLES:
#   ❌ function MyComponent() { const apiClient = new ApiClient(); ... }
#   ✅ const apiClient = new ApiClient();  ← module level
RULE_ID="frontend-api-client-in-component-body"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Scope: only scan frontend directories — avoids false positives from backend files
  [[ "$file" =~ (^|/)(components|hooks|app|pages|features)/ ]] || continue
  strip blank "$file" | grep -nE "^\s{2,}const\s+\w*(Client|Api|Sdk|Http)\w*\s*=" \
    | grep -vE "=\s*use[A-Z]|=\s*new\s+(Map|Set|Date|Error|URL|URLSearchParams|FormData|Promise|RegExp|AbortController)\s*[\(\[]" | emit "$RULE_ID" "$file"
done
