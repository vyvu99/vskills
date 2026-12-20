await db.update(users).set(data)
  .where(and(eq(users.id, id), eq(users.orgId, orgId)))
