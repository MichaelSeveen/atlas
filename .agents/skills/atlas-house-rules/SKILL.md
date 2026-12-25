---
name: atlas-house-rules
description: The conventions every change to Atlas follows — Go module shape, PostgreSQL schema and migrations, the HTTP edge, tests, the React app, and how a work package is executed. Use before writing, reviewing or deleting any code, SQL, test, workflow or script in this repository, and whenever a task says "per house rules".
---

# Atlas house rules

Atlas is a multi-currency wallet and ledger built to show one thing: that its author can build a system that is secure, correct under concurrency and failure, fast, and small enough to understand. Every rule here serves that. Code that does not demonstrate it does not belong in the repository.

Different agents and people will work here. These rules are what make their output indistinguishable.

## Read this, then the reference for what you are touching

| You are touching | Read |
|---|---|
| any Go | [references/go.md](references/go.md) |
| a table, migration or query | [references/sql.md](references/sql.md) |
| a route, handler or middleware | [references/http.md](references/http.md) |
| any test | [references/testing.md](references/testing.md) |
| anything under `apps/web` | [references/frontend.md](references/frontend.md) |
| a work package, commit or pull request | [references/workflow.md](references/workflow.md) |

Order of authority when two sources disagree: `AGENTS.md` → this skill → `clean-go` / `clean-typescript` / `tdd` → habit. A work package may narrow a rule for its own scope by saying so explicitly; it may not contradict one silently.

## The twelve rules that decide most questions

1. **It must earn its place.** Every type, function, parameter, file, dependency, test, script and document has a user today. "We will need it" is not a user.
2. **One package per module, and the compiler is the boundary.** Other modules call exported functions. Nobody writes SQL against a schema they do not own.
3. **The edge owns the transaction.** A use case is `func (s *Service) Verb(ctx, tx pgx.Tx, actor identity.Actor, cmd) (Result, error)`. Only HTTP handlers and job handlers call `pg.InTx`. Nothing but SQL happens inside it.
4. **PostgreSQL enforces what matters.** Money invariants, uniqueness and privilege are constraints, grants and the ledger's functions — true even if the Go is wrong. Redis holds nothing that cannot be lost.
5. **The ledger is written only through its functions.** No application role can insert, update or delete a ledger row. No balance changes without a balanced journal or a hold.
6. **Money is `money.Amount`; identifiers are `id.ID[K]`; time is a parameter.** Never a float, never a bare string ID, never `now()` in SQL or `time.Now()` in a use case.
7. **Every state change is idempotent, authorized inside the use case, audited in the same transaction, and safe under two concurrent callers.** Each of those has a test.
8. **Errors are sentinels, wrapped once per layer, mapped to a response in one file, logged once.** Unknown means 500 and a log line, never a guess.
9. **Tests prove behaviour against the real thing.** Real PostgreSQL, the real handler, the real role. No fake stores, no tests about text, no test that skips, no test that cannot fail.
10. **The contract describes what exists.** OpenAPI is edited first, in the same pull request as the handler, and a test fails if the two disagree.
11. **Nothing secret is printed.** Secrets are typed so they redact themselves; PostgreSQL messages never reach a log or a client.
12. **Done is a command that passed on a commit,** not a file that exists and not a sentence in a document.

## What Atlas does not contain

No repository interfaces, mocks of the database, `application`/`persistence`/`domain` layers, service locators, option builders, generic helpers, feature-flag frameworks, custom routers, custom loggers, hand-rolled error hierarchies, policy tests that read source text, evidence catalogues, attestation files, or scripts that print `PASS`.

No microservices, message broker, event sourcing, CQRS, ORM, query builder, cache in front of a balance, or background goroutine per request.

If a task seems to need one of these, the task is being read wrong, or it needs a line in `docs/engineering/DECISIONS.md` first, which only the owner writes.

## Commands

`task` means `go tool -modfile=tools/task/go.mod task`.

| Command | What it does | When |
|---|---|---|
| `task check` | format, lint (which includes vet), unit tests; web lint, type check and tests; `task contracts`. Needs no services | before every commit |
| `task test:db` | starts PostgreSQL and Redis if needed, runs all Go tests including database and HTTP tests | before every pull request |
| `task contracts` | fails on a breaking change against `main` and on generated TypeScript types that are out of date. It changes no file: `bun run generate:api` in `apps/web` regenerates | when a contract file changes |
| `task up`, then `task run:api` and `task run:web` | the development database, Redis and identity provider in containers; the API and the web server as plain processes | to run the app. **From R2-4**: until then these tasks do not exist |
| `task down` | stops the containers and deletes their data, development and test alike | to start again from the seed. **From R2-4** |
| `task e2e` | browser journeys against the full stack | when `apps/web` or `cmd/api` changes. **From R5-4** |
| `task vuln` | govulncheck on the Go modules (images are scanned by the weekly workflow) | weekly in CI; on demand |
| `task db:drill` | base backup, point-in-time restore into a second server, verification of what was restored | weekly in CI; when a migration, a seed or `db/recovery/` changes |

## How to work

Follow [references/workflow.md](references/workflow.md): read the work package and the files it names, write the failing test first, make it pass in the house shape, run `task check`, review your own diff against the checklist, and stop and ask when the work package and reality disagree.
