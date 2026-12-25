#!/usr/bin/env node
// <name>: <one-line description>. Usage: jobq run -- node <name>.mjs [case...]
// Shared template for browser checks: one browser, cases run in parallel, one PASS/FAIL line, exit 1 on failure.
// Pure CPU work over many items goes to node:worker_threads, not into this pool.
import { createRequire } from 'node:module';
import { availableParallelism } from 'node:os';

const { chromium } = createRequire(`${process.cwd()}/package.json`)('@playwright/test');
const LIMIT_MS = 30_000;

/** name → check(page); throw to fail. Each case gets its own context, so cases share nothing. */
const CASES = {
  'page has a title': async (page) => {
    await page.setContent('<title>ok</title>');
    if ((await page.title()) !== 'ok') throw new Error('no title');
  },
};

const picked = process.argv.slice(2);
const queue = Object.keys(CASES).filter((name) => !picked.length || picked.includes(name));
if (!queue.length) throw new Error(`no such case: ${picked.join(', ')}`);
const total = queue.length;
const failed = [];
const started = Date.now();
// The installed Chrome, so nothing has to be downloaded; add GPU args only for WebGL pages.
const browser = await chromium.launch({ channel: 'chrome' });
try {
  const workers = Math.min(total, Number(process.env.JOBQ_WORKERS) || availableParallelism());
  await Promise.all(
    Array.from({ length: workers }, async () => {
      for (let name = queue.shift(); name; name = queue.shift()) {
        const context = await browser.newContext();
        context.setDefaultTimeout(LIMIT_MS);
        try {
          await CASES[name](await context.newPage());
        } catch (error) {
          failed.push(`${name}: ${error.message.split('\n')[0]}`);
        } finally {
          await context.close();
        }
      }
    }),
  );
} finally {
  await browser.close();
}
const seconds = ((Date.now() - started) / 1000).toFixed(1);
if (failed.length) console.log(`FAIL: <name> ${failed.length}/${total} in ${seconds}s\n${failed.slice(0, 5).join('\n')}`);
else console.log(`PASS: <name> ${total} cases in ${seconds}s`);
process.exit(failed.length ? 1 : 0);
