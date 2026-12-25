# Testing house rules

A test earns its place by failing when the behaviour breaks and passing when the code is merely rearranged. A test that cannot fail, or that fails when a file is renamed, is deleted.

Base method: `.agents/skills/tdd/SKILL.md` (red, then green, one slice at a time). This file says what the slices look like here.

## 1. Rules

- **T-1 Behaviour, through the public surface.** Test exported functions, HTTP operations and SQL-visible effects. An unexported function gets a test of its own only where a work package names that test, which happens inside `cmd/api/internal/server`, a package that exports almost nothing. Never assert on source text, file names, documentation or version strings; section 6 names the few tests that read a file and why. The one document tests read is the contract: it is the specification the handlers are held to.
- **T-2 PostgreSQL is real.** Anything that runs SQL is tested against PostgreSQL through `pgtest`. There are no fake stores, no repository mocks, no in-memory doubles for the database.
- **T-3 A fake is allowed only for a system Atlas does not own** (the OIDC provider, the payout provider), and it is an HTTP server speaking that system's protocol, started by the test.
- **T-4 A test never skips.** No test calls `t.Skip`; the linter refuses it. The two harnesses are the one exception: without `ATLAS_TEST_DATABASE_URL` (or `ATLAS_TEST_REDIS_URL`) they skip the test, which is what lets `task check` run with no services. `task test:db` sets `ATLAS_TEST_REQUIRE_SERVICES`, and then they fail instead. CI runs both tasks, so nothing is skipped there.
- **T-5 Each test owns its database.** `pgtest.New(t)` clones a migrated template. Tests call `t.Parallel()`, share nothing and clean nothing up. `New` takes a `testing.TB`, so a benchmark gets its database the same way.
- **T-6 Tests connect as the role the code runs as** (`atlas_api`, `atlas_worker`). Arranging data as a superuser is allowed; acting as one is not.
- **T-7 Time is passed in.** No `time.Sleep`, no timing thresholds, no assertion that depends on what time it is. A test that needs "later" passes a later clock. A test of a timeout waits for the error, not for a duration. The one function that reads the system clock itself, `id.New`, is tested by bracketing: its timestamp lies between two readings taken around the call.
- **T-8 Expected values come from the specification,** written as literals. A test never recomputes its expectation the way the code does.
- **T-9 One behaviour per test function.** A table is for one behaviour over many inputs, not for many behaviours. A test body past about 40 lines is two tests.
- **T-10 Names are sentences about behaviour:** `TestTransferWithSameKeyRunsOnce`, `TestFrozenWalletRejectsDebit`. No phase, slice, requirement or ticket identifiers in names; put those in the commit message.
- **T-11 Assertions are plain Go.** `if got != want { t.Errorf("available = %v, want %v", got, want) }`; `cmp.Diff` for structs. No assertion library.
- **T-12 Every bug fix starts with the test that reproduces it,** committed in the same pull request, failing before the fix.

## 2. Kinds of test

| Kind | Proves | Lives in | Needs | Runs in |
|---|---|---|---|---|
| Unit | pure rules: money arithmetic, state machines, parsers, templates | `internal/<pkg>/*_test.go` | nothing | `task check`, every pull request |
| Property | invariants over generated inputs (journal balances, holds never exceed) | same, `Test…Property` using `pgregory.net/rapid` | nothing or PostgreSQL | `task check` / `task test:db` |
| Database | a use case against real tables, as the real role | `internal/<module>/*_test.go`, calls `pgtest.New` | PostgreSQL | `task test:db`, every pull request |
| Concurrency | two or more writers, one allowed outcome | same, `Test…Concurrently` | PostgreSQL, `-race` | CI every pull request |
| HTTP conformance | the real handler, every exchange validated against the contract | `cmd/api/internal/server/*_test.go` using `apitest` | PostgreSQL | `task test:db`, every pull request |
| Fuzz | parsers of untrusted input never panic and never accept garbage | `Fuzz…` beside the parser | nothing | seeds every pull request; 60 s each, weekly |
| End to end | a person completes a journey in a browser against the real stack | `apps/web/e2e/*.spec.ts` | full stack | pull requests touching `apps/web` or `cmd/api`; weekly |
| Drill | backup, point-in-time restore, replay | `task db:drill` | PostgreSQL | weekly |

There is no build tag for database tests. They compile and vet on every run and decide at run time whether a database is available.

## 3. Checklist for a use case

A work package that adds or changes a use case is not done until each line that applies has a test.

