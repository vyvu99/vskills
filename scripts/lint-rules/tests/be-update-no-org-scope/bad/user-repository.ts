await db.update(users).set(data)
  .where(eq(users.id, id))
