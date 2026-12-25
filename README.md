# Atlas

A multi-currency wallet and ledger, built to show secure, correct, fast financial engineering.
Synthetic data only: no real money, cards, identity documents or production providers.

## Status

The wallet and the ledger are not built yet. What runs today is identity: sign-in, sessions, organizations, approvals and API keys. [docs/engineering/STATUS.md](docs/engineering/STATUS.md) says what exists, what does not and what checks it.

## Requirements

- Go 1.27.5 (`toolchain` in `go.mod`).
- Bun 1.5.0 (`packageManager` in `apps/web/package.json`).
- A container runtime with compose.

## Quick start

```sh
go tool -modfile=tools/task/go.mod task check      # before every commit
go tool -modfile=tools/task/go.mod task test:db    # before every pull request
```

`task check` needs no services. `task test:db` needs the container runtime. The compose command is taken from the variable `ATLAS_COMPOSE`, and is `docker compose` when the variable is not set.

[docs/engineering/DEVELOPMENT.md](docs/engineering/DEVELOPMENT.md) has the other tasks.

## The repository

| Directory | Holds |
|---|---|
| `.agents/` | the house rules and other agent skills |
| `.github/` | the CI, weekly and release workflows, and Dependabot |
| `apps/` | the web app, in React and TypeScript |
| `cmd/` | the Go programs |
| `db/` | database roles, migrations, seeds, tests and recovery ([README](db/README.md)) |
| `deploy/` | the local containers and the environment files |
| `docs/` | product requirements and contracts, status, decisions and the plan |
| `internal/` | the Go modules |
| `tools/` | pinned development tools |

## The rules

- [AGENTS.md](AGENTS.md): the invariants, and which document wins.
- [House rules](.agents/skills/atlas-house-rules/SKILL.md): how code, SQL and tests are written.
- [Decisions](docs/engineering/DECISIONS.md): what is settled.
- [The plan](docs/engineering/audit/README.md): what is built next, and in what order.

To report a vulnerability, see [SECURITY.md](SECURITY.md).
