#!/bin/bash
# CANDIDATE: UPPER_CASE constant redefined in a non-shared file although packages/shared already exports it
# CONFIDENCE: Medium — may be an intentional local override or an unrelated same name
# FALSE POSITIVES: ~20% — same name but different meaning (e.g. local STATUS vs shared STATUS)
# EXAMPLES:
#   ❌ const STATUS_LABELS = { ... }  in an app file when the shared package already exports STATUS_LABELS
#   ✅ import { STATUS_LABELS } from '<shared-package>'
RULE_ID="shared-constant-maybe-redefined-candidate"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

# Locate the git root to find packages/shared
GIT_ROOT=$(git rev-parse --show-toplevel 2>/dev/null)
[[ -z "$GIT_ROOT" ]] && exit 0

# Find the shared package dir (try common paths)
SHARED_DIR=""
for candidate in "packages/shared/src" "packages/shared" "libs/shared/src" "libs/shared"; do
  if [[ -d "$GIT_ROOT/$candidate" ]]; then
    SHARED_DIR="$GIT_ROOT/$candidate"
    break
  fi
done
[[ -z "$SHARED_DIR" ]] && exit 0

# Rescan on every run: a cached list would not see newly exported constants
SHARED_CONSTS=$(grep -r -hE "^export (const|enum) [A-Z][A-Z_0-9]+" "$SHARED_DIR" --include="*.ts" --exclude-dir=node_modules 2>/dev/null \
  | grep -oE "(const|enum) [A-Z][A-Z_0-9]+" \
  | grep -oE "[A-Z][A-Z_0-9]+" \
  | sort -u)
[[ -n "$SHARED_CONSTS" ]] || exit 0

for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Skip the shared package and the ui package
  [[ "$file" =~ packages/(shared|ui)/ ]] && continue
  # Match both with and without a type annotation: const FOO = ... or const FOO: Type = ...
  strip keep "$file" | grep -nE "^(export\s+)?const [A-Z][A-Z_0-9]+\s*(:[^=]+)?\s*=" \
    | while IFS= read -r hit; do
        const_name=$(echo "${hit#*:}" | grep -oE "[A-Z][A-Z_0-9]+" | head -1)
        [[ -n "$const_name" ]] && grep -qxF "$const_name" <<< "$SHARED_CONSTS" && echo "${hit%%:*}"
      done | emit "$RULE_ID" "$file"
done
