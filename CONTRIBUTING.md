# Contributing

Bug reports, ideas and pull requests are welcome. For a large change, open an issue first so we can agree on the direction.

## Repo layout

| Path | Purpose |
|---|---|
| `skills/<name>/SKILL.md`, `SKILL.vi.md` | One skill, English and Vietnamese with the same line count |
| `skills/_vskills-shared/` | Reference docs shared by skills |
| `claude-md/` | Starter rules for `--with-rules` (`CLAUDE.md`, plus `jobq-rules.md` with `--with-scripts`); `optional-rules.md` is not installed |
| `evals/` | Trigger and behavior evals (`scripts/run-evals.sh`, calls `claude -p`, billable) |
| `web/` | Local webapp used by `vspecs` |
| `scripts/` | Opt-in tools: `lint-rules`, `job-queue` |

## Adding or changing a skill

```bash
mkdir skills/<name>              # add SKILL.md and SKILL.vi.md
./install.sh
```

To remove a skill, delete its folder, grep for cross-references, and re-run `./install.sh`.

## Checks

CI runs these on every pull request. Run them before you push:

```bash
node scripts/check-skills.js             # frontmatter, description length, EN/VI parity, shared-file and § pointers
./scripts/test-check-skills.sh           # the checker itself
./scripts/test-install.sh                # installer, against a throwaway HOME
./scripts/test-run-evals.sh              # eval runner failure paths, with a fake `claude`
./scripts/lint-rules/tests/run.sh        # every lint rule and run.sh
./scripts/job-queue/check-jobq           # job queue and hooks
node --test web/server.test.mjs          # webapp server
```

A new lint rule needs a fixture under `scripts/lint-rules/tests/<rule-id>/` whose path starts with `bad`; add a `good` one when the rule has exceptions. Rules tied to one project (package names, house conventions) go in the git-ignored `scripts/lint-rules/local/` (`rules/`, `rule-registry.json`, `tests/`), which `run.sh` picks up.

`run.sh` exits 0 after a scan even with violations (read the JSON), 2 when nothing could be scanned; set `LINT_STRICT=1` to get 1 on violations and 2 on any scan error.

Evals need `ANTHROPIC_API_KEY` or `CLAUDE_CODE_OAUTH_TOKEN` because each call gets an empty temporary HOME. Skills with `disable-model-invocation` only have "must not invoke" trigger cases.

## Pull requests

- One topic per pull request.
- Use [Conventional Commits](https://www.conventionalcommits.org/) (`feat:`, `fix:`, `docs:`…).
- Update both language versions of any skill or README you touch.
- Keep project names, local paths and secrets out of skills and examples.

By contributing, you agree that your work is released under the [MIT](LICENSE) license.
