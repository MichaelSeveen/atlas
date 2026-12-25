# Testing process and CI

What a green build must mean, how tests are run, what replaces the 58 scripts, and what to do about the nightly job. The rules a test must follow are in the house-rules skill (`.agents/skills/atlas-house-rules/references/testing.md`); this file is the machinery.

## 1. The nightly job: verdict

**Do not re-enable `atlas-nightly`. Replace it with a small weekly workflow that files one issue when it fails.**

Why it kept failing: from 2026-08-14 govulncheck found reachable vulnerabilities in the standard library and four modules, because the toolchain (Go 1.25.12) stopped receiving fixes when Go 1.27 shipped. The job was correct on 140 of 140 failures. It was the only gate reporting the true state of the repository.

Why disabling felt reasonable: a red X every night with no owner, no issue, and no cheap fix. The fix was never cheap because the version string is hard-coded in 23 files and every dependency bump fails policy tests (AUDIT P06), so the one thing that would have turned it green could not be merged.

What is worth running on a schedule, and nothing else:

| Check | Why it cannot be a pull-request check | Time |
|---|---|---|
| govulncheck | new advisories appear without any code change; on a pull request it blames the author for the base branch | 2 min |
| image scan (grype) | same reason | 3 min |
| backup and point-in-time-restore drill | slow, and it tests operations, not a diff | 4 min |
| fuzzing, 60 s per target | open-ended by nature | 5 min |
| end-to-end journeys against the full stack | catches drift in the identity provider image | 8 min |

Weekly is enough: Dependabot security updates (once alerts are switched on) arrive within hours of an advisory, independently of this workflow. The schedule is the backstop.

A failure opens one issue labelled `scheduled-failure`, comments on it while it keeps failing, and closes it when the checks pass. There is never more than one, and it is never silent.

## 2. What green means

A commit is green when, on that commit:

1. every Go test ran, **including every database test**, with the race detector, and none was skipped;
2. the linter and formatter found nothing;
3. the web app type-checked, linted and passed its tests;
4. the contract is valid, backward compatible with `main`, matches the generated TypeScript, and every route has an operation and every operation a route.

That, and the workflow run's URL, is the evidence that a requirement is met. Nothing is hashed, catalogued or attested by hand (decision D-01).

## 3. Layers

| Layer | Command | Needs | Budget | Runs |
|---|---|---|---|---|
| Check | `task check` | Go, Bun | 60 s warm | before every commit; CI on every pull request and on `main` |
| Database and HTTP | `task test:db` | PostgreSQL, Redis | 3 min | before every pull request; CI on every pull request and on `main` |
| End to end | `task e2e` | full stack with identity provider | 8 min | CI when `apps/web`, `cmd/api` or `deploy/` changes; weekly |
| Scheduled | workflow `scheduled` | as above | 25 min | weekly; on demand; on a pull request that changes the workflow file |

`task` is `go tool -modfile=tools/task/go.mod task`. Installing the `task` binary is optional.

There is deliberately no layer that needs the whole ten-container stack to run a Go test. The development laptop has four cores and 12 GB; `task test:db` needs two small containers.

## 4. Pinned tools

Each tool has its own module file so its dependencies never touch the application's `go.mod`, and Dependabot can bump it.

```
tools/task/go.mod      github.com/go-task/task/v3/cmd/task          v3.55.0
tools/lint/go.mod      github.com/golangci/golangci-lint/v2/cmd/golangci-lint   v2.16.0
tools/vuln/go.mod      golang.org/x/vuln/cmd/govulncheck            v1.11.0
tools/oasdiff/go.mod   github.com/oasdiff/oasdiff                   v1.46.0
```

Created with, for example:

```sh
go mod init -modfile=tools/lint/go.mod github.com/MichaelSeveen/atlas/tools/lint
go get -tool -modfile=tools/lint/go.mod github.com/golangci/golangci-lint/v2/cmd/golangci-lint@v2.16.0
go tool -modfile=tools/lint/go.mod golangci-lint version
```

The Go version is written in `go.mod` (`go 1.27.0` and `toolchain go1.27.5`), which CI reads with `go-version-file: go.mod`, and in the tag of the build image in `deploy/local/Containerfile.backend`; `TestBackendImageIsBuiltWithTheModulesGo` keeps the two equal (R1-3). `.go-version`, `tools/go-tools.lock.json`, `tools/supply-chain.lock.json`, `deploy/images.lock.json` and `.github/actions-lock.json` are deleted: each duplicates a value that already has one authoritative home (`go.mod`, the compose file, the workflow file). Bun's version is written in the `packageManager` field of `apps/web/package.json`, which is what CI installs, and in the image tag of `apps/web/Containerfile`; the weekly and release workflows check that the image runs the version the field names (R1-8).

## 5. Taskfile

