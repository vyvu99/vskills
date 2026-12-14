# Reference study

Only when an image, a site or "like X" is the bar, including a before/target pair. Runs before the Design Brief. Take principles (tone, rhythm, light, material, restraint), never layout or content.

1. **Read it as data first.**
   - Image: look first and describe what you see. Optionally back it with numbers: `python3 <this skill's folder>/scripts/measure-image.py <image>` prints palette, tonal range, warmth, saturation, light direction, dominant-color share, detail and grain; `--tokens <image>` turns it into starting color roles with contrast ratios. Numbers correct the impression, they do not replace it. No Pillow: estimate by eye and mark values "estimated".
   - Site: record font families and roles, the hues beyond neutrals, heading and body sizes and their ratio, radius and button shape, the kind of imagery (photography, custom illustration, stock, none) and the copy voice. Screenshot at 1280 and 390px; with no browser mark visuals "not seen".
2. Write `## Vibe sheet` in the brief file: 3-5 mood words, the measured values, one sentence on what the reference makes a viewer feel, and what numbers cannot give (rhythm, first focal point, material, era or culture, image grading). For a site add `## Craft readout`: the few measurable facts that make it memorable and its one signature move.
3. The brief cites the sheet line for every group the sheet speaks to; a silent group says "no signal from reference". Adopt only values this run's research and user read support, possibly none.
4. Write `## Asset gap`: what the reference relies on that code cannot produce (commissioned type, real photography, hand-made art, a brand voice). See `asset-plan.md`.

After building, screenshot at 1280px next to the reference and judge each vibe-sheet line matched, partly matched or missed; fix the missed ones once. `measure-image.py --compare <reference> <screenshot> --board <out.png>` gives a second opinion and a side-by-side board; its hints are never a pass or fail.
