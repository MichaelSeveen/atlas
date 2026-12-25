# Atlas status

Atlas is an identity service with no money in it yet. The ledger, wallets and transfers are planned and not built.

## What exists

**Processes**

- `cmd/api`: serves the HTTP API. Without an environment file it answers the three platform operations, reports not ready and refuses the rest.
- `cmd/worker`: does nothing yet. It loads its environment file, logs that it started and waits to be stopped.
- `cmd/simulator`: does nothing yet, in the same way.
- `cmd/dbctl`: `verify` checks the migration files against their manifest. It applies nothing.
- `cmd/envctl`: validates the environment files, and writes and removes generated local settings under `.tmp/`.

**Modules** (`internal/`)

- `identity`: sign-in through OIDC, sessions, step-up, organizations, members, invitations, authorization and API keys.
- `operations`: approvals that need a second person, for one action: a change of an administrator's role.
- `audit`: writes append-only audit records to PostgreSQL.
- `platform`: shared code, including a money type that nothing uses yet.

**Web app** (`apps/web`)

- `/` overview, and `/signed-out`.
- `/customer`: who you are, and your sessions.
- `/merchant`: the same, plus organizations and members, invitations, role changes, approvals and API keys.
- `/workforce`: who you are, your sessions, approvals and your permissions.

**Database**: 15 migrations. `db/roles/bootstrap.sql` creates six roles: migration, API, worker, reporting-read, backup and an expired break-glass role.

**HTTP**: 30 operations on 27 paths. An API key can call only `GET /v1/me`.

| Tag | Operations |
|---|---|
| Identity | 9 |
| Organizations | 8 |
| Approvals | 6 |
| API credentials | 4 |
| Platform | 3 |

## What it is not yet

- There is no ledger, no wallet, no transfer and no money of any kind.
- The identity code is in the old shape and is rewritten by R4: it is split into `application` and `persistence` layers that the house rules do not allow, though its session, CSRF, concealment, one-time-secret and database-role designs are kept.
- The web app has no screen for accepting an invitation or for an administrator ending someone's session ([DECISIONS.md](DECISIONS.md) 3.6). The API does both.

## What proves it

- `go tool -modfile=tools/task/go.mod task check`: Go format, lint, vet and unit tests; web type check and tests; contract checks. It needs no services.
- `go tool -modfile=tools/task/go.mod task test:db`: starts PostgreSQL and Redis, applies roles, migrations and seeds, runs four shell tests of the database and then every Go test. A skipped test fails it.
- The CI jobs `check` and `test` run these two.
- The weekly `scheduled` workflow runs govulncheck, image scans, the backup and restore drill and the fuzz targets, and opens an issue when one fails.

All of it has run on GitHub. On 2026-12-25, on `main` at `847807f`: `ci` passed (`check`, and `test` with the race detector), `scheduled` passed on the push and again started by hand, and the first CodeQL analysis passed. Code scanning, Dependabot and secret scanning show no open alert.

## Where the work is

The next work package is R2-1. See the [remediation plan](audit/PLAN-REMEDIATION.md) and the [product plan](audit/PLAN-PRODUCT.md).

## History

The process and evidence system that preceded this was deleted; its files are in the history of `main` at revision `ab82bcb`.

## Log

Each work package appends one line here when it merges.

- 2026-12-25 · R0 and R1 · process replaced, everything upgraded, repository cut to what is needed · pull request 38, `847807f`