```yaml
# Taskfile.yml
version: '3'

dotenv: ['deploy/local/dev.env']   # committed development values; every secret in it is marked dev-only

vars:
  LINT: go tool -modfile=tools/lint/go.mod golangci-lint
  VULN: go tool -modfile=tools/vuln/go.mod govulncheck
  OASDIFF: go tool -modfile=tools/oasdiff/go.mod oasdiff
  COMPOSE: '{{.ATLAS_COMPOSE | default "docker compose"}} --file deploy/local/compose.yaml --env-file deploy/local/dev.env'
  COMPOSE_TEST: '{{.ATLAS_COMPOSE | default "docker compose"}} --file deploy/local/compose.test.yaml'
  OPENAPI: docs/atlas-prd/03-contracts/openapi.yaml
  RACE: '{{if .CI}}-race{{end}}'

env:
  ATLAS_TEST_DATABASE_URL: postgres://postgres:postgres@127.0.0.1:55432/postgres?sslmode=disable
  ATLAS_TEST_REDIS_URL: redis://:atlas-test@127.0.0.1:56379/0

tasks:
  check:
    desc: Format, lint, unit tests, web checks, contract checks. Needs no services.
    deps: [check:go, check:web, contracts]

  check:go:
    cmds:
      - '{{.LINT}} fmt --diff'
      - '{{.LINT}} run'
      - go vet ./...   # until R4-7: the linter's own vet pass does not read the excluded legacy directories
      # From R2-2 until R4-7: the linter's rule against skipping does not read those directories either.
      - |
        ! git grep -nE '\.Skip(f|Now)?\(' -- '*_test.go'
      - go test ./...
    env:
      ATLAS_TEST_DATABASE_URL: ''   # no services here: the harness skips a database or Redis test
      ATLAS_TEST_REDIS_URL: ''

  check:web:
    dir: apps/web
    deps: [web:install]
    cmds:
      - bun run lint
      - bun run typecheck
      - bun test

  web:install:
    internal: true
    run: once   # check:web and contracts both need it, and they run side by side
    dir: apps/web
    cmds:
      - bun install --frozen-lockfile

  contracts:
    desc: Contract is compatible with main and the generated types are current.
    deps: [web:install]
    cmds:
      - '{{.OASDIFF}} breaking --fail-on ERR --severity-levels tools/oasdiff/levels.txt origin/main:{{.OPENAPI}} {{.OPENAPI}}'   # oasdiff reads the first one from git itself
      - cd apps/web && bun run check:api   # openapi-typescript --check: fails if the generated types are stale
      - cd apps/web && bun run check:planned   # the planned document still parses and its references resolve

  db:up:
    desc: Start the test PostgreSQL and Redis and wait until they accept connections.
    cmds:
      - '{{.COMPOSE_TEST}} up --detach --wait'

  test:db:
    desc: Every Go test, with the database. Nothing may skip.
    deps: [db:up]
    cmds:
      - go test {{.RACE}} -count=1 ./...
    env:
      ATLAS_TEST_REQUIRE_SERVICES: '1'   # the harness fails where it would skip

  test:db:repeat:
    desc: One package's tests, COUNT times, with the database. task test:db:repeat PKG=./internal/ledger RUN=TestConcurrent COUNT=20
    deps: [db:up]
    requires:
      vars: [PKG]
    cmds:
      - go test {{.RACE}} -count={{.COUNT | default "20"}} -run '{{.RUN | default "."}}' {{.PKG}}
    env:
      ATLAS_TEST_REQUIRE_SERVICES: '1'

  db:dev:
    desc: Start the development PostgreSQL; create roles, migrate, load development data.
    cmds:
      - '{{.COMPOSE}} up --detach --wait postgres'
      - task: db:apply

  db:apply:
    desc: Create roles, migrate and load development data in the database the settings name.
    cmds:
      - go run ./cmd/dbctl bootstrap
      - go run ./cmd/dbctl migrate
      - go run ./cmd/dbctl seed

  db:status:
    desc: List the migrations the development database has not applied.
    cmds:
      - go run ./cmd/dbctl status

  up:
    desc: Development database, Redis and the identity provider. Then `task run:api` and `task run:web`.
    cmds:
      - task: db:dev
      - '{{.COMPOSE}} --profile idp up --detach --wait redis keycloak'
      - curl --silent --show-error --fail --retry 60 --retry-delay 2 --retry-all-errors http://127.0.0.1:18081/realms/atlas-customer-local/.well-known/openid-configuration > /dev/null   # the Keycloak image has no health check: wait until a realm answers

  run:api:
    cmds:
      - go run ./cmd/api

  run:worker:
    cmds:
      - go run ./cmd/worker

  run:web:
    dir: apps/web
    deps: [web:install]
    cmds:
      - bun run build   # the server serves the built files and nothing else
      - bun run start

  down:
    desc: Stop the development and test containers and delete their data. Everything in them is rebuilt from the repository.
    cmds:
      - '{{.COMPOSE}} --profile idp --profile observability --profile recovery down --volumes'   # every profile, or its containers stay
      - '{{.COMPOSE_TEST}} down --volumes'

  e2e:
    desc: Browser journeys against the real stack. Empties the development stack first, so every run starts from the seed.
    cmds:
      - task: down
      - task: up
      - task: web:install
      - cd apps/web && bun run e2e

  db:drill:
    desc: Base backup, WAL archive, point-in-time restore into a second server, verify.
    cmds:
      - task: db:dev
      - '{{.COMPOSE}} exec -T postgres sh /database/recovery/backup.sh'
      - '{{.COMPOSE}} --profile recovery up --detach --force-recreate --wait postgres-restore'
      - '{{.COMPOSE}} --profile recovery exec -T postgres-restore sh /recovery/verify-restore.sh'
      - '{{.COMPOSE}} --profile recovery stop postgres-restore'

  vuln:
    cmds:
      - '{{.VULN}} ./...'

  fuzz:
    desc: Run every fuzz target for FUZZTIME (default 60s). Go fuzzes one target per invocation.
    cmds:
      - |
        go list ./... | while read -r pkg; do
          go test "$pkg" -list '^Fuzz' | grep '^Fuzz' | while read -r target; do
            go test "$pkg" -run '^$' -fuzz "^${target}\$" -fuzztime {{.FUZZTIME | default "60s"}} || exit 1
          done || exit 1
        done
```

