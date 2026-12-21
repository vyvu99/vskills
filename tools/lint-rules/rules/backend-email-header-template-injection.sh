#!/bin/bash
# Template literal in an email subject/header → CRLF injection risk
# An attacker injects "\r\nBCC: victim@evil.com" through a user-controlled field
# FIX: sanitize by stripping \r \n before using the value in a header
# EXAMPLES:
#   ❌ subject: `Hi ${senderName}, you received...`   ← senderName may contain \r\n
#   ✅ subject: `Hi ${sanitizeEmailHeader(senderName)}, you received...`
RULE_ID="backend-email-header-template-injection"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Scope: mail/email/notification service files
  [[ "$file" =~ (mail|email|notification|mailer)\.(service|handler|util)\.(ts)$ ]] || continue
  # Detect: template literal used directly in email header fields with user-controlled interpolation
  grep -nE '(subject|from|to|cc|bcc|replyTo|reply_to)\s*:\s*`[^`]*\$\{' "$file" 2>/dev/null \
    | grep -vE "^[0-9]+:\s*//" \
    | while IFS= read -r hit; do
        printf '%s\t%s\t%s\t%s\n' "$RULE_ID" "$file" "${hit%%:*}" "${hit#*:}"
      done
done
