---
name: vdesign
description: "Redesigns the UI/UX of an existing page, component, feature, or PR diff. Reads the real user and task, researches current practice and references from niche sources, writes a Design Brief grounded in that evidence, then audits, builds, and verifies at 375/768/1280px. When the bar is a showpiece (award-level, or 'not impressive yet') it also runs a concept gate and plans assets. API-layer changes are in scope; DB schema is not."
user-invocable: true
when_to_use: "Use when the user asks to redesign, upgrade, modernize, or make an existing page, component, feature, or PR look and feel better, or wants a reference site, an award-level result, or a cinematic, heavily animated one (`--creative`). Not for building a new UI from scratch, a read-only design critique, or a one-line CSS bug fix."
argument-hint: "[URL | localhost:PORT/path | component | feature | --pr | --diff | --ref <URL> | --creative | [Image]]"
metadata:
  author: vyvu
  version: "12.1.0"
---
> **Other CLIs:** tool names here are Claude Code's. Read `AskUserQuestion` as "ask the user directly", `TodoWrite` as your task list, `Skill tool` as loading another installed skill, `subagent` as your CLI's delegation feature (or do it inline), `CLAUDE.md` as `AGENTS.md` / `GEMINI.md`, and `$ARGUMENTS` as the text given after the skill name. `_vskills-shared/` is the sibling folder of this skill's folder.

# vdesign — UI/UX Redesign

Upgrade an existing web UI to a high execution standard. The direction (bold or restrained, close to the current system or a departure) is decided fresh each run from research and the real user and task, never from habit and never asked up front. It fixes whatever the audit finds, from spacing up to a change of visual direction. Keep the tech stack and change only what the audit and the brief require. Never change the DB schema or run a migration; API/service changes are in scope when a better view needs them. Native mobile apps are out of scope, because the checks here are web checks.

Load a file under `references/` only when its step says so.

Before choosing how to build, fix or tune something, read `_vskills-shared/solution-bar.md` and follow it.

## Principles

1. **Evidence over habit.** Every choice that shapes the look (type, color, motion, layout, concept, signature move) traces to a source: a research finding (URL and date), the user and task read, the project profile, or the taste file. Your own sense of what looks good is not a source. A choice with no source is labelled "default, no evidence" and must be conservative; a signature move with no source fails the run.
2. **Research stays off the mass market.** A mass-market page can confirm a finding but never counts as evidence by itself, and never supplies the signature move.
3. **Style rules are defaults.** The brief may depart from any style number or list with a one-line reason. Accessibility, safety and the hard rules are fixed.
4. **Named things are examples.** Choose a library, font or product because research supports it, never because this skill names it.
5. **A reference is a sample.** Take principles and measured values, never layout or assets.
6. **Taste and the original idea belong to the user.** You cannot guarantee originality.
7. **The user's words set the floor.** Research decides how, never how little. Put the request verbatim at the top of the brief, turn each demand (scope, boldness, exclusions, deadline) into a line that can be checked, and answer each line in the report. Every brief and subagent prompt carries the request verbatim too.
8. **A redesign is not a reskin.** It changes the composition of each screen body in scope: what comes first, how content is grouped, which shape it takes. Changing only the shared header, colors, type, radius, spacing or a hero strip is a reskin and never meets a request to redesign.

## Input modes

| Input | Handling |
|-------|----------|
| _(empty)_ | Ask one question: "Which part do you want to redesign?" |
| URL or `localhost:PORT/path` | Screenshot first, then read the matching source files |
| Route path, component or feature name | Find the page and component files |
| `[Image]` | Extract design gaps and apply them. An image that sets the bar (mockup, competitor shot) also runs Reference study |
| `--ref <URL>`, or "like <site>" | That site is the bar; runs Reference study |
| `--pr` | Every UI file in `gh pr diff --name-only`. Read `_vskills-shared/repo-profile.md` §2 only; without gh, print its message and ask for a branch or use `--diff` |
| `--diff` | UI files in `git diff --name-only HEAD` plus `git ls-files --others --exclude-standard` |
| `--creative` | With any target: cinematic effects, per `references/creative-mode.md` |

**Showpiece bar:** the user names an award-level target, asks for a bold, radical or complete redesign (in any language), or says the page is still not impressive after a redesign. If they do not say which part, ask which part first; a full redo that guesses has been rejected repeatedly.

## Where the run stops for the user

| Run | Stops |
|-----|-------|
| Normal, or `--creative` without a showpiece bar | The one question after the audit, only if it has something to ask; pilot approval, only when there is a component inventory |
| Showpiece bar | Concept pick before the brief; the question after the audit; approval of the hero scene before the rest |

## Phase 0: Scope and read

Read the data source, component files and tokens below in one message, not one file at a time.

Report paths are under `plans/reports/` and `.vdesign/` at the git root (`git rev-parse --show-toplevel`). Create them when missing.