**Rules**
- [ ] each precondition has a test that violates it and names the error returned
- [ ] each state transition that is not allowed is refused

**Authorization**
- [ ] wrong principal, wrong tenant, insufficient assurance, missing purpose (workforce) are each refused
- [ ] a refused request for someone else's resource is indistinguishable from "not found"

**Audit**
- [ ] the change leaves one `allowed` entry that names the actor, the permission and the target
- [ ] each refusal leaves one `denied` or `refused` entry that names the target, and no row of the change

**Idempotency and concurrency** (state-changing operations)
- [ ] same key, same body, twice: one effect, the same bytes returned
- [ ] same key, different body: `IDEMPOTENCY_KEY_REUSED_WITH_DIFFERENT_REQUEST`, no effect
- [ ] same key, twice at once: one effect
- [ ] two different requests competing for the same resource at once: exactly the allowed outcome
- [ ] stale `version`: refused, nothing changed

**Failure**
- [ ] the transaction rolls back: nothing visible, and a repeat succeeds
- [ ] the response is lost after commit: a repeat with the same key returns the original
- [ ] every row written with the change (audit, outbox) is absent when the change is absent

**Money** (anything that posts or holds)
- [ ] every journal balances per currency
- [ ] available never goes below zero where overdraft is not allowed, including under concurrency
- [ ] balances rebuilt from postings and holds equal the stored balances after the test

**Contract** (HTTP operations)
- [ ] success and each documented error validate against `openapi.yaml`

## 4. Harness: `pgtest`

```go
// file: internal/platform/pgtest/pgtest.go

// Package pgtest gives every test its own PostgreSQL database: a migrated one
// from New, an empty one from Empty.
package pgtest

import (
	"context"
	"crypto/rand"
	"net/url"
	"os"
	"strings"
	"testing"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/MichaelSeveen/atlas/internal/platform/pg"
)

const (
	envURL     = "ATLAS_TEST_DATABASE_URL"     // a superuser URL, e.g. postgres://postgres:postgres@127.0.0.1:55432/postgres
	envRequire = "ATLAS_TEST_REQUIRE_SERVICES" // set by `task test:db`: a missing server is then a failure
)

// DB is one test's private database.
type DB struct {
	admin url.URL // superuser URL pointing at this test's database
}

// Empty creates a database with nothing in it and drops it when t ends. It is
// for tests of code that builds a schema itself: package pg and the migration
// runner. Every other test uses New.
//
// Without a configured PostgreSQL the test is skipped, unless
// ATLAS_TEST_REQUIRE_SERVICES is set, as `task test:db` sets it: then it fails.
func Empty(t testing.TB) *DB {
	t.Helper()
	admin := server(t)
	ctx := t.Context()
	conn, err := pgx.Connect(ctx, admin.String())
	if err != nil {
		t.Fatalf("connect to test server: %v", err)
	}
	defer conn.Close(ctx)
	return &DB{admin: create(ctx, t, conn, admin, "")}
}

// Pool connects to the test database as role, whose password in the test
// server is the role name. Use the role the code under test runs as.
func (d *DB) Pool(t testing.TB, role string) *pgxpool.Pool {
	t.Helper()
	u := d.admin
	u.User = url.UserPassword(role, role)
	pool, err := pg.Open(t.Context(), pg.Config{URL: u.String(), Application: t.Name(), MaxConns: 8})
	if err != nil {
		t.Fatalf("open pool as %s: %v", role, err)
	}
	t.Cleanup(pool.Close)
	return pool
}

// Admin connects as the superuser, for arranging data and for inspecting
// tables the application roles cannot read.
func (d *DB) Admin(t testing.TB) *pgxpool.Pool {
	t.Helper()
	pool, err := pg.Open(t.Context(), pg.Config{URL: d.admin.String(), Application: t.Name(), MaxConns: 4})
	if err != nil {
		t.Fatalf("open admin pool: %v", err)
	}
	t.Cleanup(pool.Close)
	return pool
}

// server returns the superuser URL of the test server, or skips or fails the
// test as Empty describes.
func server(t testing.TB) url.URL {
	t.Helper()
	raw := os.Getenv(envURL)
	if raw == "" {
		if os.Getenv(envRequire) != "" {
			t.Fatalf("%s is not set: `task test:db` runs every database test", envURL)
		}
		t.Skipf("%s is not set", envURL)
	}
	admin, err := url.Parse(raw)
	if err != nil {
		t.Fatalf("parse %s: %v", envURL, err)
	}
	return *admin
}

// create makes a database on the test server, with the given CREATE DATABASE
// options, and drops it when t ends. It returns the superuser URL of the new
// database.
func create(ctx context.Context, t testing.TB, conn *pgx.Conn, admin url.URL, options string) url.URL {
	t.Helper()
	name := "atlas_test_" + strings.ToLower(rand.Text())
	if _, err := conn.Exec(ctx, "CREATE DATABASE "+quote(name)+options); err != nil {
		t.Fatalf("create test database: %v", err)
	}
	serverURL := admin.String()
	t.Cleanup(func() {
		// t.Context is cancelled before cleanup runs.
		ctx := context.Background()
		conn, err := pgx.Connect(ctx, serverURL)
		if err != nil {
			t.Errorf("connect to drop test database: %v", err)
			return
		}
		defer conn.Close(ctx)
		if _, err := conn.Exec(ctx, "DROP DATABASE "+quote(name)+" WITH (FORCE)"); err != nil {
			t.Errorf("drop test database: %v", err)
		}
	})
	admin.Path = "/" + name
	return admin
}

func quote(identifier string) string { return pgx.Identifier{identifier}.Sanitize() }
```