Notes for whoever writes it (work package R1-3):

- The file grows with the packages; a task is not written before the package that needs it. R1-3 writes `check`, `check:go`, `check:web`, `web:install`, `contracts`, `test:db` (transitional form, below), `vuln` and `fuzz`. `db:up` comes with R2-1; `db:dev`, `db:apply`, `db:status`, `db:drill` and `down` with R2-2; `up`, `run:api` and `run:web` with R2-4; `run:worker` with R2-8; `e2e` with R5-4; the last line of `contracts` with R1-7. Two parts of `check:go` come later as well, and R1-3 leaves them out: its `env` block with the two blank addresses (R2-1), and its search for `Skip` (R2-2). Twelve test files of the old code call `t.Skip` until R2-2 rewrites them, and the search would fail on every one.
- Until R5-1 the web app's `lint` script is its type check, so `check:web` type-checks twice. R5-1 makes `lint` the linter.
- The three parts of `check` are `deps`, which Task runs side by side. Two of them need the web app's packages, so installing them is a task of its own with `run: once`: it runs one time and whoever else needs it waits for it. The proof is `task check` on a checkout with no `apps/web/node_modules`.
- `contracts` gives oasdiff the base as `origin/main:<path>`, which the tool reads from git without a file in between (its documentation: *Loading Specs from Git Revisions*). That is why the `check` job fetches the whole history: with the default shallow checkout there is no `origin/main` to read.
- `tools/oasdiff/levels.txt` holds three lines. Two were added on 2026-12-25, `response-optional-property-added info` and `response-required-property-added info`: the tool calls a new member of a closed response schema an error, every schema here is closed, and `http.md` H-15 allows a response to gain a member. Tried on the contract with one member added to `Approval`: 7 errors without the lines, none with them. The first line is `response-property-enum-value-added info`. oasdiff 1.46.0 calls a new value in an enumeration that a response carries an error, and reports it once for every operation and status that can return the schema, so one new error code is 316 errors. By the API's own rules it is no breaking change: *New enum values require tolerant clients* (PRD API standards §8), *Additive codes may be introduced without a major API version* (error catalogue), and the one client in this repository is tolerant by rule (`frontend.md` F-8). Every other check keeps the tool's level (`http.md` H-15). Tried with the tool on a contract that gains one error code and one action type: with the line it passes, without it it fails.
- Task brings its own `mkdir`, `cp`, `rm` and the like on Windows (since 3.45.3), so a command here may use them. Anything else a command calls has to be on the `PATH` of every machine that runs the task.
- `db:drill` asserts only on what the drill itself wrote: a marker row, the number of applied migrations, and that recovery ended (R2-2). A later package that drops a table or changes a seed has nothing to change in it. From P1-3 the check also runs the ledger's verification inside the restored server.
- `up --wait` needs a compose provider that implements it (Docker Compose v2 does). The restore check waits for recovery to end by itself (R2-2), so the Taskfile needs no sleep. If a provider returns before the recreated restore server accepts connections at all, use Docker Compose's binary as the provider rather than adding one here.
- `check:go` blanks the two test-service addresses, so `task check` never needs a database or Redis: without an address the harness skips the test. `test:db` sets `ATLAS_TEST_REQUIRE_SERVICES`, under which the harness fails where it would skip. No workflow sets or clears anything for this. The `CI` variable is read in one place: it adds `-race` to `test:db` and `test:db:repeat`, because the race detector needs a C compiler, which CI has and the owner's Windows machine does not. A value a task sets loses to one already in the environment Task was started from, so do not export either address in a shell profile.
- `test:db:repeat` is how a work package's "run it twenty times" is run. A plain `go test -count=20` on a laptop would skip every database test and report success.
- Until work package R2-2 lands `pgtest`, the existing database tests read `ATLAS_P01_*` variables from a prepared stack. During that window `test:db` is the form R1-3 built and the file holds: `db:legacy` starts PostgreSQL and Redis of the development stack and applies roles, migrations and seeds; the four shell tests of the database run; then every Go test runs once with `-p 1` (the old tests share one database) and the task fails on any `--- SKIP` line. `ATLAS_COMPOSE` names the compose command (`docker compose` unless set). `test:db:repeat` comes with R2-2, which switches `test:db` to the form shown here.
- **The old identity tests race, and the old stores give up under a race.** Measured before anything was changed: 11 failures in 25 runs of `internal/identity/persistence`, across five tests, each a racing call answered `IDENTITY_UNAVAILABLE` (findings C02 and C17), plus one stopwatch assertion. A gate that fails one run in three teaches whoever runs it to run it again, so two things were done to the old tests and nothing to the old code: every call made from a racing goroutine goes through `settled` (`settled_test.go`), which repeats it while the store answers that it gave up, as a client is told to; and the stopwatch assertion is gone. The assertions about what a race leaves behind are untouched. R4 replaces these stores with ones that wait for a row lock, and the file goes with the directory in R4-6. Do not use `settled`, or anything like it, in a new test.
- **A lock timeout in a test is a finding.** Test pools keep the limits of their roles (`lock_timeout` 250 ms for `atlas_api`), so a deadlock shows as `55P03` long before PostgreSQL would name it one, and `pg.InTx` does not retry that. A new test that fails with it has found a slow holder or two commands that lock in different orders. Fix the order. Do not raise the limit, lift it in the harness, or repeat the test.
- **Empty caches are slow, and the limits allow for it.** On Linux with four processors and nothing cached, building Task took 398 s, building the linter 344 s and the first analysis 412 s; warm, the analysis takes 4 s. The linter therefore has no time limit of its own (`run.timeout` unset means none in golangci-lint 2), and the two CI jobs have 30 minutes, which only the first run after a change of a `go.sum` comes near. A job cut off before it ends saves no cache, so a limit below the cold time would fail every run after it too.
- The test stack is its own compose file (`deploy/local/compose.test.yaml`, project `atlas-test`) with fixed throwaway credentials and no variables, so `task test:db` needs no environment file and never touches the development database.
- The `dotenv` line and the `--env-file` in `COMPOSE` are shown as they stand from work package R2-4, when the development values become a committed file. A `dotenv` at the top of a Taskfile is read before any task runs, and a missing file is passed over without a word, so it may only name a file that always exists. Between R2-2 and R2-4 the values still come from a file the legacy tooling generates on first use; R2-2 says how the tasks read it in that window.
- `db:apply` is `db:dev` without the container: it creates the roles, migrates and seeds whatever database the settings name. `db:status` lists what is not applied. They exist so that nobody runs `dbctl` without its settings. A variable set in the shell wins over the file, which is how R2-2 builds a second database with `db:apply`.
- `up` waits for Keycloak itself. The image has no health check, so `up --wait` returns as soon as the container runs, well before the realms are imported, and an API started then fails at its first discovery request. The `curl` line asks for a realm's discovery document until it answers, for up to two minutes. `curl` ships with Windows 10 and later, with macOS and with the CI runners.
- The drill keeps the existing shell scripts under `db/recovery/`, which run inside the PostgreSQL image where `pg_basebackup` lives. Only the orchestration moves from PowerShell into the Taskfile.
- `fuzz` runs in CI on Linux, where `grep` exists. It is not expected to run on Windows.
- On the owner's Windows machine `ATLAS_COMPOSE` is set to whatever compose provider is installed for Podman. That is the only machine-specific setting.

