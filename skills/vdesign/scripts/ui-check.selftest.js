#!/usr/bin/env node
// Runs ui-check.js against a small fixture in a headless Chrome that is already installed. Prints PASS, FAIL or SKIP.
// Usage: node ui-check.selftest.js [chrome-binary]
'use strict';
const fs = require('fs');
const os = require('os');
const path = require('path');
const assert = require('assert');
const { execFileSync } = require('child_process');

function findChrome() {
  const cache = [path.join(os.homedir(), 'Library/Caches/ms-playwright'), path.join(os.homedir(), '.cache/ms-playwright')];
  const shells = cache.filter(fs.existsSync).flatMap((root) => fs.readdirSync(root)
    .filter((d) => d.startsWith('chromium_headless_shell'))
    .flatMap((d) => fs.readdirSync(path.join(root, d)).map((s) => path.join(root, d, s, 'chrome-headless-shell'))));
  return [process.argv[2], ...shells, '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
    '/usr/bin/google-chrome', '/usr/bin/chromium'].find((p) => p && fs.existsSync(p));
}

const chrome = findChrome();
if (!chrome) {
  // On CI a missing Chrome must fail, or the test would pass without testing anything.
  if (process.env.CI) { process.stderr.write('FAIL ui-check self-test: no headless Chrome found on CI\n'); process.exit(1); }
  process.stdout.write('SKIP ui-check self-test: no headless Chrome found (pass its path as the argument)\n');
  process.exit(0);
}

const source = JSON.stringify(fs.readFileSync(path.join(__dirname, 'ui-check.js'), 'utf8')).replace(/</g, '\\u003c');
const fixture = `<!doctype html><meta name="viewport" content="width=device-width"><style>
body{margin:0;font:16px sans-serif;color:#111;background:#fff}
</style><main>
<div id="wide" style="width:500px">wide block</div>
<div style="overflow-x:auto"><table style="width:900px"><tr><td>scrolls on purpose</td></tr></table></div>
<p style="color:oklch(0.8 0 0)">faint text</p>
<button id="tiny" style="width:20px;height:20px;padding:0"></button>
<button id="fine" style="width:48px;height:48px">ok</button>
<div id="gap" style="display:flex;gap:16px;margin:8px 0"><button style="width:48px;height:48px;border-radius:6px">a</button><button style="width:48px;height:48px;border-radius:6px;margin-left:-16px">b</button></div>
<div role="group" style="display:flex;margin:8px 0"><button style="width:48px;height:48px;border-radius:0">x</button><button style="width:48px;height:48px;border-radius:0">y</button></div>
<div id="spill" style="width:100px;height:40px;border:1px solid #888;border-radius:4px;margin:8px 0">line one<br>line two<br>line three</div>
<div id="fits" style="width:100px;border:1px solid #888;border-radius:4px;padding:4px;margin:8px 0">fits inside</div>
<div id="clip" style="width:60px;overflow:hidden;white-space:nowrap;margin:8px 0">this text is far too long</div>
<div id="row" style="display:flex;gap:8px;margin:8px 0"><div style="width:120px;height:60px;border:1px solid #888;border-radius:4px">short</div><div style="width:120px;height:90px;border:1px solid #888;border-radius:4px">tall</div></div>
<div id="rows2" style="display:grid;grid-template-columns:120px 120px;gap:8px;margin:8px 0"><div style="height:60px;border:1px solid #888;border-radius:4px">a</div><div style="height:60px;border:1px solid #888;border-radius:4px">b</div><div style="height:60px;border:1px solid #888;border-radius:4px">c</div><div style="height:90px;border:1px solid #888;border-radius:4px">d</div></div>
</main><script>
addEventListener('load', async () => {
  if (top !== self) return;
  await eval(${source});
  console['error']('boom after install');
  const out = await vdesignCheck();
  const pre = document.createElement('pre');
  pre.textContent = '@@' + out + '@@';
  document.body.append(pre);
});
</script>`;

const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'ui-check-'));
const render = (name, html) => {
  const file = path.join(dir, name);
  fs.writeFileSync(file, html);
  return execFileSync(chrome, ['--headless', '--disable-gpu', '--allow-file-access-from-files', '--window-size=1280,800',
    `--user-data-dir=${path.join(dir, 'profile')}`, '--virtual-time-budget=30000', '--dump-dom', `file://${file}`],
    { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'], timeout: 60000 });
};
// The verdict of a page holding only `body`.
const verdict = (name, body, then = '') => (render(name, `<!doctype html><body>${body}<script>
addEventListener('load', async () => {
  if (top !== self) return;
  let out = await eval(${source});
  ${then}
  document.body.append(Object.assign(document.createElement('pre'), { textContent: '@@' + out + '@@' }));
});
</script>`).match(/<pre>@@([\s\S]*)@@<\/pre>/) || [])[1];
try {
  assert.match(verdict('blank.html', ''), /^INCOMPLETE[\s\S]*no visible element/);
  assert.match(verdict('shadow.html', `<div id="h">host</div><script>document.getElementById('h').attachShadow({ mode: 'open' }).innerHTML = '<button style="width:5px;height:5px"></button>'</script>`), /^INCOMPLETE[\s\S]*inside 1 shadow root/);
  assert.match(verdict('no-width.html', '<p>text</p>', 'out = await vdesignCheck([]);'), /^INCOMPLETE[\s\S]*no width was given/);
  const dom = render('fixture.html', fixture);
  const out = (dom.match(/<pre>@@([\s\S]*)@@<\/pre>/) || [])[1];
  assert(out, 'the check produced no report');
  assert(/NOT MEASURED console errors of the reloaded frames \(375, 768px\)/.test(out));
  const [narrow, mid, wide] = out.split(/^(?=\d+px)/m).slice(1);
  try {
    assert(out.startsWith('FAIL'));
    assert(/FAIL overflow \(1\): div#wide/.test(narrow), '375 must flag only the wide block');
    assert(!/FAIL overflow/.test(mid + wide), 'no overflow at 768 and 1280; the table scroller is allowed');
    assert(/horizontal scroll area/.test(narrow));
    assert(/FAIL contrast \(1\)/.test(narrow), 'oklch text must be measured');
    assert(/FAIL target under 44px \(1\): button#tiny/.test(narrow));
    assert(/info target under 44px/.test(wide));
    assert(/FAIL elements touching or overlapping \(1\): button/.test(wide), 'overlapping pair flagged once, joined group allowed');
    assert(/FAIL text leaves its card \(1\): div#spill/.test(wide), 'only the card that is too short');
    assert(/FAIL text clipped without a tooltip \(1\): div#clip/.test(wide));
    assert(/FAIL cards in one row differ in height \(2\)/.test(wide) && /div#rows2 "abcd" cards 62\/92px/.test(wide), 'a later row of a grid is checked too');
    assert(/FAIL control without a name \(1\): button#tiny/.test(wide));
    assert(/font sizes \(\d, limit 7\)/.test(wide));
    assert(/FAIL console error \(1\): boom after install/.test(out));
    assert(!/px NOT MEASURED:/.test(out), 'all three widths must be measured');
  } catch (error) {
    process.stdout.write(out + '\n');
    throw error;
  }
  process.stdout.write('PASS ui-check self-test\n');
} finally {
  fs.rmSync(dir, { recursive: true, force: true });
}
