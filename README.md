# vskills

[![CI](https://github.com/vyvu99/vskills/actions/workflows/ci.yml/badge.svg)](https://github.com/vyvu99/vskills/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

🌐 English | [Tiếng Việt](README.vi.md)

Skills for the full life of a coding task: spec, plan, build, review, fix. Each skill is a plain `SKILL.md` symlinked into `~/.claude/skills` (Claude Code) and, with `--target`, the skills folders of Codex, Gemini CLI, Copilot CLI, OpenCode, Kiro and Command Code. No plugin layer, no config file.

```mermaid
flowchart LR
    idea(["idea / bug"]) --> specs["/vspecs"] --> plan["/vplan"] --> cook["/vcook"] --> review["/vreview"] --> fix["/vreview --fix"] --> ship(["ship"])
    fix -. more issues .-> review
```

## Install

Requires a CLI that loads `SKILL.md` skills (Claude Code, Codex, Gemini CLI…), `git` and `bash`. Optional: `gh` (GitHub skills), Node.js (lint rules, `check-skills`), `jq` (evals, `jobq` hooks).

```bash
git clone git@github.com:vyvu99/vskills.git && cd vskills
./install.sh
```

> [!NOTE]
> Skills are written for Claude Code, and the behaviour evals run only there. On other CLIs the installer links the files and each skill carries a tool-name note, but nobody has verified that the workflows behave the same.

| Flag | Effect |
|---|---|
| `--lang=vi` | Install the Vietnamese variant of every skill |
| `--target=<list>` | Comma list of `claude` (default), `codex`, `gemini`, `copilot`, `opencode`, `kiro`, `commandcode`, `qwen`, `amp`, `kilo`, `crush`, `zed`, `goose`, `cline`, `junie`, `agents`, or `all`. Links skills into each CLI's skills folder. Cursor, Windsurf, Roo, Factory Droid, Warp, Devin CLI and Pi read the shared `~/.agents/skills`, so `agents` covers them |
| `--with-scripts` | Also install lint rules and the `jobq` job queue |
| `--with-rules` | Replace each target's instruction file (`CLAUDE.md`, `AGENTS.md`, `GEMINI.md`…) with your `~/.claude/CLAUDE.md` (the repo starter if you have none); the old file is kept as `.bak.<timestamp>` |
| `--with-hooks` | With `--with-scripts` and `jq`, add the `jobq-guard` (PreToolUse) and `jobq-stop-guard` (Stop) hooks to the CLIs whose hook config is documented: `claude`, `codex`, `commandcode`, `droid` (the shell tool's matcher name is set per CLI). Existing hook files are backed up and your own hooks kept; running it twice adds nothing. The `vsweep` stop guard is added for `claude` only, because only Claude can arm it. Other CLIs are skipped: OpenCode and Amp take hooks as JavaScript plugins that cannot hold a turn open, and Gemini, Copilot, Qwen, Cursor, Kiro, Goose and Cline use other event names or have no verified user-level format |
| `--dry-run` | Print what would happen, change nothing |

Skills are symlinks, so editing the repo edits the installed skill. Edit the files in the repo folder, not through `~/.claude/skills/...`: some tools refuse to write through a symlink. A file, folder or symlink of your own at a destination is moved to `<path>.bak.<timestamp>`, never deleted. Re-running removes skills that were deleted from the repo.

## Skills

`*` runs only when invoked by hand.

| Skill | What it does | Example |
|---|---|---|
| `vspecs` | Writes plain-language feature specs, deciding edge cases with you | `/vspecs Feature: rebooking` |
| `vplan` | Checks each spec case against the code (PASS/FAIL/MISSING), writes a phased plan | `/vplan plans/specs/rebooking.md` |
| `vcook`* | Branch, tests first, code, review, PR from a plan or a task | `/vcook plans/rebooking` |
| `vreview` | Reviews a diff, PR, branch or directory into `.code-review/REPORT.md`; `--fix` fixes it by priority | `/vreview #482` |
| `vtickets`* | Creates or syncs a GitHub epic and sub-issues from a plan | `/vtickets plans/rebooking` |
| `vci` | Format, typecheck, build, lint (and tests with `--test`) across a JS/TS repo, fixing what fails | `/vci --changed` |
| `vdesign` | Redesigns a page or component: research, audit, fix, verify at 375/768/1280px | `/vdesign /clients/[id]` |
| `vsweep` | Unattended, time-boxed pass over a backlog; unclear items become pending decisions | `/vsweep --until 06:00` |
| `vretro` | Scans chats and memory over a period, writes a proposal report to improve everything in vskills: skills, CLAUDE.md, scripts, lint, hooks | `/vretro --from 7d` |
| `vrollback`* | Rolls back one migration on a local dev database, with confirmation | `/vrollback 0007_add_status` |
| `vguide` | Writes a role-based user guide for a product or feature | `/vguide Feature: checkout` |

Flags and edge cases are in `skills/<name>/SKILL.md`.

## Job queue (optional)

`jobq` keeps the machine responsive when Claude launches heavy commands: it runs a few at a time, limits derived from your CPU and RAM, and reports commands that exceed their time limit so they can be split.

```bash
./install.sh --with-scripts        # links jobq, stepper, lint-script into ~/.local/bin
jobq run -- pnpm --filter api test # queue a command
jobq watch                         # live view in the terminal (q to quit)
```

To have Claude reminded to use it, copy the `jobq-guard` hook (advisory, never blocks) into `~/.claude/settings.json` (needs `jq`). Details: [`scripts/job-queue/README.md`](scripts/job-queue/README.md).

## Contributing

Bug reports and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for the repo layout and checks. Report security problems privately, as described in [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE). Copyright (c) 2026 vyvu.
