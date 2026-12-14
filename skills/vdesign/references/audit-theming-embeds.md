# Audit: dark mode and self-styled components

## Dark mode (only if the project has it)
- [ ] Contrast re-checked in dark: run `vdesignCheck()` again with dark on?
- [ ] Soft dark background, not pure `#000000`?
- [ ] Elevation shown by lighter surfaces or stronger shadow, not light-mode shadows?
- [ ] Images and icons adapt (no white boxes, no dark-on-dark)?

## Third-party components that bring their own CSS
Rich text or code editor, date or color picker, select library, map.

- [ ] Exactly one side draws border and shadow (wrapper or library), with no double border?
- [ ] Focus ring and error state managed in that same one place; disabled visible on the wrapper too?
- [ ] When the wrapper owns it: override the library's CSS variables first, then scoped `border: none; box-shadow: none`, then focus state on the wrapper?
- [ ] Scrollbars do not eat content width or look foreign?
