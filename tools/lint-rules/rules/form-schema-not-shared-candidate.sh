#!/bin/bash
# CANDIDATE: form file defines z.object({ inline instead of importing the schema from shared
# CONFIDENCE: Medium — a local form schema is valid, but check that its constraints match the shared schema
# FALSE POSITIVES: ~40% — a form may use a local schema with a valid mapping
# EXAMPLES:
#   ❌ z.object({ signatureName: z.string().min(1) })  in form.tsx — missing .max(200) from the shared schema
#   ✅ import { signTreatmentPlanSchema } from '<shared-package>/schemas'
RULE_ID="form-schema-not-shared-candidate"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Only check form/modal/dialog components
  [[ "$file" =~ [Ff]orm\.(ts|tsx)$|-(form|modal|dialog|sheet)\.(ts|tsx)$ ]] || continue

  # Skip if the file already imports a schema/validation symbol from any module
  # (scoped package, path alias, or relative import — no hardcoded project name)
  if grep -E "^\s*import\b.*\bfrom\s+['\"]" "$file" 2>/dev/null \
      | grep -qiE "(schema|validation)"; then
    continue
  fi

  # Flag: inline z.object({ definition
  grep -nE "z\.object\s*\(\s*\{" "$file" 2>/dev/null \
    | grep -v "^[0-9]*:.*[/][/]" \
    | while IFS= read -r hit; do
        printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "${hit%%:*}" "${hit#*:}"
      done
done