1. **Project profile.** Use `.vdesign/profile.md` if present; otherwise infer the UI library, design tokens, breakpoints, motion library and the best-built screens from `package.json`, the styling config and the components folder. Still ambiguous: ask one question and offer to save the answer. Read `.vdesign/taste.md` if present: a rejected pattern stays rejected unless the brief gives a reason. When the user praises or rejects a result, append one dated line there.
2. **Real user and purpose.** Read the real data feeding the target (prop types, query or server action, response type), because rendered output hides unused fields; if the DB schema file is readable, note fields never fetched. Infer the persona (role, task, time pressure, device, skill) and state what must stand out, what is noise, and whether the current view type (table, cards, kanban, timeline, master-detail, calendar, tree, …) fits. This read is the only license to restructure.
3. **Component tree.** Read the target, its local components two levels down (stop at library components), the design tokens and one good reference component. Note layout, variants, motion, and which of loading, empty, error, hover, focus, active, disabled exist. When the user says "like X", read X first.
4. **Inventory.** A whole page with 2 or more component clusters: number every visible instance as a checkbox and group same-role ones. Several screens ("all pages", a portal, an app): first one checkbox per route in scope, from the router, not from memory, with excluded routes named.
   **Floor:** with no reference from the user, take the boldest screen the product already has (one they excluded from the redo counts), screenshot it, and write in the brief which of its layout moves every other screen must match or beat.