## 6. Linter

```yaml
# .golangci.yml
version: "2"

formatters:
  enable:
    - gofumpt
    - goimports
  settings:
    goimports:
      local-prefixes:
        - github.com/MichaelSeveen/atlas

linters:
  default: none
  enable:
    - bodyclose
    - copyloopvar
    - errcheck
    - errorlint
    - exhaustive
    - forbidigo
    - gocritic
    - gosec
    - govet
    - ineffassign
    - modernize
    - nilerr
    - noctx
    - nolintlint
    - rowserrcheck
    - sloglint
    - sqlclosecheck
    - staticcheck
    - unconvert
    - unparam
    - unused
    - usestdlibvars
    - usetesting
    - wastedassign
  settings:
    errcheck:
      exclude-functions:
        - (github.com/jackc/pgx/v5.Tx).Rollback
        - (*github.com/jackc/pgx/v5.Conn).Close
    exhaustive:
      default-signifies-exhaustive: true
    forbidigo:
      analyze-types: true
      forbid:
        - pattern: ^time\.Now$
          msg: time is a parameter (house rule G-8); use the service clock
        - pattern: ^(float32|float64)$
          msg: money is money.Amount (house rule G-7)
        - pattern: ^strconv\.ParseFloat$
          msg: money is money.Amount (house rule G-7)
        - pattern: ^os\.(Getenv|LookupEnv|Environ)$
          msg: configuration is read once in cmd/*/config.go (house rule G-37)
        - pattern: ^fmt\.Print(f|ln)?$
          msg: use slog
        - pattern: .*
          pkg: ^encoding/json$
          msg: JSON is encoding/json/v2 (house rule G-42)
        - pattern: ^testing\.(T|B|F|TB|common)\.Skip(f|Now)?$
          msg: a test never skips (house rule T-4); only the two harnesses may, and under task test:db they fail instead
    nolintlint:
      require-explanation: true
      require-specific: true
    sloglint:
      context: all
      key-naming-case: snake
      no-mixed-args: true
  exclusions:
    generated: strict
    rules:
      - path: ^cmd/
        linters: [forbidigo]
        text: 'time\.Now|os\.(Getenv|LookupEnv|Environ)'
      - path: _test\.go$
        linters: [gosec, unparam, noctx]
      - path: _test\.go$                 # a test may use the clock, floats, the environment and print; it may not skip
        linters: [forbidigo]
        text: 'time\.Now|float(32|64)|strconv\.ParseFloat|os\.(Getenv|LookupEnv|Environ)|fmt\.Print'
      - path: ^internal/platform/(pgtest|redistest|logx)/
        linters: [forbidigo]
```

