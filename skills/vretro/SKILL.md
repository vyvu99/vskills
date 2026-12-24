---
name: vretro
description: "Looks back over a time window and finds which file of vskills (skills, shared docs, the CLAUDE.md starter, scripts, hooks, lint rules, evals, installer) made the user's work harder, by measuring the loop of what the user asked, what Claude did and what the user did next. A script does the measuring; the report proposes file-level changes, each one checked against the live file. Proposes only; never edits the toolkit."
argument-hint: "--from <7d|YYYY-MM-DD> [--to <date>] [--project <name>]"
user-invocable: true
when_to_use: "Use to look back over a period and improve the toolkit from real use: 'retro the last week', 'what keeps going wrong with my skills', 'review the last 7 days to improve the skills, hooks and lint rules', or /vretro --from 7d. Not for reviewing code (vreview) or summarizing one session (handoff)."
metadata:
  author: vyvu
  version: "2.0.0"
---
> **Other CLIs:** tool names here are Claude Code's. Read `AskUserQuestion` as "ask the user directly", `Skill tool` as loading another installed skill, `CLAUDE.md` as `AGENTS.md` / `GEMINI.md`, and `$ARGUMENTS` as the text given after the skill name. `_vskills-shared/` is the sibling folder of this skill's folder. It reads Claude Code's chat files (`~/.claude/projects`); on another CLI it finds no sessions and says so.

# vretro

Measure first, opinion second. A script splits every chat into turns (a prompt, what Claude did, the next prompt), ties each turn to the toolkit files that took part, scores the friction per file and cuts a small packet of evidence for the worst ones. You read only those packets, write proposals as data, and a second run of the script refuses any proposal whose evidence or quoted text is not real. Nothing in the toolkit is changed.

```
$ARGUMENTS
```

## Rules

- Be blunt and ambitious: when the evidence supports it, propose a restructure, replacing or deleting a skill, a new skill. Put it in "Big changes" with the cost and what breaks; size alone is never a reason to leave it out. When nothing supports one, say so in one line.
- Scope is the whole vskills repo: `skills/`, `claude-md/`, `tools/`, `dev/`, `install.sh`, README. A proposal names a file inside it. A fix outside (the user's own `~/.claude/CLAUDE.md`, a personal hook, a project's CLAUDE.md) goes in as an `outside` item.
- Propose only. Never edit a skill, rule, script, hook or installer, and never commit.
- A decision the user already confirmed, or a rule saved in memory, is sticky: do not propose to reverse it. If new evidence argues against it, put it under "Needs your decision" with the user's original words, the evidence and the trade-off.
- Write the report in the user's language, following `_vskills-shared/plain-writing.md`.

## Steps

1. **Window.** Needs `--from` (`7d`, `36h`, or a date, counted back from now); `--to` defaults to now and a bare date there includes that whole day. If `--from` is missing, ask once. Without `--project` every project is scanned; say so. A `--project` that matches no chat file in the window is an error.
2. **Measure.** Run `node <this skill's folder>/scripts/retro.js run --from … [--to …] [--project …] --out plans/reports/retro-<from>-<to>`. It also runs the active session, so its own events are in the numbers. Short replies that rules cannot call go in batches to `claude -p --model haiku` with no tools. `--no-model` sends nothing and leaves those turns unjudged; the brief says how many.

   What leaves the machine, per question (each text is cut to the length shown):
   - reaction: the end of Claude's reply (200) and the user's next message (240);
   - which file a correction was about: that message (240), the end of the reply (160) and the toolkit's own file descriptions;
   - which skill fits: **every** request that used no skill (240), not only the corrected ones;
   - complaint theme: the message (240) and the request it answered (100);
   - missed check: the command or tool name (140), the end of the reply (160) and the next message (240);
   - generic script: the script's name, one command that ran it (140) and the first comment line of its file (140), from any project.

   Answers (labels, file ids, a few topic words) are cached in `~/.cache/vretro/classify.json`. The report folder keeps chat excerpts.
