# Audit: images, illustration, video

- [ ] The project's sized image component in a container with explicit size or aspect ratio, so nothing shifts?
- [ ] Full-bleed `object-contain`: the container's aspect ratio matches the measured image? If slight cropping is fine, `object-cover` with faded edges?
- [ ] The subject stays visible in the mobile crop; different compositions use `<picture>` sources?
- [ ] Illustration that overlaps text is absolutely positioned with space reserved for the text? (`float` + `shape-outside` does nothing inside flex or grid.)
- [ ] Illustrations across a row anchored to the same edge with matching `object-position`?
- [ ] Decorative overlays have an explicit `z-index`, so later positioned siblings do not cover them?
- [ ] Illustration passes the anti-slop gate in `SKILL.md`?
- [ ] Hero video: `muted autoplay loop playsinline` with a poster, a still image on mobile?