The work package that adds this file proves each `forbidigo` pattern fires by planting a violation, seeing the linter reject it, and removing it. A pattern that does not fire is fixed or dropped, never left as decoration. The `Skip` pattern names both `testing.T` and `testing.common` because the method is declared on the second and called on the first; the planted violation shows which form the linter reports, and the other alternative is then removed.

The formatters read every Go file. `linters.exclusions` does not apply to them, and the configuration gives them no exclusion of their own: R1-3 formats the whole tree once, in a commit that holds nothing else, so that `fmt --diff` starts from a clean tree.

Two structural rules are tests, because the build system knows the answer exactly and a text search does not:

- `TestModuleDependencies` runs `go list -json ./internal/...` and compares each module's imports with a literal allow-list (`identity: {}`, `ledger: {}`, `wallet: {identity, ledger}`, `transfer: {identity, ledger, wallet}`; platform packages import no module).
- `TestModulesTouchOnlyTheirOwnSchema` parses every non-test Go file under `internal/<module>` and fails on a string literal that names another module's schema (`atlas_<other>.`).

These two replace the 403-line `internal/architecture` checker and its 59 text-asserting tests. A third test in the same file, `TestBackendImageIsBuiltWithTheModulesGo`, holds the one version that is written twice: the Go of the backend's build image against the `toolchain` line of `go.mod`.

## 7. Local stack

Two files. `deploy/local/compose.yaml` is the development stack, with profiles instead of variants:

| Service | Profile | Notes |
|---|---|---|
| `postgres` | (default) | the development database: durable volume, WAL archiving, `127.0.0.1:15432`; also the source for `task db:drill` |
| `redis` | (default) | `127.0.0.1:16379` |
| `keycloak` | `idp` | real sign-in for `task up` and `task e2e`; realms imported from the JSON files, no configuration script |
| `otel-collector` | `observability` | optional; the API runs without it |
| `postgres-restore` | `recovery` | the restore target for `task db:drill` |

`deploy/local/compose.test.yaml` is the test stack (project `atlas-test`). It takes no variables and keeps nothing:

| Service | Notes |
|---|---|
| `postgres` | `127.0.0.1:55432`; memory-backed data directory, `fsync=off`, superuser `postgres`/`postgres`; holds the migrated template and every test database |
| `redis` | `127.0.0.1:56379`; no persistence; password `atlas-test` |

Removed, by the package named: `nats` (nothing publishes or consumes; the outbox is PostgreSQL) and `minio` (unused, and unmaintained upstream) in R1-5, where readiness stops probing them; the `api`, `worker`, `simulator` and `web` containers in R2-4, which also gives `keycloak` and `otel-collector` their profiles. From then on the processes run on the developer's machine and in CI as plain programs, with one set of addresses. Images are built by the release workflow and, so that they keep building, by the weekly one.

Each image is pinned by digest in this file and nowhere else.

## 8. Workflows

Pin every action by commit SHA, reusing the SHAs already in the current workflows. `permissions` is `contents: read` unless a job says otherwise. Every checkout sets `persist-credentials: false`, as today's do: the job's token is then not left on disk for the commands that follow, which run other people's code (`bun install`, `go test`).