3. **Read the brief, then the packets.** Open `retro-brief.md` and the packets it lists, in order, and the file each packet names. Do not open `turns.json` or the dossier; look an id up there by grep. The brief also lists outside-repo hooks, repeated instructions, corrections where no toolkit file took part, and standing instructions: those are where a missing or ignored general rule shows up.
4. **Separate causes.** For each file decide: the toolkit is wrong (fix it), the toolkit is right and the request changed (no change), or unclear (needs the user). Check the live file; it may already be fixed. A turn counts for every file that took part, so a file that always runs beside a bad one shares its blame: check whether the corrected behavior is really in this file.
5. **Write three files in the output folder** (the user's language for the text fields):
   - `proposals.json`: `[{ "id": "P1", "file": "skills/x/SKILL.md", "problem": "...", "before": "exact text now in the file, or empty for an addition", "after": "the new text", "change": "one-line summary", "evidence": ["<turn id>", "R2"], "effort": "small|medium|large", "risk": "low|medium|high", "pattern": true }]`. An outside item uses `"outside": true, "where": "~/.claude/hooks/…"` instead of `file`; a new file uses `"new": true`. Evidence is turn ids from packets and brief; `pattern` needs two or more sessions. For `claude-md/` and `_vskills-shared/` the evidence may be a correction or instruction id from the brief. A repeated instruction (R id) or script (S id) backs only a `claude-md/` or `_vskills-shared/` file, the file that script's `covers` names, or a file tied to the turns it came from.
   - `nochange.json`: `[{ "artifact": "<file>", "reason": "why the evidence does not call for a change" }]`. Every high-friction file needs a proposal or a line here.
   - `summary.md`: write every number as a placeholder the script fills from the scorecard: `{{rate}}`, `{{turns}}`, `{{judged}}`, `{{tied}}`, `{{file:<path>:<field>}}` (fields `turns judged bad correction interrupt repeat blocks`), `{{X1:blocks}}` for an outside source (`sessions`, `turns`, `bad` too). A number typed by hand is not checked, so do not type one. Content: the verdict and what the user must do; "Big changes" or one line saying there are none; limits; "Needs your decision" with options and a recommendation; repeated manual work that should become a script.
6. **Finish.** Run `node <skill folder>/scripts/retro.js finish --out <folder> --lang <en|vi>`. On FAIL fix the json files and run again; never edit `scorecard.json` or invent an id. On PASS it writes `retro-report.md` with the numbers filled in by the script.
7. **Reply** with the report path, the top three proposals and anything the user must decide. Offer `vcook` or a direct edit for approved items; do not start them.

## What the numbers mean

- A turn has friction when the next message corrects it, repeats it, or the user interrupted a tool call. A file's friction is compared with the overall rate; the excess is what ranks it.
- A rule in `CLAUDE.md` leaves no trace in a chat, so a turn is never tied to it by tracing. When the user never names the toolkit, the small model reads each correction, repeat, interrupt or standing instruction against a catalogue of what every file is for (skill descriptions, shared docs, each section of the starter `CLAUDE.md`, the first comment line of each script) and names up to two files. Those links are marked `inferred`: only `high` ones count toward the ranking, they never count as traced turns, and a proposal may cite them only together with the message text. Check the file really covers the case before you propose.
- "Complaints no toolkit file claims" groups every correction, repeat, interrupt or standing instruction that no file was tied to under a fixed list of themes (screen layout, scrolling and popups, wording on screen, wrong scope, wrong result, tool failure and so on). A theme seen in two or more sessions is a pattern. Check whether a file already covers it; if none does, that missing coverage is the finding, and a proposal for the nearest file may cite the theme's ids as evidence.
- "Where the tokens go" ranks files by how many tokens the turns that used them cost, against the mean turn. High cost is not friction. For each costly file ask what the model does that a script could do (searching, counting, formatting, repeated reads) and propose moving it into a script; the packet shows the file size and calls per turn.
- "Requests that fit a skill which was not used" is the model's judgement that a request matched a skill's description and no skill ran. Read the example turns before proposing a change to the skill's description.
- A tool script whose name is an ordinary word (for example `stepper`) ties a turn only when a command runs it, never when the word is an argument or appears in text, because the same word is often a UI component or a library in the user's project.
- Sessions forked or resumed from another copy its earlier lines; each line is counted once, in the larger file.
- A subagent's calls are added to the turn of the same session that was open at that moment, so the turn carries their cost and the files they read or ran. Blocks raised inside a subagent stay in the raw events.
- Claude Code and Command Code chats are turned into turns. Copilot and prompt history feed the repeated-instruction check; other tools show as "no reader yet".
- "Work declared done while the user still saw the problem" finds turns where Claude ran checks, then the user said the problem was still there. The small model says whether a check was aimed at that very problem (it ran and missed it) or only checks that could not see it ran (type check, lint, unit tests of other code), and names the kind of defect in a few words. A plain search of the repo then lists the files that already mention those words. No file means the toolkit never teaches the right check: the gap is the finding, and a generic rule goes where checks are taught. A file that does mention it means the guidance exists and was missed or was not followed: read the lines shown and strengthen them, for example by requiring that a new check first fails on the known-bad state before it is trusted, or that a visible problem is checked by looking at the rendered result.
- "Scripts run in other projects that look generic" lists scripts the user's sessions ran in 2+ projects or 3+ sessions that the toolkit does not have. The small model sees only the script's name, one command that ran it and the first comment line of the file, and says whether the job fits any project and which toolkit file already does it. A script with `covers: none` may justify a new toolkit script: propose it with `"new": true`, say what it does and cite the S id. A script that is covered is a hint that its toolkit counterpart is hard to find or too weak. A project's own build or data script is not a finding.
- `retro-history.json` next to the report folders keeps each run's scores. The next run shows the last rate beside the new one, and a `*` when the file changed in between. When a file changed inside the window, its rate before and after the change is in the packet.
- Work done outside Claude Code is invisible. Say so when the window looks thin.
