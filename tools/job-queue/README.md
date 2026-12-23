# job-queue

🌐 English | [Tiếng Việt](README.vi.md)

A queue for heavy commands (test, typecheck, build, e2e, image processing...) so the machine does not get overloaded when Claude runs many jobs at once. Pure bash: no background process, no server.

| Component | Purpose |
|---|---|
| `jobq` | Queues commands, gates admission by RAM, paces CPU while commands run, measures weight, enforces a time limit only when you set one |
| `jobq-guard` | Claude Code hook that reminds Claude to queue heavy commands; it never blocks |
| `jobq-stop-guard` | Optional Claude Code hook that keeps Claude working while a background job is still running |
| `template.sh` + `lint-script` | Shared template for every test/check script, plus the template linter |
| `stepper` | Runs heavy scripts step by step; on failure it stops, and a rerun resumes from the failed step |
| `check-jobq` | Self-test for the whole toolkit, prints a single `PASS`/`FAIL` line (about 1 minute on a busy machine) |

## Installation

```bash
./install.sh   # links this folder into ~/.claude/scripts/job-queue and jobq, stepper, lint-script into ~/.local/bin
```

`~/.local/bin` must be in `PATH`. The installer also adds the hooks (needs `jq`): `jobq-guard` on PreToolUse and `jobq-stop-guard` on Stop for Claude, Codex, Command Code and Factory Droid, and `opencode-plugin/` for OpenCode. The plugin runs the same `jobq-guard` and appends its reminder to the command's result. To attach the Claude hook by hand, add to `hooks.PreToolUse` in `~/.claude/settings.json`:

```json
{ "matcher": "Bash", "hooks": [{ "type": "command", "command": "$HOME/.claude/scripts/job-queue/jobq-guard", "timeout": 5 }] }
```

## Quick start

```bash
jobq run -- pnpm --filter api test        # queue, then run
jobq run -t 1800 -- pnpm test:e2e         # optional: stop it after 30 minutes
jobq run --cost cpu=3,mem=2000 -- <command>  # declare the weight up front for a command with no history
jobq profile                             # the limits derived from this machine's cores, RAM and idle lag
jobq workers [N]                         # worker threads one command may use now (free cores and RAM, shared among N batches); put it in --maxWorkers=$(jobq workers)
jobq each [-n MAX] -- cmd... ::: item...  # worker pool for a script already under `jobq run`: resizes itself every 5s from live load, counting its own usage
jobq slots                               # how many commands the machine can run at once right now (running + room for more)
jobq map [-n N] [-t SEC] -- cmd... ::: item...   # split items into batches, queue every batch at once, wait, retry failed batches once
jobq watch [-n SECS]                      # live terminal view: CPU/RAM/slot gauges, memory pressure and swap, running commands with a column header, why commands are waiting, paused commands, last 8 finished runs; f shows full commands, q quits
jobq status                               # running and waiting commands (similar waiting ones grouped), active limits, machine load
jobq stats                                # heaviest commands (run count, peak CPU/RAM, duration) and why the first command in line had to wait
jobq clean                                # clean up slots of dead processes, trim history to 2000 lines
```

Exit codes: the command's own, except `124` (only with a limit you set: timed out, the whole process tree was stopped), `125` (refused because previous runs of this command used too much RAM, see Common problems) and `130` (interrupted with Ctrl-C).

## How it works

```mermaid
flowchart LR
    A[Command queued] --> B{Its turn?}
    B -- no --> C{Light command, head does not fit yet?}
    C -- yes, head has waited under 120s --> D
    C -- no --> B
    B -- its turn --> D{Room by live measurement and machine free?}
    D -- no --> B
    D -- fits --> E[Run with nice, taskpolicy, heap cap]
    E --> F[Sample CPU/RAM every 2s, record history]
```

