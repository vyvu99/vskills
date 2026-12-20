try {
  run()
} catch (e) {
  // A failing status write is logged instead of masking the original error.
  await db.update(orders).set({ state: 1 }).catch((err) => logger.error(err))
}
