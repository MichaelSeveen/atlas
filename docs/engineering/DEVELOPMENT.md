# Development

## Install

- Go, at the `toolchain` version in [go.mod](../../go.mod).
- Bun, at the `packageManager` version in [apps/web/package.json](../../apps/web/package.json). No Node.js, npm, pnpm or Yarn.
- A container runtime with compose. The tasks run `docker compose`; set `ATLAS_COMPOSE` if your compose command is different.

The first run downloads the tool modules and the web packages.

## Tasks

Run a task from the repository root:

```sh
go tool -modfile=tools/task/go.mod task <name>
```

| Task | What it does |
|---|---|
| `check` | Format, lint, unit tests, web checks, contract checks. Needs no services. |
| `contracts` | Contract is compatible with `main` and the generated types are current. |
| `test:db` | Every Go test and the four shell tests of the database, on real PostgreSQL and Redis. Nothing may skip. |
| `db:drill` | Base backup, WAL archive, point-in-time restore into a second server, verify. |
| `fuzz` | Run every fuzz target for `FUZZTIME` (default 60s). |
| `vuln` | govulncheck on the Go code. `task --list` does not show it. |

`check:go` and `check:web` run one half of `check`.

- `check` needs no services. `contracts`, which `check` includes, compares with `origin/main`, so the clone needs that ref.
- `test:db` and `db:drill` start PostgreSQL and Redis through compose and write generated local credentials under `.tmp/`. They leave the containers running, and no task stops them yet.
- Starting the API and the web app locally is not a task yet. It comes with work package R2-4.

## Commits and pull requests

The subject is `<area>: <imperative, lower case>`, at most 72 characters, with no full stop. Recent areas are `build`, `ci`, `docs`, `style`, `test` and `web`.

One work package has one branch (`wp/<id>-<slug>`) and one pull request. CI runs on every pushed branch and again for the pull request. `main` takes only a pull request whose checks `check` and `test` are green; the session that did the package merges it then. The full routine is in the [workflow house rules](../../.agents/skills/atlas-house-rules/references/workflow.md).
