import { createUserSchema } from './user-schemas'

// The route only imports its schema from the domain schema file.
const body = createUserSchema.parse(await c.req.json())