```go
// file: internal/platform/pgtest/template.go
package pgtest

import (
	"context"
	"net/url"
	"testing"

	"github.com/jackc/pgx/v5"

	"github.com/MichaelSeveen/atlas/db"
	"github.com/MichaelSeveen/atlas/internal/platform/pg"
)

// templateLock is the advisory lock that serializes template creation across
// test binaries.
const templateLock = 7_238_001

// New creates a database for t that holds the current roles and migrations,
// and drops it when t ends. It skips or fails as Empty does.
func New(t testing.TB) *DB {
	t.Helper()
	admin := server(t)
	ctx := t.Context()
	conn, err := pgx.Connect(ctx, admin.String())
	if err != nil {
		t.Fatalf("connect to test server: %v", err)
	}
	defer conn.Close(ctx)

	digest, err := db.Digest()
	if err != nil {
		t.Fatalf("hash the embedded database files: %v", err)
	}
	template := "atlas_template_" + digest
	ensureTemplate(ctx, t, conn, admin, template)

	d := &DB{admin: create(ctx, t, conn, admin, " TEMPLATE "+quote(template))}
	// PostgreSQL does not copy a database's own privileges from its template.
	grant(ctx, t, d.admin)
	return d
}

// ensureTemplate builds the database called name, holding the current roles
// and migrations, unless it already exists. New names it after a digest of
// the embedded files, so changing one of them gives a new template.
func ensureTemplate(ctx context.Context, t testing.TB, conn *pgx.Conn, admin url.URL, name string) {
	t.Helper()
	if _, err := conn.Exec(ctx, `SELECT pg_advisory_lock($1)`, templateLock); err != nil {
		t.Fatalf("lock template creation: %v", err)
	}
	defer func() {
		// Released now rather than when conn closes, so other test binaries are
		// not held up while this one clones the template.
		if _, err := conn.Exec(context.Background(), `SELECT pg_advisory_unlock($1)`, templateLock); err != nil {
			t.Errorf("unlock template creation: %v", err)
		}
	}()

	var exists bool
	if err := conn.QueryRow(ctx, `SELECT EXISTS (SELECT FROM pg_database WHERE datname = $1)`, name).Scan(&exists); err != nil {
		t.Fatalf("look up template: %v", err)
	}
	if exists {
		return
	}

	// Build under another name and rename last, so that a run that dies half
	// way leaves nothing a later run would take for a finished template.
	building := name + "_building"
	if _, err := conn.Exec(ctx, "DROP DATABASE IF EXISTS "+quote(building)+" WITH (FORCE)"); err != nil {
		t.Fatalf("drop unfinished template: %v", err)
	}
	if _, err := conn.Exec(ctx, "CREATE DATABASE "+quote(building)); err != nil {
		t.Fatalf("create template: %v", err)
	}
	admin.Path = "/" + building
	build(ctx, t, admin)
	if _, err := conn.Exec(ctx, "ALTER DATABASE "+quote(building)+" RENAME TO "+quote(name)); err != nil {
		t.Fatalf("publish template: %v", err)
	}
}

// build creates the roles and applies every migration in the database admin
// points at. Its connections are closed when it returns: a database cannot be
// renamed, or cloned, while anyone is connected to it.
func build(ctx context.Context, t testing.TB, admin url.URL) {
	t.Helper()
	tc, err := pgx.Connect(ctx, admin.String())
	if err != nil {
		t.Fatalf("connect to template: %v", err)
	}
	defer tc.Close(ctx)
	if err := pg.Bootstrap(ctx, tc, db.Roles(), testPasswords); err != nil {
		t.Fatalf("bootstrap roles: %v", err)
	}
	if _, err := tc.Exec(ctx, db.Database()); err != nil {
		t.Fatalf("grant database privileges: %v", err)
	}

	// Migrate as the migration role, so ownership matches a real deployment.
	admin.User = url.UserPassword("atlas_migration", "atlas_migration")
	mc, err := pgx.Connect(ctx, admin.String())
	if err != nil {
		t.Fatalf("connect to template as atlas_migration: %v", err)
	}
	defer mc.Close(ctx)
	if err := pg.Migrate(ctx, mc, db.Migrations()); err != nil {
		t.Fatalf("migrate template: %v", err)
	}
}

// grant applies the privileges on the database itself (db/database.sql) to
// the database admin points at.
func grant(ctx context.Context, t testing.TB, admin url.URL) {
	t.Helper()
	conn, err := pgx.Connect(ctx, admin.String())
	if err != nil {
		t.Fatalf("connect to grant database privileges: %v", err)
	}
	defer conn.Close(ctx)
	if _, err := conn.Exec(ctx, db.Database()); err != nil {
		t.Fatalf("grant database privileges: %v", err)
	}
}

// testPasswords gives each role that tests connect as its own name as
// password; atlas_break_glass and atlas_backup get none. The test server is
// reachable only from the machine running the tests.
var testPasswords = map[string]string{
	"atlas_migration":      "atlas_migration",
	"atlas_api":            "atlas_api",
	"atlas_worker":         "atlas_worker",
	"atlas_reporting_read": "atlas_reporting_read",
}
```

