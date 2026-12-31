# job-queue

🌐 English | [Tiếng Việt](README.vi.md)

A queue for heavy commands (test, typecheck, build, e2e, image processing...): the next one starts as soon as a CPU core is idle. Pure bash: no background process, no server.

| Component | Purpose |
|---|---|
| `jobq` | Queues commands until a core is idle, pauses the newest while the machine is stuck, keeps history, enforces a time limit only when you set one |
| `jobq-guard` | Claude Code hook that reminds Claude to queue heavy commands; it never blocks |
| `jobq-stop-guard` | Optional Claude Code hook that keeps Claude working while a background job is still running |
| `template.sh` + `lint-script` | Shared template for every test/check script, plus the template linter |
| `stepper` | Runs heavy scripts step by step; on failure it stops, and a rerun resumes from the failed step |
| `check-jobq` | Self-test for the whole toolkit, prints a single `PASS`/`FAIL` line (about 1 minute on a busy machine) |

## Installation

```bash
./install.sh   # links this folder into ~/.claude/scripts/job-queue and jobq, stepper, lint-script into ~/.local/bin
```

- `~/.local/bin` must be in `PATH`.
- The installer also adds the hooks (needs `jq`):
  - Claude, Codex, Command Code, Factory Droid: `jobq-guard` (PreToolUse) and `jobq-stop-guard` (Stop).
  - OpenCode: `opencode-plugin/`, which runs `jobq-guard` and adds its reminder to the command's result (`run_in_background` reads `background` there).

To attach the Claude hook by hand, add to `hooks.PreToolUse` in `~/.claude/settings.json`:

```json
{ "matcher": "Bash", "hooks": [{ "type": "command", "command": "$HOME/.claude/scripts/job-queue/jobq-guard", "timeout": 5 }] }
```

## Quick start

```bash
jobq run -- pnpm --filter api test        # queue, then run
jobq run -t 1800 -- pnpm test:e2e         # optional: stop it after 30 minutes
jobq logs [N]                            # recent commands with their output (1 = newest)
jobq split N -- <file...>                # cut a file list into N batches
jobq profile                             # cores, RAM and lag limit of this machine
jobq workers [N]                         # worker threads: fair share of the cores or the idle ones if more, divided by N batches, 1 while stuck; put it in --maxWorkers=$(jobq workers)
jobq each [-n MAX] -- cmd... ::: item...  # worker pool for a script already under `jobq run`: follows `jobq workers`, checked every 5s
jobq slots                               # batches to run at once: the cores that are on, 1 while stuck
jobq map [-n N] [-t SEC] -- cmd... ::: item...   # split items into batches, queue them all, wait, retry failed batches once
jobq watch [-n SECS]                      # live terminal view: CPU/RAM gauges, running, waiting and paused commands, why they wait, last 8 finished runs, redrawn every 2s, click ⧉ to copy a command, and how long commands like the running one usually take; f shows full commands, q quits
jobq status                               # running, waiting and paused commands, why they wait, CPU and free RAM
jobq stats                                # heaviest commands (run count, peak CPU/RAM, duration)
jobq clean                                # drop records of dead processes, trim history to 2000 lines
```

Exit codes: the command's own, except `124` (only with a limit you set: timed out, the whole process tree was stopped) and `130` (interrupted with Ctrl-C).

## How it works

```mermaid
flowchart LR
    A[jobq run] --> B{Oldest waiting?}
    B -- no --> B
    B -- yes --> C{Nothing running, or a core is idle and not stuck?}
    C -- no --> B
    C -- yes --> D[Run with nice, heap cap; record history]
    D --> E{Stuck for 10s with 2+ running?}
    E -- yes --> F[Pause the newest until recovery or 30s]
```

**Letting a command in**

- Commands start in the order they arrived.
- When nothing is running, the next one starts at once.
- Otherwise it waits until the machine is not stuck and at least one core is idle.
  - The CPU reading must be newer than the last start, so one old reading cannot let a whole burst in.
- RAM, swap and `--cost` never make a command wait. The `-t` limit starts counting when the command starts.

**While commands run**

- They run with `nice`, and the Node heap cap is all of RAM.
- The only brake: the machine is stuck (a 0.1s sleep wakes 5s or more late) for 10 seconds with 2 or more commands running. Then the newest one is paused.
  - It resumes when the lag is gone, or after 30 seconds. The next pause is at least 20 seconds later.
  - RAM pressure and paging never pause anything.
- A nested `jobq` call runs at once, inside the outer command; its `-t` is ignored with a warning.
- When you run `jobq` in a terminal, the command gets no keyboard input: a question such as `y/n` reads end-of-input.

**Worker threads**

- Each command gets the larger of two figures, from 1 to the number of cores the system has on (macOS turns the fast ones off in Low Power Mode or when hot; `jobq status` says so):
  - a fair share: the cores divided by the running commands, rounded up;
  - the cores that are idle right now, so commands that mostly wait on disk or network leave theirs to others.
- A lone command gets every core. While the machine is stuck, the answer is 1.
- `JOBQ_WORKERS` is set from this when the command starts. `jobq workers N` divides it by N batches.

