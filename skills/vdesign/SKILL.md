---
name: vdesign
description: "Redesigns the UI/UX of an existing page, component, feature, or PR diff. Reads the real user and task, researches current practice and references from niche sources, writes a Design Brief grounded in that evidence, then audits, builds, and verifies at 375/768/1280px. When the bar is a showpiece (award-level, or 'not impressive yet') it also runs a concept gate and plans assets. API-layer changes are in scope; DB schema is not."
user-invocable: true
when_to_use: "Use when the user asks to redesign, upgrade, modernize, or make an existing page, component, feature, or PR look and feel better, or wants a reference site, an award-level result, or a cinematic, heavily animated one (`--creative`). Not for building a new UI from scratch, a read-only design critique, or a one-line CSS bug fix."
argument-hint: "[URL | localhost:PORT/path | component | feature | --pr | --diff | --ref <URL> | --creative | [Image]]"
metadata:
  author: vyvu
  version: "11.0.0"
---
> **Other CLIs:** tool names here are Claude Code's. Read `AskUserQuestion` as "ask the user directly", `TodoWrite` as your task list, `Skill tool` as loading another installed skill, `subagent` as your CLI's delegation feature (or do it inline), `CLAUDE.md` as `AGENTS.md` / `GEMINI.md`, and `$ARGUMENTS` as the text given after the skill name. `_vskills-shared/` is the sibling folder of this skill's folder.

# vdesign — UI/UX Redesign

Upgrade an existing UI to a high execution standard. The direction (bold or restrained, close to the current system or a deliberate departure) is decided fresh each run from research and the real user and task, never from habit and never asked up front.

`vdesign <target>` is the only mode. It is audit-driven: it fixes whatever the audit finds, from spacing up to a change of visual direction. Boundaries: keep the tech stack, change only what the audit and the brief require, and never change the DB schema or run a migration. API/service-layer changes are in scope when the redesign needs them, because a better view often needs a field the API never returned.

---

## Principles

1. **Evidence over habit.** Every choice that shapes the look (type, color, motion, layout, concept, the signature move) must trace to a source: a research finding (URL and date), the real user and task read, the project profile, or the user's taste file. The model's own sense of what looks good is not a source. A choice with no source is labelled "default, no evidence" and may only be a conservative one. A signature move with no source fails the run.
2. **Research stays off the mass market.** Sources are niche or firsthand (see Domain Research). A mass-market page can confirm a finding but never counts as evidence by itself, and never supplies the signature move.
3. **Rules are defaults, not limits.** Everything about style in this skill and its references (option lists, numbers, ratios, examples) is a default. The brief may depart from any of it with a one-line reason, because rules that cannot be broken make every result the same page. Fixed: accessibility, safety, and the hard rules below.
4. **Named things are examples.** Any product, library, font or site named in this skill illustrates a kind of thing. Never choose something because it is named here; choose it because research supports it.
5. **A reference is one sample, not a template.** Take principles and measured values the evidence supports; never copy a layout, and never copy assets.
6. **Taste and the original idea belong to the user.** The model can research, propose and build. It cannot guarantee originality, so the user judges the concept and the first scene.

---

## Input modes

| Input | Handling |
|-------|----------|
| _(empty)_ | Ask one question: "Which part do you want to redesign?" |
| URL or `localhost:PORT/path` | Screenshot first, then read the matching source files |
| Route path (e.g. `/clients/[id]?tab=notes`) | Resolve to the page and component files |
| Component or feature name | Grep for the file, then read its component tree |
| `[Image]` | Extract design gaps and apply fixes. A before/target pair (current state plus a mockup or competitor shot) makes the reference the bar to beat; see "Beating a reference" in Phase 3. An image that sets the bar also runs Reference study in Phase 1 |
| `--ref <URL>` | A reference site is the bar. Runs Reference study in Phase 1. "Like <site>" in the request counts as `--ref` |
| `--pr` | `gh pr diff --name-only`, redesign every UI file in it. Needs gh (`repo-profile.md` §2); unavailable falls back to `--diff` |
| `--diff` | `git diff --name-only` for staged and unstaged UI files |
| `--creative` | Goes with any target: cinematic effects (hero sequence, camera moves, shaders). Rules in `references/creative-mode.md` |

---

## Quality floor

These hold on every run whatever the brief decides. They govern how well a choice is executed, not which choice is made.

