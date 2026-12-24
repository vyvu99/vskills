#!/bin/bash
# void operator on an async function call → floating promise, the error is swallowed completely
# FIX: asyncFn().catch(() => setStatus('failed')) or .catch(logAsyncFailure)
# EXAMPLES:
#   ❌ void downloadPdfFile(url);
#   ❌ void sendAnalytics(data);
#   ✅ downloadPdfFile(url).catch(() => setStatus('failed'));
RULE_ID="frontend-void-async-call"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  strip blank "$file" | grep -nE '\bvoid\s+[a-zA-Z_][a-zA-Z0-9_.]*\s*\(' \
    | grep -vE 'Promise<void>|\):\s*void\b|=>\s*void\b|void\s+0\b|return\s+void\b' | emit "$RULE_ID" "$file"
done
