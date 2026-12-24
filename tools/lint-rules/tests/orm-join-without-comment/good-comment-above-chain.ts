// one round trip: the list needs both rows
const rows = await db
  .select({
    a: x,
  })
  .from(a)
  .leftJoin(b, on);
