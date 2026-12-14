# Optional Rules

Not installed by `install.sh`. These depend on your stack (backend, frontend, TypeScript) or on one author's taste (presentation, git habits). Copy the sections you want into your `CLAUDE.md` or a project's `CLAUDE.md`.

## Backend

- No N+1 queries — batch instead of querying inside a loop; sequential queries outside a loop are fine.
- Two independent DB queries with no dependency between them → `Promise.all([q1, q2])`, not sequential awaits.
- Parameterized SQL for all user input — never string-concatenate a query.
- Use the correct HTTP status code via an error classifier — don't hardcode status numbers.
- Consistent error response shape across the whole API.
- Wrap multi-write operations in a transaction.
- Never expose a stack trace, internal ID, or other sensitive detail when the client only needs a boolean/derived value.
- Paginate and rate-limit list endpoints.
- If an entity has a soft-delete column, every query touching it must filter it out.
- Add an index for any column actually filtered, joined, or sorted on in a hot query path.
- Dropping a constraint or enum value needs a data-migration step *before* the `ALTER TABLE`, not after — existing rows must already satisfy the new shape when the constraint lands.
- Adding a new HTTP method or header to an endpoint → check the CORS config actually allows it.
- A dev-only bypass flag (`SKIP_*`, `*_LOCAL_*`) must assert it isn't running in production before it does anything — an unguarded one is a standing security hole.
- An idempotency key must be deterministic for the same logical operation — a nullable fallback that shifts across retries defeats the point of having one.
- Error handling by layer:
  - **Repository** — don't throw; return `null`/`undefined`, let DB errors bubble up naturally.
  - **Service** — throw a typed application error (e.g. `NotFoundError`, `ForbiddenError`, `ConflictError`, `ValidationError`); a global handler formats the response.
  - **Route/controller** — no try/catch needed; call the service, return the response, let the global error handler handle exceptions.
- Log errors with the actual `Error` object, not wrapped in a plain object (wrapping loses the stack trace).

## Frontend

- Before writing interactive UI (buttons, inputs, selects, forms, links), check for the project's own component library first (`packages/ui`, `@{scope}/ui`, `components/ui/`) — reach for raw HTML elements only when nothing in the library already covers it. Unsure what the project uses? Ask before guessing.
- No leftover `console.log` in committed code.
- No hardcoded color/spacing/text — pull from the project's design tokens/theme.
- Loading, error, and empty states for both queries and mutations. A button that triggers a mutation needs a visible loading indicator (spinner or text change), not just `disabled`.
- `key` must be a stable unique value — never array index for a list that can reorder.
- Clean up subscriptions/listeners/timers on unmount. Don't monkey-patch native browser APIs — use framework-native patterns with proper cleanup instead.
- Alt text + accessible label for every interactive element.
- Anything read from browser storage (`localStorage`, cookies, `sessionStorage`) is external input — validate it before use, same as any other untrusted source.
- Go through the shared API client layer — no bypassing it with raw `fetch`/`axios`. A stateless HTTP client should be created once at module level, not re-created inside a function/component/handler body.
- Scope cache invalidation to the specific query key affected — don't invalidate everything.
- A `useEffect` that reads a variable not in its dependency array is a bug (stale closure) — add it to the deps or move the variable out of the effect.
- `eslint-disable` needs a comment explaining why, never a bare disable.

## TypeScript

- No `any`, no `unknown` used as an escape hatch, no `@ts-ignore`/`@ts-expect-error`, no non-null assertion (`!`) to paper over a type error — fix the root type instead.
- No `as` casting to force a type — the one exception is a true external 3rd-party boundary that doesn't expose a typed output, and even then it needs a comment explaining why.
- Prefer letting TypeScript infer return types on functions/callbacks; only annotate when inference is wrong or needs narrowing.
- No floating promises — always `await` or `.catch()`.
- A domain type should live in exactly one place in the codebase, not be redefined per-file.

## Styling & UX

- Use the project's design tokens/theme for color, spacing, and typography — never a raw hex/rgb value or a magic number.
- Use one consistent icon library/set across the project — not a mix of inline SVGs, emoji, and ASCII characters as icons.
- Minimize clicks, maximize automation — prefer bulk/multi-select actions and "copy all" over one-at-a-time when it's cheap to offer.
- Any UI action that creates or modifies data needs a clear place to see the result — never ship a "create" button with no way to view what got created.

## Presenting Results

Write for a reader who does not know the context: short plain sentences, result first, everyday words before technical names. Pick the block that fits the content; a one- or two-sentence answer needs none. Every sentence carries new information, so never retell a table or picture in prose. If a renderer such as prismantis is installed, these blocks draw in color; without it they still read as plain markdown.

| Content | Block |
|---|---|
| several items with a status | table: ≤5 columns, ✓ ✗ ○ centered (`:---:`), numbers right-aligned (`---:`); name columns plainly (status, duration, method, type, source, rank) so a renderer can recognise test runs, benchmarks, schemas, configs and APIs |
| verdict, risk, caveat | one alert: `[!TIP]` done, `[!IMPORTANT]` partial or waiting on the user, `[!WARNING]` blocked or risky; at most three per reply |
| steps | task list `- [x]` / `- [ ]` |
| flow, timing, shares, counts | `mermaid` flowchart / sequence / `gantt` / `pie` / `xychart-beta` (name each series); `quadrantChart` for priority by impact and effort |
| commands the user may copy | fenced block with a language tag, never inline code |

For a work report, scale the frame to the work: one or two sentences need none. Otherwise, in this order and skipping empty blocks: a session strip (task list that adds up over the session, only when there are two or more tasks or one is open), the verdict alert (say in the same sentence what was run and seen, and what was not), one line of what the user needs to do ("You need to do nothing." if so), a body table only when there are several cases, a `[!NOTE]` only when the result is long or something unrun is worth worrying about. Add a `[!IMPORTANT]` decision box only when the user must decide; give the options as bullets and end with a bold recommendation, its reason and "say `go` to take it"; silence is not consent, so wait.

## Convention

- Commits: `feat:`, `fix:`, `refactor:`, `chore:`, `docs:`, `test:`. No AI-tool references in commit messages or PR descriptions. Keep commits focused on the actual code change — no unrelated formatting/refactor noise mixed in.
- Branch names describe the actual goal of the work — no tool/agent-name prefixes unless the repo's own convention requires one.
- Git/PR workflow: work on the current branch — never create or switch branches (`checkout -b`, `switch`, worktrees) on your own; if a new branch is needed, ask first. Commit and push to the branch's existing PR — never open a new PR on your own; if there is no PR yet or it should be split, ask first. After every push to a PR, re-read its title and description, compare them against the full current diff, and fix any drift (add what's new, remove what's no longer true).
- File naming: components in PascalCase, everything else kebab-case (adjust to match whatever the project already does).
- Don't add a dependency the codebase already has an equivalent for; remove dependencies that are no longer used.
- Export style (default vs. named) must be consistent across the project.
- Access environment variables through one centralized config module, validated at startup — not `process.env.X` scattered across the codebase.
