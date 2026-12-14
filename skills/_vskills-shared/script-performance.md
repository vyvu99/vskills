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

1. **Set up once.** Anything slow to start (process, browser, connection, model, index, build) is created once and shared by every case. Import the folder's existing setup helper; write one when a second script needs the same setup.
2. **Wait for the condition, not the clock.** Wait on the event, state or file that means "ready". Where only polling works, use a short interval with an upper bound.
3. **Do only what a result reads.** Set the state under test directly instead of replaying the steps that lead to it, and skip any rendering, writing, copying or fetching that no check reads. Replay the steps only when the path itself is under test.
4. **Cross a boundary once per batch.** One call that returns many facts beats one call per fact (process, network, database, page).
5. **Run independent items concurrently,** through the project's job queue or the tool's own concurrency flag, with a fixed low cap.
6. **Rerun the part, not the whole.** An argument selects one case or group, and a failure prints the command that reruns just it.
7. **Report its own time** in the result line: the total, plus the slowest step when there are several.
8. **Print little:** every printed line is read back as tokens. One line on pass; on failure, what and where, capped at the first few.

## Right before fast

- A check proves something only if it can fail: break one input of a copy once by hand and see it fail. No self-test mode inside the script.
- Exit non-zero on any failure, including a case that was skipped or never reached.
- Same input, same verdict: fix the clock, random seed and order wherever they change the result.
- A speed change keeps the same cases and assertions.

## After the first run

Read the slowest steps before using the script again. If a step other than the named cost takes more than about a third of the run (a default, not a measured threshold), fix it now.
