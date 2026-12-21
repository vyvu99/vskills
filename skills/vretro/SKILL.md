---
name: vretro
description: "Reviews everything done in a time window (chat sessions plus saved project memory) with a script, finds where anything in vskills failed or needed correcting (skills, the CLAUDE.md starter, scripts, lint rules, hooks, evals, installer), and writes a detailed improvement proposal report. Proposes only; never edits the toolkit."
argument-hint: "--from <7d|YYYY-MM-DD> [--to <date>] [--project <name>]"
user-invocable: true
when_to_use: "Use to look back over a period and improve the toolkit from real use: 'retro the last week', 'what keeps going wrong with my skills', 'review the last 7 days to improve the skills, hooks and lint rules', or /vretro --from 7d. Not for reviewing code (vreview) or summarizing one session (handoff)."
metadata:
  author: vyvu
  version: "1.1.0"
---
> **Other CLIs:** tool names here are Claude Code's. Read `AskUserQuestion` as "ask the user directly", `Skill tool` as loading another installed skill, `CLAUDE.md` as `AGENTS.md` / `GEMINI.md`, and `$ARGUMENTS` as the text given after the skill name. `_vskills-shared/` is the sibling folder of this skill's folder. It reads Claude Code's chat files (`~/.claude/projects`); on another CLI it finds no sessions and says so.

# vretro

Evidence first, opinion second. A script collects every event in the window with an id; you turn that evidence into proposals; a second run of the script checks that no flagged event was skipped. The output is a report for the user to approve. Nothing in the toolkit is changed.

```
$ARGUMENTS
```

## Rules

- Be blunt and ambitious: when the evidence supports it, propose a full restructure, replacing a skill outright, a new skill, deleting one, or anything else that makes vskills better. Do not shrink a big idea into a small patch; put it in its own "Big changes" section with the evidence, the cost and what breaks. Size alone is never a reason to leave it out.
- Scope is everything in the vskills repo: `skills/`, `claude-md/`, `tools/` (jobq, lint rules, hooks), `dev/` (checks, evals), `install.sh`, README. Every proposal names a file inside it. A fix that lives outside (the user's own `~/.claude/CLAUDE.md`, a project's CLAUDE.md, saved memory) goes in a short "Outside vskills" list, not in the proposal table.
- Propose only. Never edit a skill, CLAUDE.md rule, script, lint rule, hook or installer, and never commit.
- A decision the user already confirmed, or a rule saved in memory, is sticky: do not propose to reverse it. If the evidence argues against it, list it under "Needs your decision" with the user's original words, the new evidence and the trade-off.
- Every proposal cites event ids from the dossier. No id, no proposal. One correction is a hint; the same failure in two or more sessions is a pattern.
- Read the file you want to change before proposing a change to it, and name the exact file and the exact change.
- Write the report in the user's language, following `_vskills-shared/plain-writing.md`.

## Steps

1. **Window.** Needs `--from` (`7d`, `36h`, or a date), always counted back from now; `--to` defaults to now, and a bare date there includes that whole day. If `--from` is missing, ask once. `--project` narrows to one project folder name; without it every project is scanned, so say which you used.
2. **Collect.** Run `node <this skill's folder>/scripts/collect.js --from … [--to …] [--project …] --out plans/reports/retro-<from>-<to>`. It writes `retro-dossier.json` (every event) and `retro-raw.md` (coverage, skill usage, blocks by area, the list that must be handled). Read the coverage block first: unreadable lines, a missing memory file or no `sqlite3` go into the report as limits, never silently. It reads Claude Code chats including subagent files, older typed prompts from `~/.claude/history.jsonl`, and Copilot CLI chats; Codex, Gemini CLI, OpenCode, Kiro and Command Code show as "no data" or "data but no reader yet", and the report must repeat that so nobody assumes they were reviewed. To add a tool, write one reader like `readCopilot`.
3. **Read the evidence.** For each area in `retro-raw.md`, open the surrounding events in the dossier by id and read what happened before and after, not only the flagged line. Areas: skills (a correction right after a skill ran), CLAUDE.md and memory rules (the same instruction repeated across sessions, a rule ignored; only rules every project needs belong in `claude-md/CLAUDE.md`, personal ones stay in the user's own file), hooks (a block that was a false alarm, or one that fired too late), lint rules (flags on code that was fine, or a miss the user caught), scripts such as `jobq` and `check-*` (timeouts, retries, manual re-runs), evals, installer, README, and vretro itself (noise it flagged, events it missed or miscounted).
4. **Separate causes.** For each cluster decide: the toolkit is wrong (fix it), the toolkit is right and the user's request changed (no change), or unclear (needs your decision). Check the live file before claiming it is wrong; it may already be fixed.
5. **Write the report** at `plans/reports/retro-<from>-<to>/retro-report.md`: verdict and what the user must do; a "Big changes" section (or one line saying the evidence supports none); coverage and limits; one table of proposals ranked by impact over effort (`Area · File · Problem · Change · Evidence ids · Effort · Risk`); each proposal in detail (before, after, why, how to check it worked); a "No change" table with a reason for each cleared id; "Needs your decision" with options and a recommendation; repeated manual work that should become a script.
6. **Verify.** Run `node <skill folder>/scripts/collect.js --verify plans/reports/retro-<from>-<to>/retro-report.md`. On FAIL, every listed cluster id must become a proposal or a "No change" row with a reason, on a line that carries text beside the id (an id alone does not count); add it and run again until PASS. Never delete ids from the dossier to pass.
7. **Reply** with the report path, the top three proposals and anything the user must decide. Offer `vcook` or a direct edit for approved items; do not start them.

## Limits

- Chat files hold only what the CLI recorded; work done outside Claude Code is invisible. Say so when the window looks thin.
- A correction pattern in the script is a hint (`that's wrong`, `don't`, `again`), not a verdict; read the context before counting it.