- **Weight score.** Each command gets a CPU and RAM score equal to the peak measured over the last 5 runs of the same command in the same directory. With no history, the estimate comes from the machine size (see below).
- **Self-derived limits.** Nothing to tune by hand: slots and reservations are wide (three commands per core, RAM up to 150% of total RAM, because the scores are usually higher than real use); the real limit is the live measurements below. The brake thresholds follow the machine too: the page-out limit is 1/640 of RAM (8-64MB, counted in the machine's real page size), the swap-growth brake 1/64 of RAM (64-512MB), the node heap cap a quarter of RAM (512-3072MB), and Linux page-outs are read from `/proc/vmstat`. `jobq profile` prints what was derived on this machine. A command runs when the running total plus its own score stays within the limit; a command heavier than the whole limit still runs when the queue is empty, so the queue never gets stuck.
- **Machine conditions.** Everything adapts to the machine, with nothing to configure. Once something is running, the next command waits only when memory shows real strain: the machine is paging heavily (1500 RAM pages pushed to disk in one measurement), swap is nearly full or growing fast, or macOS memory pressure is critical. There is no fixed CPU or free-RAM percentage: the CPU ceiling starts at 100% and drops by 10 points (down to 70%) each time a command runs more than 1.5 times slower than its own recent average, then recovers 10 points per quiet minute; a free-RAM margin (10% of RAM, 1-6GB) is only kept while macOS reports elevated memory pressure, otherwise a command just needs its own peak RAM to fit. The ceiling also follows the hardware by itself (macOS, checked every 30 seconds): when the machine is hot and the CPU is throttled, the ceiling drops in proportion to the speed left, and on battery power it is 85%, so the laptop stays cool and keeps its charge; where `pmset` does not exist the factor is 100%. Only RAM gates admission: a command is admitted when its full peak RAM fits after subtracting what commands that just started will still ramp up over their first 10 seconds. CPU is not a gate, because commands run at background priority and a paused command still holds its RAM; instead the newest command is paused (and resumed) whenever the machine lags or pages, and the CPU ceiling above only decides how many worker threads `jobq workers` hands out. A command with no history is estimated from the machine size (a quarter of the cores, a sixth of the RAM). One process measures every 3 seconds and all waiting commands read that result.
- **Queue jumping.** A light command may go first if the head of the queue does not fit yet. Once the head has waited more than 120 seconds, jumping stops so heavy commands are not starved.
- **Throttling by real measurements.** A command that has run for more than 10 seconds is counted by its measured CPU and RAM (no more estimates), so a command lighter than predicted frees room for others, and a heavier one tightens the limit. Newly started commands still use the estimate to be conservative.
- **Startup cooldown.** After admitting a command, `jobq` waits 3 seconds (`JOBQ_COOLDOWN_SEC`) before admitting the next, so the first one has time to reach its full resource usage and a burst of commands does not all jam up together.
- **Swap brake.** If swap grows by 256MB (`JOBQ_SWAP_GROWTH_MB`) between two samples taken 5 to 60 seconds apart, `jobq` stops admitting new commands for 30 seconds (`JOBQ_SWAP_BRAKE_SEC`).
- **Lag probe and real free RAM.** Every 3 seconds one process also times a 0.1s sleep at normal priority (commands run at background priority, so this is what you feel, not what the commands do). If it overshoots by 5s (`JOBQ_MAX_LAT`), no new command is admitted: lags of 5-10s are accepted on purpose, in exchange for speed. Free RAM on macOS comes from the OS's own free-memory percentage, which counts file cache as reclaimable, not from a page sum that makes a calm machine look full. A next command needs only 60% of its peak RAM free (`JOBQ_RAMF_MIN`); after a freeze this goes back to 100% and relaxes 10 points per calm minute.
- **Freeze under strain.** When macOS memory pressure reaches critical, the machine is paging to disk, or the lag probe trips, and two or more commands are running, `jobq` pauses only the newest one (`SIGSTOP`) so older ones finish first. It resumes when pressure drops, or after 30 seconds (`JOBQ_FREEZE_MAX_SEC`) and then waits 20 seconds (`JOBQ_FREEZE_COOL_SEC`) before it may freeze again, so test timeouts are not burned for long. Pausing stops growth but does not give back RAM already used.
- **Linux.** The paging check, the swap brake and the relaxed limits while you are away rely on macOS tools, so they are off on Linux. CPU and free-RAM limits work on both.
- **Child environment.** `nice 10` and `taskpolicy -b` (macOS), `NODE_OPTIONS` capping the heap at 3GB, and `JOBQ_WORKERS` (also `UV_THREADPOOL_SIZE`) for child scripts to use as their default worker count: 90% of the cores divided by the number of commands running at the same moment, so a command running alone uses nearly all cores and finishes fast, while a crowd of commands each get few workers and do not fight over the CPU.
- **Nested calls.** If a child command calls `jobq` again, it runs directly, since the slot is already held.

## Configuration

There is no config file or command for changing numbers: every limit is derived from the machine's core count and RAM, then tightened by real measurements. A queued command waits as long as it takes and is never dropped, and a running command has no time limit. Per command you can set `-t` (maximum run time in seconds; `JOBQ_TIMEOUT` does the same from the environment), plus `--cost cpu=N,mem=MB` to declare the weight in advance for a command with no history. The other `JOBQ_*` variables at the top of the `jobq` file are only override points for tests.

## Command history and output

Every command run through `jobq run` is saved in `~/.cache/jobq/runs/` (the 50 most recent, older ones are deleted): metadata (`.meta`), raw output (`.log`). Output goes through `tee`, so the caller still sees it immediately as before, but stdout and stderr are merged. Only the last 512KB of output is kept per command. View it in the terminal with `jobq logs`. A command killed with `kill -9` is finalized with exit code 137 when `jobq` cleans up.

## The `jobq-guard` hook

Advisory only. When a command looks heavy and does not go through `jobq run`, the hook adds a one-line reminder to Claude's context (`additionalContext`) and lets the command run. It always exits 0: `jobq` does the load limiting, so a missed command costs a slow machine while a wrong block would leave the agent stuck.

- **Heavy:** package scripts (`test`, `check`, `typecheck`, `build`, `lint`, `e2e`, `verify`), JS/TS tools (`tsc`, `vitest`, `jest`, `playwright`, `eslint`, `turbo`, `next build`...), `cargo`, `go`, `pytest`, `gradle`, `docker build`, `ffmpeg`, `check-*.sh`... Wrappers such as `timeout`, `nohup`, `npx`, `pnpm -C dir` or a full path are looked through. The list is in `heavy()` inside the hook.
- **Other reminders:** run `jobq` in the background (`JOBQ_FG=1` silences it), one heavy command per `jobq run`, give `turbo` a `--filter`, and do not treat `jobq status` as a reason to stop pushing. `JOBQ_WHOLE=1` silences the split reminders.

**Automatic batching** is done by `jobq` itself: `jobq run -- vitest run` (also `jest`, `playwright`, optionally behind `npx`/`pnpm exec`) with no shard/filter/grep flag and no file argument is split into `NCPU/2` shards (2-6); output is merged per shard and the exit code is the largest one. Put `JOBQ_WHOLE=1` before the command to run it whole.

To remove the hook, delete its entry from `hooks.PreToolUse`.

## The `jobq-stop-guard` hook

When Claude is about to stop while a `jobq` job started under the session folder is still running, this hook blocks the stop once and asks it to finish the work that does not depend on the result. It blocks at most once every 10 minutes per session, so a long job can be mentioned again and a job started within those 10 minutes is not. It checks nothing else. Add it to the `hooks.Stop` array:

```json
{ "hooks": [{ "type": "command", "command": "$HOME/.claude/scripts/job-queue/jobq-stop-guard", "timeout": 10 }] }
```

## Writing a new test/check script

Every new script starts from `template.sh` and then goes through `lint-script`:

```bash
cp template.sh check-foo.sh && lint-script check-foo.sh
```

Required template: shebang `#!/usr/bin/env bash`, `Usage:` on line 2, `set -euo pipefail`, `--help`, `--scope`, a `trap` that cleans temp files, a final `echo "PASS: ..."` line, and the self-queuing line `exec jobq run -- "$0"` so the script enters the queue even when called directly. `lint-script` also rejects self-parallelism (`&`, `xargs -P`), worker/concurrency above 2, heavy commands not going through `jobq`, and scripts longer than 120 lines.

A heavy script (over 120 lines, running over 2 minutes, or with multiple phases) is split into a folder of `NN-name.sh` files and run with `stepper`:

```bash
stepper scripts/x/steps                   # run in order, each step through jobq
stepper <dir> --from 03                   # start from step 03
stepper <dir> --reset                     # clear state, start over from the beginning
```

A failing step stops there; after fixing, rerun the same command to resume from the failed step; steps that already `PASS` are not rerun.

## Common problems

- **Exit `124`:** the command passed the limit set with `-t` or `JOBQ_TIMEOUT`. `jobq` prints "TIMED OUT", records it in the history and shows the command and its last 20 output lines so you can see how far it got.
- **Exit `125`:** `jobq` refused to run because one of the last 3 runs of this exact command peaked above a quarter of the machine's RAM. Split the command into smaller batches (`jobq split N -- <file...>` or `--shard=i/N`) and run each one; if you really need the whole run, put `JOBQ_WHOLE=1` before the command.
- **Only one command runs even though the limit is higher:** low on RAM, swap is growing fast, memory pressure is critical, or the command just admitted is still in its 3-second startup cooldown. `jobq status` shows CPU use, free RAM and how many more commands it can take right now (computed live from free RAM and the weight of the next waiting command, so it changes with the machine).
- **A child command spawns many workers on its own:** `jobq` cannot limit that, so you must still pass `--concurrency=2`, `--maxWorkers=2`, `--workers=2` to turbo/vitest/jest/playwright.
- **CPU/RAM measurements are only approximate:** they come from `ps` every 2 seconds, RAM is summed so it may overcount for processes sharing memory, and processes that detach into their own group (like Chrome) may not be counted.
- **Your dev servers (api, web) do not go through `jobq`:** they raise machine load, so commands in the queue may wait longer.
