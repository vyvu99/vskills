// vdesign measurable UI checks: plain page JavaScript, no dependency. Evaluate this whole file in the page with any
// browser tool (await the result). It runs once and leaves `await vdesignCheck([375, 768, 1280])` for later calls.
// The current width is measured on the live page; other widths reload the URL in a same-origin iframe, so they lose
// in-page state (open modal, typed text) and do not emulate touch. Console errors are caught from the first run on.
(() => {
  if (!window.__vdErrors) {
    const log = (window.__vdErrors = []);
    const push = (m) => log.push(String(m).slice(0, 160));
    const original = console.error;
    console.error = (...a) => { push(a.join(' ')); original.apply(console, a); };
    addEventListener('error', (e) => push(e.message || 'failed to load ' + (e.target.src || e.target.href)), true);
    addEventListener('unhandledrejection', (e) => push('unhandled rejection: ' + e.reason));
  }

  const canvas = document.createElement('canvas').getContext('2d', { willReadFrequently: true });
  // Painting one pixel converts any CSS color syntax (oklch, lab, color()) to sRGB.
  const rgba = (css) => {
    canvas.clearRect(0, 0, 1, 1);
    canvas.fillStyle = css;
    canvas.fillRect(0, 0, 1, 1);
    const d = canvas.getImageData(0, 0, 1, 1).data;
    return [d[0], d[1], d[2], d[3] / 255];
  };
  const over = (top, bottom, a = top[3]) => [0, 1, 2].map((i) => top[i] * a + bottom[i] * (1 - a));
  const luminance = (c) => {
    const [r, g, b] = c.map((v) => ((v /= 255) <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4));
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  };
  const hex = (c) => '#' + c.slice(0, 3).map((v) => Math.round(v).toString(16).padStart(2, '0')).join('');
  const name = (el) => {
    const id = el.id ? '#' + el.id : [...el.classList].slice(0, 2).map((c) => '.' + c).join('');
    const text = (el.textContent || '').trim().replace(/\s+/g, ' ').slice(0, 24);
    return el.localName + id + (text ? ` "${text}"` : '');
  };
  const list = (label, items) =>
    items.length ? `  ${label} (${items.length}): ${items.slice(0, 5).join('; ')}${items.length > 5 ? '; …' : ''}` : '';

  function measure(win) {
    const doc = win.document;
    const vw = doc.documentElement.clientWidth;
    const style = (el) => win.getComputedStyle(el);
    const narrow = win.innerWidth <= 768;
    const overflow = [], scrollers = [], targets = [], unnamed = [], smallInputs = [], contrast = new Map();
    const flagged = [], sizes = new Map(), radii = new Map();
    let unmeasured = 0;
    const count = (map, key) => map.set(key, (map.get(key) || 0) + 1);
    const ancestors = function* (el) {
      for (let p = el.parentElement; p && p !== doc.body && p !== doc.documentElement; p = p.parentElement) yield p;
    };

    for (const el of doc.body.querySelectorAll('*')) {
      if (el.closest('[aria-hidden="true"], [inert]')) continue;
      if (!el.checkVisibility({ checkOpacity: true, checkVisibilityCSS: true })) continue;
      const r = el.getBoundingClientRect();
      if (!r.width || !r.height) continue;
      const s = style(el);
      const ownText = [...el.childNodes].some((n) => n.nodeType === 3 && n.textContent.trim());
      const control = el.matches('a[href], button, input:not([type=hidden]), select, textarea, summary, [role=button], [role=link], [role=checkbox], [role=radio], [role=switch], [role=tab], [role=menuitem]');

      // A wide child inside a horizontal scroll area (table wrapper, carousel) is intended. A large area that
      // scrolls both ways is an app shell, where sideways scroll is a bug.
      if (/auto|scroll/.test(s.overflowX) && el.scrollWidth > el.clientWidth + 1) {
        const shell = el.scrollHeight > el.clientHeight + 1 && el.clientWidth >= vw * 0.7 &&
          el.clientHeight >= win.innerHeight * 0.5 && !el.querySelector(':scope > table, :scope > pre, :scope > [role=grid]');
        (shell ? overflow : scrollers).push(`${name(el)} ${el.scrollWidth}px in ${el.clientWidth}px`);
      }
      // Fully off the left edge is the screen-reader-only / closed-drawer pattern; off the right edge is cut content.
      if ((r.right > vw + 1 || (r.left < -1 && r.right > 1)) && !flagged.some((f) => f.contains(el))) {
        const up = [...ancestors(el)].map((p) => style(p).overflowX);
        const scrolled = up.some((o) => /auto|scroll/.test(o));
        const decoration = up.some((o) => /hidden|clip/.test(o)) && !control && !el.textContent.trim();
        if (!scrolled && !decoration) {
          flagged.push(el);
          overflow.push(`${name(el)} spans ${Math.round(r.left)}..${Math.round(r.right)}`);
        }
      }

      if (control) {
        const inline = el.localName === 'a' && s.display === 'inline' &&
          [...el.parentElement.childNodes].some((n) => n.nodeType === 3 && n.textContent.trim());
        const big = [el, ...(el.labels || [])].some((n) => {
          const b = n.getBoundingClientRect();
          return b.width >= 43.5 && b.height >= 43.5;
        });
        if (!inline && !big) targets.push(`${name(el)} ${Math.round(r.width)}x${Math.round(r.height)}`);
        const named = el.textContent.trim() || (el.labels && el.labels.length) ||
          el.matches('[aria-label], [aria-labelledby], [title], input[type=submit], input[type=reset], input[type=button][value]') ||
          el.querySelector('img[alt]:not([alt=""]), [aria-label], svg title');
        if (!named) unnamed.push(name(el));
        if (el.matches('textarea, select, input:not([type=checkbox], [type=radio], [type=range], [type=color], [type=submit], [type=button], [type=reset])') && parseFloat(s.fontSize) < 16)
          smallInputs.push(`${name(el)} ${s.fontSize}`);
      }

      const radius = s.borderTopLeftRadius;
      if (radius !== '0px') count(radii, radius === '50%' || parseFloat(radius) >= 999 ? 'full' : radius);
      if (!ownText || el.closest(':disabled, [aria-disabled="true"]')) continue;
      count(sizes, s.fontSize);

      // shortcut: backgrounds come from ancestors only, so text laid over an image by positioning is not seen.
      const layers = [];
      let opacity = 1, unknown = el instanceof win.SVGElement;
      for (let p = el, solid = false; p; p = p.parentElement) {
        const ps = style(p);
        opacity *= +ps.opacity;
        if (solid) continue;
        if (ps.backgroundImage !== 'none') unknown = true;
        const bg = rgba(ps.backgroundColor);
        if (bg[3]) layers.push(bg);
        solid = bg[3] === 1;
      }
      const fg = rgba(s.color);
      if (unknown || !fg[3]) { unmeasured++; continue; }
      const back = layers.reverse().reduce((under, layer) => over(layer, under), [255, 255, 255]);
      const front = over(fg, back, fg[3] * opacity);
      const [hi, lo] = [luminance(front), luminance(back)].sort((a, b) => b - a);
      const ratio = (hi + 0.05) / (lo + 0.05);
      const px = parseFloat(s.fontSize);
      const need = px >= 24 || (px >= 18.66 && +s.fontWeight >= 700) ? 3 : 4.5;
      const pair = `${hex(front)} on ${hex(back)} ${ratio.toFixed(2)}<${need}`;
      if (ratio < need && !contrast.has(pair)) contrast.set(pair, `${pair} at ${name(el)}`);
    }

    if (!overflow.length && doc.documentElement.scrollWidth > vw + 1)
      overflow.push(`page scrolls sideways: ${doc.documentElement.scrollWidth}px`);
    const failedRequests = win.performance.getEntriesByType('resource')
      .filter((e) => e.responseStatus >= 400).map((e) => `${e.responseStatus} ${e.name.slice(-80)}`);
    const tokens = (map) => [...map].sort((a, b) => parseFloat(a[0]) - parseFloat(b[0])).map(([k, n]) => `${k}×${n}`).join(' ');
    return {
      failed: overflow.length + contrast.size + unnamed.length + failedRequests.length +
        (narrow ? targets.length + smallInputs.length : 0),
      lines: [
        list('FAIL overflow', overflow),
        list('FAIL contrast', [...contrast.values()]),
        list('FAIL control without a name', unnamed),
        list(narrow ? 'FAIL target under 44px' : 'info target under 44px', targets),
        list(narrow ? 'FAIL input text under 16px' : 'info input text under 16px', smallInputs),
        list('FAIL request', failedRequests),
        list('info horizontal scroll area, confirm it is meant', scrollers),
        `  ${sizes.size > 7 ? 'WARN' : 'info'} font sizes (${sizes.size}, limit 7): ${tokens(sizes)}`,
        `  ${radii.size > 4 ? 'WARN' : 'info'} radii (${radii.size}, limit 4): ${tokens(radii)}`,
        unmeasured ? `  NOT MEASURED contrast on ${unmeasured} text element(s) (image, gradient or SVG): check by eye` : '',
      ].filter(Boolean),
    };
  }

  async function inFrame(width) {
    const frame = document.createElement('iframe');
    const height = width < 500 ? 812 : width < 900 ? 1024 : 800;
    frame.style.cssText = `position:fixed;left:0;top:0;width:${width}px;height:${height}px;border:0;opacity:0;pointer-events:none;z-index:-1`;
    const sleep = (ms) => new Promise((done) => setTimeout(done, ms));
    try {
      const loaded = new Promise((done) => (frame.onload = done));
      frame.src = location.href;
      document.documentElement.append(frame);
      await Promise.race([loaded, sleep(10000)]);
      // Wait until client rendering stops adding nodes.
      for (let last = -1, same = 0, i = 0; same < 3 && i < 40; i++) {
        await sleep(200);
        const now = frame.contentDocument.getElementsByTagName('*').length;
        same = now === last ? same + 1 : 0;
        last = now;
      }
      if (!frame.contentDocument.body.childElementCount) return null;
      return measure(frame.contentWindow);
    } catch {
      return null; // framing refused (X-Frame-Options, CSP) or cross-origin redirect
    } finally {
      frame.remove();
    }
  }

  window.vdesignCheck = async (widths = [375, 768, 1280]) => {
    const report = [];
    let failed = window.__vdErrors.length, missing = 0;
    for (const width of widths) {
      const live = width === window.innerWidth;
      const result = live ? measure(window) : await inFrame(width);
      if (!result) {
        missing++;
        report.push(`${width}px NOT MEASURED: the page cannot be framed; resize the window to ${width} and run again`);
        continue;
      }
      failed += result.failed;
      report.push(`${width}px (${live ? 'live page' : 'reloaded in a frame'})`, ...result.lines);
    }
    report.push(list('FAIL console error', window.__vdErrors) || '  console: no error since the first run on this page');
    return [failed ? 'FAIL' : missing ? 'INCOMPLETE' : 'PASS', ...report].join('\n');
  };
  return window.vdesignCheck();
})()
