# Audit checklist (core)

Judgement calls only. Overflow, target size, contrast, control names, input text size, font-size/radius counts, text leaving its card, clipped text, touching or overlapping controls and uneven card rows are measured by `scripts/ui-check.js`, so they are not listed. Flag only what actually hurts visual or UX quality. Class names are shorthand; translate to the project's styling system and breakpoints.

## Type, scale, color, depth
- [ ] Hierarchy readable at a glance: heading, body, caption, muted?
- [ ] Sizes and spacing follow the project's scale and tokens, with no near-token values?
- [ ] Same-variant components share height and padding (check the shared class, not by eye)?
- [ ] Icons sized and optically centered against adjacent text, one icon set, one meaning per icon?
- [ ] Colors come from tokens; surfaces of one type look the same everywhere; active and selected states have a distinct, non-default color?
- [ ] A few elevation tiers used consistently, one light source, heavy shadow and blur only on floating layers?
- [ ] Z-index from one scale, overlays portalled, nothing clipped by a transform, opacity or sticky parent?

## Layout
- [ ] Mobile-first; grids and rows collapse; no fixed width without a fallback?
- [ ] A page that scrolls uses `min-h-[100dvh]`; an inner scroll frame (fixed header or footer, scrolling content) needs `h-[100dvh]` or a bounded flex parent, never `h-screen`?
- [ ] Consistent alignment and container width; less padding and smaller headings on narrow screens?
- [ ] Long text, email and URL truncate or wrap; wide tables scroll or become cards?
- [ ] Menus, modals and sheets fit a phone (`max-h-[90dvh]`, scrollable); safe-area insets on fixed top and bottom bars?
- [ ] Sticky headers have a solid background, stay compact and cover neither content nor focus?

## Components and states
- [ ] Library components everywhere, with form wrappers for fields?
- [ ] Primary, secondary and tertiary actions clearly ranked?
- [ ] Cards are not identical boxes where spacing or a divider would do; grid cards stretch to equal height?
- [ ] Tabs, tooltips, popovers and badges match the rest of the product; tooltips only where needed?
- [ ] Loading mirrors the real layout; empty says what to do next; error is readable with no stack trace?
- [ ] Hover, focus, active and disabled all visible?
- [ ] Nothing depends on hover alone: row and toolbar actions revealed on hover also show on focus and on touch?

## Motion
- [ ] Motion has a job (reveal, state change, entry), stays short, and respects `prefers-reduced-motion`?
- [ ] Animate the wrapper, not each child; hide without unmounting when state must survive?

## UX
- [ ] View type fits the data and the task from Phase 0; the key value or action is visible without scrolling?
- [ ] Sections with different purposes look different, not generic repeated boxes?
- [ ] A needed field missing because it was never fetched, or a thin view while data goes unrendered? List them for the question after the audit; never invent data.
- [ ] Choices in one view are few or grouped; long option lists are searchable?
- [ ] Bulk actions for repeated row work; inline edit for one simple field; undo instead of confirm unless destructive?
- [ ] Every action shows feedback at once; frequent choices are remembered?
- [ ] Button labels say verb and object, destructive ones say the consequence; errors say what to do next?
- [ ] On-screen text follows `_vskills-shared/plain-writing.md`?

A fix that truly needs a new endpoint gets one; do not fake it in the client.

## Keyboard and assistive use
- [ ] Tab order follows reading order; skip link where navigation repeats?
- [ ] Composite widgets take arrow keys; Escape closes the top layer?
- [ ] Every drag has a click alternative; login allows paste and needs no puzzle without an alternative?
