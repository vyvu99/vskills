
## solution-hint

A Claude Code `UserPromptSubmit` hook. When a prompt asks how to do or improve something, it adds one line pointing at `_vskills-shared/solution-bar.md`, once per session and again after a compaction. It cannot check the answer, only remind. Turn it off with `VSKILLS_SOLUTION_HINT=off`; test it with `tools/guards/check-solution-hint`.