```yaml
# .github/workflows/ci.yml
name: ci
on:
  push:
    branches-ignore: ['dependabot/**']   # Dependabot's branches are tested as pull requests, below
  pull_request:
permissions:
  contents: read
concurrency:
  group: ci-${{ github.ref }}
  cancel-in-progress: true

jobs:
  check:
    runs-on: ubuntu-24.04
    timeout-minutes: 30
    steps:
      - uses: actions/checkout@<sha>
        with:
          fetch-depth: 0          # contracts are compared with origin/main
          persist-credentials: false
      - uses: actions/setup-go@<sha>
        with:
          go-version-file: go.mod
          cache-dependency-path: |
            go.sum
            tools/*/go.sum
      - uses: oven-sh/setup-bun@<sha>
        with:
          bun-version-file: apps/web/package.json
      - run: go tool -modfile=tools/task/go.mod task check

  test:
    runs-on: ubuntu-24.04
    timeout-minutes: 30
    steps:
      - uses: actions/checkout@<sha>
        with:
          persist-credentials: false
      - uses: actions/setup-go@<sha>
        with:
          go-version-file: go.mod
          cache-dependency-path: |     # its own cache: this job builds with the race detector and only needs Task
            go.sum
            tools/task/go.sum
      - run: go tool -modfile=tools/task/go.mod task test:db
```

Nothing counts skipped tests after the run, because none can exist. A test can skip in only two ways. It calls `t.Skip` itself: the linter refuses that call everywhere but in the two harnesses, so `check` fails. Or a harness skips it: under `task test:db` the harness fails instead. Two things cover the transition. While old tests still call `t.Skip`, the transitional task `test:db:go` fails on any `--- SKIP` line in the output. From R2-2, which rewrites the last of those tests and deletes that task, until R4-7, the linter still does not read the excluded legacy directories, so `check:go` also searches every test file for the call (§5).

```yaml
# .github/workflows/e2e.yml
name: e2e
on:
  pull_request:
    paths: ['apps/web/**', 'cmd/api/**', 'deploy/**', 'docs/atlas-prd/03-contracts/**']
  push:
    branches: [main]
  workflow_call:                  # lets scheduled.yml reuse this job
permissions:
  contents: read
jobs:
  e2e:
    runs-on: ubuntu-24.04
    timeout-minutes: 20
    steps:
      - uses: actions/checkout@<sha>
        with:
          persist-credentials: false
      - uses: actions/setup-go@<sha>
        with: { go-version-file: go.mod }
      - uses: oven-sh/setup-bun@<sha>
        with: { bun-version-file: apps/web/package.json }
      - name: Install the browser   # Playwright only; with chromedp the runner's own Chrome is used and this step goes
        working-directory: apps/web
        run: bun install --frozen-lockfile && bunx --bun playwright install --with-deps chromium   # under Bun, like every other command here: R5-4's spike runs this installer before the workflow is written, and if it cannot run under Bun the fallback applies
      - run: go tool -modfile=tools/task/go.mod task e2e
      - if: failure()
        uses: actions/upload-artifact@<sha>
        with: { name: e2e-traces, path: apps/web/e2e/results, retention-days: 7 }
```

