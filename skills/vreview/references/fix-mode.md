# Fix mode (`vreview --fix`)

Read this only when the user typed `--fix`. Fix the reported root causes, nothing else: no refactors, extra tests or docs. Fix directly; use the `fix` skill (if installed) only when the cause is unclear.

## Before touching anything

```bash
node "<skill-dir>/scripts/gather-context.js" check-fix '<report-dir if not .code-review>'
```

`<skill-dir>` is the folder of this skill's `SKILL.md`.

It checks that the current branch is the reviewed one, the working tree is clean (untracked files under `plans/` or `.vdesign/` and an untracked `.code-review-history.jsonl` do not count, and are not reviewed either) and `HEAD` holds exactly the reviewed content. If it fails, show why and stop: never switch branches, stash, commit or discard the user's work to make it pass. The review may have included uncommitted changes; the user commits them, then fix mode can run.

No `REPORT.md`: ask which issue to fix.

## Order

Finish and commit each step before the next. An empty step is "skip".

1. **Lint items** (`Source: lint`): read `~/.claude/scripts/lint-rules/rules/{rule_id}.sh` (`## FIX`), check the cited line is really wrong, and change only lines this change touched. If the rule's fix breaks a test, stop and say the rule looks wrong. One commit.
2. **CRITICAL**, batched by shared flow or file, one commit per batch.
3. **WARNING**, the same way.
4. **SUGGESTION**: each needs the user's decision. List them numbered, ask once which to apply, fix only those, one commit. The rest get `REJECTED`.

Verify each batch before committing: tests and typecheck of the packages it touched (through `jobq run --` if present; the `vci` skill if installed). If it fails, fix it or undo your own edits and mark `DEFERRED (reason)`. If nothing can verify it, say so in the item's `Status:`.

If a batch changes a shared schema or API route, run the project's `sdk:generate`, `api:generate` or `codegen` script, if any, before committing.

After each commit set `Status:` to `FIXED (commit <sha>)`, `REJECTED (reason)` or `DEFERRED (reason)`.

## Stop and ask

Use `AskUserQuestion` before a fix that:

- depends on an unclear business decision, or the report says to confirm it;
- needs a database migration, or runs `UPDATE` or `DELETE` on existing data;
- changes a package used by two or more apps or services.

## Wrap up

1. Run the project's format command if any; commit its changes separately as `chore: apply format and generated output after review fixes`.
2. Append one line per report item to `.code-review-history.jsonl`: `{date, rule_or_source, file, status}`. Commit it only if the repo already tracks it. A source rejected repeatedly is a candidate to tighten or retire.
3. Ask before deleting `.code-review/`. Never push: end with one line saying which commits are not pushed yet and, when a PR is open, that its description may need updating.
