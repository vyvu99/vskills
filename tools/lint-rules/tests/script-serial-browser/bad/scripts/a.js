const b = await chromium.launch();
for (const c of cases) await c(b);
