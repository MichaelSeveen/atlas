# Go house rules

Target: Go 1.27. Base style: `.agents/skills/clean-go/SKILL.md`. Where this file is more specific, this file wins.

The code blocks marked `// file:` are the canonical kernel. When a work package says "create X per go.md", copy the block and change nothing that the work package does not name.

## 1. Layout

```
cmd/api/            HTTP process: main.go, config.go, internal/server/
cmd/worker/         outbox and scheduled jobs
cmd/dbctl/          bootstrap, migrate, seed, status, verify
internal/platform/  pg, pgtest, id, money, idempotency, outbox, audit, logx
internal/<module>/  identity, ledger, wallet, transfer, payout, recon, ...
db/migrations/      NNNN_<name>.sql
```

- **G-1 One package per module.** `internal/ledger` is one package. No `application/`, `persistence/`, `domain/`, `models/` sub-packages. A sub-package exists only for an adapter to an external system (`identity/oidc`, `payout/provider`).
- **G-2 Unexported means private to the module.** Other modules use only exported functions. Nothing outside a module writes SQL against that module's schema (`atlas_<module>.`); `TestModulesTouchOnlyTheirOwnSchema` enforces it.
- **G-3 Imports point one way:** `cmd/*` → modules → `internal/platform/*`. Platform packages never import a module. Module-to-module imports are an explicit allow-list in `TestModuleDependencies`; adding an edge is a reviewed change.
- **G-4 Files are named for what they hold:** `account.go`, `post.go`, `reversal.go`. SQL lives in the same file as the function that runs it, as unexported functions at the bottom. No `utils.go`, `helpers.go`, `types.go`, `models.go`.
- **G-5 No new third-party module without a line in the work package saying why the standard library is not enough.** Current allow-list: `pgx/v5`, `go-oidc/v3`, `go-redis/v9`, `go.opentelemetry.io/otel/*`, `golang.org/x/oauth2`, `golang.org/x/text`; test-only: `pgregory.net/rapid`, `github.com/google/go-cmp`, one OpenAPI validator.

## 2. Types

- **G-6 Identifiers are `id.ID[K]`.** Declare the kind and an alias in the owning module. The zero ID means "absent": `NULL` in SQL, omitted in JSON (`json:",omitzero"`). Never pass an ID as `string` or `uuid.UUID` between functions.
- **G-7 Money is `money.Amount`.** Never `float64`, never a bare `int64` across a function boundary. Arithmetic goes through `Amount` methods, which check currency and overflow.
- **G-8 Time is a parameter.** A service takes `now func() time.Time` at construction; SQL receives timestamps as arguments and never calls `now()`. Tests control time by passing a clock. The clock a process gives its services returns UTC truncated to the microsecond, which is what PostgreSQL stores, so a time reads the same before and after it is saved.
- **G-9 States are `type Status string` with constants.** Parse at the boundary (request, database row); inside the module the type is trusted. The same set appears in a `CHECK` constraint.
- **G-10 Pointers are not optionality.** Use the zero value. Exceptions: a request field whose absence must differ from zero (`*bool`), and nullable non-ID columns (`*time.Time`).
- **G-11 Wire types are not domain types.** Request and response structs live in `cmd/api/internal/server`, named `<operation>Request` / `<operation>Response`. Domain structs carry no `json` tags.
- **G-12 `any` appears only** at `slog` call sites, in pgx argument lists, and in the one function that writes a JSON response.
- **G-13 Generics appear only** in `id.ID[K]`, `decode[T]` and test helpers. Use `new(expr)` (Go 1.26) instead of a `Ptr[T]` helper.

## 3. Functions

- **G-14 A use case is one method:**

  ```go
  func (s *Service) Verb(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd VerbCommand) (Result, error)
  ```

  It takes the caller's transaction. It never begins, commits or retries one. A command struct is used when there are more than three inputs.
- **G-15 A read takes `pg.DB`** (satisfied by the pool and by a transaction) instead of `pgx.Tx`.
- **G-16 The edge owns the transaction.** HTTP handlers and worker job handlers call `pg.InTx`; nothing else does. A workflow that needs external I/O between steps is a method that calls `pg.InTx` once per step and never holds a transaction across the I/O.
- **G-17 Authorize inside the use case,** as its first decision after loading the resource. Handlers authenticate; use cases authorize. A caller that is not a person passes an explicit system `Actor`. When the resource is not there, return `Authorizer.Missing` and never an error of the module's own: it refuses exactly as `Require` refuses another tenant's resource, so the caller cannot tell absence from what they may not see (`http.md` H-8).
- **G-18 Order inside a use case:** lock and load → authorize → check preconditions → change → audit → outbox → return. One kind of check comes after the change: one that is true only under a lock the change takes. It is returned the same way, and the rollback takes the change with it (the daily limit of a transfer, P3-1). A precondition that fails after `Require` allowed the action is returned through the decision, `allowed.Refuse(ErrNotActive)`: the error still matches the sentinel, and the audit entry of the refusal names the decision and the target.
- **G-19 No constructor that only repeats a struct literal.** `New` exists when it validates or builds something, or when it sets unexported fields for a caller in another package.
- **G-20 A function that fits on one screen.** Past about 60 lines, look for a missing name, not a place to cut.

## 4. Errors