```yaml
# .github/workflows/scheduled.yml
name: scheduled
on:
  schedule:
    - cron: '17 4 * * 1'          # Mondays 04:17 UTC
  workflow_dispatch:
  push:
    # A change to this file, or to an image it builds and scans, is proven on the push that makes it.
    paths:
      - .github/workflows/scheduled.yml
      - deploy/local/Containerfile.backend
      - apps/web/Containerfile
permissions:
  contents: read

jobs:
  vuln:
    runs-on: ubuntu-24.04
    timeout-minutes: 20
    steps:
      - uses: actions/checkout@<sha>
        with:
          persist-credentials: false
      - uses: actions/setup-go@<sha>
        with: { go-version-file: go.mod }
      - run: go tool -modfile=tools/task/go.mod task vuln

  images:
    runs-on: ubuntu-24.04
    timeout-minutes: 20
    strategy:
      fail-fast: false
      matrix:
        include:
          - { name: backend, context: ., file: deploy/local/Containerfile.backend }
          - { name: web, context: apps/web, file: apps/web/Containerfile }
    steps:
      - uses: actions/checkout@<sha>
        with:
          persist-credentials: false
      - run: docker build --file ${{ matrix.file }} --tag atlas-${{ matrix.name }}:scan ${{ matrix.context }}
      - uses: anchore/scan-action@<sha>
        with: { image: 'atlas-${{ matrix.name }}:scan', fail-build: true, severity-cutoff: high, only-fixed: true, output-format: table }   # table: the log names what was found
      - if: matrix.name == 'web'
        name: The image runs the Bun the tests ran on
        run: test "bun@$(docker run --rm --entrypoint bun atlas-web:scan --version)" = "$(jq -r .packageManager apps/web/package.json)"

  drill:
    runs-on: ubuntu-24.04
    timeout-minutes: 20
    steps:
      - uses: actions/checkout@<sha>
        with:
          persist-credentials: false
      - uses: actions/setup-go@<sha>
        with: { go-version-file: go.mod }
      - run: go tool -modfile=tools/task/go.mod task db:drill

  fuzz:
    runs-on: ubuntu-24.04
    timeout-minutes: 30
    steps:
      - uses: actions/checkout@<sha>
        with:
          persist-credentials: false
      - uses: actions/setup-go@<sha>
        with: { go-version-file: go.mod }
      - run: go tool -modfile=tools/task/go.mod task fuzz

  e2e:
    uses: ./.github/workflows/e2e.yml

  report:
    needs: [vuln, images, drill, fuzz, e2e]
    if: always() && github.event_name != 'push'   # a push shows its own result; it opens no issue
    runs-on: ubuntu-24.04
    timeout-minutes: 5
    permissions:
      issues: write
    steps:
      - env:
          GH_TOKEN: ${{ github.token }}
          NEEDS: ${{ toJSON(needs) }}
          RUN_URL: ${{ github.server_url }}/${{ github.repository }}/actions/runs/${{ github.run_id }}
        run: |
          failed=$(jq -r 'to_entries[] | select(.value.result != "success") | .key' <<<"$NEEDS" | paste -sd ' ' -)
          open=$(gh issue list --repo "$GITHUB_REPOSITORY" --label scheduled-failure --state open --json number --jq '.[0].number // empty')
          if [ -n "$failed" ]; then
            body="Failing: $failed. Run: $RUN_URL"
            if [ -n "$open" ]; then
              gh issue comment "$open" --repo "$GITHUB_REPOSITORY" --body "$body"
            else
              # --force makes this succeed whether or not the label is already there
              gh label create scheduled-failure --repo "$GITHUB_REPOSITORY" --color B60205 --description "The scheduled checks are failing" --force
              gh issue create --repo "$GITHUB_REPOSITORY" --title "Scheduled checks are failing" --label scheduled-failure --body "$body"
            fi
          elif [ -n "$open" ]; then
            gh issue close "$open" --repo "$GITHUB_REPOSITORY" --comment "Passing again: $RUN_URL"
          fi
```

**Release** (`release.yml`): keep keyless signing, provenance and the SBOM attestation. Change the order to *build and push once → scan that digest in the registry → sign and attest that digest*. Today the preflight scans images it builds itself and the workflow then builds again and publishes, so the published artefact is not the scanned one. An image that fails the scan stays unsigned, and signing runs only for a version tag, so a run started by hand from a branch writes nothing to the public transparency log. R1-4 has the steps.

**CodeQL:** switch on GitHub's default setup in repository settings and delete the custom CodeQL jobs. Results are then uploaded and visible under Security; today they are produced with `upload: never` and seen by nobody.

## 9. Dependencies and security signals

```yaml
# .github/dependabot.yml
version: 2
updates:
  - package-ecosystem: gomod
    directories: ['/', '/tools/task', '/tools/lint', '/tools/vuln', '/tools/oasdiff']
    schedule: { interval: weekly, day: monday }
    groups:
      go: { update-types: [minor, patch] }
  - package-ecosystem: bun
    directory: /apps/web
    schedule: { interval: weekly, day: monday }
    groups:
      web: { update-types: [minor, patch] }
  - package-ecosystem: github-actions
    directory: /
    schedule: { interval: weekly, day: monday }
    groups:
      actions: { patterns: ['*'] }
  - package-ecosystem: docker-compose
    directory: /deploy/local
    schedule: { interval: weekly, day: monday }
  - package-ecosystem: docker
    directories: ['/deploy/local', '/apps/web']   # where the two container files are
    schedule: { interval: weekly, day: monday }
```

A dependency bump must be able to go green on its own. That is true once nothing outside the file Dependabot edits repeats the version (section 4) and no test asserts on a version string (AUDIT P06). There are two exceptions, kept on purpose, and each is a pull request completed by hand: one that raises the Bun image leaves `packageManager` behind (R1-8), and one that raises the Go image leaves `toolchain` in `go.mod` behind (R1-3). In both a test fails until the two agree, because the alternative is to test with one version and ship another.

Repository settings only the owner can change:

| Setting | Value | Why |
|---|---|---|
| Dependabot alerts and security updates | on | the advisory feed that the nightly job was standing in for |
| Code scanning | default setup, Go and JavaScript/TypeScript | results visible, no workflow to maintain |
| Secret scanning and push protection | on | replaces the full-history gitleaks script |
| Branch ruleset required checks | `check`, `test` | the five current names stop existing; strict mode stays on |
| Label | none to create | the weekly report job makes `scheduled-failure` itself the first time it opens an issue |

## 10. What replaces what