The harness is two files because it arrives in two steps. `pgtest.go` comes with work package R2-1, whose tests need only `Empty`; `template.go` comes with R2-2, which specifies what it calls: `pg.Migrate`, `pg.Bootstrap`, `db.Migrations()`, `db.Roles()`, `db.Database()` and `db.Digest()`. The digest covers every embedded file, so a changed role, migration or seed gives a new template; `task down` throws the old ones away with the test server's volume. Only the files are hashed, not the code that applies them: after changing `pg.Migrate`, `pg.Bootstrap`, `db.Seed` or this package, run `task down` once. CI always starts from an empty server. The test server runs with `fsync=off` on a memory-backed volume (`deploy/local/compose.test.yaml`, started by `task db:up`), so cloning the template takes tens of milliseconds.

Redis is the one other service a test may need. `redistest.New(t)` in `internal/platform/redistest` follows the same rule (skip without an address, fail under `ATLAS_TEST_REQUIRE_SERVICES`) with `ATLAS_TEST_REDIS_URL`, and returns connection options plus a key prefix unique to the test, so parallel tests never share a counter.

## 5. Templates

### Database test

```go
func TestFrozenWalletRejectsDebit(t *testing.T) {
	t.Parallel()
	db := pgtest.New(t)
	api := db.Pool(t, "atlas_api")
	clock := fixedClock("2027-01-15T10:00:00Z")
	svc := wallet.New(clock, authz(t, api))

	owner := seedCustomer(t, db)
	w := seedWallet(t, db, owner, "NGN", "1000000") // 10,000.00 available
	mustFreeze(t, api, svc, w)

	err := pg.InTx(t.Context(), api, func(tx pgx.Tx) error {
		_, err := svc.Debit(t.Context(), tx, owner.Actor, wallet.Debit{WalletID: w.ID, Amount: ngn("100")})
		return err
	})

	if !errors.Is(err, wallet.ErrNotActive) {
		t.Fatalf("Debit on a frozen wallet: err = %v, want ErrNotActive", err)
	}
	if got := availableOf(t, db, w); got != "1000000" {
		t.Errorf("available = %s, want 1000000 (unchanged)", got)
	}
}
```

Seed helpers (`seedCustomer`, `seedWallet`) live in the module's own `_test.go` files and go through the module's exported functions wherever one exists. A helper inserts rows directly only for states the public surface cannot produce.

### Concurrency test