- **G-21 Sentinels by default:** `var ErrInsufficientFunds = errors.New("ledger: insufficient available funds")`. A struct error type only when it carries data the caller uses (`*identity.DeniedError`).
- **G-22 Wrap with the action that failed:** `fmt.Errorf("lock wallet: %w", err)`. Never return a bare `err` from a call that crosses a package or reaches the database.
- **G-23 Map errors to responses in exactly one place,** `cmd/api/internal/server/errors.go`. Unknown errors are 500 and are logged there, once. Nothing below the edge logs an error it returns.
- **G-24 Never return a value together with a non-nil error.** On error return the zero value.
- **G-25 A constraint violation is not control flow.** A failed statement aborts the PostgreSQL transaction. Use `ON CONFLICT`, or lock then check. `pg.IsUniqueViolation` exists to translate the last-line-of-defence violation into a conflict.
- **G-26 `RowsAffected()` is checked separately from `err`.** `if err != nil { return wrap }` then `if tag.RowsAffected() != 1 { return ErrStaleVersion }`. Never `err != nil || rows != 1`.
- **G-27 `panic` only at package initialisation** (`regexp.MustCompile`). `recover` only in the HTTP and worker boundary, which logs value and stack and then fails the request or job.

## 5. Concurrency and transactions

- **G-28 READ COMMITTED with explicit row locks.** `pg.InSerializableTx` needs a decision in `docs/engineering/DECISIONS.md` first, naming the invariant that locks cannot express.
- **G-29 Global lock order:** idempotency key → aggregate rows in ascending ID (`ORDER BY id FOR NO KEY UPDATE`) → the actor's grant, which `Require` locks when it runs in a transaction (shared and advisory: it waits only for a change of that grant, R4-3) → one ledger call. A transaction makes at most one ledger write call unless its accounts are passed in ascending ID order.
- **G-30 Nothing but SQL inside `pg.InTx`.** No HTTP call, no Redis call, no sleep, no channel send. The function may run more than once.
- **G-31 No goroutine per request.** Work that must outlive the request is an outbox message. Process-level goroutines are started in `main` and stopped by context.
- **G-32 Ambiguous commit is unknown, not failed.** `pg.ErrCommitUnknown` is returned to the client as a retryable 503; the idempotency key resolves it on retry.

## 6. Logging, metrics, config

- **G-33 `log/slog` only,** JSON to stdout. Keys are `snake_case`. One access-log line per request, written by middleware. No "entering/leaving" logs.
- **G-34 Secrets are typed.** Anything that must never be printed is a `logx.Secret`, made with `logx.NewSecret` where the value enters the process; it redacts itself in `slog`, `fmt` and JSON. The raw value is not kept beside it.
- **G-35 PostgreSQL errors are logged as SQLSTATE and constraint name,** never the message (it can contain values).
- **G-36 Metric labels are bounded:** route pattern, outcome code, template name. Never an ID, never a raw path.
- **G-37 Configuration is read once,** in `cmd/<process>/config.go`, into a struct that is passed down. `os.Getenv` appears nowhere else. Every setting is required unless the struct documents a default; a missing setting stops start-up with a message naming the variable.
- **G-42 JSON is `encoding/json/v2`,** with `encoding/json/jsontext` where raw values are needed. New code never imports `encoding/json`; the linter refuses it. Version 2 refuses a duplicate name, invalid UTF-8 and a name in the wrong case by itself, and with `json.RejectUnknownMembers(true)` an unknown member. It needs no build flag on the Go this module names. Old code keeps the old package until the work package that rewrites it.

## 7. Naming and comments

- **G-38** No `Manager`, `Helper`, `Util`, `Impl`, `Base`, `Common`, `Data`, `Info`. No stutter: `ledger.Post`, not `ledger.PostLedgerJournal`.
- **G-39** Receivers are one or two letters. Acronyms keep case: `ID`, `URL`, `HTTP`.
- **G-40** A comment says why, or states a contract the signature cannot. Exported identifiers have a doc comment that starts with the name.
- **G-41** Names never carry a phase, slice or ticket number. `TestTransferIsIdempotent`, not `TestP06S02ITR014`.

---

## 8. Kernel: `internal/platform/pg`

