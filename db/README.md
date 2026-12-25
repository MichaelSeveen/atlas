# Database

PostgreSQL 18, with four schemas: `atlas_foundation`, `atlas_identity`, `atlas_audit` and `atlas_operations`. None holds money: there is no wallet, ledger or transfer table.

| Directory | Holds |
|---|---|
| `roles/` | `bootstrap.sql` creates six roles: `atlas_migration`, `atlas_api`, `atlas_worker`, `atlas_reporting_read`, `atlas_backup`, and `atlas_break_glass`, whose password is created already expired |
| `migrations/` | 15 SQL files, each with a `.metadata.json` beside it, and `MANIFEST.sha256` |
| `seeds/` | 5 synthetic data files, their loaders and `MANIFEST.sha256` |
| `tools/` | the scripts that apply migrations and seeds |
| `tests/` | shell tests that run inside the PostgreSQL container |
| `recovery/` | the scripts of the backup and restore drill |

## Who runs what

- `task test:db` bootstraps the roles, applies the migrations and seeds, then runs `migration_lanes.sh`, `phase01_identity.sh`, `role_matrix.sh`, `lock_timeout.sh` and the Go tests.
- `task db:drill` takes a base backup, archives the write-ahead log, restores to a point in time into a second server and runs `recovery/verify-restore.sh`. It uses `tests/phase01_credential_recovery.sh`.
- No task runs `tests/phase01_session_repository.sh`.

`task` means `go tool -modfile=tools/task/go.mod task`.

## Rules

- A migration or seed that has been applied is not edited: add a new one. The apply scripts stop when an applied file's checksum has changed. The migration history is rewritten once, at the end of work package R4 ([DECISIONS.md](../docs/engineering/DECISIONS.md) 3.8).
- The seed script checks `seeds/MANIFEST.sha256`. No task or workflow checks `migrations/MANIFEST.sha256`; `go run ./cmd/dbctl verify` does, by hand.

The drill works on unencrypted local volumes with synthetic data. It shows the restore mechanics, not a production recovery plan.
