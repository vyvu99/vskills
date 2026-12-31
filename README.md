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
git clone https://github.com/vyvu99/vskills.git && cd vskills
./install.sh
```

The installer finds your AI CLIs and sets them up. Your existing files are kept or backed up.

- **Needs:** `bash` and `git`; Node.js for `vreview`, `vretro`, `vguide` and `vrollback`.
- **Optional:** `jq` (hooks), `gh` (GitHub skills), Node.js (lint rules).
- **Preview:** `./install.sh --dry-run` shows the changes first.
- **Update:** `git pull`, then run `./install.sh` again.

| Works with | Skills | Hooks |
|---|:---:|:---:|
| Claude Code, Codex, Command Code, Factory Droid, OpenCode | ✓ | ✓ |
| Gemini, Copilot, Kiro, Qwen, Goose, Cline, Cursor, Windsurf, Warp, Roo, Amp, Kilo, Crush, Zed, Devin, Pi, Junie | ✓ | |

Built and tested on Claude Code. OpenCode hooks need OpenCode 2 or newer.

The installer honors `CLAUDE_CONFIG_DIR`, `CODEX_HOME` and, for OpenCode, `XDG_CONFIG_HOME`; other CLIs are set up in their default folders. Tools always go to `~/.claude/scripts`.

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

`jobq` runs the heavy commands an agent starts:

- Queues them: the next one starts as soon as a CPU core is idle.
- Splits the CPU cores between running commands, and pauses the newest one only when the machine stays stuck.
- Tells the agent to split a command that runs too long.
- The installer adds a reminder hook so agents use it.

```bash
jobq run -- pnpm --filter api test   # run a command
jobq watch                           # live view (q to quit)
```

Details: [`tools/job-queue/README.md`](tools/job-queue/README.md).

## Commit reminder (on by default)

Before the first `git commit` of a set of changes, a hook makes the agent check what else the change touches:

- What it removed or renamed that something still uses.
- What else shows the same data.
- Which units of the same kind are not updated yet.
- What is left of the plan.

The agent answers, runs the same commit again, and it passes.

- **Skipped:** changes that are only docs or lock files.
- **Works in:** Claude Code, Codex, Command Code, Factory Droid.
- **Off:** `VSKILLS_RELATED_GUARD=off`.

Details: [`tools/guards/README.md`](tools/guards/README.md).

## Hooks

The installer adds these whenever `jq` is present:

| Hook | What it does | Added to | Off |
|---|---|---|---|
| `jobq-guard` | Reminds the agent to queue heavy commands | All CLIs with hooks | Remove its entry |
| `related-guard` | [Commit reminder](#commit-reminder-on-by-default) | All but OpenCode | `VSKILLS_RELATED_GUARD=off` |
| `jobq-stop-guard` | Keeps the session going while a queued job runs | All but OpenCode | Remove its entry |
| `solution-hint` | Reminds the agent to weigh solutions, and to change approach when the same problem keeps coming back | Claude Code | `VSKILLS_SOLUTION_HINT=off` |
| `read-range` | Keeps `context-mode` from cutting reads of short files | Claude Code with that plugin | `VSKILLS_READ_RANGE=off` |
| `vsweep/stop-guard.sh` | Stops a running `vsweep` from ending early | Claude Code | `rm ~/.claude/vsweep-active-*` |

Entries live in `~/.claude/settings.json`, `~/.codex/hooks.json`, `~/.commandcode/settings.json`, `~/.factory/hooks.json` and, for OpenCode, `plugins` in `~/.config/opencode/opencode.json`. A removed entry comes back the next time you run the installer.

## Uninstall

1. Delete the entries above from those files.
2. From the repo folder, remove the links:

```bash
find ~/.claude ~/.agents ~/.gemini ~/.copilot ~/.config/opencode ~/.kiro ~/.commandcode ~/.cline ~/.junie \
  -maxdepth 6 -type l -lname "$PWD/*" -delete 2>/dev/null
rm -f ~/.local/bin/jobq ~/.local/bin/stepper ~/.local/bin/lint-script
```

3. Restore any `*.bak.*` files you want back, then delete the repo folder.

## Contributing

Bug reports and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for the layout and checks. Report security problems privately, as described in [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE). Copyright (c) 2026 vyvu.