| Today | Becomes | Kept behaviour |
|---|---|---|
| `scripts/verify-s01…s08.ps1`, `verify-p01*.ps1`, `verify-p02*.ps1` (18 files) | `task check`, `task test:db` | none of their printed `PASS` lines; all of their real assertions that are not text checks |
| `db/tests/role_matrix.sh` | `TestRolePrivileges` (Go, as each role) | every allowed and denied statement |
| `db/tests/migration_lanes.sh` | tests of `pg.Migrate` | changed file refused, out-of-order refused, two migrators serialize |
| `db/tests/lock_timeout.sh` | `TestRoleLockTimeoutBoundsEveryWait` (R2-2), `TestTransientDatabaseFailuresAre503` (R3-1) | a held lock produces SQLSTATE 55P03 within the role's bound, and the API answers it with a 503 the client may retry |
| `db/tests/phase01_*.sh` | constraint tests beside each identity table | each constraint rejects its bad row |
| `scripts/test-s08-constrained-pool.ps1` and the probe's integration test | `TestRequestsQueueWhenThePoolIsSmallerThanTheLoad` (R3-6) | sixteen concurrent requests through a pool of two all succeed |
| backup / WAL / restore scripts | `task db:drill` driving `db/recovery/*.sh` | the drill itself; its checks are reduced to what the drill wrote |
| OIDC and persona journeys in PowerShell | `apps/web/e2e/*.spec.ts` | real sign-in and sign-out through Keycloak; journeys that succeed, not only denials |
| `internal/contractcompat`, `cmd/contractctl` | `oasdiff breaking` against `origin/main` | breaking-change detection, now covering more than removals and comparing with `main` |
| `internal/architecture` (checker and policy tests) | the linter, two structural tests, the compiler | forbidden imports, float money, direct `time.Now` — now actually detected |
| `tests/contract/*.go` (YAML parsing) | `apitest` conformance in handler tests; `TestRoutesMatchContract` | the contract is checked against a running handler |
| `evidence/`, catalogues, attestations, manifests | the CI run on the commit; `docs/engineering/STATUS.md` | archived under a tag, not deleted from history |
| `atlas-nightly` | `scheduled` (weekly) plus Dependabot alerts | vulnerability, restore and end-to-end checks, with an issue on failure |
| Canary scripts | each linter rule and each structural test proven once by a planted violation in its work package | the idea that a check must be able to fail |

## 11. What to measure

Report these in the pull request that changes them, not in a dashboard:

| Measure | Target |
|---|---|
| Tests skipped in CI | 0, by construction (section 8) |
| `task check`, warm | under 60 s |
| `task test:db` in CI | under 3 min |
| Implemented operations with a conformance test | all |
| Statement coverage of `internal/ledger`, `internal/platform/money`, `internal/platform/idempotency`, `internal/platform/pg` with database tests on | at least 85%; a drop is explained in review |
| Open `scheduled-failure` issues older than 7 days | 0 |

Coverage is a smoke alarm for the money core, not a goal for the repository.

## 12. Proof tests

These are the tests the portfolio is for. Each is a named test in the product plan, with the slice that writes it, and each runs in `task test:db` unless marked otherwise.

| Claim | Test |
|---|---|
| The database refuses an unbalanced, malformed or mutated ledger, even from the application's own role and even from the ledger's owner | `TestApplicationRolesCannotWriteLedgerTables`, `TestDatabaseRefusesMalformedJournals`, `TestPostedRowsCannotChangeEvenForTheOwner` (P1-1) |
| Only the worker's role can bring money into existence | `TestOnlyTheWorkerRoleMayPostADeposit` (P1-1) |
| No sequence of valid operations desynchronises balances from postings | `TestRandomHistoryMatchesModelProperty` (P1-3), `TestRandomTransfersMatchModelProperty` (P3-1): random operations against a model kept in the test, then verification |
| Money is never created, destroyed or double-spent under concurrency | `TestConcurrentDebitsNeverOverdraw`, `TestOppositeTransfersDoNotDeadlockConcurrently` (P1-1), `TestConcurrentTransfersCannotSpendTheSameMoney` (P3-1) |
| The suite would notice a broken ledger | `TestSuiteDetectsMutatedLedgerFunctions` (P1-3): the posting function is altered in a scratch database and a named test must fail |
| Tampering is found and stops the accounts involved | `TestVerifyFindsEachKindOfTampering`, `TestAccountWithAVarianceStopsPosting` (P1-3) |
| A retry never repeats an effect | `TestSameKeyAndBodyCreatesOneTransfer`, `TestSameKeySentConcurrentlyCreatesOneTransfer` (P3-1) |
| A lost response is recoverable | `TestRetryAfterALostResponseReturnsTheFirstTransfer` (P3-1) |
| Nobody learns that another organization's wallet or transfer exists | `TestOthersResourcesLookLikeMissingOnes` (R3-5, extended in P2-1 and P3-1) |
| A restored database is a correct ledger | `task db:drill` (weekly): restore to a point in time, then the ledger's own verification, run inside the restored server, reports no variance (P1-3). Replaying the outbox after a restore joins in P4 |
| Throughput and tail latency of transfers on one node | P7: numbers, method and limits recorded in `docs/engineering/PERFORMANCE.md`. Until then no number is claimed |
