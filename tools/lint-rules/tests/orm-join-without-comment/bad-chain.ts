const x = 1; // unrelated
run();
const rows = await db
  .select()
  .from(a)
  .leftJoin(b, on);
