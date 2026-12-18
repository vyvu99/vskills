# vskills

[![CI](https://github.com/vyvu99/vskills/actions/workflows/ci.yml/badge.svg)](https://github.com/vyvu99/vskills/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

🌐 English | [Tiếng Việt](README.vi.md)

Skills for the full life of a coding task: spec, plan, build, review, fix. Each skill is a plain `SKILL.md` symlinked into the skills folder of every AI coding CLI found on your machine. No plugin layer, no config file.

```mermaid
flowchart LR
    idea(["idea / bug"]) --> specs["/vspecs"] --> plan["/vplan"] --> cook["/vcook"] --> review["/vreview"] --> fix["/vreview --fix"] --> ship(["ship"])
    fix -. more issues .-> review
```

## Install

Requires a CLI that loads `SKILL.md` skills (Claude Code, Codex, OpenCode…), `git` and `bash`. Optional: `jq` (hooks, evals), `gh` (GitHub skills), Node.js (lint rules, `check-skills`).
```bash
git clone git@github.com:vyvu99/vskills.git && cd vskills
./install.sh
```

> [!NOTE]
> Skills are written for Claude Code, and the behaviour evals run only there. On other CLIs the installer links the files and each skill carries a tool-name note, but nobody has verified that the workflows behave the same.

There are two options: `--dry-run` (print what would happen, change nothing) and `--lang=vi` (install the Vietnamese variant of every skill; `en` is the default). The installer looks for each CLI (its command on `PATH`; for editors and extensions with no command, such as Cline, Zed, Junie and Cursor, its config folder; Claude Code always). A leftover folder of a removed CLI does not count and, for every one it finds:

| Step | What it does |
|---|---|
| Skills | Symlinks every skill into the CLI's skills folder. Claude, Gemini, Copilot, OpenCode, Kiro, Command Code, Cline and Junie have their own; Codex, Qwen, Amp, Kilo, Crush, Zed, Goose, Factory Droid, Cursor, Windsurf, Warp, Devin CLI, Pi and Roo read the shared `~/.agents/skills` |
| Scripts | Links the lint rules and the `jobq` job queue into `~/.claude/scripts`, and `jobq`, `stepper`, `lint-script` into `~/.local/bin` |
| Instruction file | Links the CLI's instruction file (`AGENTS.md`, `GEMINI.md`…) to your `~/.claude/CLAUDE.md`, so one edit reaches all. A file the CLI already has is kept; with no `CLAUDE.md` yet, the repo starter creates it |
| Hooks | With `jq`, adds the `jobq-guard` (PreToolUse) and `jobq-stop-guard` (Stop) hooks to Claude, Codex, Command Code and Factory Droid, and a reminder plugin to OpenCode. The shell tool's name differs per CLI, so each gets its own matcher. Your hook files are backed up and your own hooks kept; running again adds nothing. The `vsweep` stop guard goes to Claude only, because only Claude can arm it |

Other CLIs get skills but no hooks: Gemini, Copilot, Qwen, Cursor, Kiro, Goose and Cline use other event names or have no verified user-level format. Without `--lang`, a locale starting with `vi` gives the Vietnamese skills, anything else English.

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
./install.sh                        # also links jobq, stepper, lint-script into ~/.local/bin
jobq run -- pnpm --filter api test # queue a command
jobq watch                         # live view in the terminal (q to quit)
```

The installer also adds the `jobq-guard` hook (advisory, never blocks) to the CLIs that support hooks, so the agent is reminded to use it (needs `jq`). Details: [`scripts/job-queue/README.md`](scripts/job-queue/README.md).

## Contributing

Bug reports and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for the repo layout and checks. Report security problems privately, as described in [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE). Copyright (c) 2026 vyvu.
