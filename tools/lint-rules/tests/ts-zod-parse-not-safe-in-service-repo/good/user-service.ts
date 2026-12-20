// safeParse returns a result instead of throwing, so legacy rows cannot crash the service.
const parsed = schema.safeParse(input)
if (!parsed.success) return null
// JSON.parse is not a Zod call; its failure is handled by the caller's try/catch.
const payload = JSON.parse(raw)
