# Creative mode (`--creative`) and showpiece bar

For a UI that should feel like a frame from a generated cinematic video (AI video generators and similar): camera moves, depth, light, morphing transitions, kinetic type. It is an opt-in layer on top of the normal vdesign workflow. It changes how far motion and effects may go, and it does not relax accessibility or the hard rules.

## Concept gate

For `--creative` and for a showpiece bar. After research, before the Design Brief, and not optional: no code until the brief file holds these, or the result is a pile of effects.
1. `## Concept`: the steps under "Concept first". Every reference and every excluded common answer comes from this run's research.
2. `## Shot list`: 3-5 shots. A showpiece bar without effects writes its hero scene and supporting moments the same way.
3. Showpiece bar only: show the concept and the 3 directions in one `AskUserQuestion` (pick, adjust or supply their own). The concept may be typographic, editorial or physical; effects are not required.
4. `--creative` fixes boldness at Experimental and motion at Expressive; a showpiece bar fixes boldness only.

The table and the effect vocabulary below are for `--creative`.

## What changes versus a normal run

| Normal run | Creative mode |
|---|---|
| Boldness follows research and the real user | Boldness is fixed at *Experimental*; motion decision is *Expressive* |
| One signature element, the rest restrained | One **hero sequence** (the opening shot) plus at most two supporting moments; everything else stays calm so the effects read |
| Animate only `transform` and `opacity` | Also `filter`, `clip-path`, `mask`, SVG filters, `mix-blend-mode`, canvas, and shaders, but only inside the budget below |
| Research aspects by target size | Add the `cinematic` research subagent (SKILL.md Phase 1) |

## Concept first (how a working designer starts)

Effects come last. A professional starts from an idea, tests it against alternatives, and only then crafts it.

1. **One-sentence concept.** A metaphor drawn from the product's real truth and the user's task ("the dashboard is a night-shift control room", not "dark glassmorphism with glow"). If the sentence names an effect, it is not a concept yet.
2. **Reference outside the domain.** Take 3 references from fields unlike the product (architecture, film title sequences, scientific instruments, print, game menus), found per `_vskills-shared/research-sources.md`. For each, write the principle borrowed (rhythm, scale contrast, how it reveals), never the surface look.
3. **Diverge.** Write 3 directions, each with its own concept and a one-line hero shot. They must differ in metaphor and structure, not only in color or typeface. Before keeping any direction, list what the 5 most common answers to this brief would be (gradient mesh hero, floating 3D blob, glassmorphism cards, neon on black, generic scroll fade-ins) and drop any direction that is one of them.
4. **Converge.** Score each direction on fit to the user's task, distance from the common answers, and feasibility inside the budget below. Pick one and write one line on why each of the others lost.
5. **Craft the hero shot first.** Build it alone, view its key frames, then do a critique pass: squint test for hierarchy, check the timing curve by feel, remove one element. Only then extend to the supporting shots.
6. **Separate critic.** The adversarial verify step in SKILL.md judges the result against the concept sentence, not only against the checklist.

## Shot list (goes into the Design Brief)

Before code, write 3-5 shots. Each shot is one line: **trigger** (load, scroll position, hover, completion), **camera move** (from the table), **duration and easing**, **what the user is told or can do during it**, **reduced-motion fallback**. A page with no shot list is a pile of effects.

Rule of thumb: the hero shot may take up to 1.2s and must never block input; supporting shots 300-600ms; hover and press feedback stays under 200ms.

## Camera and effect vocabulary

| Effect | How to build it | Cost / needs |
|---|---|---|
| Dolly / push-in | Layered scene in a `perspective` container; scale and `translateZ` the layers at different rates, scrubbed on scroll | Low. a scroll-trigger library or native `animation-timeline: scroll()` |
| Crash zoom | Scale 1 to about 1.5 in 200-300ms with a hard ease-out, optional radial-blur overlay | Low. Keep the blur on a small overlay |
| Whip pan | Outgoing and incoming views translate on one axis with a sharp ease; fake motion blur with a horizontal-only SVG blur or two faded ghost copies | Low-mid. View Transitions API where supported |
| Orbit / parallax depth | Layers with different `translateZ`; `rotateX/Y` follows the pointer, only when `(pointer: fine)` | Low |
| Speed ramp | Slow, fast, slow in one timeline: keyframes with a steep middle segment or a custom ease | Low |
| Match cut / morph | Shared element across routes with `view-transition-name`, or FLIP | Low-mid |
| Liquid / melt / displacement | SVG `feTurbulence` + `feDisplacementMap` on one bounded image, animate the turbulence seed or scale | Mid. A WebGL shader looks better |
| RGB split / chromatic aberration | Three offset copies of the text or image in red, green, blue with `mix-blend-mode: screen`, offset animated on hover or transition | Low |
| Light leak, bloom, glow | Radial-gradient overlay with `mix-blend-mode: screen` or `plus-lighter`, animate its `opacity` and `transform` | Low |
| Depth of field / rack focus | `filter: blur()` on background layers, animate the radius; cap at 24px on one large layer | Mid. Blur is expensive on big areas |
| Mask reveal / wipe | `clip-path` inset or circle, or a CSS mask, per word or per block | Low |
| Kinetic type | Split text by word or character; stagger transform and opacity; keep the full sentence readable to assistive tech (visually hidden copy or `aria-label`) | Low |
| Particles, smoke, grain | Canvas 2D with a capped count, or one static SVG `feTurbulence` grain under 10% opacity | Mid |
| Pre-rendered backdrop clip | Generate the cinematic clip in a video tool, then embed it muted, looping, `playsinline`, with a `poster`; the UI is composed on top of it | Weight: set a size budget, no `preload` on mobile |

## Budget (what "too much" means)

- Only one full-viewport canvas or shader running at a time.
- At most one large blurred layer; blur radius 24px or less.
- Target 60fps on a desktop, 30fps or better on a mid-range phone. Failing that, remove an effect, do not lower the frame rate target.
- Pause everything offscreen (`IntersectionObserver`) and when the tab is hidden (`visibilitychange`).
- Below 768px or on `(pointer: coarse)`, run a lighter variant: fewer layers, no pointer-driven parallax, no particles.

## Floors creative mode still clears

- `prefers-reduced-motion: reduce` gets a still or a simple fade that shows the same content; never an empty page.
- Content and actions are usable before any shot finishes, and nothing autoplays longer than 5s without a way to skip.
- Text over moving or glowing areas keeps contrast; check the worst frame, not the first.
- No flashing faster than 3 times per second.
- If WebGL or the clip fails to load, the page falls back to a static composition.
- Every new dependency goes into the one question after the audit.
- The normal anti-slop gate applies, plus: an effect with no job in the shot list is removed, and the same effect is not reused on every section.

## Verify (added to Phase 4)

- With a Playwright script: screenshot under `reducedMotion: 'reduce'` (all content still there), capture start, middle and end of each shot, and sample `requestAnimationFrame` during the hero sequence with CPU throttling for the phone target. A tool that cannot emulate these, or a background tab: report "reduced motion not checked" or "performance not measured".
- Every effect maps to a shot, the concept sentence names no effect, none of the 5 common answers was chosen.
- Give the adversarial subagent `## Concept` and `## Shot list`; it fails any effect with no shot and any direction matching the common answers.
- In the report add the number of shots.