```go
// file: internal/platform/pg/tx.go

// Package pg is the only code that opens pools and begins, commits or retries
// PostgreSQL transactions.
package pg

import (
	"context"
	"errors"
	"fmt"
	"math/rand/v2"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"
)

// DB is satisfied by *pgxpool.Pool and by pgx.Tx. Functions that only read
// take a DB so they work inside or outside a transaction.
type DB interface {
	Exec(ctx context.Context, sql string, args ...any) (pgconn.CommandTag, error)
	Query(ctx context.Context, sql string, args ...any) (pgx.Rows, error)
	QueryRow(ctx context.Context, sql string, args ...any) pgx.Row
}

// ErrCommitUnknown reports that the connection failed while COMMIT was in
// flight, so the transaction may or may not have committed. Callers must not
// redo the work themselves: they report a retryable failure and the caller's
// idempotency key settles the outcome.
var ErrCommitUnknown = errors.New("pg: commit outcome unknown")

const maxAttempts = 4

// InTx runs fn in a READ COMMITTED transaction and commits it.
//
// fn runs again after a deadlock or serialization failure, so it must keep no
// state between attempts and must do nothing but SQL on tx.
func InTx(ctx context.Context, pool *pgxpool.Pool, fn func(tx pgx.Tx) error) error {
	return retry(ctx, pool, pgx.TxOptions{}, fn)
}

// InSerializableTx is InTx at SERIALIZABLE isolation. Use it only where a
// line in DECISIONS.md names the invariant that row locks cannot express.
func InSerializableTx(ctx context.Context, pool *pgxpool.Pool, fn func(tx pgx.Tx) error) error {
	return retry(ctx, pool, pgx.TxOptions{IsoLevel: pgx.Serializable}, fn)
}

func retry(ctx context.Context, pool *pgxpool.Pool, opts pgx.TxOptions, fn func(pgx.Tx) error) error {
	for attempt := 1; ; attempt++ {
		err := once(ctx, pool, opts, fn)
		if err == nil || attempt == maxAttempts || !IsRetryable(err) {
			return err
		}
		// Full jitter under a doubling ceiling: up to 5ms, 10ms, 20ms.
		delay := rand.N(5 * time.Millisecond << (attempt - 1)) //nolint:gosec // G404: jitter for a retry delay, not a secret
		select {
		case <-ctx.Done():
			return ctx.Err()
		case <-time.After(delay):
		}
	}
}

func once(ctx context.Context, pool *pgxpool.Pool, opts pgx.TxOptions, fn func(pgx.Tx) error) error {
	tx, err := pool.BeginTx(ctx, opts)
	if err != nil {
		return fmt.Errorf("begin transaction: %w", err)
	}
	// After a successful Commit this is a no-op. If ctx is already cancelled
	// the rollback cannot be sent, and the pool discards the connection.
	defer tx.Rollback(ctx)

	if err := fn(tx); err != nil {
		return err
	}
	if err := tx.Commit(ctx); err != nil {
		if commitRejected(err) {
			return fmt.Errorf("commit transaction: %w", err)
		}
		return fmt.Errorf("%w: %w", ErrCommitUnknown, err)
	}
	return nil
}

// commitRejected reports whether a failed COMMIT certainly rolled back: the
// server refused it with an integrity (class 23) or rollback (class 40) error,
// or answered COMMIT with ROLLBACK because the transaction had already failed.
// Anything else, including a dropped connection or a server shutdown, leaves
// the outcome unknown.
func commitRejected(err error) bool {
	if errors.Is(err, pgx.ErrTxCommitRollback) {
		return true
	}
	pgErr, ok := errors.AsType[*pgconn.PgError](err)
	return ok && (strings.HasPrefix(pgErr.Code, "23") || strings.HasPrefix(pgErr.Code, "40"))
}
```

```go
// file: internal/platform/pg/errors.go
package pg

import (
	"errors"
	"strings"

	"github.com/jackc/pgx/v5/pgconn"
)

// SQLSTATE codes Atlas handles by name.
const (
	uniqueViolation      = "23505"
	serializationFailure = "40001"
	deadlockDetected     = "40P01"
	lockNotAvailable     = "55P03"
)

// IsUniqueViolation reports whether err violates the named unique constraint.
func IsUniqueViolation(err error, constraint string) bool {
	pgErr, ok := errors.AsType[*pgconn.PgError](err)
	return ok && pgErr.Code == uniqueViolation && pgErr.ConstraintName == constraint
}

// IsLockTimeout reports whether a statement gave up waiting for a lock.
func IsLockTimeout(err error) bool {
	pgErr, ok := errors.AsType[*pgconn.PgError](err)
	return ok && pgErr.Code == lockNotAvailable
}

// SQLState returns the PostgreSQL error code carried by err, or "".
// It is what gets logged in place of the server's message.
func SQLState(err error) (code, constraint string) {
	if pgErr, ok := errors.AsType[*pgconn.PgError](err); ok {
		return pgErr.Code, pgErr.ConstraintName
	}
	return "", ""
}

// IsRetryable reports whether err is a deadlock or serialization failure: the
// transaction did nothing and may simply run again.
func IsRetryable(err error) bool {
	pgErr, ok := errors.AsType[*pgconn.PgError](err)
	return ok && (pgErr.Code == serializationFailure || pgErr.Code == deadlockDetected)
}

// Redact returns err's text for a log line with the PostgreSQL server's own
// message taken out, because that message can quote row values (G-35). Log it
// beside SQLState.
func Redact(err error) string {
	pgErr, ok := errors.AsType[*pgconn.PgError](err)
	if !ok {
		return err.Error()
	}
	text := strings.ReplaceAll(err.Error(), pgErr.Error(), "SQLSTATE "+pgErr.Code)
	if strings.Contains(text, "(SQLSTATE ") {
		// A second server error is in the tree. Say too little rather than too much.
		return "database error, SQLSTATE " + pgErr.Code
	}
	return text
}
```

```go
// file: internal/platform/pg/pool.go
package pg

import (
	"context"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
)

// Config describes one pool. A process opens one pool per database role it uses.
type Config struct {
	URL         string // postgres://role:password@host:5432/atlas?sslmode=verify-full
	Application string // application_name, visible in pg_stat_activity
	MaxConns    int32
}

// Open connects and verifies the connection. Call it from main and Close the
// pool after the HTTP server and workers have stopped.
//
// The pool keeps pgx's default execution mode, in which the server names the
// type of every parameter. Typed identifiers depend on it: told the type, pgx
// writes one as a uuid; under QueryExecModeExec or the simple protocol it is
// not told, sends the identifier's text form, and a uuid column refuses it
// with 22P02. So no URL sets default_query_exec_mode.
func Open(ctx context.Context, cfg Config) (*pgxpool.Pool, error) {
	pc, err := pgxpool.ParseConfig(cfg.URL)
	if err != nil {
		return nil, fmt.Errorf("parse database URL: %w", err) // pgx redacts the password
	}
	pc.MaxConns = cfg.MaxConns
	pc.MaxConnLifetime = 30 * time.Minute
	pc.MaxConnIdleTime = 5 * time.Minute
	pc.ConnConfig.RuntimeParams["application_name"] = cfg.Application

	pool, err := pgxpool.NewWithConfig(ctx, pc)
	if err != nil {
		return nil, fmt.Errorf("open database pool: %w", err)
	}
	if err := pool.Ping(ctx); err != nil {
		pool.Close()
		return nil, fmt.Errorf("ping database: %w", err)
	}
	return pool, nil
}
```

