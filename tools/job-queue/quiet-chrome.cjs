// A headless Chrome still opens the speaker and keeps the OS audio service busy, though nobody can hear it.
// jobq preloads this so headless Chrome gets no audio output, unless the running script is about sound:
// without a real output the page's audio clock crawls (measured on macOS: about 0.1x) and `ended` events stall.
const fs = require('node:fs');
const cp = require('node:child_process');

function needsSound(args) {
  if (args.some((a) => a.startsWith('--autoplay-policy'))) return true;
  const main = process.argv[1] || '';
  // shortcut: only the main script is read; a test runner lives in node_modules and its specs are unknown, so sound stays on there
  if (main.includes('node_modules')) return true;
  try {
    return /audio|sound|âm thanh/i.test(fs.readFileSync(main, 'utf8'));
  } catch {
    return true;
  }
}

const spawn = cp.spawn;
cp.spawn = function (file, args, ...rest) {
  if (Array.isArray(args) && /chrom|headless_shell/i.test(file) && args.some((a) => /^--headless(=|$)/.test(a)) && !needsSound(args)) {
    process.stderr.write('jobq: audio output is off for this headless Chrome; a script about sound keeps it by saying "audio" in its source\n');
    args = [...args, '--disable-audio-output'];
  }
  return spawn.call(this, file, args, ...rest);
};
