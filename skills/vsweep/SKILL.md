---
name: vsweep
description: "Unattended, time-boxed sweep through an open-ended body of work (audit, backlog, research, writing, data cleanup, ops checklist, brainstorming): dispatches subagents, finishes and verifies clear-cut items, logs ambiguous ones as pending decisions, and on resume implements the user's answers."
argument-hint: "[--until <HH:MM>|<duration>] [--resume] [topic/scope hint]"
user-invocable: true
when_to_use: "Use for an open-ended pass with a deadline and no fixed task list: 'audit the whole system until morning', 'brainstorm every angle for 2 hours', 'work through the backlog while I'm away', or --resume with decisions on a previous sweep. Not for a single well-defined task."
metadata:
  author: vyvu
  version: "2.2.0"
---
> **Other CLIs:** tool names here are Claude Code's. Read `AskUserQuestion` as "ask the user directly", `TodoWrite` as your task list, `Skill tool` as loading another installed skill, `subagent` as your CLI's delegation feature (or do it inline), `CLAUDE.md` as `AGENTS.md` / `GEMINI.md`, and `$ARGUMENTS` as the text given after the skill name. `_vskills-shared/` is the sibling folder of this skill's folder.

# vsweep

This is a loop, not a one-shot task. The skill assumes no task type: a work item is whatever unit the topic breaks into (a module, a question, a document, a data slice, a checklist line), and "verified" means whatever proves that kind of work (a test, a recomputation, a source check, a dry run, a second reader). Each iteration picks one item, dispatches a subagent, triages its report and checks the clock, until the stop condition. Steps that mention servers, tests, builds or migrations apply only when the work involves them. Scope is the user's topic: nothing outside it. Inside it, do what the words imply: "develop", "expand" or "improve everything" asks for new features and content, not only fixes. The user should never have to remind you of a source to read or a tool to use; each such reminder is a failed Phase 0.

```
$ARGUMENTS
```

`--resume` or decisions on logged findings: read `references/resume-mode.md`; it replaces Phases 1-4, while the standing rules and Phases 5-6 still apply.

Before choosing how to build, fix or tune something, read `_vskills-shared/solution-bar.md` and follow it.

## Standing rules

- Never start, restart or auto-recover a server or service. If a down service blocks an area, say so and sweep elsewhere. A standing user rule beats any mid-run permission.
- Never run a migration, reset or bulk delete unless the user asked for it by name.
- Whatever a hook, permission gate or the user's instructions mark "ask first" (a trade-off, two readings, a new abstraction or dependency, a branch change) is logged as a pending decision while the sweep moves on. Never set an approval flag yourself (`CMD_APPROVED=1` or similar).
- Never run two agents against the same shared live resource (a browser session, an exclusive lock): they collide and can crash a shared dev server.
- Never close a logged pending decision yourself; only the user's answer does.
- Open the subagent's written report before trusting a finding. A chat reply is compressed and does not persist.
- A fact the user verified by hand beats anything an agent read or inferred. A vendor page, store listing or marketing claim stays unverified until someone has used the thing.

## Phase 0 — Scope