Statement and lock timeouts are set per role in the database (`ALTER ROLE atlas_api SET lock_timeout = '250ms'`), not per query. Do not wrap queries in `context.WithTimeout`; the request deadline set by middleware bounds everything.

## 9. Kernel: `internal/platform/id`

```go
// file: internal/platform/id/id.go

// Package id defines Atlas identifiers: a UUIDv7 in memory and in PostgreSQL,
// "<prefix>_<26 Crockford base32 characters>" in JSON, URLs and logs.
package id

import (
	"encoding/base32"
	"errors"
	"strings"
	"uuid"

	"github.com/jackc/pgx/v5/pgtype"
)

// ErrInvalid reports a malformed identifier or one of the wrong kind.
var ErrInvalid = errors.New("id: invalid identifier")

// Kind names a family of identifiers. Implementations are empty structs:
//
//	type walletKind struct{}
//	func (walletKind) Prefix() string { return "wal" }
//	type WalletID = id.ID[walletKind]
type Kind interface{ Prefix() string }

// ID is an identifier of kind K. The zero ID means "absent": it is NULL in
// PostgreSQL and is never accepted by Parse.
type ID[K Kind] struct{ value uuid.UUID }

var crockford = base32.NewEncoding("0123456789ABCDEFGHJKMNPQRSTVWXYZ").WithPadding(base32.NoPadding)

const bodyLen = 26 // 16 bytes in unpadded base32

// New returns a new identifier. Identifiers sort by creation time.
func New[K Kind]() ID[K] { return ID[K]{value: uuid.NewV7()} }

// Parse reads the wire form and rejects every spelling but the canonical one.
func Parse[K Kind](s string) (ID[K], error) {
	var kind K
	body, ok := strings.CutPrefix(s, kind.Prefix()+"_")
	if !ok || len(body) != bodyLen {
		return ID[K]{}, ErrInvalid
	}
	var parsed ID[K]
	if _, err := crockford.Decode(parsed.value[:], []byte(body)); err != nil {
		return ID[K]{}, ErrInvalid
	}
	if parsed.IsZero() || parsed.String() != s {
		return ID[K]{}, ErrInvalid
	}
	return parsed, nil
}

func (i ID[K]) IsZero() bool { return i.value == uuid.UUID{} }

// Bytes returns the identifier without its kind, for platform tables that
// reference identifiers of several kinds.
func (i ID[K]) Bytes() [16]byte { return i.value }

func (i ID[K]) String() string {
	var kind K
	return kind.Prefix() + "_" + crockford.EncodeToString(i.value[:])
}

func (i ID[K]) MarshalText() ([]byte, error) { return []byte(i.String()), nil }

func (i *ID[K]) UnmarshalText(text []byte) error {
	parsed, err := Parse[K](string(text))
	if err != nil {
		return err
	}
	*i = parsed
	return nil
}

// UUIDValue implements pgtype.UUIDValuer. The zero ID is written as NULL, so a
// NOT NULL column rejects an identifier that was never set.
func (i ID[K]) UUIDValue() (pgtype.UUID, error) {
	return pgtype.UUID{Bytes: i.value, Valid: !i.IsZero()}, nil
}

// ScanUUID implements pgtype.UUIDScanner. NULL scans as the zero ID.
func (i *ID[K]) ScanUUID(v pgtype.UUID) error {
	*i = ID[K]{}
	if v.Valid {
		i.value = v.Bytes
	}
	return nil
}
```

Only `id.ID[K]`, `[16]byte` and `pgtype.UUID` are passed to pgx. A bare `uuid.UUID` is not: pgx does not know the standard-library type.

## 10. Kernel: `internal/platform/idempotency`

