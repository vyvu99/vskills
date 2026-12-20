await db.delete(users).where(and(eq(users.id, id), eq(users.orgId, orgId)))