```go
func TestTwoDebitsCannotSpendTheSameFunds(t *testing.T) {
	t.Parallel()
	db := pgtest.New(t)
	api := db.Pool(t, "atlas_api")
	svc := wallet.New(fixedClock("2027-01-15T10:00:00Z"), authz(t, api))
	owner := seedCustomer(t, db)
	w := seedWallet(t, db, owner, "NGN", "1000") // enough for one debit of 600, not two

	const writers = 2
	start := make(chan struct{})
	errs := make(chan error, writers)
	for range writers {
		go func() {
			<-start
			errs <- pg.InTx(t.Context(), api, func(tx pgx.Tx) error {
				_, err := svc.Debit(t.Context(), tx, owner.Actor, wallet.Debit{WalletID: w.ID, Amount: ngn("600")})
				return err
			})
		}()
	}
	close(start)

	var ok, refused int
	for range writers {
		switch err := <-errs; {
		case err == nil:
			ok++
		case errors.Is(err, ledger.ErrInsufficientFunds):
			refused++
		default:
			t.Errorf("unexpected error: %v", err)
		}
	}
	if ok != 1 || refused != 1 {
		t.Errorf("succeeded = %d, refused = %d; want exactly one of each", ok, refused)
	}
	ledgertest.AssertConsistent(t, db) // re-verify every balance from the postings
}
```

Every test that posts or holds money ends with `ledgertest.AssertConsistent` (inside `internal/ledger` itself, the unexported `assertConsistent`). Both run `ledger.Verify` as the worker role and fail on any variance.

### Property test

```go
func TestAnyAcceptedJournalBalancesProperty(t *testing.T) {
	rapid.Check(t, func(rt *rapid.T) {
		lines := rapid.SliceOfN(genLine(), 2, 12).Draw(rt, "lines")
		j, err := ledger.NewJournal(lines)
		if err != nil {
			return // refusing is allowed; accepting an unbalanced journal is not
		}
		for currency, sum := range j.SumsByCurrency() {
			if sum.Debit != sum.Credit {
				rt.Fatalf("accepted journal does not balance in %s: debit %d, credit %d", currency, sum.Debit, sum.Credit)
			}
		}
	})
}
```

A property that needs PostgreSQL creates its database once, before `rapid.Check`, and gives every case fresh rows in it (new accounts, new wallets). Helpers called inside the property take the outer `t`: a failure there is a broken arrangement, not a counterexample.

### HTTP conformance test

```go
func TestCreateTransferWithSameKeyRunsOnce(t *testing.T) {
	t.Parallel()
	api := apitest.New(t) // real handler, real database, every exchange checked against openapi.yaml
	alice, bob := api.Customer(t), api.Customer(t)
	from := fundedWallet(t, api, alice, "NGN", "1000000")
	to := fundedWallet(t, api, bob, "NGN", "0")
	body := transferBody(from, to, "250000")
	key := apitest.Key("same-key-runs-once-1") // the contract asks for 16 to 128 characters

	first := alice.Post("/v1/transfers", body, key)
	second := alice.Post("/v1/transfers", body, key)

	first.WantStatus(t, http.StatusCreated)
	if second.Status != first.Status || !bytes.Equal(second.Body, first.Body) {
		t.Errorf("repeat differs from the original response")
	}
	if got := journalCount(t, api); got != 1 {
		t.Errorf("journals posted = %d, want 1", got)
	}
}
```

`apitest` signs a test principal in the way a browser does: through `/v1/auth/login` and the callback, against a fake provider the harness started (T-3). It never inserts a session row, forges a cookie or calls a service to sign in. `fundedWallet`, `transferBody` and `journalCount` are helpers in the test package: they arrange through the operations and the modules' exported functions, with `api.DB()` for the database.

## 6. What is not a test

Delete on sight, and do not write:

- a test that reads `.md`, `.yaml`, `.json`, `.ps1` or `.go` files to assert on their text. A test reads a file for three purposes only, each named by a work package: to compare the contract with what the handlers do (`apitest`, `TestRoutesMatchContract`, `TestEveryErrorCodeIsInContract`); to hold the module boundaries the compiler cannot (`TestModuleDependencies`, `TestModulesTouchOnlyTheirOwnSchema`); and to hold a runtime version that has to be written in two places, where a difference means testing with one version and shipping another (`TestBackendImageIsBuiltWithTheModulesGo`, and in the web app `the Bun running the tests is the Bun the project pins`);
- a test that asserts a constant equals itself or a version string equals another copy of it (`TestVersionReportsTheContractVersion` is not this: it compares what the running handler reports with the contract document. Nor are the two runtime-version tests named above);
- a test whose double returns whatever the test told it to and then asserts it was returned;
- a "canary" or "mutation" that the test both plants and catches;
- a test that passes when its dependency is missing;
- a script that prints `PASS`.

The linter and the compiler enforce structure. Tests prove behaviour.