5. **Before screenshots** of a runnable page at 375, 768 and 1280px (or the project's breakpoints plus 375), saved as files. A page behind login or with no server running: ask the user; never start a server yourself. No browser tool: say so and continue.

Write the persona, task, 2-3 information-architecture decisions, inventory and screenshot paths to `plans/reports/vdesign-brief-<slug>-<YYMMDD-HHMMSS>.md` (the brief file).

## Phase 1: Research and brief

Research and the brief come before any pattern is picked, or the result is a grab-bag.

- **Single component, or a diff of 3 files or fewer:** search yourself, no subagent.
- **Otherwise 2 subagents in one message:** `visual` (layout, type, UI, spatial depth) and `experience` (UX, motion, copy, flow). With `--creative` or a showpiece bar add `cinematic`.
- Reuse a `researcher-vdesign-<slug>-<aspect>-*.md` dated today instead of re-running it.
- Each brief gives: the aspect and target in its domain; named current patterns, not generic advice; the absolute path of `_vskills-shared/research-sources.md` to follow; each source tagged `niche`, `mid` or `mainstream` with URL and date; the absolute output path `plans/reports/researcher-vdesign-<slug>-<aspect>-<YYMMDD-HHMMSS>.md`; research only, no code edits, no scope proposals.
- A failed aspect retries once, then is marked unavailable; never fill it from memory. Under half `niche` sources: re-run once, then treat it as no evidence and say so.
- Before citing research in the brief, open 2-3 of the cited URLs yourself. A dead link or a page that does not say it drops that finding.
- With a browser, study the 1-3 best sources: screenshot them and read `getComputedStyle()` on 1-2 standout elements.
- **Reference bar:** follow `references/reference-study.md` before the brief.
- **Showpiece bar or `--creative`:** read `references/creative-mode.md`; its concept gate comes before the brief.

**Design brief.** Read `references/aesthetic-customization.md`, decide its 8 groups, and write each choice with its source, then 5-10 concrete lines (real typeface names, palette, motion timing, shape and imagery, spacing scale, layout, tone, boldness) into the brief file. Phase 3 re-reads the file instead of trusting memory. The brief is the contract: do not build bolder or safer than it says.

## Phase 2: Audit

Read `references/audit-checklist.md`, plus only the parts that apply: `references/audit-forms-tables.md` (form, wizard, table or list), `references/audit-theming-embeds.md` (dark mode, or a third-party component that styles itself), `references/audit-media.md` (images, illustration or video). Numbers (overflow, contrast, target size, type and radius counts) come from the script in Phase 4; on a runnable page run it now too, as the baseline. Write findings under `## Audit Findings` in the brief file.

**Then ask once** (`AskUserQuestion`), everything that needs a yes, before any code:
- Data fields worth showing that the UI does not render or never fetches ("all / some / none"). For each, state which role may see it and where the server enforces that. Passwords, tokens and personal data are excluded unless the user picks that field by name.
- Every new dependency, as one set, including motion libraries.
- Missing art, fonts or photos: read `references/asset-plan.md` first and offer its routes.

## Phase 3: Fix

Fix everything found, including accepted fields end to end. Depth is proportional: a spacing finding does not license a rewrite. A generic layout where every section is the same box is a structural finding, and structural moves follow the Phase 0 read. A table stays a table unless that read says otherwise.

- **Pilot first** (with an inventory, or a showpiece bar's hero scene; when the user is away, judge the pilot against the request and the floor yourself instead of waiting, and keep the before/after for them): redesign the cluster with the most findings, show a before/after or the diff, ask approve, adjust or another direction (at most 3 cycles), then propagate the same design language and tick each box. Shared parts alone do not tick a box: each screen needs its own body composition.
- **One signature element** (bold brief, reference bar, or "not impressive"): one structural move from research or the concept; keep the rest restrained.
- Patterns come only from this run's research.
- **Beating a reference:** match its grouping, color tiers, iconography and layout moves, then exceed it in consistency, real motion, responsiveness and accessibility.
- If one decision stops fitting, re-decide that group, update the brief file and report it.

**Anti-slop gate.** Judges only what this run introduces; fonts, tokens and data the project already had are not failures, and real data is never edited to pass. Fail on: an overused default typeface as the only face, a purple-to-blue gradient look, 3 or more identical cards in a row where content differs, placeholder names or round sample numbers, generic startup copy, UI text that uses an internal label or process word ("surprise questions", "audited") or sounds machine-written, pure `#000000` background, missing hover or focus states, unmodified stock or template illustration (prefer custom hand-drawn, line-art, isometric, customized flat, abstract, none), or a result with nothing a viewer would recall. A small (32px or less) custom line icon placed with intent is fine.

**Hard rules:**
- Work in the existing stack.
- Use the project's component library for every control, link, image and form field. Native HTML only where the project has no library; add `role`/`aria-*` only when neither can express it, then the full set.
- Design tokens, not hardcoded hex; never the library's default color when the project has its own primary.
- Mobile-first. Hide with opacity or visibility when component state must survive.
- Animate only `transform` and `opacity`, except under `--creative`.
- A toast only for a deliberate completion moment.
- Accessibility is never traded for style.
- Never take images, art, fonts or code from a reference site or any page without a clear open license.

## Phase 4: Verify

1. **Project checks.** Start these in the background and do steps 2-5 while they run. API changed: regenerate the SDK or client with the project's command. Run format, typecheck, lint and the tests of what you touched, the way the project and the user's instructions say heavy commands run, limited to the affected package.
2. **Measured checks.** Evaluate `scripts/ui-check.js` (in this skill's folder) on the page. Load it from disk when the tool can (Playwright `page.evaluate`, browser-use `js()`); otherwise read it and pass its content to the tool's JavaScript runner. It measures 375, 768 and 1280px (`await vdesignCheck([...])` for other widths): overflow, targets, contrast, unnamed controls, input text size, font-size and radius counts, plus how elements relate: text leaving its card, text clipped without a tooltip, controls or labels touching or overlapping, cards in one row with different heights. Run it on every state that changes layout (open dialog, expanded row, filled form, long data), not only the first load. Fix every FAIL in the target and list the ones outside it; judge each WARN and scroll area; report each NOT MEASURED. The result is INCOMPLETE, never a pass, when a width cannot be framed, no width was given, no element is visible, or a shadow root has visible content. Console errors of a width reloaded in a frame are NOT MEASURED: resize the window to it and reload to check them.
3. **Behaviour.** Do the main task from Phase 0 by hand with test data, asking before anything that sends or deletes. Read console and network errors with the browser tool, and call `vdesignCheck()` again without reloading. Then compare with the old version: list what the user could do before (each button, menu, filter, link, row action) and mark each one kept, moved or dropped. Keep by default; move or drop only when the redesign has a reason (the brief asks for it, the control is unused or duplicated), and say where it went or why it is gone. Never lose one silently. Open every menu, popup and drawer by hover and by click, and after each popup or page change check that the element acted on stays in view, with no jump to the top. Measure it: read its bounding box after the action and confirm it lies inside the viewport and below any sticky header, scrolling the inner frame instead of the window when the page has one.
4. **Look.** Screenshot the same widths and compare with the before files; check by eye for clipping and wrong stacking. A component with no route: use the project's preview page. Put each screen's before and after side by side and ask: would the user, glancing, say the layout changed? A screen that only changed color, type or header is not done. Low script failures say nothing about this. No browser or runnable page: say steps 2-4 did not run, name the widths, and do not claim them verified.
5. **Accessibility.** Run `axe-core` if the project has it; always tab through the main task.
6. **Adversarial verify** (structure changed, bold brief, or interaction logic touched): one fresh read-only subagent without your reasoning. Give it absolute paths of the brief file, the checklist parts you used and the result screenshots; the diff including untracked files; the anti-slop gate pasted in full. Give it the user's request verbatim, and on a bold run the before screenshots too: it first answers, per screen, whether the layout differs at a glance (a "no" fails that screen). It returns PASS or a list of remaining issues, over-reach, slop, and any signature move with no source in the brief. Save to `plans/reports/vdesign-adversarial-<slug>-<YYMMDD-HHMMSS>.md`; fix and re-run once.
7. **Self-check:** audit findings closed, brief followed, inventory ticked, every creative choice sourced or labelled default.

An image overwritten at the same path may stay cached by the image optimizer; hard-refresh or clear its cache.

## Report

Use `_vskills-shared/result-format.md`, in the user's language. vdesign's items: main changes (3-5), boldness and the 1-2 groups that shaped it, research status, script result per width, behaviour check, adversarial outcome, mid-run revisits, remaining placeholders, everything not verified. With a reference, which vibe-sheet lines matched. With a concept, the concept sentence, what came from the user and what from you, and that originality is not guaranteed.
