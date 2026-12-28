# guards

Hooks that remind an agent of something at the right moment. The installer links this folder to `~/.claude/scripts/guards` and registers each hook once, beside your own.

| Script | Event | What it does |
|---|---|---|
| `related-guard` | PreToolUse, shell tool | Before the first `git commit` of a set of changes, denies once and asks four questions about what else the change touches. The same commit run again passes, once. If a CLI runs the hook twice for one tool call (two hook configs list it), the twin passes too. |
| `check-related-guard` | (check) | Runs the hook against throwaway repos and prints one PASS/FAIL line. |
| `solution-hint` | UserPromptSubmit, Claude Code only | Points the agent at the solution bar when you ask how to do or improve something. |
| `check-solution-hint` | (check) | Tests the hint hook. |

## The four questions

1. What was removed, moved or renamed that something else still uses? The hook lists deleted and renamed files.
2. What else reads or shows the same data or rule (statistics, exports, docs, sample data)?
3. Which units of the same kind (pages, forms, roles) are not updated yet? The hook counts same-type files that sit beside the changed ones.
4. Against the plan or specs, what is still not done?

## Settings

- `VSKILLS_RELATED_GUARD=off` turns the hook off.
- "Already reminded" is remembered per set of changes in `${XDG_STATE_HOME:-~/.local/state}/vskills/related-guard` and cleaned after a day. `VSKILLS_STATE_DIR` moves its parent folder. `VSKILLS_RELATED_GUARD_GAP` (milliseconds, default 1000) is how close two runs must start to count as one tool call.

## Limits

- It skips changes that are only `.md`, `.txt` or lock files.
- It only reads the command text, so a commit made through a wrapper script is not seen.
- A reminder cannot make the agent check carefully. It only makes skipping the check a visible choice.

## solution-hint

- **When:** your prompt asks how to do or improve something.
- **What:** adds one line pointing at `_vskills-shared/solution-bar.md`.
- **How often:** once per session, and again after a compaction.
- **Limit:** it only reminds, it cannot check the answer.
- **Off:** `VSKILLS_SOLUTION_HINT=off`.