| Keyword | Meaning in code |
|---------|-----------------|
| Refined | Consistent radius, even icon sizes, text overflow handled, no off-scale spacing |
| Harmonious | The committed direction applied everywhere, no one-off islands; type, spacing and sizes follow one scale |
| Modern | No dated patterns (bordered tables, stateless flat buttons); whitespace used well |
| Elegant | Clear hierarchy, low noise, a visible primary/ghost/link button hierarchy |
| Deep | Clear elevation tiers with one light source; flat only when the brief chose flat |
| True to the brief | A half-committed direction reads as sloppy, so execute the brief fully |
| Accessible | Labels clear, important icons have tooltips, empty/loading/error states present |
| Efficient | Fewer clicks: bulk actions, inline edit, safe smart defaults |

The Design Brief is the contract. Do not make the result bolder or more conservative than it committed to, because drifting toward habit is the main way output turns generic.

---

## Workflow: Scope → Brief → Audit → Fix → Verify

### Phase 0: Scope and read

1. Parse the input mode. For a URL or localhost target, screenshot immediately with whatever browser tool exists; none available means ask the user to paste one.
2. `--pr`: resolve the VCS profile per `../_vskills-shared/repo-profile.md` §2 (absent: assume full gh mode). Degraded mode: print the §2 message, then ask for a branch name or fall back to `--diff`.
3. Project Profile: use `.vdesign/profile.md` at the git root (`git rev-parse --show-toplevel`) if present. Otherwise infer the UI library and design tokens from `package.json`, the styling config and the components folder. Still ambiguous: ask one question and offer to save the answer to `.vdesign/profile.md`. Also read `.vdesign/taste.md` if present (references the user liked, patterns the user rejected, earlier verdicts): a rejected pattern stays rejected unless the brief gives a one-line reason. After a run in which the user reacts (praise or rejection), append one dated line to that file; create it if missing.
4. **Real User & Purpose read.** Read the real data shape feeding the target: prop types, the query/hook/server action it calls, and the response type or schema (read the type; rendered output hides unused fields). When the DB schema file is reachable, note fields that are never fetched; Phase 2's sparse check uses them. Then take the persona's view (role, task goal, time pressure, device, skill level) inferred from the route name and the profile. State which field or action must stand out, what is noise, and whether the current structure (table, card grid, kanban, timeline, master-detail, calendar, matrix, tree, feed, or whatever the data and task call for) fits that persona.
5. This read is the only gate on structural freedom: restructure whenever it serves the real task, and trace every restructure to a concrete reason stated here. Record the persona, the task and 2-3 information-architecture decisions in `plans/reports/vdesign-brief-<slug>-<HHMMSS>.md`.

---

### Phase 1: Research, Brief, and scan

The Design Brief depends on Phase 0's read and on the research below, so both come first. Never pick patterns before the brief is written, because the result is a grab-bag instead of a design.

**Domain Research.** Slug = domain from the profile + target feature (e.g. `healthcare-booking-form`).

- Scale the aspects to the target, because broad fan-out on a small target costs far more than it returns:
  - Single component or a PR diff of 3 files or fewer: `ui`, `ux`.
  - One page or feature (default): add `animation`, `layout`, `text`.
  - Whole multi-cluster page or flow: add `3d` (only if the brief might use spatial depth), `features`, `flow`. The last two are context and never expand the redesign scope.
  - With `--creative` or a showpiece bar: add `cinematic` (camera moves, transitions, shaders and depth that fit the domain), from creative-coding communities and individuals' write-ups per `_vskills-shared/research-sources.md`.
- Reuse per aspect: a `plans/reports/researcher-vdesign-bold-<slug>-<aspect>*.md` from this session or today counts as a hit.
- Spawn one subagent per missed aspect, all in one message. Each brief gives: the aspect and target feature in its domain; the goal (current named patterns, not generic advice); the sources (follow `_vskills-shared/research-sources.md`: hard-to-reach firsthand sources such as small studios' own write-ups, product teardowns, design-system docs and issue trackers, local-market and niche products, archived versions; never mass-market pages as the main source or as a pattern source; curated award galleries are for finding what to study, then read the work itself and its makers' write-ups); the report tags each source `niche`, `mid` or `mainstream`; the output (named patterns with real source URLs, saved to `plans/reports/researcher-vdesign-bold-<slug>-<aspect>-<HHMMSS>.md`); and the boundary (research only, no code edits, no scope proposals for `features`/`flow`).
- Top-hit study, done by you because subagents have no browser: with browser automation, open the 1-3 best source URLs, screenshot for composition and hierarchy, and read `getComputedStyle()` on 1-2 standout elements. Computed values survive minified CSS. No browser tool means skip this; the text reports are the floor.
- A failed aspect retries once, then is marked "unavailable" in the brief and replaced by the profile plus the quality floor. It never falls back to a remembered pattern list.
- Check each report before using it: every source row has a URL, a date and a tag, and at least half are `niche` (a showpiece bar needs most). If not, re-run that aspect once and name the gap; if it still falls short, use it, mark the aspect "mostly mainstream sources" in the brief file, treat it as no evidence, and say so in the report.

