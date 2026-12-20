// The status is checked before the body is read, so an HTML error page is never parsed as JSON.
const r = await fetch(url)
if (!r.ok) throw new Error(`fetch failed: ${r.status}`)
const d = await r.json()
