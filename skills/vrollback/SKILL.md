---
name: vrollback
description: "Rolls back one specific migration on the local development database and deletes its tracking row, so the database looks as if the migration never ran. Detects the framework (Drizzle, Prisma, Knex, TypeORM, raw SQL), the database (Postgres, MySQL, SQLite) and the Docker container, and refuses any non-local target. Run it explicitly as /vrollback <migration>."
argument-hint: "<migration-name-or-version>"
user-invocable: true
disable-model-invocation: true
when_to_use: "Use when the user wants to undo one migration on a local dev database and clear its migration-history record. Never for staging or production."
metadata:
  author: vyvu
  version: "2.1.0"
---
> **Other CLIs:** tool names here are Claude Code's. Read `AskUserQuestion` as "ask the user directly", `TodoWrite` as your task list, `Skill tool` as loading another installed skill, `subagent` as your CLI's delegation feature (or do it inline), `CLAUDE.md` as `AGENTS.md` / `GEMINI.md`, and `$ARGUMENTS` as the text given after the skill name. `_vskills-shared/` is the sibling folder of this skill's folder.

# vrollback

Removes one migration from the local database, schema and tracking row. Destructive, so it runs only on a local or dev database, only after the user confirms (Step 3), and only for the one migration asked for. Data is touched only by path A, which the user picks knowing it wipes the database. The user's rules and hooks win over this skill: show a blocked command and run it only with their consent.

```
$ARGUMENTS
```

If `$ARGUMENTS` is empty, ask for the migration name or version.

## Step 1 — Detect the environment

1. Framework: check `package.json` for `drizzle-orm`/`drizzle-kit`, `@prisma/client`/`prisma`, `knex`, `typeorm`, or a custom script under `scripts/migrate*`. Find its config: `drizzle.config.ts`, `prisma/schema.prisma` and `prisma.config.ts`, `knexfile.*`, `ormconfig.json`/`data-source.ts`. None of these (for example a non-JavaScript project): ask which migration tool and command it uses before going on.
2. Target database: never read `.env` into the conversation. Run one command that loads it the way the migration command does and prints only host, port and database name, e.g. `node --env-file=.env -e 'const u=new URL(process.env.DATABASE_URL);console.log(u.hostname,u.port,u.pathname)'`. The host must be `localhost`, `127.0.0.1` or a local container; anything else, or a value you cannot read: stop and warn the user. A local port held by `ssh`, a cloud SQL proxy or `kubectl` (`lsof -nP -iTCP:<port> -sTCP:LISTEN`) is a tunnel: stop. This refusal is absolute because a rollback on a shared database is not recoverable by this skill.
3. Docker: `docker ps` for a container matching the database type. Several matches: ask which. None: the database runs natively or is a SQLite file, so run commands directly without `docker exec`.

## Step 2 — Find the migration and confirm it was applied

1. Locate the migration file in the project's migrations directory.
2. Query the tracking table through `docker exec <container> psql -U <user> -d <db> -c "..."` (or `mysql -e`, `sqlite3 <file>`): Drizzle `__drizzle_migrations` (on Postgres in the `drizzle` schema, not `public`), Prisma `_prisma_migrations`, Knex `knex_migrations`, TypeORM `migrations`, raw SQL tools usually `schema_migrations`.
3. Not in the tracking table: tell the user there is nothing to roll back and stop. Later migrations already applied (they may depend on this one): list them and ask before continuing.

## Step 3 — Confirm with the user (always, even if they ask to skip it)

This is a destructive operation on a real database, so a clear migration name or a "just do it" does not replace the confirmation. Offer two paths:
- **A, reset and replay** (recommended when the dev data can be thrown away): wipe the database, re-apply the migrations before the target, seed.
- **B, reverse SQL** (keeps the data): undo only this migration.

Show the migration (name or version, file path), the target (database name, container, host), the tracking row, the exact commands or SQL, and the backup folder `~/.vrollback/<db>-<YYYYMMDD-HHMMSS>/`. Path B: if the migration has `INSERT`/`UPDATE`/`DELETE` on existing rows, say the data is not restored and require a second confirmation.

Ask the user to type the exact database name. This catches a host that passes the local check but is the wrong database. If the database or role name contains `prod`, `live` or `production`, flag it and do not proceed silently. Wait for the answer before Step 4. Write this confirmation by `_vskills-shared/plain-writing.md`: say in everyday words what will be lost, then give the command.

After the confirmation and before any change, back up into that folder (`pg_dump`, `mysqldump`, or a copy of the `.sqlite` file). A failed or empty backup stops the run; skip the backup only if the user says so.

## Step 4 — Path A: reset and replay

1. Move the target migration and every later one into the backup folder. Drizzle before v1: copy `meta/` there first, then remove their entries from `meta/_journal.json` and their snapshots.
2. Prisma: `prisma migrate reset --force`; if it refuses because an agent is running it, show the user its message and follow their answer. Other tools: drop and recreate the database (SQLite: delete the file), then run the tool's migrate command.
3. Seed with the project's seed command (Prisma 7: `prisma db seed`, reset no longer does it).
4. Move the later migrations back (Drizzle: with their journal entries and snapshots), even if a step failed. They stay pending; apply them only if the user says so.

## Step 5 — Path B: reverse SQL

- Knex: `knex migrate:down <name>`, not `migrate:rollback`, which reverts the whole last batch. TypeORM: `typeorm migration:revert` only when the target is the last one executed. Both remove their own tracking row, so skip the DELETE.
- Everything else: read the up file, write the inverse SQL (`DROP TABLE` for `CREATE TABLE`, and so on) and show it. No statements in it: stop, because deleting the row would leave history and schema disagreeing. Do not use `prisma migrate resolve --rolled-back`: it only applies to failed migrations.
- On Postgres and SQLite put the SQL and the DELETE of the tracking row in one `BEGIN; ... COMMIT;`, so both happen or neither. MySQL DDL is not transactional, so say that and delete the row only after the SQL succeeds.
- Drizzle: `__drizzle_migrations` (Postgres: `drizzle."__drizzle_migrations"`), match `name` if the column exists, else `created_at` = the entry's `when` in `meta/_journal.json`. Before v1 only entries newer than the newest row are applied, so a removed older migration does not come back by itself.
- Prisma: `"_prisma_migrations"`, match `migration_name`. TypeORM and raw SQL: the tracking table's name or version column.
- Run it through `docker exec` into the Step 1 container, or directly for a native database or SQLite.

Both paths: then ask whether to delete the target migration file or keep it (path A: move it back); if it stays in the migrations folder, the next `migrate` run applies it again. Drizzle before v1: delete the `.sql`, its journal entry and its snapshot together, or `migrate` fails; with later migrations kept, say the snapshot chain needs `drizzle-kit check`.

## Step 6 — Verify

Run the framework's status command (or a schema query) and a `SELECT` on the tracking table. Report that the schema change is gone and the row is absent, with the output and the backup folder. If a check cannot run, say which.

Print the final result as described in `_vskills-shared/result-format.md`.

