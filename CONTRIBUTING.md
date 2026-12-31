# Contributing

Bug reports, ideas and pull requests are welcome. For a large change, open an issue first so we can agree on the direction.

## Repo layout

| Path | Purpose |
|---|---|
| `skills/<name>/SKILL.md` | One skill, written in English |
| `skills/_vskills-shared/` | Reference docs shared by skills |
| `claude-md/` | Starter rules the installer uses when you have no `~/.claude/CLAUDE.md` (`CLAUDE.md`, plus `jobq-rules.md`); `optional-rules.md` is not installed |
| `tools/` | Tools the installer links into `~/.claude/scripts`: `job-queue`, `lint-rules`, `guards` (hooks: commit reminder and solution hint) |
| `dev/` | For this repo only, never installed: the checks and tests below, and `dev/evals/` (trigger and behavior evals run by `dev/run-evals.sh`, which calls `claude -p` and is billable) |

## Adding or changing a skill

```bash
mkdir skills/<name>              # add SKILL.md
./install.sh
```

To remove a skill, delete its folder, grep for cross-references, and re-run `./install.sh`.

## Checks

CI runs these on every pull request (the installer and eval runner tests also on macOS). Run them before you push:

```bash
node dev/check-skills.js             # frontmatter, description length, shared-file and § pointers
./dev/test-check-skills.sh           # the checker itself
./dev/test-install.sh                # installer, against a throwaway HOME
./dev/test-run-evals.sh              # eval runner failure paths, with a fake `claude`
./tools/guards/check-related-guard    # the commit reminder hook, against throwaway repos
./tools/guards/check-solution-hint    # the solution bar reminder hook
./tools/guards/check-read-range       # the full-range Read hook
./tools/lint-rules/tests/run.sh        # every lint rule and run.sh
./tools/job-queue/check-jobq           # job queue and hooks
node --test skills/vreview/scripts/gather-context.test.js
node --test skills/vretro/scripts/retro.test.js
node skills/vdesign/scripts/ui-check.selftest.js
python3 -m pip install pillow                              # or the next one only prints SKIP
python3 skills/vdesign/scripts/measure-image.selftest.py
node skills/vguide/scripts/check-guide-test
./skills/vsweep/check-stop-guard
```

A new lint rule needs a fixture under `tools/lint-rules/tests/<rule-id>/` whose path starts with `bad`; add a `good` one when the rule has exceptions. Rules tied to one project (package names, house conventions) go in the git-ignored `tools/lint-rules/local/` (`rules/`, `rule-registry.json`, `tests/`), which `run.sh` picks up.

`run.sh` exits 0 after a scan even with violations (read the JSON), 2 when nothing could be scanned; set `LINT_STRICT=1` to get 1 on violations and 2 on any scan error.

Evals need `ANTHROPIC_API_KEY` or `CLAUDE_CODE_OAUTH_TOKEN` because each call gets an empty temporary HOME. Skills with `disable-model-invocation` only have "must not invoke" trigger cases.

## Pull requests

- One topic per pull request.
- Use [Conventional Commits](https://www.conventionalcommits.org/) (`feat:`, `fix:`, `docs:`…).
- Update both language versions of any README you touch.
- Keep project names, local paths and secrets out of skills and examples.

By contributing, you agree that your work is released under the [MIT](LICENSE) license.
