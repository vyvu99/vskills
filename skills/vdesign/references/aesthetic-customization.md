# Design Decision Checklist

vdesign decides every axis below itself, every run — no `AskUserQuestion`, no per-run
user picks. This is the taxonomy + decision priority it uses to fill in the Design
Brief (`SKILL.md` Phase 1, Design Brief): 8 decision groups (each decided as one coherent set), covering every axis
that actually changes how a redesign looks and feels. Skip only the criteria that are
structurally inapplicable to the target (e.g. the data part of Layout & density when the target has no data-heavy
surface at all — say so, don't force a decision with no real answer).

These option lists are examples of directions, not a catalog and not a source of truth.
Every choice must come from this run's research or the real user and task; a choice with
no source is labelled "default, no evidence". Pick a project-specific option whenever one
fits better than any listed here.

## Decision priority

For each criterion, decide in this order and state which one actually drove the
pick (never "just felt right"):

0. **Reference study** (`SKILL.md` Phase 1, Reference study) — only when the user gave an image or a reference site as the bar. For every criterion the vibe sheet speaks to, its observed or measured value wins over everything below. A criterion the image says nothing about is marked "no signal from image" and falls through to 1-4.
1. **This run's Domain Research** (`SKILL.md` Phase 1, Domain Research) — a
   concrete, current finding for this exact aspect/domain beats any generic
   default below.
2. **Project Profile** — existing design tokens, `package.json` dependencies, the
   "Good reference UI" entry, already-read component code. Use when there's a real
   reason to stay consistent, not by default.
3. **Real User & Purpose** (`SKILL.md` Phase 0, Real User & Purpose read) — the actual persona and task
   this screen serves; drives density, tone, and whether a bolder or more
   restrained choice actually fits the context (e.g. a clinical B2B tool and a
   consumer wellness app land on different answers for the same criterion).
4. **Personal Aesthetic Quality Floor** (`SKILL.md`) — when no strong signal exists
   from 1-3 (greenfield, no precedent), pick the most common/conservative option for
   that axis rather than guessing boldly, and say so explicitly.

## A — Direction

Decide this group first: every other group scales against the boldness chosen here.

- **Structural freedom** — how much the page/component's structure itself may
  change, not just its styling. Decided primarily by Phase 0's Real User & Purpose
  read, not this file: restructure (merge/reorder/split sections, change view-type)
  whenever the current structure genuinely doesn't fit the real task — never bounded
  by "proportional to what the audit found" for structural moves specifically, but
  every restructure must trace to a concrete reason from that read, not "because it
  could look better."
- **Brand personality & tone of voice** — how the UI "talks," including microcopy. With a reference: take the mood words and the era or culture it evokes.
    - *Professional/Ruler* — authoritative, structured, formal
    - *Playful/Jester* — fun, unexpected, cheeky microcopy
    - *Empathetic/Caregiver* — warm, supportive language
    - *Adventurous/Explorer* — bold, experimental, curious tone
- **Aesthetic boldness / overall direction** — the master dial everything else scales against. No longer locked to "stay close to the system by default" — Domain Research runs every time, so pick whichever direction this run's findings and the Real User & Purpose read actually support:
    - *Brand-centric/cohesive* — every decision serves one clear, consistent identity; stays close to the project's existing system
    - *Experimental/bold* — pushes norms, unexpected choices, genuine creative freedom, may depart from the existing system entirely
    - *Functional/minimalist* — content-first, no decoration beyond what clarity needs
    - *Trend-forward* — actively pulls from current real-world design trends surfaced by this run's Domain Research
    - *Game-inspired/Arcade* — HUD-style panels, glow/neon accents, chunky tactile feedback (squash/bounce on press), weighty satisfying motion; art direction borrowed from game UI, not gamification mechanics (no points/levels/streaks added)

## B — Typography

- **Typography** — primary typeface direction and sizing voice.
   - *Minimal/Professional* — neutral, technical
   - *Bold/Editorial* — distinctive, branded
   - *Code/Technical* — dev-tool, creative
   - *Startup/Modern* — contemporary, friendly

## C — Color

Dark mode is not decided separately: follow the theming the project already supports.

- **Color palette philosophy** — how the palette gets built. With a reference: take the measured palette, tonal range and warmth.
   - *Keep existing tokens* — full consistency with the current codebase, no brand color changes anywhere in this run
   - *Accent colors only* — keep primary, add exactly one new brand accent; base/primary tokens stay untouched
   - *Full palette redesign* — new palette from brand colors, built from scratch, every color token in scope may change
   - *Dynamic/auto-generated* — tool-generated palette with accessibility built in, same freedom as full redesign

## D — Motion

- **Motion/animation philosophy** — how much movement the UI carries.
   - *Minimal* — 150-300ms transitions only, no micro-interactions
   - *Balanced* — transitions + a few key micro-interactions (hover, page transition)
   - *Expressive* — staggered reveals, orchestrated page loads, emotional micro-interactions
   - *Utilitarian* — motion only to communicate state changes, never decorative

## E — Surface

Decide as one set: elevation, background and radius must read as the same material.

- **Elevation & shadow system** — how depth gets built. With a reference: take the light direction and its color temperature.
   - *Flat/minimal* — no shadows or very subtle ones, separation via stroke/border
   - *Layered (soft + sharp)* — ambient + directional shadows combined for natural depth
   - *Strong elevation* — pronounced shadows, multiple layers, clear z-axis hierarchy
   - *Monochromatic/minimal* — opacity + stroke instead of shadow
- **Backgrounds & texture** — page/section background treatment. With a reference: take the material feel (glass, paper, metal, film) and the grain.
   - *Solid colors* — minimalist, content-first
   - *Subtle gradients* — depth without overwhelming
   - *Geometric patterns/SVG* — brand personality, playful or technical
   - *Atmospheric effects* — layered/blurred/mesh, backdrop-filter-driven
- **Shape language & border radius** — corner treatment as a personality signal.
   - *Sharp/geometric* (0-2px) — professional, authoritative, technical
   - *Soft rounded* (8-12px) — friendly, approachable, modern
   - *Playful/soft* (16px+) — warm, welcoming, casual
   - *Squircles/premium* (CSS `corner-shape`) — playful-premium hybrid

## F — Imagery

Decide as one set: icons and illustrations share one line quality and one level of detail.

- **Iconography style** — icon construction, not just which icon set.
   - *Outline* — thin strokes, empty fill, clean and flexible
   - *Filled* — bold, solid, easy to spot
   - *Hand-drawn/playful* — loose strokes, varied weight, unique
   - *Geometric/minimal* — strict grid, perfect geometry, technical
- **Illustration & imagery style** — how (and whether) visuals represent people/concepts. With a reference: take the color grade and treatment of its images.
   - *Photography/realistic* — authentic, trust-focused
   - *Abstract/geometric* — shapes and color, no literal representation
   - *Hand-painted/character* — custom illustration, mascot, emotional
   - *Minimal/icon-based* — icons only, content stays the focus

## G — Layout & density

Decide as one set: spacing, grid, layout and data density follow one rhythm.

- **Information density & spacing mode.**
   - *Compact* (4px grid) — data-heavy, dashboards, dense tables
   - *Comfortable* (8px grid) — the balanced default
   - *Spacious* (16-24px gutters) — editorial, breathing room, premium feel
- **Component density & grid approach.**
    - *Tight* (4-8px) — precise, technical
    - *Standard* (8-12px) — balanced, most common
    - *Generous* (16px+) — readable, editorial
    - *Flexible/organic* — no strict grid, flow-based
- **Layout structure & breakpoints.** With a reference: take the rhythm, the first focal point, the negative space and the scale contrast.
    - *Standard 12-column* — flexible, responsive, industry default
    - *8-column* — bolder sections, larger components
    - *Fluid/viewport-based* — percentage gutters, organic scaling
    - *Fixed containers* — classic, controlled max-width
- **Data & table density** — how data-heavy surfaces (tables, dashboards, lists) get built.
    - *Spreadsheet-dense* — maximal rows-per-screen, compact cells, sort/filter chrome always visible
    - *Card/row-hybrid* — table semantics but each row reads like a mini-card (avatar, badges, more breathing room)
    - *Chart-first dashboard* — data visualized (charts/sparklines) before raw tables, tables are drill-down only
    - *Minimal/inline* — data folded into prose or simple lists, no table chrome unless the dataset demands it

## H — States & forms

Decide as one set: forms and empty/loading/error states share one tone.

- **Form & input style** — visual + interaction treatment of inputs, not just color.
    - *Floating label* — label animates into the input on focus/fill
    - *Top label + helper text* — label always visible above, helper/error text below
    - *Inline/borderless* (minimal) — underline or no border, label as placeholder-adjacent
    - *Grouped/segmented* — related fields visually grouped in a bordered card, clear field-to-field rhythm
- **Empty / loading / error state style** — how the UI represents "nothing here yet" / "still working" / "something broke".
    - *Skeleton screens* — gray content-shaped placeholders while loading, matches final layout
    - *Spinner/minimal* — simple spinner or progress bar, no layout mimicry
    - *Illustrated* — custom illustration/icon + friendly copy for empty/error states (onboarding feel)
    - *Text-only/utilitarian* — plain text message, no illustration, fastest to build and lowest visual weight

## How vdesign decides

- **Structural Freedom** (group A) is driven by Phase 0's Real User & Purpose read,
  not guessed from this list — see that section's note above.
- **Domain Research** (`SKILL.md` Phase 1) runs every time, regardless of
  which boldness direction the boldness choice in group A lands on — it's an input to the decision,
  not gated by it.
- **Phase 3 Fix** executes the Design Brief (below) — every axis that used to be
  unlocked by a flag or a user answer is now unlocked by the Decision Priority
  above, stated explicitly in the brief, never left implicit.
- Hard technical rules (accessibility, GPU-safe motion, no DB schema/migration
  changes) are never affected by any decision here — they are safety/engineering
  constraints, not aesthetic ones. API/service-layer changes ARE in scope when a
  decision above needs them (e.g. exposing a field for a new data/table density
  choice) — see `SKILL.md`'s Hard rules.

## Design Brief

After deciding all 8 groups (self-determined, not asked), write a short concrete
brief (5-10 lines, not a one-word label per criterion) translating those decisions —
plus Domain Research's findings and the Real User & Purpose read — into specific
choices: the actual typeface names, the actual palette approach, the actual motion
timing/easing, the actual shape/icon/imagery direction, the actual spacing scale, the
actual layout system, the actual tone, the actual boldness level, and (when
applicable) the actual data/table, form, and empty/loading/error treatment. State it
out loud before Phase 2 starts. This is the single source of truth Phase 3 executes
against — an un-synthesized pile of raw decisions is not a brief.
