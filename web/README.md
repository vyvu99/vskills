# vskills webapp

Local interactive webapp shared by `vspecs` for steps that need
a visual UI (colors, fonts, batch diff review) instead of chat-only
`AskUserQuestion`. See `skills/_vskills-shared/webapp-templates.md` for the
JSON contract and how a skill drives this from Claude.

Zero dependencies, zero build step — plain `node:http` + vanilla JS. Nothing
to install; just run it.

## Run manually (debugging)

```bash
node web/server.mjs   # serves both the API and the frontend on :4270
```

Open `http://localhost:4270`.

The server answers only requests whose `Host` is localhost and whose `Origin`, when sent, is the server itself; `POST /api/answer` also needs the `x-step-id` header with the id from `/api/current`.

Port is fixed by default (`4270`); override with `VSKILLS_WEBAPP_PORT` if it's
taken on your machine.

## Tests

```bash
node --test web/server.test.mjs
```