**Reference study** (when the user gave an image, a site, or "like X" as the bar; including a before/target pair). Runs before the Design Brief. Take principles from the reference (tone, rhythm, light, material, restraint), never its layout or content.
1. *Read it as data first.*
   - Image: look first and describe what you see. Optionally back it with numbers: `python3 <this skill's folder>/scripts/measure-image.py <image>` prints palette, tonal range, warmth, saturation, light direction, dominant-color share, detail and grain; `--tokens <image>` turns it into starting color roles with contrast ratios. Numbers correct the impression, they do not replace it. No Pillow: estimate by eye and mark values "estimated".
   - Site: with a scrape tool or a browser, record font families and roles, the palette (count the distinct hues beyond neutrals), heading and body sizes and their ratio, radius and button shape, the kind of imagery (real photography, custom illustration, stock, none) and the copy voice. Screenshot at 1280 and 390px when a browser exists; otherwise mark visuals "not seen".
2. Write `## Vibe sheet` in the brief file: 3-5 mood words, the measured values, one sentence on what the reference makes a viewer feel, and what numbers cannot give (rhythm, first focal point, material feel, era or culture, image grading). For a site, add `## Craft readout`: the few measurable facts that make it memorable and its one signature move. The brief adopts only the values this run's own research and user read support, and may adopt none; a copied number is a target at most, a copied layout is never one.
3. The Design Brief cites, for every group the sheet speaks to, the sheet line and value it took (top of the priority order in `references/aesthetic-customization.md`). A group the reference is silent on says "no signal from reference".
4. Write `## Asset gap`: what the reference relies on that code cannot produce (commissioned type, real photography, hand-made art, a brand voice). It feeds the Asset plan in Phase 3.

**Concept gate** (`--creative`, or a showpiece bar: the user names an award-level target, or says the page is not impressive after a redesign). Runs after Domain Research and before the Design Brief and is not optional: no code is written until the brief file holds the sections below. Skipping it produces a pile of effects.
1. `## Concept`: follow the concept-first steps in `references/creative-mode.md` (one-sentence concept, 3 references from outside the domain, 3 directions, the 5 most common answers listed and excluded, the pick and one line on why each other lost). Every reference and every excluded "common answer" comes from this run's research, not from memory.
2. `## Shot list`: 3-5 shots in the format given in that file (for `--creative`; for a showpiece bar without effects, the hero scene plus supporting moments in the same format).
3. Showpiece bar only: the concept and the 3 directions go to the user in one `AskUserQuestion` (pick, adjust, or supply their own). This is an exception to "no upfront Q&A", because the original idea and the taste are the user's to judge. The concept may be typographic, editorial or physical; effects are not required.
4. `--creative` fixes Boldness at Experimental and Motion at Expressive; a showpiece bar fixes Boldness at Experimental and leaves motion to the concept. Type, palette and layout derive from the concept, not from habit.

**Design Brief.** Decide all 8 groups using the priority order in `references/aesthetic-customization.md` (reference, Domain Research, Project Profile, Real User & Purpose read, quality floor). For each group write the choice and its source (URL, sheet line, profile entry, taste line, or "default, no evidence"). Then write a concrete 5-10 line brief: real typeface names, palette approach, motion timing, shape/icon/imagery direction, spacing scale, layout system, tone, boldness level. A one-word label per group is not a brief. Save the decisions and the brief to the same `vdesign-brief-<slug>-<HHMMSS>.md`, with the status per research aspect (cached, fresh, skipped by size, unavailable). Phase 3 re-reads this file instead of trusting conversation memory.

**Component tree.** Trace it, not just one file:

```
Target component/page
  └── local components (level 1) → read
        └── local sub-components (level 2) → read
              └── stop at UI library components (the project's own UI package or third-party library)
```