1. Resolve the stop condition from the user's words: a clock time, a duration, or "until I say stop". If it is truly ambiguous, ask once with `AskUserQuestion` rather than guessing a deadline.
2. Decide and write down three things for this kind of work: the **area** one iteration covers (a module, a question, a chapter, a table, a checklist line); the **done-proof** (a failing-then-passing test plus a runtime check, a source you opened yourself, a second reader, a recount, a dry run; the agent's say-so never counts); the **parallelism** (independent read-only items may run side by side, anything touching a shared live resource goes one at a time).
3. Note which services are already running and their ports, how to verify a change safely (read-only query, build, preview, dry run), and that destructive operations are off-limits unless the user says otherwise. Collect credentials or reference docs the work needs from seed scripts, fixtures or specs, and never invent them.
   Record `git status --porcelain` and `git diff --stat` in the state file, so the user's uncommitted edits are never taken for the sweep's own.
   An agent that writes a script first reads `_vskills-shared/script-performance.md`; put that line in its brief with the path made absolute, since agents start in the project folder.
4. Pull prior progress from project memory and past reports, so finished work is not rediscovered. Then inventory two things before writing the coverage map, and record both in the state file:
   - **Intent sources:** every plan, spec, request list, proposal and catalog in the project, plus earlier user messages about this work. Read them all (fan out agents when long). Each requirement becomes its own checkbox marked done, shallow or missing, proven in the live work. A map built from areas you thought up yourself is not a coverage map. Later user decisions override older documents. A product the user names as a model is an intent source too: look at it yourself (real screens or video frames, not a description), list every screen, mechanic and visual, and map each one before the first build pass.
   - **Means at hand:** local tools, generators, scripts and data that could serve the request (generators, CLIs, scripts, datasets, connectors). Plan to use them; an idle one that fits a gap is a gap in the plan.
5. Create the state file `{reports}/vsweep-<slug>-state.md` (`{reports}` is the project's reports directory, e.g. `plans/reports/`) before dispatching. It holds the start time and `DEADLINE` (from `date`, never estimated; `none` for "until I say stop"), the coverage map (a checkbox per area), the three decisions from step 2, a **User decisions (sticky)** section quoting the user verbatim (never reversed without asking), a **Pending decisions** section (a checkbox per item), and the settled findings. Re-read it after any context compaction, and point dispatch prompts at it instead of retyping context.
6. With a deadline, arm the stop guard for this session only: `mkdir -p ~/.claude && printf '%s\n%s\n' "<absolute state file path>" "$(( $(date +%s) + <seconds> ))" > ~/.claude/vsweep-active-$CLAUDE_CODE_SESSION_ID`. Then run `grep -qs vsweep/stop-guard.sh ~/.claude/settings.json .claude/settings*.json || echo "stop guard not installed"` and, if it prints, tell the user in one line that nothing will hold the run open. Skip this step when `DEADLINE` is `none`.
7. Write the prompt file `{reports}/vsweep-<slug>-prompt.md`: every request the user has made for this work, in their language, merged and edited so a reader with no context can act on it. Add nothing they did not ask for; limits you set yourself go in a separate, clearly labelled section. Tell the user those limits in your first reply ("no new art", "no new features"), and never use one to drop something they asked for: a limit you invented is yours to lift. Update it in the same turn whenever the user adds or changes a request. Repeat passes (Phase 4) run from this file.

## Phase 1 — Pick the next area

Highest value first:
1. Requirements from the intent sources still marked missing or shallow.
2. Areas never touched, or only looked at on paper.
3. Areas not revisited since a nearby change (a fix, a dependency bump, a spec change).
4. A different systemic lens on covered ground (for example "does this follow the pattern its siblings use", "does the doc still match the code"), not another pass with the same lens.
5. Anything a previous report flagged as unconfirmed or cut short.

If it is unclear which area is highest value, run a survey wave before choosing; that costs less than duplicating work.

### Survey waves

Effort decays over a long run: after the first wave the orchestrator drifts to small fixes on whatever is in front of it. A survey wave resets that. Run one as soon as any of these holds: fewer than 3 open items remain outside Pending decisions; the last 90 minutes had no survey; the last 3 finished items were all small (a wording, a single-line fix). Its agents run in parallel, start fresh, and read, not skim:
- **The whole work, again:** the codebase or corpus split into parts that together cover every file, including what this run just added; each agent reports gaps, weak spots and what each part implies should also exist.
- **The memory, again:** project memory, past sessions, earlier reports, plans and every user message, for wishes and complaints not yet turned into items. New memory and new messages count too.
- **Outside:** research how strong comparable work does it (official docs, leading products, user complaints), with sources.
- **As the user:** use the result for real and list what feels missing or thin.

Turn what they return into checkbox items sized to matter: batch trivia into one item, and when the request is to develop or improve, keep at least one substantial item (a capability, a redesign of a weak part) in flight. Append `survey: <epoch from date +%s> found=<new items>` on its own line in the state file; the stop guard reads it.

## Phase 2 — Dispatch

Default to parallel: dispatch every independent item with no shared live resource at once. Start with 3 in flight, add one while no report waits unread and drop one when reports pile up or the machine slows; fall back to one in flight only when items depend on each other or share a live resource. A fresh agent knows nothing of this conversation, so every brief contains:
- The objective and the single area.
- Write access: `read-only` (the default) or `may edit: <files>`, with no file in two briefs at once.
- Credentials or reference material it needs, and a short "already confirmed, do not rediscover" list from earlier iterations.
- The first three standing rules above, verbatim, and: stop rather than retry blindly if a service crashes.
- The exact report path and naming pattern, a `TL;DR` of at most 20 lines at the top (so triage reads the head and greps the rest), and the closing contract `Status: DONE | DONE_WITH_CONCERNS | BLOCKED` plus a one-line `Summary`.
- That the report file must be written; a long chat reply without a file is a failed dispatch, so resume that agent and have it save the file.

Do not poll a running agent with short waits: its completion resumes this session. Wait deliberately only when nothing is in flight and the clock is the only thing left.

## Phase 3 — Triage

Read the written report, then put each finding in exactly one bucket:
- **Do now**: safe, root-cause, matches a pattern already established elsewhere. You make these fixes one at a time (or give one agent the file list). Add or run the check that would have failed before the change, and rerun it.
- **Do now and verify for real**: as above, but a static read is not proof (access rules, a behavior or UI change, a number that depends on live data). Exercise it in both directions: the broken case now works and the working case still does.
- **Log as pending decision**: a trade-off, a scope boundary, a requirement unclear from the code or spec, "intentional or a gap". Record the concrete scenario, the root cause and 2-3 named options with your recommendation, under **Pending decisions** in the state file, in plain words the user can read cold per `_vskills-shared/plain-writing.md`, and keep sweeping.
- **Already known**: a duplicate. Note it and move on.

A report that says "unconfirmed" or "could not reproduce" is a finding in itself; carry the uncertainty forward. Before recording anything, verify one load-bearing claim per report yourself (grep the file, open the cited source, recompute the figure). Then update the state file: settled findings, corrections to earlier reports, new questions for the user.

Run an adversarial pass (find contradictions between reports, unsourced numbers, claims nobody checked by hand) about every 3-4 reports and once before the final summary, giving it the raw reports, not your conclusions.

## Phase 4 — Loop control

After every iteration check the real clock (`date`, never estimate) against `DEADLINE`. Not reached or `none`: go to Phase 1. Reached: stop dispatching at once and go to Phases 5-6.

A skill cannot force a turn to continue, so keep it moving:
- Make the tool call for the next step in the same turn instead of writing "next I will X" and ending the turn.
- Ending a turn is fine only when an agent is in flight (its completion wakes you) or every remaining item depends on a user answer. Otherwise dispatch now.
- One slow job or agent is not a reason to idle: while unchecked items exist that do not touch its files or resources, dispatch them.
- Before claiming that everything is done or waits on the user, reopen the intent sources and the means at hand and name what is still missing or unused. "Waiting on the user" covers only a real decision, never work you postponed or a limit you set.
- A user message mid-run gets a one or two line answer, then the loop continues in the same turn.
- Coverage finished early and time remains: do not stop and do not pad. Start a new pass (next section).

### Repeat passes

When every item is done and the deadline is ahead, run the whole request again from the prompt file, pass after pass.
- Dispatch fresh agents (never one that inherits this conversation) whose only inputs are the prompt file and the work itself. Tell them not to read memory, the state file, earlier reports or history, and not to search past sessions. If the CLI injects memory or project instructions anyway, say the pass was not fully blind.
- Leave the "already confirmed" list out of these briefs: the point is to reach conclusions without it.
- Compare with earlier passes yourself: keep only what is new or contradicts them, and record the pass number in the state file.
- The standing rules still apply. A later pass never redoes a change already made and never reopens the user's decisions.
- A pass with nothing new is never repeated as it was, and never ends the run: widen as below. Stop early only when the user says so.
- Stop guard: `stop-guard.sh` next to this file is an opt-in Stop hook. While this session is armed and the deadline is ahead, it nudges once per stop, stays quiet while an agent is running, and never blocks another session. Install it with the hook entry in the comment at the top of the script. Disarm with `rm -f ~/.claude/vsweep-active-$CLAUDE_CODE_SESSION_ID`.

### Widen instead of giving up

Before every new pass, and whenever an item is stuck, build the next round from what the run has learned. Note each move in the state file with what it yielded; follow the ones that yield, retire the dry ones.
- **Spread:** turn each confirmed finding into its class and search every sibling place for it, one agent per class.
- **Infer:** from the user's words, who uses the result and what they complained about, list what they would expect but did not say, and check it.
- **Change the angle:** another user role, a failure or bad-input case, two things happening at once, doing the thing for real where earlier passes only read it, attacking the run's own conclusions.
- **Research:** official docs, known issues, how others solve the same problem. Feed what you learn into new lenses.
- **Stuck:** try a different route (reproduce it smaller, read the source, search the exact error) before logging it as pending, and keep the other items moving meanwhile. The standing rules still bind: an "ask first" gate is logged, never worked around.

## Phase 5 — Final verification

Before the stop summary, re-verify everything touched together, not each item alone, because changes accumulate across a long run. For code: the full test suite and every project gate (typecheck, lint, build, any boundary check), run the way the project's and user's command rules say (job queue, apps not to build, concurrency cap). A transpile-only test runner can miss a type error the real typecheck catches, so green tests alone do not mean done. For other kinds of work, run the equivalent whole-set check. If a gate cannot run, say so in the summary.

## Phase 6 — Stop and hand off

1. Disarm the stop guard, then compare `git status --porcelain` and `git diff --stat` with the start record and confirm each newly touched file traces to an explainable change.
2. Give one consolidated summary in the conversation, not a new file unless the project requires one, laid out as `_vskills-shared/result-format.md` says and written by `_vskills-shared/plain-writing.md`: what is settled and how it was verified, what is unverified, contradictions found, anything fixed incidentally, and the pending decisions ordered by what blocks the work, each with its named options and your recommendation.
3. Notify the user only if something needs their decision on return, not for a routine "done".
