try {
  run()
} catch (e) {
  await db.update(orders).set({ state: 1 })
}
