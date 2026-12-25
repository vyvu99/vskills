await page.locator('#x').waitFor();
await page.waitForTimeout(500); // sleep-ok: measures idle CPU
