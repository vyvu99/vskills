await db.delete(users).where(eq(users.id, id))
