const b = await chromium.launch();
await Promise.all(Array.from({ length: n }, async () => { for (const c of queue) await c(b); }));
