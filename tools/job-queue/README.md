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
jobq run --cost cpu=3,mem=2000 -- <command>  # declare the weight up front for a command with no history
jobq logs [N]                            # recent commands with their output (1 = newest)
jobq split N -- <file...>                # cut a file list into N batches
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

Exit codes: the command's own, except `124` (only with a limit you set: timed out, the whole process tree was stopped) and `130` (interrupted with Ctrl-C).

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

**Estimating a command**

- Its weight is the highest CPU and RAM of its last 5 runs in the same folder.
- With no history: a quarter of the cores and a sixth of the RAM.
- After 10 seconds of running, real measurements replace the estimate.

**Letting a command in**

- When nothing is running, the next command always starts.
- Otherwise only memory can make it wait:
  - 60% of its peak RAM must be free (100% right after a pause, then 10 points less per calm minute).
  - Swap is not nearly full (a third of RAM) or growing fast.
  - The machine is not paging heavily, and macOS memory pressure is not critical.
- Booking limits are wide: 3 commands per core, RAM up to 150% of the machine.
- After a command starts, the next waits 3 seconds (1 second when the CPU is nearly idle).
- A light command may jump the queue until the first one has waited 120 seconds.

**While commands run**

- They run at low priority, with a Node heap cap of a quarter of RAM (512MB to 3GB).
- When the machine pages, memory is critical, or it lags 5 seconds or more, the newest command is paused.
  - Only when 2 or more are running.
  - It resumes when things calm down, or after 30 seconds.
  - Pausing stops RAM growth but does not give RAM back.
- A nested `jobq` call runs at once, inside the slot already held; its `-t` is ignored with a warning.
- When you run `jobq` in a terminal, the command gets no keyboard input: a question such as `y/n` reads end-of-input.

**Worker threads**

- `JOBQ_WORKERS` is 90% of the cores divided by the number of running commands.
- It drops when the machine is hot, on battery (85%), or when commands run unusually slowly (down to 70%).

`jobq profile` prints the figures for your machine. On Linux the swap brake is off. In a container, the cgroup CPU and memory limits replace the host's figures when they are smaller.

## Configuration

- No config file: every limit comes from the machine's cores and RAM, then real measurements.
- A queued command waits as long as it takes and is never dropped.
- A running command has no time limit.
- Per command you can set:
  - `-t` for maximum run time in seconds (or `JOBQ_TIMEOUT`).
  - `--cost cpu=N,mem=MB` for the weight of a command with no history.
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
- **How often:** at most once every 10 minutes per session.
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
- **"so it runs alone":** a recent run of this exact command used over a quarter of the machine's RAM, so nothing else runs beside it.
  - Split it (`jobq split N -- <file...>` or `--shard=i/N`) to let others run at the same time.
  - `JOBQ_WHOLE=1` before the command gives it the normal weight again.
- **Only one command runs:** RAM is short, swap is growing, or the last one is still starting.
  - `jobq status` shows free RAM and how many more commands fit.
- **A child command spawns many workers on its own:** `jobq` cannot limit that. Pass `--concurrency`, `--maxWorkers` or `--workers` with `$(jobq workers)`.
- **CPU/RAM measurements are only approximate:** they come from `ps` every 2 seconds, RAM is summed so it may overcount for processes sharing memory, and processes that detach into their own group (like Chrome) may not be counted.
- **Your dev servers (api, web) do not go through `jobq`:** they raise machine load, so commands in the queue may wait longer.
