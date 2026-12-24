---
name: vci
description: "Runs format, typecheck, build and lint (plus tests with --test) across all or some packages of a JS/TS repo, fixes the errors and rechecks what the fixes touched."
argument-hint: "[package-names...] [--test] [--changed]"
user-invocable: true
when_to_use: "Use to typecheck, build, lint or test a whole repo or a group of packages, for example before a commit or PR, or 'does everything still build after this refactor'. Not for explaining code, reviewing a PR or writing tests."
allowed-tools: Bash(pnpm:*), Bash(npm:*), Bash(yarn:*), Bash(bun:*), Bash(bunx:*), Bash(tsc:*), Bash(turbo:*), Bash(nx:*), Bash(eslint:*), Bash(prettier:*), Bash(biome:*), Bash(git:*), Bash(jobq:*), Bash(timeout:*), Bash(gtimeout:*), Bash(command:*), Bash(mktemp:*), Bash(cat:*), Bash(echo:*), Bash(wait:*)
metadata:
  author: vyvu
  version: "2.1.0"
---
> **Other CLIs:** tool names here are Claude Code's. Read `AskUserQuestion` as "ask the user directly", `TodoWrite` as your task list, `Skill tool` as loading another installed skill, `subagent` as your CLI's delegation feature (or do it inline), `CLAUDE.md` as `AGENTS.md` / `GEMINI.md`, and `$ARGUMENTS` as the text given after the skill name. `_vskills-shared/` is the sibling folder of this skill's folder.

# vci

Checks a JS/TS repo (monorepo or single package) with format, typecheck, build and lint, plus tests on request. It edits files: the formatter rewrites them and failing checks get fixed. Scope is the checks only, with no unrequested features, tests or docs.

```
$ARGUMENTS
```

## 1. Resolve the profile and the package list

Read only §1 of `../_vskills-shared/repo-profile.md` (and §9 for `--changed`): package manager, workspace shape, command and script names. If the file is missing, assume pnpm with a workspace. If §1 says this is not a JS/TS project, stop and say so.

Record `git status --porcelain` and `git diff --stat` now, so the user's uncommitted edits can be told apart from yours at the end.

Package list, first match wins:
- Names in `$ARGUMENTS` (after stripping `--test` and `--changed`): use exactly those.
- `--changed`: take `git diff --name-only $(git merge-base <default-branch> HEAD)` plus `git ls-files --others --exclude-standard` (committed and uncommitted work), mapped to their packages. A changed root config or lockfile means the whole workspace. An empty list means report "no package checked", never a pass.
- Otherwise the whole workspace: resolve the globs in `pnpm-workspace.yaml` or `workspaces`, read each `package.json` name, and keep packages with a `tsconfig.json` or a `build`, typecheck, lint or test script. A single-package repo is just the root.

Before running anything, read the project's and the user's command rules (job queue such as `jobq run --`, apps that must not be built, concurrency cap). They beat every template below. Default cap: 3 packages at once.

If `turbo.json` or `nx.json` exists, use the orchestrator for the checks in step 3 (`turbo run typecheck build lint --filter=<pkg> --concurrency=3` or `--affected`, `nx run-many -t <targets> --parallel=3`). It gives cache hits and dependency order, and you read its output instead of per-package logs.

## 2. Format first

Format before the checks so they verify the final code. Use the first that applies: the root `format`/`format:fix` script, `prettier --write`, `biome check --write`, `eslint --fix`. With package names or `--changed`, run the binary on the changed files of those packages only; a whole-repo format would rewrite files outside the scope.

## 3. Run the checks

Lint needs no build output, so it runs alongside typecheck and build, within the same cap; where typecheck needs built dependencies, build those first. Test runs after the build.

- Command per stage: typecheck uses the `typecheck` script, then `type-check`, then the `tsc --noEmit` binary; build uses the `build` script and skips packages without one; lint uses `lint`, then `lint:check`, then the `eslint .` binary; test (only with `--test`) prefers `test:run`/`test:ci` over a watch-mode `test`. A package without `tsconfig.json` has no typecheck, which is not an error. Scripts and binaries have different command forms (§1).
- Build in a workspace follows dependency order: `pnpm --filter <a> --filter <b> --workspace-concurrency=3 run build` or `bun run --filter`. With npm or yarn, build dependencies first, one at a time.
- Other stages: one line per package, at most 3 per Bash call, each call ending in `wait` with the tool timeout at 600000 ms:

With `jobq`, skip the template below: queue wait has no limit, so a foreground call can be killed while commands are still queued. Issue one `jobq run -- <command>` per Bash call with `run_in_background: true`, all in one message.

```bash
(<command>; echo "exit=$?") > <dir>/<stage>-<safe-name>.log 2>&1 &
wait
```

- `<dir>`: the path printed by one `mktemp -d` per run, so two repos or sessions never share logs. `<safe-name>`: package name with `/` and `@` replaced by `_`.

Read each log's last lines. A log that does not end in `exit=0` is a failure, including one cut off by a timeout. Fix the cause, then rerun that package and stage. Never silence a check (`@ts-ignore`, `any`, `eslint-disable`, loosened config, skipped or weakened test). After 3 fix rounds on the same package and stage, stop and report it.

## 4. Verify and report

After the last fix, rerun the stages that touched fixed files, for the fixed packages and the packages that depend on them (`pnpm --filter "...<pkg>" run <script>`), so the final state is proven rather than assumed. Print one table, one row per package: typecheck, build, lint, test (pass, fail, or skipped with reason), plus files the formatter changed (compare with the record from step 1). If a stage could not run (missing script, tooling error), say so instead of reporting pass.

Print the final result in the terminal following `_vskills-shared/result-format.md` and `_vskills-shared/plain-writing.md`. This skill does not commit: when files changed, say in one line which are left to commit (`/vreview --fix` needs a clean tree).
