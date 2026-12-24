#!/bin/bash
# DB .update() in a catch block without .catch() → if the update fails, the record is stuck in its old state forever
# FIX: await db.update(...).catch(err => logger.error(err, 'failed to update status'))
# EXAMPLES:
#   ❌ } catch (err) { await db.update(table).set({ status: 'FAILED' }); }
#   ✅ } catch (err) { await db.update(table).set({ status: 'FAILED' }).catch(e => logger.error(e)); }
RULE_ID="backend-db-update-no-catch-in-catch"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Scope: backend files only
  [[ "$file" =~ (service|handler|consumer|worker|job|repository|repo)\.(ts|tsx)$ ]] || continue
  strip blank "$file" | HIT='\.(update|updateMany)[ \t]*\(' NEED='\}[ \t]*catch[ \t]*[({]|catch[ \t]*\(' NEED_FROM=-8 DENY='\.catch[ \t]*\(' DENY_TO=3 near | emit "$RULE_ID" "$file"
done
