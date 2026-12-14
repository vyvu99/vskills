# REPORT.md Format

Keep the section names; fix mode reads the `Status:` lines.

```
CODE REVIEW SUMMARY

REVIEWED: {target label} ({commits})   one line per target
FILES CHANGED: X
TOTAL ISSUES: M (Critical: A, Warning: B, Suggestion: C)
REVIEW CONFIDENCE: {HIGH|MEDIUM|LOW}, {reason}

CRITICAL ISSUES (fix before merge)

  1. [CRITICAL] {Title}
     File: path/file.ts:45-52
     Source: {group, lint or adversarial}
     Issue: {what goes wrong and for whom}
     Fix:
       {code}
     Status: PENDING

WARNING ISSUES (should fix)      same format
SUGGESTIONS (nice to have)       same format

PRE-EXISTING (not counted, not auto-fixed)
  {path:line and one sentence, or "none"}

FILES NOT REVIEWED
  {the SKIPPED list from CONTEXT.txt, or "none"}

CONFIDENCE NOTES
  {CONTEXT.txt NOTES, unread files, failed subagents, dropped findings}
```

HIGH: every group reviewed (by you or a subagent) and the spot-checks held. MEDIUM: a subagent failed or a finding was dropped. LOW: something needed could not be read or run.