For each file note the classes in use, whether library components use the right variant, the layout pattern, existing motion, and which of loading, empty, error, hover, focus, active, disabled exist. Also read the design tokens and a good reference component (the profile's "Good reference UI" entry, else the most polished component in the codebase). When the user says "like X", read X first, because guessing its pattern produces a near-miss.

**Component Inventory** (only for a whole page or URL with 2 or more component clusters): list every visible instance as a numbered checkbox (three stat cards are three items) and group adjacent same-role instances into clusters. Append it to the brief file under `## Component Inventory`. Phase 3 picks its pilot from it and Phase 4 checks every box.

---

### Phase 2: Audit

Read `references/audit-checklist.md` in full and go through each group. Flag only issues that affect visual or UX quality. Append the findings (checked, flagged, content-density candidates) to the brief file under `## Audit Findings`; when an inventory exists, tag each finding with its cluster.

---

### Phase 3: Fix

Fix everything Phase 2 found. Spacing, states, component swaps, layout restructures and full direction changes are all in scope. Keep depth proportional: a spacing-only finding does not license a JSX rewrite. The exception is a generic layout where every section is the same box regardless of content; that is itself a structural finding, so restructure it to fit the content. Structural moves follow the Phase 0 read, not the proportional bound.

**Asset plan** (whenever the brief needs images, art, fonts or textures the project lacks, which a showpiece bar or a reference almost always does). Record every asset in `## Asset register` in the brief file: path, kind (`placeholder`, `code-drawn` or `final`), source and license, and what replaces it. The user's own existing assets always win. Pick a route per asset:
1. **Code-drawn.** Make it in code: vector shapes, torn or cut-paper edges, grain, canvas or CSS patterns, generative geometry. Preferred for decoration, because it ships with no license to track.
2. **Open-license placeholder.** Fonts, photos, 3D models and materials from sources whose license allows this use. Choose by the topic and the brief's mood words (found by research, not by memory), record the license and any required credit, and mark the file `placeholder` so it is easy to swap.
3. **Prompt file for another service.** Write `plans/reports/vdesign-assets-<slug>-<HHMMSS>.md` with, per asset: file name and path, pixel size and aspect, format and transparency, where it is used, the brief's palette (hex) and mood words, a ready-to-paste prompt for an image, illustration or type service, a negative prompt, and the instruction to save it under the same file name so the swap needs no code change. Tell the user the file exists and which assets are still placeholders.

Never download or copy images, art, fonts or code from a reference site or any page without a clear open license. A placeholder never counts as done in the report; list every remaining one. Gaps from `## Asset gap` go into the one batched `AskUserQuestion` of the hard rules ("supply these / code-drawn or placeholders / give me a prompt file / skip").

**Pilot first** (only when an inventory exists; a single component or PR diff is fixed once; a showpiece bar builds the hero scene alone first, screenshots it and shows the user before touching the rest).
1. Take the cluster with the most findings (ties: first in the inventory) and redesign it at full depth.
2. Present it before touching anything else: URL targets get a before/after screenshot, others get a concrete description plus the pilot's diff. Ask via `AskUserQuestion`: approve, adjust, or try another direction. Cap at 3 cycles, then ask whether to approve with the noted disagreement or stop.
3. After approval, propagate the same design language (color, elevation, radius, spacing scale, motion; not literal values) to the rest, checking each box. A table stays a table, restyled.

**Execute the brief.** A bold brief warrants a bespoke type scale, asymmetric layout, custom motion and expressive completion moments; a restrained brief stays close to the existing system. Restrained still means the full audit drives restyling: a component with zero bugs can still fail hierarchy or depth checks. Usability principles (all states present, visible-choice limits, confirm only destructive actions) are a floor boldness must clear.

**One signature element.** Required when the brief is bold, when a reference bar exists, or when the user said the page is not impressive; optional otherwise. Commit to one move (a color discipline, a typeface, a motion language, an illustration style, or an asymmetric layout gesture) and keep the rest restrained around it. Its source must be research or the concept, not habit. Boldness spread thin reads more generic than one committed move, and it must be structural (scale, contrast, motion that clarifies), never purely decorative. Defaults that keep it the only loud thing, each open to a one-line departure: few hues beyond neutrals, one display and one body typeface, a clearly larger display scale than body. A grain overlay under 10% opacity is a no-dependency texture option.

**With `--creative`:** build the hero shot alone first and review its key frames before the supporting shots. Every effect in the code must trace to a shot in `## Shot list`; an effect with no shot is removed. "One signature element" becomes one hero sequence plus at most two supporting moments. Budget, floors and the effect list are in `references/creative-mode.md`.

**Pull patterns only from this run's research reports** (`ui`, `ux`, `animation`, `layout`, `3d`, `text`, `cinematic`). `features` and `flow` informed the brief and are not pattern sources.

**Beating a reference.** Match its devices first (grouping, color tiers, iconography, layout moves), then exceed it where a static image cannot compete: consistency across the whole flow, real motion, measured spacing and contrast, real responsiveness and accessibility.

**Mid-run revisit.** If execution shows one decision no longer fits, re-decide just that group by the same priority, update its line in the brief file, continue, and list it in the final report.

**Dependencies.** Check `package.json` first. Motion libraries standard for this kind of work (scroll-driven animation, smooth-scroll, vector-animation players, native scroll-driven animation and view transitions) fit an *Expressive* or *Balanced* motion decision. 3D engines (hundreds of KB), page-transition libraries, paid tools and custom shaders need the user's approval because of weight or cost. If the project's own instructions require asking before any new dependency, that rule wins: ask once for the whole set.

**Anti-slop gate.** Applies on every run, because a restrained brief means restrained, not generic. Fail the run on: one overused default typeface as the only face, a purple-to-blue gradient as the dominant look, 3 or more identical cards in a row, placeholder names or round numbers ("John Doe", 50%, $100), generic startup copy, a pure `#000000` background, missing hover/focus states, unmodified stock or template illustration, and a result that can only be described as "clean and modern" with no single element a viewer would recall (the safe-clean failure: fix it by committing the signature element, not by adding polish). Illustration preference, best first: custom hand-drawn, line-art, isometric 3D, heavily customized flat, geometric/abstract, none. A single small (32px or less) custom line or duotone icon placed with intent is not slop.

**Hard rules**, each with its reason:
- Work in the existing stack; a framework migration is out of scope.
- DB schema and migrations stay off-limits. API/service changes are allowed when the redesign needs them.
- Content exposure gets one batched confirmation: compile the unrendered or never-fetched fields from Phases 0 and 2, and the asset gaps, into one `AskUserQuestion` ("wire up these N fields: all / some / none"), then implement the accepted ones end to end. It is a data decision, not an aesthetic one, so it needs a yes.
- Hide with opacity/visibility, not unmount, so component state survives.
- Use design tokens, not hardcoded hex, so theming keeps working. New brand colors only when the brief's color decision allows (accent, full palette or dynamic), and never the library's default color when the project has its own primary.
- Use the profile's "Good reference UI" as the standard when the brief is Brand-centric.
- Write mobile-first and override at larger breakpoints; responsiveness is verified in Phase 4.
- A wrapper around a third-party styled component owns every visual state (border, ring, disabled opacity); null out the inner border and shadow with a CSS-variable override.
- Prefer native HTML (`<button>`, `<dialog>`, `<details>`, `<label for>`) over ARIA. Add `role`/`aria-*` only when native cannot express it, and then the full role, state and property set, because partial ARIA is worse than none.
- Animate only `transform` and `opacity` (never width, height, top, left), so motion stays GPU-composited and mobile LCP stays inside budget. Exception: `--creative`.
- Add a toast only when it is a deliberate completion moment.
- Accessibility (contrast, focus rings, all states) is never traded for style.
- Never take assets (images, art, fonts, code) from a reference site or any page without a clear open license; follow the Asset plan.

---

### Phase 4: Verify

1. **Viewports (375, 768, 1280px).** For every layout change, load the route at each width, screenshot, and run this check; any overflow or clipped content returns to Phase 3:
   ```js
   [...document.querySelectorAll('body *')].filter(e => e.getBoundingClientRect().right > innerWidth + 1).slice(0, 5)
   ```
   An empty list plus `document.documentElement.scrollWidth <= innerWidth` means no horizontal overflow; then check by eye that nothing is clipped, stacked wrongly, or below 44px as a touch target. A component target with no route: render it where the project previews components. No browser or runnable page: say viewport verification was not done, name the widths, and do not report it as verified.
2. URL target: compare before and after at 1280px. Image input: confirm the code matches the image's intent. With a reference: screenshot the result at 1280px next to the reference and judge each vibe-sheet line (mood words, palette, light, rhythm, material) as matched, partly matched or missed; fix the missed ones once. `measure-image.py --compare <reference> <screenshot> --board <out.png>` may give a second opinion on drift and writes a side-by-side board. Its hints are never a pass or fail.
3. Run the project's format script and its typecheck or lint if it has them, and fix what the redesign broke.
4. **Accessibility.** If `axe-core` tooling is present (or the user allows adding it), run it against the route and print violations. Otherwise print the manual-check steps, since visual review alone does not verify accessibility. With `--creative`: screenshot under `prefers-reduced-motion: reduce` (all content must still be there), capture key frames of each shot (start, middle, end), and measure frame times by sampling `requestAnimationFrame` during the hero sequence (targets in `references/creative-mode.md`); with no measurement, report "performance not measured".
5. **Adversarial verify**, only when the fix touched structure (component swap, layout restructure, direction change), the brief was bold, or UX-logic fixes touched interaction state. Spawn one fresh subagent with the diff, `references/audit-checklist.md` and the anti-slop gate, read-only, without your reasoning. It returns PASS or a list of remaining issues, over-reaching fixes and slop violations; it also fails any signature move or concept with no source in the brief. Save its report to `plans/reports/vdesign-adversarial-<slug>-<HHMMSS>.md`. Fix and re-run once if it finds issues. With `--creative` or a showpiece bar, also pass `## Concept` and `## Shot list` and ask it to fail any effect with no shot, and any direction that matches the common answers.
6. **Self-check** (inline): fix depth was proportional; every applicable audit group was addressed or marked not applicable; the anti-slop gate was actually checked; the result matches the committed brief; every inventory box is checked or marked not applicable with one reason; every creative choice in the brief has a source or is labelled default. With `--creative` or a showpiece bar: `## Concept` and `## Shot list` exist, the concept sentence names no effect, every effect maps to a shot, none of the 5 common answers was chosen. With a reference: `## Vibe sheet` exists and every group it speaks to cites it; for a site, also `## Craft readout` and `## Asset gap`. With assets: `## Asset register` is complete and no placeholder is reported as done.
7. **Content-exposure confirmation**, only if candidates were flagged: ask the single batched question from the hard rules, then wire the accepted fields through the API and UI before reporting.
8. **Short report** (worded by `_vskills-shared/plain-writing.md`): "Redesigned [X]. Main changes:" with 3-5 bullets, then one line with the committed brief (boldness level and the 1-2 groups that shaped it), the research status per aspect, the viewport result, and the adversarial outcome when it ran. List every mid-run revisit, every remaining placeholder and anything not verified. With `--creative` or a showpiece bar, add the concept sentence, the number of shots, which of idea, assets and taste came from the user and which from the model, and say plainly that originality is not guaranteed. With a reference, add which vibe-sheet lines matched, partly matched or missed.

Image-optimizer note: an image overwritten at the same path under a static folder may still show the old version because the optimizer caches by URL and size. Hard-refresh or clear the optimizer cache before editing again.

---

## Project Profile

Resolution order is in Phase 0. A profile is a short table of constraints; a typical shape:

| Constraint | Detail |
|------------|--------|
| UI library | The project's own UI package plus its component library; use it before raw HTML |
| Design tokens | CSS variables in the global stylesheet; no new colors |
| Motion library | e.g. one already installed |
| Context | e.g. B2B healthcare: clarity over impressiveness |
| Good reference UI | Two or three well-built screens to learn patterns from |
| Form fields | Use the project's form wrappers, not raw boilerplate |

## Pitfalls beyond the audit checklist

- Rewriting the whole layout when one part needed a tweak; it hides the real change and risks regressions.
- Line-clamping varied-length copy in parallel cards; rebalancing the copy is the root fix for uneven cards.
- Changing structure or adding a field with no link to the Phase 0 read; creative freedom is not license for arbitrariness.
- Writing code before the brief exists; patterns picked first produce a grab-bag.
- Choosing a style from memory because "it usually works"; if research did not support it, label it default.
- Researching on mass-market pages because they are easy to find; they confirm, they do not inspire.
- Re-running research for an aspect already cached for the same slug; it wastes subagents.
- Reporting done without a screenshot when a URL was available.
- With `--creative`: spreading effects over the whole page instead of a few shots from the shot list; heavy effects look fine on a dev machine and stutter on a mid-range phone.

## Next steps

Print the final result as described in `_vskills-shared/result-format.md`.

Follow the Next Steps convention in `_vskills-shared/repo-profile.md` §7.
