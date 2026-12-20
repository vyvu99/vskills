const q = db.select()
  .from(a)
  // join: members of the same org only
  .leftJoin(b, on)