`jobq profile` prints the figures for your machine. In a container, the cgroup CPU and memory limits replace the host's figures when they are smaller.

**Headless Chrome is silent.** A queued Node or Bun script that starts a headless Chrome gets no audio output, so the OS audio service is left alone. A script whose source mentions audio or sound keeps it, and so does a headed browser or a test runner (`quiet-chrome.cjs`).

## Configuration

- No config file.
- A running command has no time limit.
- Per command you can set `-t` for maximum run time in seconds (or `JOBQ_TIMEOUT`).
- `--cost` is still accepted and ignored, so older scripts keep working.
- Other `JOBQ_*` variables in the `jobq` file are only for tests.

## Command history and output

- The 50 most recent commands are kept in `~/.cache/jobq/runs/`: details (`.meta`) and output (`.log`).
- You still see output live, with stdout and stderr merged.
- Only the last 512KB per command is kept.
- View with `jobq logs`.
- A command killed with `kill -9` is recorded as exit 137.

## The `jobq-guard` hook

- **Advisory only:** if a heavy command skips `jobq run`, it adds a one-line reminder for Claude and lets it run.
- **Always exits 0:** a missed command only makes the machine slow, a wrong block leaves the agent stuck.

- **Heavy commands:**
  - Package scripts: `test`, `check`, `typecheck`, `build`, `lint`, `e2e`, `verify`.
  - JS/TS tools: `tsc`, `vitest`, `jest`, `playwright`, `eslint`, `turbo`, `next build`...
  - Others: `cargo`, `go`, `pytest`, `gradle`, `docker build`, `ffmpeg`, `check-*.sh`...
  - Also seen through `timeout`, `nohup`, `npx`, `pnpm -C dir` or a full path.
  - The full list is `heavy()` in the hook.
- **Other reminders:** run `jobq` in the background (`JOBQ_FG=1` silences it), one heavy command per `jobq run`, give `turbo` a `--filter`, and do not treat `jobq status` as a reason to stop pushing. `JOBQ_WHOLE=1` silences the split reminders.

**Automatic batching** is done by `jobq` itself:

- Applies to `vitest run`, `jest`, `playwright` (also behind `npx` or `pnpm exec`) with no shard, filter or file argument.
- Splits into half as many shards as cores (2 to 6).
- Not split with `--coverage`, `--reporter`, `--outputFile`, `--list`, `--version` or `--help`.
- Run again whole when the output shows batches cannot judge it: fewer test files than shards, or coverage switched on in the config.
- Output is grouped per shard; the exit code is the largest one.
- Put `JOBQ_WHOLE=1` before the command to run it whole.

To remove the hook, delete its entry from `hooks.PreToolUse`.

## The `jobq-stop-guard` hook

- **Does:** if a `jobq` job from this session folder is still running, blocks the stop once and asks Claude to finish independent work.
- **How often:** at most once every 10 minutes per session. A reminder that led to nothing doubles the wait; one that led to work sets it back to 10 minutes.
- **Add it** to the `hooks.Stop` array:

```json
{ "hooks": [{ "type": "command", "command": "$HOME/.claude/scripts/job-queue/jobq-stop-guard", "timeout": 10 }] }
```

## Writing a new test/check script

Every new script starts from `template.sh` and then goes through `lint-script`:

```bash
cp template.sh check-foo.sh && lint-script check-foo.sh
```

`template.sh` already has what a script must have:

- `#!/usr/bin/env bash`, `Usage:` on line 2, `set -euo pipefail`.
- `--help` and `--scope`.
- A `trap` that removes temp files, and a final `echo "PASS: ..."`.
- `exec jobq run -- bash "$0"`, so it queues even when called directly.

`lint-script` also rejects:

- Self-parallelism (`&`, `xargs -P`).
- More than 2 workers.
- Over 120 lines.

A heavy script (over 120 lines, running over 2 minutes, or with multiple phases) is split into a folder of `NN-name.sh` files and run with `stepper`:

```bash
stepper scripts/x/steps                   # run in order, each step through jobq
stepper <dir> --from 03                   # start from step 03
stepper <dir> --reset                     # clear state, start over from the beginning
```

A failing step stops there; after fixing, rerun the same command to resume from the failed step; steps that already `PASS` are not rerun.

## Common problems

- **"cannot write the state folder":** `~/.cache/jobq` is read-only (some sandboxes) or the disk is full. Point `JOBQ_DIR` at a writable folder.
- **Exit `124`:** the command passed the limit you set with `-t` or `JOBQ_TIMEOUT`.
  - `jobq` prints "TIMED OUT" and the last output lines, so you see how far it got.
- **A child command spawns many workers on its own:** `jobq` cannot limit that. Pass `--concurrency`, `--maxWorkers` or `--workers` with `$(jobq workers)`.
- **CPU/RAM measurements are only approximate:** they come from `ps` every 2 seconds, RAM is summed so it may overcount for processes sharing memory, and processes that detach into their own group (like Chrome) may not be counted.
- **Your dev servers (api, web) do not go through `jobq`:** they are never paused and add to the machine load.
