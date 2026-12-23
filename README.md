# vskills

[![CI](https://github.com/vyvu99/vskills/actions/workflows/ci.yml/badge.svg)](https://github.com/vyvu99/vskills/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

🌐 English | [Tiếng Việt](README.vi.md)

**Skills that carry a coding task from idea to pull request: spec, plan, build, check, review, fix.**
Each skill is a plain `SKILL.md` file. One command links them into every AI coding CLI on your machine. No plugin layer, no config file.

## The flow

```mermaid
flowchart LR
    start(["Idea or bug"]) --> specs["/vspecs<br/>what to build"]
    specs --> plan["/vplan<br/>how to build it"]
    plan --> cook["/vcook<br/>build it"]
    cook --> ci["/vci<br/>format, types, build"]
    ci --> review["/vreview<br/>find problems"]
    review -->|issues| fix["/vreview --fix<br/>fix them"]
    fix --> review
    review -->|clean| ship(["Ship"])

    classDef step fill:#e8f1ff,stroke:#3b82f6,color:#0b2a5b
    classDef edge fill:#e9f9ee,stroke:#22a559,color:#0b3d1f
    class specs,plan,cook,ci,review,fix step
    class start,ship edge
```

## Install

```bash
git clone git@github.com:vyvu99/vskills.git && cd vskills
./install.sh
```

Needs `bash` and `git`. Optional: `jq` (hooks), `gh` (GitHub skills), Node.js (lint rules). Run it again after a `git pull` to update.

The installer finds the AI CLIs on your machine and sets up each one: skills, one shared rules file, job queue hooks and scripts.

| CLI | Skills | Hooks |
|---|:---:|:---:|
| Claude Code, Codex, Command Code, Factory Droid | ✓ | ✓ |
| OpenCode | ✓ | ✓ (plugin) |
| Gemini, Copilot, Kiro, Qwen, Goose, Cline | ✓ | not yet |
| Cursor, Windsurf, Warp, Roo, Amp, Kilo, Crush, Zed, Devin, Pi, Junie | ✓ | not yet |

A CLI counts as installed when its command is on your `PATH`. Editors with no command (Cline, Zed, Junie, Cursor) count by their config folder.

- **Safe by default.** Nothing of yours is deleted. A file in the way is moved to `<name>.bak.<time>` (a skill folder you linked yourself goes to `skills.bak/`), your own hooks and instruction files are kept, and running again adds nothing twice.
- **Edit in the repo.** Skills are symlinks, so edit the files in this folder, not through `~/.claude/skills/...`.
- **Preview first.** `--dry-run` shows what would happen and changes nothing.

> [!NOTE]
> Skills are written for Claude Code, and the behavior tests run only there. On other CLIs the files link and load, but nobody has checked that the workflows behave the same.

## Skills

`*` runs only when you type it.

| Skill | What it does | Example |
|---|---|---|
| `vspecs` | Writes plain-language feature specs, settling edge cases with you | `/vspecs Feature: rebooking` |
| `vplan` | Checks each spec case against the code, writes a phased plan | `/vplan plans/specs/rebooking.md` |
| `vcook`* | Branch, tests first, code, review, PR from a plan or a task | `/vcook plans/rebooking` |
| `vci` | Format, typecheck, build, lint (and tests) across a JS/TS repo, fixing what fails | `/vci --changed` |
| `vreview` | Reviews a diff, PR, branch or folder into `.code-review/REPORT.md`; `--fix` repairs it by priority | `/vreview #482` |
| `vdesign` | Redesigns a page or component: research, audit, fix, check at 3 screen sizes | `/vdesign /clients/[id]` |
| `vsweep` | Works through a backlog unattended with a deadline; unclear items wait for your decision | `/vsweep --until 06:00` |
| `vguide` | Writes a user guide per role for a product or feature | `/vguide Feature: checkout` |
| `vrollback`* | Rolls back one migration on a local dev database, after you confirm | `/vrollback 0007_add_status` |
| `vretro` | Looks back over a period and proposes improvements to skills, rules, scripts and hooks | `/vretro --from 7d` |

Flags and edge cases live in `skills/<name>/SKILL.md`.

## Job queue (optional)

`jobq` keeps your machine responsive when an agent starts heavy commands:

- Starts as many commands as your RAM allows.
- Paces the CPU while they run: background priority, and the newest command is paused when the machine lags.
- Tells the agent to split a command that runs too long.
- The installer adds a reminder hook so agents use it.

```bash
jobq run -- pnpm --filter api test   # queue a command
jobq watch                           # live view (q to quit)
```

Details: [`tools/job-queue/README.md`](tools/job-queue/README.md).

## Commit reminder (on by default)

Before the first `git commit` of a set of changes, a hook asks the agent four questions about what else the change touches: what it removed or renamed, what else shows the same data, which units of the same kind are not updated yet, and what is left of the plan. The agent answers, then runs the same commit again and it passes. Changes that are only docs or lock files are skipped. The hook is registered for Claude Code, Codex, Command Code and Factory Droid; other CLIs read the skills but do not get it. Turn it off with `VSKILLS_RELATED_GUARD=off`.

Details: [`tools/guards/README.md`](tools/guards/README.md).

## Contributing

Bug reports and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for the layout and checks. Report security problems privately, as described in [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE). Copyright (c) 2026 vyvu.
