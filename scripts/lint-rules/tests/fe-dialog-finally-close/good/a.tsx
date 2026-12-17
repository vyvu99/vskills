try {
  await save()
  setOpen(false)
} catch (error) {
  report(error)
}