```go
// file: internal/platform/idempotency/idempotency.go

// Package idempotency makes a state-changing request safe to repeat.
//
// Inside the caller's transaction:
//
//	Begin     locks the key and returns the stored response if the request already ran
//	          and its key has not expired
//	(change)  the caller does the work
//	Complete  stores the response, which commits or rolls back with the change
//
// Two requests with the same key cannot interleave. The second waits on the
// lock, then finds the first one's response.
package idempotency

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/binary"
	"errors"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5"

	"github.com/MichaelSeveen/atlas/internal/platform/pg"
)

var (
	// ErrKeyReused reports a key first used with a different request.
	ErrKeyReused = errors.New("idempotency: key reused with a different request")
	// ErrInProgress reports that a request with the same key is still running.
	ErrInProgress = errors.New("idempotency: request in progress")
)

// Retention is how long a repeat gets the first response, unless Complete is
// given another time. It must stay longer than the longest session, which a
// test in package identity holds: the web app repeats a payment only in the
// session that sent it, and relies on the key outliving that session.
const Retention = 24 * time.Hour

// Key identifies one logical request.
type Key struct {
	Principal [16]byte          // who is asking
	Tenant    [16]byte          // zero when the principal acts outside a tenant
	Operation string            // route pattern, for example "POST /v1/transfers"
	Value     string            // the Idempotency-Key header
	Hash      [sha256.Size]byte // digest of the request path and body
}

// Response is what a repeated request receives.
type Response struct {
	Status int
	Header map[string]string // only headers that must replay, such as Location
	Body   []byte            // JSON
}

// Begin serializes requests that share k until the transaction ends. If the
// request has already completed, and its key has not expired at now, it
// returns the stored response and true. An expired key is a new request.
func Begin(ctx context.Context, tx pgx.Tx, k Key, now time.Time) (Response, bool, error) {
	if _, err := tx.Exec(ctx, `SELECT pg_advisory_xact_lock($1)`, k.lockID()); err != nil {
		if pg.IsLockTimeout(err) {
			return Response{}, false, ErrInProgress
		}
		return Response{}, false, fmt.Errorf("lock idempotency key: %w", err)
	}

	var (
		hash []byte
		resp Response
	)
	err := tx.QueryRow(ctx, `
		SELECT request_hash, response_status, response_header, response_body
		FROM atlas_platform.idempotency_keys
		WHERE principal_id = $1 AND tenant_id = $2 AND operation = $3 AND key = $4
		  AND expires_at > $5`,
		k.Principal, k.Tenant, k.Operation, k.Value, now,
	).Scan(&hash, &resp.Status, &resp.Header, &resp.Body)
	if errors.Is(err, pgx.ErrNoRows) {
		return Response{}, false, nil
	}
	if err != nil {
		return Response{}, false, fmt.Errorf("read idempotency key: %w", err)
	}
	if !bytes.Equal(hash, k.Hash[:]) {
		return Response{}, false, ErrKeyReused
	}
	return resp, true, nil
}

// Complete stores the response for k until now+keep. Call it last, in the
// transaction that made the change, after a Begin that found nothing. It
// replaces an expired key the purge has not removed yet, and nothing else.
func Complete(ctx context.Context, tx pgx.Tx, k Key, resp Response, now time.Time, keep time.Duration) error {
	body := resp.Body
	if body == nil {
		body = []byte{} // a 204 has no body; pgx sends a nil slice as NULL and the column is NOT NULL
	}
	tag, err := tx.Exec(ctx, `
		INSERT INTO atlas_platform.idempotency_keys AS stored
			(principal_id, tenant_id, operation, key, request_hash,
			 response_status, response_header, response_body, created_at, expires_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
		ON CONFLICT ON CONSTRAINT idempotency_keys_pkey DO UPDATE
		SET request_hash = EXCLUDED.request_hash,
		    response_status = EXCLUDED.response_status,
		    response_header = EXCLUDED.response_header,
		    response_body = EXCLUDED.response_body,
		    created_at = EXCLUDED.created_at,
		    expires_at = EXCLUDED.expires_at
		WHERE stored.expires_at <= EXCLUDED.created_at`,
		k.Principal, k.Tenant, k.Operation, k.Value, k.Hash[:],
		resp.Status, resp.Header, body, now, now.Add(keep),
	)
	if err != nil {
		return fmt.Errorf("store idempotent response: %w", err)
	}
	if tag.RowsAffected() != 1 {
		return errors.New("idempotency: Complete called for a key that is still live")
	}
	return nil
}

// lockID folds the key into the 64-bit space of advisory locks. A collision
// only makes two unrelated requests wait for each other.
func (k Key) lockID() int64 {
	h := sha256.New()
	h.Write(k.Principal[:])
	h.Write(k.Tenant[:])
	h.Write([]byte(k.Operation))
	h.Write([]byte{0})
	h.Write([]byte(k.Value))
	return int64(binary.BigEndian.Uint64(h.Sum(nil)))
}
```

The table is in [sql.md](sql.md#idempotency). The HTTP wrapper that calls `Begin` and `Complete` is in [http.md](http.md#commands).

## 11. Kernel: `internal/platform/outbox`

```go
// file: internal/platform/outbox/outbox.go

// Package outbox delivers work that must happen after a transaction commits:
// provider calls, notifications, webhooks. A message is written in the same
// transaction as the change that caused it and is handled at least once.
package outbox

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"runtime/debug"
	"sync"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"go.opentelemetry.io/otel/attribute"
	"go.opentelemetry.io/otel/codes"
	"go.opentelemetry.io/otel/propagation"
	"go.opentelemetry.io/otel/trace"

	"github.com/MichaelSeveen/atlas/internal/platform/logx"
	"github.com/MichaelSeveen/atlas/internal/platform/pg"
)

// Message is one unit of deferred work.
type Message struct {
	ID       [16]byte
	Topic    string // names the handler, for example "transfer.completed"
	Payload  []byte // JSON
	Attempts int

	scope       logx.Scope // of the request that added it; zero when there was none
	traceparent string     // that request's W3C trace context; empty when it had none
}

// Add enqueues a message in the caller's transaction. id is a fresh identifier
// of any kind. The message keeps the request scope and the trace found in ctx,
// so that its handler's log lines and span belong to the request that caused
// them.
func Add(ctx context.Context, tx pgx.Tx, id [16]byte, topic string, payload []byte, now time.Time) error {
	scope, _ := logx.ScopeFrom(ctx)
	carrier := propagation.MapCarrier{}
	propagation.TraceContext{}.Inject(ctx, carrier)
	_, err := tx.Exec(ctx, `
		INSERT INTO atlas_platform.outbox
			(message_id, topic, payload, created_at, available_at, request_id, correlation_id, traceparent)
		VALUES ($1, $2, $3, $4, $4, NULLIF($5, ''), NULLIF($6, ''), NULLIF($7, ''))`,
		id, topic, payload, now, scope.RequestID, scope.CorrelationID, carrier.Get("traceparent"),
	)
	if err != nil {
		return fmt.Errorf("add outbox message %s: %w", topic, err)
	}
	return nil
}

// Handler performs the work for one topic. It runs outside any transaction and
// may run more than once for the same message, so its effect must be keyed by
// Message.ID: an inbox row, a unique business reference, or the provider's own
// idempotency key. Handlers of different messages run at the same time. ctx
// ends shortly before the message's lease does: a handler that is not done by
// then returns the context's error, and the message is tried again.
type Handler func(ctx context.Context, m Message) error

// Worker claims and handles messages until its context ends. It calls Now
// and the handlers from several goroutines at once.
type Worker struct {
	Pool        *pgxpool.Pool
	Handlers    map[string]Handler
	Log         *slog.Logger
	Tracer      trace.Tracer // one span for each message handled
	Now         func() time.Time
	Lease       time.Duration // how long a claimed message stays invisible; its handler gets nine tenths of it
	MaxAttempts int           // after this many failures a message is quarantined
	Idle        time.Duration // pause when there is nothing to do
}

// batch is how many messages one claim takes, and so how many handlers run
// at once.
const batch = 16

// Run handles messages until ctx is cancelled. It returns nil on cancellation.
func (w *Worker) Run(ctx context.Context) error {
	if w.Lease <= 0 || w.Idle <= 0 || w.MaxAttempts <= 0 {
		return errors.New("outbox: Lease, Idle and MaxAttempts must be positive")
	}
	for {
		n, err := w.drain(ctx)
		if ctx.Err() != nil {
			return nil
		}
		if err != nil {
			state, _ := pg.SQLState(err)
			w.Log.ErrorContext(ctx, "outbox claim failed", "error", pg.Redact(err), "sqlstate", state)
		}
		if n == batch {
			continue // more is probably waiting
		}
		select {
		case <-ctx.Done():
			return nil
		case <-time.After(w.Idle):
		}
	}
}

// drain claims one batch and handles it. The batch shares one lease, so its
// handlers run side by side: handled one after another, the last would start
// with most of its lease already spent.
func (w *Worker) drain(ctx context.Context) (int, error) {
	msgs, err := w.claim(ctx)
	if err != nil {
		return 0, err
	}
	var wg sync.WaitGroup
	for _, m := range msgs {
		wg.Go(func() { w.handle(ctx, m) })
	}
	wg.Wait()
	return len(msgs), nil
}

// claim leases a batch. Pushing available_at forward is the lease: if this
// process dies, the messages become visible again when it expires.
func (w *Worker) claim(ctx context.Context) ([]Message, error) {
	now := w.Now()

	// A message that used every attempt without an outcome took its worker
	// down each time, or was never settled. It is not handed out again.
	if _, err := w.Pool.Exec(ctx, `
		UPDATE atlas_platform.outbox
		SET quarantined_at = $1, last_error = 'abandoned: every attempt ended without an outcome'
		WHERE processed_at IS NULL AND quarantined_at IS NULL AND available_at <= $1 AND attempts >= $2`,
		now, w.MaxAttempts,
	); err != nil {
		return nil, fmt.Errorf("quarantine abandoned outbox messages: %w", err)
	}

	rows, err := w.Pool.Query(ctx, `
		WITH due AS (
			SELECT message_id
			FROM atlas_platform.outbox
			WHERE processed_at IS NULL AND quarantined_at IS NULL AND available_at <= $1
			ORDER BY available_at, message_id
			LIMIT $3
			FOR UPDATE SKIP LOCKED
		)
		UPDATE atlas_platform.outbox o
		SET available_at = $2, attempts = o.attempts + 1
		FROM due
		WHERE o.message_id = due.message_id
		RETURNING o.message_id, o.topic, o.payload, o.attempts,
			COALESCE(o.request_id, ''), COALESCE(o.correlation_id, ''), COALESCE(o.traceparent, '')`,
		now, now.Add(w.Lease), batch,
	)
	if err != nil {
		return nil, fmt.Errorf("claim outbox messages: %w", err)
	}
	return pgx.CollectRows(rows, func(row pgx.CollectableRow) (Message, error) {
		var m Message
		err := row.Scan(&m.ID, &m.Topic, &m.Payload, &m.Attempts,
			&m.scope.RequestID, &m.scope.CorrelationID, &m.traceparent)
		return m, err
	})
}

// handle runs one message's handler in a span of its own, under the scope and
// the trace of the request that added the message. A message added outside a
// request has neither: its lines carry no request, and its span starts a trace.
func (w *Worker) handle(ctx context.Context, m Message) {
	if m.scope != (logx.Scope{}) {
		ctx = logx.WithScope(ctx, m.scope)
	}
	ctx = propagation.TraceContext{}.Extract(ctx, propagation.MapCarrier{"traceparent": m.traceparent})
	ctx, span := w.Tracer.Start(ctx, "process "+m.Topic,
		trace.WithSpanKind(trace.SpanKindConsumer),
		trace.WithAttributes(attribute.Int("outbox.attempt", m.Attempts)))
	defer span.End()

	h, ok := w.Handlers[m.Topic]
	if !ok {
		err := fmt.Errorf("no handler for topic %q", m.Topic)
		span.SetStatus(codes.Error, err.Error())
		w.settle(ctx, m, err, true)
		return
	}
	// The handler must be done, and its outcome recorded, before the lease
	// ends: after that another worker may hold the message. The lease began
	// before the claim was sent, so the handler gets nine tenths of it. The
	// outcome is recorded under ctx, which lasts longer.
	leased, cancel := context.WithTimeout(ctx, w.Lease*9/10)
	err := w.invoke(leased, h, m)
	cancel()
	if err != nil {
		span.SetStatus(codes.Error, pg.Redact(err))
	}
	w.settle(ctx, m, err, m.Attempts >= w.MaxAttempts)
}

var errHandlerPanicked = errors.New("handler panicked")

// invoke calls h and turns a panic into a failure, so that one bad message
// cannot stop the worker: it is retried, then quarantined, like any other.
func (w *Worker) invoke(ctx context.Context, h Handler, m Message) (err error) {
	defer func() {
		if r := recover(); r != nil {
			w.Log.ErrorContext(ctx, "outbox handler panicked",
				"topic", m.Topic, "panic", fmt.Sprint(r), "stack", string(debug.Stack()))
			err = errHandlerPanicked
		}
	}()
	return h(ctx, m)
}

// settle records the outcome. If it fails, the lease expires and the message
// is handled again, which handlers must tolerate. Every statement names the
// attempt it settles: when the lease has run out and another worker has
// claimed the message since, this outcome is stale and changes nothing.
func (w *Worker) settle(ctx context.Context, m Message, handleErr error, giveUp bool) {
	now := w.Now()
	var err error
	switch {
	case handleErr == nil:
		// A message handled under its latest claim is processed, even if a
		// worker has since given it up as abandoned: the work was done.
		_, err = w.Pool.Exec(ctx, `
			UPDATE atlas_platform.outbox SET processed_at = $3, quarantined_at = NULL
			WHERE message_id = $1 AND attempts = $2 AND processed_at IS NULL`,
			m.ID, m.Attempts, now)
	case giveUp:
		cause := pg.Redact(handleErr)
		w.Log.ErrorContext(ctx, "outbox message quarantined", "topic", m.Topic, "attempts", m.Attempts, "error", cause)
		_, err = w.Pool.Exec(ctx, `
			UPDATE atlas_platform.outbox SET quarantined_at = $3, last_error = $4
			WHERE message_id = $1 AND attempts = $2 AND processed_at IS NULL AND quarantined_at IS NULL`,
			m.ID, m.Attempts, now, cause)
	default:
		_, err = w.Pool.Exec(ctx, `
			UPDATE atlas_platform.outbox SET available_at = $3, last_error = $4
			WHERE message_id = $1 AND attempts = $2 AND processed_at IS NULL AND quarantined_at IS NULL`,
			m.ID, m.Attempts, now.Add(backoff(m.Attempts)), pg.Redact(handleErr))
	}
	if err != nil {
		state, _ := pg.SQLState(err)
		w.Log.ErrorContext(ctx, "outbox settle failed", "topic", m.Topic, "error", pg.Redact(err), "sqlstate", state)
	}
}

// backoff is 2s, 4s, 8s ... capped at five minutes.
func backoff(attempts int) time.Duration {
	d := time.Second << min(attempts, 9)
	return min(d, 5*time.Minute)
}
```

Handler errors written to `last_error` must not contain secrets or personal data; handlers return sentinel-style messages. The worker removes a PostgreSQL message from what it stores, logs and puts on a span, and nothing else.

A message remembers who caused it. `Add` stores the request identifier, the correlation identifier and the `traceparent` of the context it is called with, and the worker puts them back before it calls the handler. One search by correlation identifier then finds the request's lines and every line its messages wrote, minutes or retries later, and the handler's span is a child of the request's span in the same trace. Only `traceparent` is kept; vendor trace state does not cross the queue. A use case therefore passes the request's context to `Add`, never a fresh one.

## 12. Kernel: `internal/platform/logx`

```go
// file: internal/platform/logx/logx.go

// Package logx configures structured logging and the types that keep secrets
// out of it.
package logx

import (
	"context"
	"io"
	"log/slog"
)

// New returns a JSON logger that stamps every record with the service, its
// version, and the request scope found in the context.
func New(w io.Writer, level slog.Level, service, version string) *slog.Logger {
	h := slog.NewJSONHandler(w, &slog.HandlerOptions{Level: level})
	return slog.New(scoped{h}).With("service", service, "version", version)
}

// Scope is the per-request data every log line carries.
type Scope struct {
	RequestID     string
	CorrelationID string
}

type scopeKey struct{}

// WithScope returns a context whose log records carry s.
func WithScope(ctx context.Context, s Scope) context.Context {
	return context.WithValue(ctx, scopeKey{}, s)
}

// ScopeFrom returns the scope set by WithScope.
func ScopeFrom(ctx context.Context) (Scope, bool) {
	s, ok := ctx.Value(scopeKey{}).(Scope)
	return s, ok
}

type scoped struct{ slog.Handler }

func (h scoped) Handle(ctx context.Context, r slog.Record) error {
	if s, ok := ScopeFrom(ctx); ok {
		r.AddAttrs(slog.String("request_id", s.RequestID), slog.String("correlation_id", s.CorrelationID))
	}
	return h.Handler.Handle(ctx, r)
}

func (h scoped) WithAttrs(attrs []slog.Attr) slog.Handler { return scoped{h.Handler.WithAttrs(attrs)} }
func (h scoped) WithGroup(name string) slog.Handler       { return scoped{h.Handler.WithGroup(name)} }

// Secret is a value that must never be printed. Read it with Reveal at the
// single point where the value is needed. The value sits behind a pointer
// because fmt cannot call a method on an unexported struct field and prints
// what it finds there: for a pointer that is an address, for a string it
// would be the secret. For the same reason two Secrets are never ==: compare
// what Reveal returns, in constant time.
type Secret struct{ value *string }

const redacted = "[redacted]"

// NewSecret wraps value.
func NewSecret(value string) Secret { return Secret{value: &value} }

func (Secret) String() string               { return redacted }
func (Secret) GoString() string             { return redacted }
func (Secret) LogValue() slog.Value         { return slog.StringValue(redacted) }
func (Secret) MarshalText() ([]byte, error) { return []byte(redacted), nil }

// Reveal returns the value. The zero Secret holds "".
func (s Secret) Reveal() string {
	if s.value == nil {
		return ""
	}
	return *s.value
}
```

Always call `Log.ErrorContext(ctx, …)` / `InfoContext`, never the context-free forms, or the request scope is lost.

## 13. Shape of a module

The example is a shape to copy, not a file to create: a state-changing use case on an aggregate that keeps its own status and version. What a real module holds is decided by its work package.

```go
// file: (illustrative) internal/wallet/freeze.go
package wallet

// Service holds what wallet use cases depend on. It holds no pool: callers
// supply the transaction.
type Service struct {
	now   func() time.Time
	authz *identity.Authorizer
}

func New(now func() time.Time, authz *identity.Authorizer) *Service {
	return &Service{now: now, authz: authz}
}

var (
	ErrNotFound     = errors.New("wallet: not found")
	ErrNotActive    = errors.New("wallet: not active")
	ErrStaleVersion = errors.New("wallet: stale version")
)

// FreezeWallet is the input to Freeze.
type FreezeWallet struct {
	WalletID        ID
	ExpectedVersion int64
	Reason          FreezeReason
}

// Freeze stops new outgoing activity on a wallet. Incoming credits continue.
func (s *Service) Freeze(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd FreezeWallet) (Wallet, error) {
	w, err := lockWallet(ctx, tx, cmd.WalletID)
	if errors.Is(err, ErrNotFound) {
		// Absence is refused exactly as another tenant's wallet would be.
		return Wallet{}, s.authz.Missing(ctx, tx, actor, identity.WalletFreeze,
			identity.Resource{Type: "wallet", ID: cmd.WalletID.Bytes()})
	}
	if err != nil {
		return Wallet{}, err
	}
	allowed, err := s.authz.Require(ctx, tx, actor, identity.WalletFreeze, w.resource())
	if err != nil {
		return Wallet{}, err
	}
	if w.Version != cmd.ExpectedVersion {
		return Wallet{}, allowed.Refuse(ErrStaleVersion)
	}
	if w.Status != StatusActive {
		return Wallet{}, allowed.Refuse(ErrNotActive)
	}

	w.Status, w.Version, w.UpdatedAt = StatusRestricted, w.Version+1, s.now()
	if err := saveStatus(ctx, tx, w); err != nil {
		return Wallet{}, err
	}
	// The audit row is written from the decision, so what is recorded is
	// exactly what was authorized: this actor, this permission, this resource.
	if err := allowed.Audit(ctx, tx, w.UpdatedAt); err != nil {
		return Wallet{}, err
	}
	return w, nil
}

func lockWallet(ctx context.Context, tx pgx.Tx, id ID) (Wallet, error) {
	row := tx.QueryRow(ctx, `
		SELECT wallet_id, owner_id, account_id, currency, status, version, created_at, updated_at
		FROM atlas_wallet.wallets
		WHERE wallet_id = $1
		FOR NO KEY UPDATE`, id)
	w, err := scanWallet(row)
	if errors.Is(err, pgx.ErrNoRows) {
		return Wallet{}, ErrNotFound
	}
	if err != nil {
		return Wallet{}, fmt.Errorf("lock wallet: %w", err)
	}
	return w, nil
}

// scanWallet reads one row in the column order used by every wallet query.
func scanWallet(row pgx.Row) (Wallet, error) {
	var w Wallet
	err := row.Scan(&w.ID, &w.OwnerID, &w.AccountID, &w.Currency, &w.Status, &w.Version, &w.CreatedAt, &w.UpdatedAt)
	return w, err
}

func saveStatus(ctx context.Context, tx pgx.Tx, w Wallet) error {
	tag, err := tx.Exec(ctx, `
		UPDATE atlas_wallet.wallets
		SET status = $2, version = $3, updated_at = $4
		WHERE wallet_id = $1 AND version = $3 - 1`,
		w.ID, w.Status, w.Version, w.UpdatedAt)
	if err != nil {
		return fmt.Errorf("save wallet status: %w", err)
	}
	if tag.RowsAffected() != 1 {
		return ErrStaleVersion
	}
	return nil
}
```

What this shape rules out, by construction:

| Removed | Because |
|---|---|
| Repository interfaces and their fakes | SQL is called directly; tests use PostgreSQL |
| `Store`, `Repository`, `Runtime`, `application` layers | one function loads, one saves |
| Cookie or header parameters in a service | the handler has already produced an `Actor` |
| A transaction manager | the caller passes `pgx.Tx` |
| Per-layer copies of the same struct | `Wallet` is the row, the domain value and the result |

## 14. Before you write a line

Ask of every type, function, parameter and file: **who calls this today?** If the answer is "a later work package", do not write it now.
