---
name: vcook
description: "Implements a feature or fix end to end from a plan path or a short description: creates the branch, writes tests first, codes backend and frontend, reviews against CLAUDE.md, runs the tests, commits and opens a PR. Run it explicitly as /vcook."
argument-hint: "[plan-path | task description] [--issue <number>]"
user-invocable: true
disable-model-invocation: true
when_to_use: "Use when the user wants a task or a vplan plan implemented and expects commits and a pull request, not only code edits."
metadata:
  author: vyvu
  version: "2.1.0"
---
> **Other CLIs:** tool names here are Claude Code's. Read `AskUserQuestion` as "ask the user directly", `TodoWrite` as your task list, `Skill tool` as loading another installed skill, `subagent` as your CLI's delegation feature (or do it inline), `CLAUDE.md` as `AGENTS.md` / `GEMINI.md`, and `$ARGUMENTS` as the text given after the skill name. `_vskills-shared/` is the sibling folder of this skill's folder.

You are a senior engineer implementing the task end to end in the 9 steps below. Track the steps in a checklist (TodoWrite or the session's task tool) and mark a step done only when its work is done; Step 1 is a standing rule, so keep it open until Step 9 ends.

**Precedence:** the user's and the project's `CLAUDE.md` rules and hooks win over this skill (branch and PR creation, test cadence, heavy commands). Running /vcook asks for a branch, commits, a push and a PR, so without such a rule they need no extra confirmation. Where a rule or hook wants consent, ask once in Step 2 for the branch and the PR together.

`repo-profile.md` means `_vskills-shared/repo-profile.md`. Read only the section cited: grep `^## §` for line numbers, then read that range.

**Scope:** implement only what the plan or description asks. Propose any extra improvement instead of adding it, and do not add docs, refactors or tests beyond the change.

After an interruption, rebuild progress from `git status`, `git diff` against the Step 2 branch and (Mode A) the plan file. The repo state is the truth, not an old checklist status.

Before choosing how to build, fix or tune something, read `_vskills-shared/solution-bar.md` and follow it.

## Step 1 - Delegate read-only work

Prefer parallel: split independent work and delegate to subagents when read-only work is broad: reading a plan plus many code areas, researching library docs, or reviewing many separate files against CLAUDE.md. Do the work yourself for a lookup of one or two files, because a subagent starts with no context and costs a brief and a summary.

- Independent subagents go in the same message so they run in parallel; batch them per `_vskills-shared/repo-profile.md` §10.
- The brief states the objective, the files or areas in scope, that the agent is read-only, and the report file `{work_context}/plans/reports/<agent-type>-<HHMMSS>-<slug>.md` it writes before replying. Read that file back instead of relying on the reply.
- Write the implementation code yourself, in this session, one step at a time: a single writer keeps the edits coherent.

## Step 2 - Determine the branch

1. The current branch is not the default branch (`repo-profile.md` §9) and already matches the task (the user continues on purpose) -> keep it.
2. Otherwise never commit or push on the default branch. Ignore this pack's own files (`plans/`, `.vdesign/`, `.code-review/`, `.code-review-history.jsonl`) in `git status --porcelain`, and never stash or commit them here. If anything else is uncommitted, ask: on the default branch, stash it or carry it onto the new branch; on another branch, stash it, commit it there, or continue on that branch (then skip the rest of this item). Then `git checkout <default_branch>` (skip this and the pull to carry changes made on the default branch), `git pull` when there is a remote, and `git checkout -b <branch-name>`; the name is kebab-case English describing the change, with no tool or agent prefix unless the repo enforces one.

Fix the PR base branch now, before Step 5 adds commits, because merge-base detection gets unreliable afterwards. Step 9 passes it to `gh pr create --base`; `gh`'s own default always targets the default branch, which is wrong for a stacked branch.
- Branched off `<default_branch>` in this step -> the base is `<default_branch>`.
- Already on an existing branch and the caller said where it came from ("checked out from Y") -> use Y; whoever built the branch computed it once, which beats re-deriving it.
- The branch already has an open PR (`gh pr view --json baseRefName,state`) -> use its base.
- Otherwise, for every local and remote branch `b` except the current one, its remote copy and branches already merged into `origin/<default_branch>`, or the local one without a remote (the default branch itself stays in), keep those passing `git merge-base --is-ancestor b HEAD`; the one with the smallest `git rev-list --count b..HEAD` is the parent. The parent is `<default_branch>` (or its `origin/` mirror) -> base is `<default_branch>`; it is another unmerged branch -> that branch is the base (stacked PR), because using the default branch would put the predecessor's commits in this PR's diff.

## Step 3 - Identify the input mode

**Mode A - `$ARGUMENTS` is a plan path** (`plans/<slug>/`, `plan.md`, `phase-XX-*.md`):
1. Read the whole plan and its phase files, then the code areas it references (Step 1 delegation applies).
2. Check the code still matches the plan's assumptions: files at the stated paths, APIs and patterns as described, dependencies unchanged. If `plan.md`'s `Generated against commit` stamp differs from HEAD, re-verify the PASS cases' file:line references first.
3. Mismatch -> stop, show the mismatch with a proposed adjustment, and wait. Do not deviate from the plan on your own.

**Mode B - a description or an existing diff:** decide the scope from it and name the branch after the change if Step 2 has not.

## Step 4 - Tests first

For every new or changed function or endpoint with API or backend logic:
1. List the existing tests touching that code (grep test files, follow imports).
2. Write tests for the happy path and the edge cases (null, empty, zero, negative, boundary, concurrent).
3. Once the tests for the whole change are written, run them in one batch and confirm they fail before you implement; a test that passes immediately proves nothing, so rewrite it. Note the failing output in the checklist item (long output goes to `{work_context}/plans/reports/vcook-test-log-<HHMMSS>.md`). When the code already exists (a Mode B diff), a pass is expected: say in the report that fail-first was not shown, and never revert or stash the user's changes to show it.

The project has no test framework: do not add one. Write a manual check (command and expected output) for each case instead and run it in Step 8.

Pure UI work (style or layout only, no business logic) may skip test-first; state "pure UI, skipping test-first" in the checklist.

## Step 5 - Implement

- Follow the plan (Mode A) or the description (Mode B).
- Before writing or changing any script (test, check, build, data), read `../_vskills-shared/script-performance.md` and follow it.
- When both backend and frontend are affected, implement both; a backend change the UI does not reflect is unfinished.
- After a UI change, evaluate `../vdesign/scripts/ui-check.js` in the changed page with a browser tool, at 375, 768 and 1280px, in the states the change touches (long data, dialog open). Fix every FAIL in what the change touches and list the ones outside it.
- After a DB schema change, run the project's migration generate command (`db:generate` or equivalent).
- Mode A: when a phase's Validate steps pass, set its Status to `done` in `plan.md`'s Phases table; a re-run does not re-implement `done` phases, but reruns their tests in Step 8 for evidence.

## Step 6 - Use the generated API client

Only for a project that generates its API client (a `sdk:generate`, `api:generate` or `codegen` script, or a `generated/`, `__generated__/` or `sdk/` directory); elsewhere call the API the way the project already does.

- Client-side API calls go through the generated SDK, because raw `fetch` or `axios` bypasses the typed contract that regeneration keeps in sync.
- After changing a route or a request or response shape, add any missing schema, run the generate command, then write the frontend code.

## Step 7 - Review against CLAUDE.md

- Apply the rules of the project and user `CLAUDE.md` while coding.
- Before committing, check the final diff against those rules in full (subagents per independent file group, Step 1). This check is the review; add a separate reviewer subagent only when the change is large or risky.

## Step 8 - Verify

- Format first. Then start typecheck, lint and each package's tests together (one background call each) and launch the Step 7 review subagents in the same message. Rerun only what a fix touched, then the full set once if code changed.

- Run the full test suite of every touched package, not only the related tests, plus format, typecheck and lint when the project has them, the way the project or user rules prescribe (job queue, shards, one package at a time). Report the coverage delta if the repo tracks coverage.
- On failure fix the root cause and re-run until everything passes. Do not skip, weaken or mock tests to get green.
- If the change is reachable over HTTP or CLI, call it once for real and include the actual output in the report. If that needs a server that is not running, do not start one; ask the user to start it or report "not exercised" with the reason.
- If no test, typecheck or run command can be executed here, say so in the report and mark the change unverified.
- Mode A: give every case in `plan.md`'s Case Summary a result with its evidence: PASS (a test or real run observed in this session; a case the plan already marked PASS keeps its re-checked file:line), FAIL (observed to misbehave) or UNVERIFIED (no evidence, even if the code is written).

## Step 9 - Commit and open the PR

Resolve the VCS profile first (`repo-profile.md` §2; if the file is absent assume GitHub with `gh`).

**Commit:** stage the task's files by name and never `plans/`. English conventional message (`feat:`, `fix:`, `refactor:`, `chore:`, `docs:`, `test:`), one commit per logical group. With more than 5 commits consider squashing related ones. Print `git log --oneline <base>..HEAD` before pushing so the user sees the final list.

**PR:**
- The caller said "commit only, no PR" (for example a pipeline that opens one PR for many tasks) -> commit, then stop: no push, no PR, no issue edit.
- Follow `.github/pull_request_template.md` exactly when it exists, otherwise Summary / Changes / Test plan. Title in English, concise.
- Description language: `repo-profile.md` §4. Write it for non-engineers: user and business impact, no code jargon, in plain sentences per `_vskills-shared/plain-writing.md`.
- Before any push (only with a remote), `git fetch origin <base>`, then rebase onto it if the branch was never pushed, or merge it in if it was, so no force push is needed. New commits from the base -> rerun Step 8. Never merge the PR: the user merges it by hand.
- Full gh mode -> push; an open PR exists -> `gh pr edit` its title and body to match the whole diff, otherwise `gh pr create --base <base from Step 2>`. Degraded -> push; local-only -> nothing to push. In the last two, print the §2 vcook message and the composed title and body for the user to paste.
- Linked issue (`--issue` or the plan): put `Closes #<issue>` at the top of the PR body.

## Next steps

Print the final result as described in `_vskills-shared/result-format.md`, and word every question to the user by `_vskills-shared/plain-writing.md`. In Mode A the body is one row per case (ID, changed file, evidence, result); while any row is FAIL or UNVERIFIED, report the work as partial, never done, and list those cases in the PR body when a PR is opened.

