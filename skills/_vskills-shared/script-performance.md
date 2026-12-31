# Writing a script that is fast from its first version

Applies to any script you write to check, build, convert, measure or automate. A script gets rerun far more often than it gets rewritten, so decide its speed before the first line.

## Header: three lines before the code

```
Cost:   the one operation that will dominate the run time
Runs:   how often it will run, over how many items
Budget: how long one run should take
```

Every choice below follows from these. A one-off over a handful of items needs only the header.

**Run time outranks script length.** Code is written once and run many times, so add the lines that make each run faster (shared setup, batching, concurrency, caching what does not change). Lines that save no run time and catch no wrong result are left out.

## Before the shape: algorithm and tools

- **Pick the algorithm first.** Ask how run time grows when the items grow tenfold. Look things up in a map or set instead of scanning again, sort or index once, stream large inputs, and skip inputs unchanged since the last run.
- **Use what the installed version already offers.** Check the runtime and tool versions, then prefer built-in features (parallel, sharding, caching, incremental or affected-only runs) over hand-written loops. Confirm a feature in the docs for that version, since memory may be out of date. Speed alone does not justify a new dependency.

## Shape

1. **Set up once.** Anything slow to start (process, browser, connection, model, index, build) is created once and shared by every case. Import the folder's existing setup helper; write one when a second script needs the same setup. Before sharing one browser server across scripts that run at the same time, measure run time as well as memory under that real load: it saves memory, but GPU-heavy pages then share one GPU process and can load far slower.
2. **Wait for the condition, not the clock.** Wait on the event, state or file that means "ready". Where only polling works, use a short interval with an upper bound.
3. **Do only what a result reads.** Set the state under test directly instead of replaying the steps that lead to it, and skip any rendering, writing, copying or fetching that no check reads. Replay the steps only when the path itself is under test. A trial copy of a project takes only the files the trial reads, never the whole folder; inputs and results that took long to get live outside the temp folder.
4. **Cross a boundary once per batch.** One call that returns many facts beats one call per fact (process, network, database, page).
5. **Run independent items concurrently** (see the table below), capped at `$JOBQ_WORKERS` when set, otherwise what the machine can hold. A `jobq run` inside an already queued script runs inline and adds no parallelism.
6. **Rerun the part, not the whole.** An argument selects one case or group, and a failure prints the command that reruns just it.
7. **Report its own time** in the result line: the total, plus the slowest step when there are several.
8. **Print little:** every printed line is read back as tokens. One line on pass; on failure, what and where, capped at the first few.
9. **Cheapest and likeliest to fail first.** Stop before the slow steps once the verdict is settled.
10. **Every external wait has a timeout,** and a timeout is a failure that names what hung. macOS has no GNU `timeout`: use `perl -e 'alarm N; exec @ARGV' -- <command>`.

## Scripts that drive a browser

Start from `~/.claude/scripts/job-queue/template.mjs`: it already shares one browser and runs cases in parallel.

A browser costs hundreds of MB before the page loads, so open what the assertions read and nothing more. Decide per script:

| The script checks | Open with |
|---|---|
| Text, DOM, layout, console or network errors | default launch, no GPU flags, no screenshots or video; abort images, media and fonts with `page.route` unless layout depends on them |
| Pixels of ordinary pages | the real viewport and scale factor, screenshots only of what is compared |
| WebGL or 3D | GPU flags, and only here |
| Sound | say "audio" in the script; other headless runs under `jobq` get no audio output |

One browser per script, a new context per case, closed as soon as the last assertion passes. Playwright already turns off background services, extensions and sync, so do not copy lists of "speed-up" flags.

## Which kind of concurrency

Match the technique to the named cost. In a queued check script, `lint-script` rejects `&` and `xargs -P`: use the tool's own flag, or put the concurrency in a logic helper.

| Where the time goes | Use |
|---|---|
| Waiting on network, disk or child processes | async I/O with a bounded pool; start independent waits together, never `await` one by one in a loop |
| CPU work in your own code | worker threads (Node, Bun) or a process pool (Python, where threads do not speed up pure Python code) |
| One external tool over many files | pass all files in one call, then its own `--jobs`, `--workers` or `--shard` flag |
| A process spawned per item (shell loops) | one `awk`, `grep` or `jq` pass over everything |
| Producer and consumer, both slow | a pipe or stream, so the second starts before the first ends |
| The same expensive result across runs | a cache keyed by a hash of the inputs and the tool version |
| Start-up dominates a frequent call (hooks) | exit before loading anything when the call does not apply |

Concurrent items must not share a file, port or working folder. Collect results by item and print them in input order, and fail when any one fails.

## Right before fast

- A check proves something only if it can fail: break one input of a copy once by hand and see it fail. No self-test mode inside the script.
- Exit non-zero on any failure, including a case that was skipped or never reached.
- Same input, same verdict: fix the clock, random seed and order wherever they change the result.
- A speed change keeps the same cases and assertions.

## After the first run

Read the slowest steps before using the script again. If a step other than the named cost takes more than about a third of the run (a default, not a measured threshold), fix it now.
