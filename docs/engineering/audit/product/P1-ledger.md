# P1 · Ledger

The ledger is the product. Everything before it exists so that this package can be written once and trusted; everything after it is a caller.

P1 delivers accounts, balanced immutable journals, balances that cannot overdraw, reversal, and a verifier that recomputes every balance from the postings. It ships no HTTP operation and no screen: its callers arrive in [P2](P2-wallets.md) and [P3](P3-transfers.md).

The SQL is in [ledger_draft.sql](ledger_draft.sql), Part A. **It has been run, unchanged, on PostgreSQL 18.4, and the Go of section 3 has been run against it.** Section 5 says what that showed, and names the two checks that are still P1's to make. Copy the SQL; do not redesign it. If a server ever disagrees with the draft, keep the behaviour described here, change the SQL, and say so in the pull request.

**Needs** D-02 (ledger first), D-05 (invariants in the database), D-14 (account shape); R1 complete; R2-1 `pg`, R2-2 runner and `pgtest`, R2-3 identifiers, R2-4 configuration, R2-5 `logx` and telemetry, R2-9 money. It does not need R3, R4 or R5 and can run beside them.

Three slices, one pull request each: **P1-1** accounts and posting, **P1-2** reversal, **P1-3** verification.

---

## 1. Requirements

| Requirement | Met by | Proven by |
|---|---|---|
| LED-001 accounts only from templates | `open_account` copies class, side and overdraft policy from `account_templates`; no role can insert an account | P1-1 tests 1, 4 |
| LED-002 account identity immutable | trigger `accounts_identity_immutable` (stricter than asked: from creation, not from first posting) | P1-1 test 3 |
| LED-003 frozen accounts reject postings, except corrections | `_post` step 4; `journal_types.posts_to_frozen` | P1-1 test 14, P1-2 test 6 |
| LED-010 what a posting carries | parameters of `post_journal`; idempotency is the business reference | P1-1 tests 5, 7 |
| LED-011 at least two positive lines | `_post` step 1; `postings_amount_minor_check` | P1-1 test 16 |
| LED-012 debits equal credits per currency | `_post` step 1; one currency per journal; `verify` | P1-1 test 16, P1-3 tests 2, 6 |
| LED-013 posting currency is the account's | foreign key `postings_account_id_currency_fkey` | P1-1 test 16 |
| LED-014 posted rows immutable to application roles | no write grant to any role; triggers refuse even the owner | P1-1 tests 1, 3 |
| LED-015 journal and balances commit together | one function, one statement writes both | P1-1 tests 12, 13 |
| LED-016 no duplicate economic effect | unique `(journal_type, reference_type, reference_id)`, read under lock | P1-1 tests 7, 8 |
| LED-017 callers cannot choose accounts and sides freely | Go: only typed methods build a journal. Database: `journal_legs` limits each type to its legs, `journal_types.posted_by` limits each type to its roles | P1-1 tests 15, 16 |
| LED-018 metadata allow-listed and free of sensitive data | by construction: a journal has no free-form field | schema |
| LED-020 reversal is a new, linked, inverted journal | `reverse_journal` | P1-2 tests 1, 7 |
| LED-021 reversed at most once | unique `reversal_of`; a reversal cannot be reversed | P1-2 tests 2, 3, 4 |
| LED-030 balances updated in the posting transaction | `_post` step 6 | P1-1 tests 5, 6 |
| LED-031 projection carries sequence and version | `balances.posting_seq`, `balances.version`; gap-free `postings.account_seq` | P1-1 tests 6, 20 |
| LED-032 independent rebuild | `verify` derives totals, sequence and running balance from postings alone | P1-3 tests 1, 2, 6 |
| LED-033 a variance blocks money movement | `verify` freezes the accounts; a metric and a runbook raise the incident | P1-3 test 3 |
| LED-050 no cross-currency equality | a journal has one currency | P1-1 test 16 |

**Not in P1, and why**

| Requirement | Where it goes |
|---|---|
| LED-004 closing an account | with wallet closure, when an operation asks for it (P6) |
| LED-022 reversal validates permission, approval, lifecycle | the use case that calls `Reverse` (P6); the ledger only guarantees the accounting |
| LED-023, LED-040…043 accounting periods | deferred: no reporting period exists in the product yet. `effective_at` is recorded so periods can be added without rewriting history |
| LED-034 signed verification report | P7, with the rest of the release evidence |
| LED-051…053 exchange | deferred until a product needs two currencies in one operation |
| The ledger events of `EVENT_CATALOG.md` (`ledger.journal.posted.v1`, `ledger.journal.reversed.v1`, `ledger.verification.failed.v1`) | nothing consumes them. Each is written to the outbox, in the transaction that posts, by the package that adds its first consumer; journals posted before then are not announced afterwards ([PLAN-PRODUCT](../PLAN-PRODUCT.md) §2, rule 10). Until then a failed verification is noticed through the worker's log line and metrics (P3-4) |

PRD "tests most agents will skip" for the ledger: 1–12, 14–17 and 19 are named tests below. 13 and 22 need periods; 18 is the HTTP decoder's job (R3-2); 20 needs exchange; 21 goes with LED-034; 23 is a drill step in P4, when the first outbox consumer exists.

---

## 2. Design

### What is stored

| Table | One row is | Written by |
|---|---|---|
| `account_templates` | a kind of account: class, normal side, whether it may go negative, whether it belongs to an owner | migrations |
| `journal_types` | a kind of journal: whether it may post to a frozen account, which login roles may post it | migrations |
| `journal_legs` | "a journal of this type may debit (or credit) an account of this code" | migrations |
| `accounts` | one account. Identity never changes; only `status` does | `open_account`, `verify` |
| `balances` | the account's position and its mutex | `open_account`, `_post`, hold functions (P4-1) |
| `journals` | one posted business event | `_post` |
| `postings` | one line of a journal, with the account's sequence number and balance after it | `_post` |
| `verification_runs`, `verification_variances` | what a verification found | `verify` |

An account has no tenant, name or wallet column (D-14). `owner_id` is the identifier of whatever the account is kept for; the wallet module knows what that is. A journal has no description or metadata: the business object it references holds those, where they can be corrected and erased.

### What enforces each invariant

| Invariant | First line | Backstop that holds if the first line has a bug |
|---|---|---|
| Only ledger functions write | no `INSERT`/`UPDATE`/`DELETE` grant to any role; tables owned by a role nobody logs in as | the migration role must `SET ROLE` deliberately; `TestLedgerObjectsBelongToTheLedgerOwner` |
| Posted rows never change | no grants | triggers on `journals` and `postings` refuse `UPDATE`, `DELETE`, `TRUNCATE` for every role |
| A journal balances | `_post` step 1 | `verify` |
| No overdraft | `_post` step 5, under row locks | `CHECK balances_available_check` |
| The balance is the sum of postings | one statement updates the balance and inserts the postings from its `RETURNING` | `CHECK balances_balance_minor_check`; `verify` |
| A posting's currency is its account's | `_post` step 4 | composite foreign key |
| One journal per business event | read under lock in `_post` step 3 | unique constraint |
| Reversed at most once | same, with the original as the reference | unique `reversal_of` |
| Money is created only by the worker | `journal_types.posted_by` checked against `session_user` | function `EXECUTE` grants |
| The overdraft rule cannot be switched off for an account | `open_account` copies it from the template | composite foreign key from `balances` to `accounts`; identity trigger on `accounts` |

### Lock order

Every writer locks `balances` rows `FOR NO KEY UPDATE` in ascending `account_id`, in one statement, before it reads anything it will rely on. Hold functions (P4-1) lock the hold row after the balance rows. Nothing locks in any other order, so two writers that share accounts queue and cannot deadlock. This is the ledger's part of the global order in `go.md` G-29: a transaction makes one ledger write call.

The statements run at READ COMMITTED. Inside a function each statement takes a new snapshot, so what is read after the locks is what the previous holder committed.

### Refusals and errors

A ledger function answers one row. `o_outcome` is `'posted'` or `'duplicate'` on success; a refusal the caller must handle is another value (`'insufficient_funds'`, `'account_not_active'`), and when it is returned nothing has changed and the transaction is still usable. An exception (SQLSTATE class `AL`, or `42501`) means the calling code is wrong; it aborts the transaction and surfaces as a 500.

`'duplicate'` is success. The same business reference posted twice is the same journal, returned twice. It must be the same journal: a reference that comes back with another account, side, amount or currency raises `AL007`, because answering `'duplicate'` would tell the caller that money moved which never did.

### What is deliberately absent

- **No currency table.** `internal/platform/money` lists the currencies; a test checks that every one has a settlement account.
- **No fee account, no fee leg.** They arrive with the first fee (P4).
- **No tuning.** No `fillfactor`, no partitioning, no extra index. P7 measures first.

---

## 3. The Go package

`internal/ledger` is one package that imports only `internal/platform/*`. The module allow-list entry is `ledger: {}`.

| File | Holds |
|---|---|
| `ledger.go` | package comment, identifier kinds, errors, `Ledger`, `Open` |
| `account.go` | `OpenWalletAccount`, `Balance`, `Balances` |
| `post.go` | `line`, `journal`, `(*Ledger).post`, `refusal` |
| `template.go` | `Deposit`, `Transfer` and their posting methods |
| `reversal.go` | `Reversal`, `(*Ledger).Reverse` (P1-2) |
| `verify.go` | `Report`, `Variance`, `Verify` (P1-3) |

Write these as given. Everything not shown follows `go.md`.

```go
// file: internal/ledger/ledger.go

// Package ledger keeps double-entry accounts. Money moves only when a typed
// method of Ledger posts a balanced journal; the functions in the atlas_ledger
// schema refuse anything else, whichever role asks.
package ledger

type (
	accountKind struct{}
	journalKind struct{}
)

func (accountKind) Prefix() string { return "acc" }
func (journalKind) Prefix() string { return "jrn" }

type (
	// AccountID identifies a ledger account.
	AccountID = id.ID[accountKind]
	// JournalID identifies a posted journal.
	JournalID = id.ID[journalKind]
)

var (
	// ErrInsufficientFunds reports that a posting would take an account below
	// zero available.
	ErrInsufficientFunds = errors.New("ledger: insufficient available funds")
	// ErrAccountNotActive reports a posting to a frozen or closed account.
	ErrAccountNotActive = errors.New("ledger: account not active")
	// ErrInvalidAmount reports an amount that is not positive or exceeds MaxLineMinor.
	ErrInvalidAmount = errors.New("ledger: invalid amount")
)

// MaxLineMinor is the most one posting line may move, in minor units.
const MaxLineMinor = 1_000_000_000_000_000

// Ledger posts journals. It holds the platform accounts, which a migration
// creates and nothing changes.
type Ledger struct {
	receivable map[money.Currency]AccountID
	journals   metric.Int64Counter
}

const selectReceivables = `
	SELECT currency, account_id
	FROM atlas_ledger.accounts
	WHERE code = 'provider_receivable' AND owner_id IS NULL`

// Open reads the platform accounts. It fails when a supported currency has none.
func Open(ctx context.Context, db pg.DB, meter metric.Meter) (*Ledger, error) {
	journals, err := meter.Int64Counter("atlas.ledger.journals",
		metric.WithDescription("Posting attempts by journal type and outcome."))
	if err != nil {
		return nil, fmt.Errorf("open ledger: %w", err)
	}
	rows, err := db.Query(ctx, selectReceivables)
	if err != nil {
		return nil, fmt.Errorf("open ledger: %w", err)
	}
	receivables := make(map[money.Currency]AccountID)
	var (
		currency money.Currency
		account  AccountID
	)
	if _, err := pgx.ForEachRow(rows, []any{&currency, &account}, func() error {
		receivables[currency] = account
		return nil
	}); err != nil {
		return nil, fmt.Errorf("open ledger: %w", err)
	}
	for _, c := range money.SupportedCurrencies() {
		if _, ok := receivables[c]; !ok {
			return nil, fmt.Errorf("open ledger: no provider receivable account for %s", c.Code())
		}
	}
	return &Ledger{receivable: receivables, journals: journals}, nil
}
```

```go
// file: internal/ledger/post.go

type side string

const (
	debit  side = "debit"
	credit side = "credit"
)

// line is one posting of a journal.
type line struct {
	account AccountID
	side    side
	minor   int64
}

// journal is what post_journal needs. Only the typed methods in template.go
// build one, so no caller chooses accounts and sides freely.
type journal struct {
	kind      string // a row of atlas_ledger.journal_types
	refType   string
	refID     [16]byte
	currency  money.Currency
	effective time.Time
	at        time.Time
	actor     [16]byte // zero when the system acted
	lines     []line
}

// The zero actor and an empty correlation identifier are stored as NULL.
const postJournal = `
	SELECT o_outcome, o_journal_id
	FROM atlas_ledger.post_journal(
		$1, $2, $3, $4, $5, $6, $7,
		NULLIF($8, '00000000-0000-0000-0000-000000000000'::uuid), NULLIF($9, ''),
		$10, $11, $12)`

func (l *Ledger) post(ctx context.Context, tx pgx.Tx, j journal) (JournalID, error) {
	accounts := make([]AccountID, len(j.lines))
	sides := make([]string, len(j.lines))
	amounts := make([]int64, len(j.lines))
	for i, ln := range j.lines {
		accounts[i], sides[i], amounts[i] = ln.account, string(ln.side), ln.minor
	}
	scope, _ := logx.ScopeFrom(ctx)

	var (
		outcome string
		posted  JournalID
	)
	err := tx.QueryRow(ctx, postJournal,
		id.New[journalKind](), j.kind, j.refType, j.refID, j.currency, j.effective, j.at,
		j.actor, scope.CorrelationID, accounts, sides, amounts,
	).Scan(&outcome, &posted)
	if err != nil {
		return JournalID{}, fmt.Errorf("post %s journal: %w", j.kind, err)
	}
	l.journals.Add(ctx, 1, metric.WithAttributes(
		attribute.String("type", j.kind), attribute.String("outcome", outcome)))
	if err := refusal(outcome); err != nil {
		return JournalID{}, err
	}
	return posted, nil
}

// refusal turns the outcome of a ledger function into an error. "duplicate"
// is success: the same business event is the same journal.
func refusal(outcome string) error {
	switch outcome {
	case "posted", "duplicate":
		return nil
	case "insufficient_funds":
		return ErrInsufficientFunds
	case "account_not_active":
		return ErrAccountNotActive
	default:
		return fmt.Errorf("ledger: unexpected outcome %q", outcome)
	}
}
```

```go
// file: internal/ledger/template.go

// Deposit is money the provider took in for a wallet account. The provider
// owes it to Atlas until a settlement moves it to the bank (P5).
type Deposit struct {
	Reference [16]byte // the deposit this journal records
	Account   AccountID
	Amount    money.Amount
	Effective time.Time // the provider's value date; never after At
	Actor     [16]byte
	At        time.Time
}

// PostDeposit credits the account and debits the provider receivable. Only the
// worker's database role may post a deposit; the database refuses any other.
func (l *Ledger) PostDeposit(ctx context.Context, tx pgx.Tx, d Deposit) (JournalID, error) {
	if err := checkAmount(d.Amount); err != nil {
		return JournalID{}, err
	}
	return l.post(ctx, tx, journal{
		kind: "deposit", refType: "deposit", refID: d.Reference,
		currency: d.Amount.Currency(), effective: d.Effective, at: d.At, actor: d.Actor,
		lines: []line{
			{l.receivable[d.Amount.Currency()], debit, d.Amount.MinorUnits()},
			{d.Account, credit, d.Amount.MinorUnits()},
		},
	})
}

// Transfer moves money from one wallet account to another.
type Transfer struct {
	Reference [16]byte // the transfer this journal records
	From, To  AccountID
	Amount    money.Amount
	Actor     [16]byte
	At        time.Time
}

// PostTransfer debits From and credits To. Posting the same Reference again
// changes nothing and returns the first journal.
func (l *Ledger) PostTransfer(ctx context.Context, tx pgx.Tx, t Transfer) (JournalID, error) {
	if err := checkAmount(t.Amount); err != nil {
		return JournalID{}, err
	}
	return l.post(ctx, tx, journal{
		kind: "transfer", refType: "transfer", refID: t.Reference,
		currency: t.Amount.Currency(), effective: t.At, at: t.At, actor: t.Actor,
		lines: []line{
			{t.From, debit, t.Amount.MinorUnits()},
			{t.To, credit, t.Amount.MinorUnits()},
		},
	})
}

func checkAmount(a money.Amount) error {
	if a.MinorUnits() <= 0 || a.MinorUnits() > MaxLineMinor {
		return ErrInvalidAmount
	}
	return nil
}
```

```go
// file: internal/ledger/account.go

const openWalletAccount = `SELECT o_account_id FROM atlas_ledger.open_account($1, 'wallet', $2, $3, $4)`

// OpenWalletAccount opens the wallet account of owner in currency, or returns
// the one that already exists.
func OpenWalletAccount(ctx context.Context, tx pgx.Tx, owner [16]byte, currency money.Currency, at time.Time) (AccountID, error) {
	var account AccountID
	err := tx.QueryRow(ctx, openWalletAccount, id.New[accountKind](), currency, owner, at).Scan(&account)
	if err != nil {
		return AccountID{}, fmt.Errorf("open wallet account: %w", err)
	}
	return account, nil
}

// Status says whether an account accepts postings.
type Status string

const (
	Active Status = "active"
	Frozen Status = "frozen" // verification found a variance; only corrections post
	Closed Status = "closed"
)

// Balance is the position of one account.
type Balance struct {
	Account   AccountID
	Status    Status
	Posted    money.Amount // in the account's normal direction
	Held      money.Amount // reserved by active holds
	Available money.Amount // Posted less Held
	Version   int64        // increases with every change to Posted or Held
	UpdatedAt time.Time
}

const selectBalances = `
	SELECT b.account_id, a.status, a.currency, b.balance_minor, b.held_minor, b.version, b.updated_at
	FROM atlas_ledger.balances b
	JOIN atlas_ledger.accounts a ON a.account_id = b.account_id
	WHERE b.account_id = ANY($1)
	ORDER BY b.account_id`

// Balances returns the position of each account, in identifier order. An
// account that does not exist is absent from the result.
func Balances(ctx context.Context, db pg.DB, accounts ...AccountID) ([]Balance, error)
```

`Balances` scans with one `scanBalance(row pgx.Row) (Balance, error)` that builds the three amounts with `money.New` and `Amount.Subtract`.

The first HTTP caller (P3-1) maps these errors in `cmd/api/internal/server/errors.go`. `ErrAccountNotActive` does not say which account refused; the calling use case decides what its caller may be told. P1 adds no mapping.

---

## 4. Work packages

P1-1, P1-2 and P1-3 below, in that order.

## P1-1 · Accounts and posting

**Goal** Two wallet accounts can be opened, funded and moved between, and no role, bug or race can make the books disagree with themselves.

**Requirements** LED-001, 002, 003, 010–018, 030, 031, 050.

**Read first** `sql.md` §1, §2, §4; `go.md` G-1…G-8, G-14…G-30, §8, §9; `testing.md` §1, §3, §4; [ledger_draft.sql](ledger_draft.sql) Part A in full; this file §2 and §3.

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_ledger.sql` | Part A of the draft, without the `'reversal'` row, `reverse_journal`, the two verification tables and `verify`. `NNNN` is the next free number on `main` when the pull request opens. |
| `internal/ledger/ledger.go`, `account.go`, `post.go`, `template.go` | §3 |
| `internal/ledger/*_test.go` | the tests below |

**Modify**

- `db/roles.sql`: the first two prerequisite statements at the top of the draft, the role and its membership.
- `db/database.sql`: the third, `ALTER DEFAULT PRIVILEGES`. PostgreSQL keeps default privileges with the database they were set in, and this is the file that `dbctl bootstrap` and `pgtest` run in every database before its migrations (R2-2).
- `internal/layout_test.go`: add `ledger: {}` to the module allow-list.
- `db/db_test.go`:
  - `TestRolePrivileges` gains the ledger rows: `atlas_api`, `atlas_worker` and `atlas_reporting_read` hold `SELECT` and nothing else on every `atlas_ledger` table; `atlas_api` and `atlas_worker` hold `EXECUTE` on `open_account` and `post_journal`; no role but the owner holds `EXECUTE` on `_post` or on a trigger function.
  - `TestSchemaConventions`: (a) the trigger rule becomes "the only triggers are these six, all in `atlas_ledger`", listing them by name; (b) add "no PL/pgSQL function exists outside `atlas_ledger`"; (c) the foreign-key rule becomes "every foreign key has an index whose leading columns are the referencing columns, or, when its first column is the referenced table's whole primary key, an index that starts with that column".

**Tests first** All in `internal/ledger`. Arrange as the admin pool where a state cannot be produced otherwise; act as `atlas_api` unless the test says worker. Amounts are literals.

1. `TestApplicationRolesCannotWriteLedgerTables` — for `atlas_api` and `atlas_worker`, on every ledger table: `INSERT`, `UPDATE`, `DELETE`, `TRUNCATE` each fail with SQLSTATE `42501`; so do `SELECT atlas_ledger._post(…)`, `SELECT atlas_ledger._same_journal(…)`, and `open_account` for a template without an owner (`provider_receivable`): an application role cannot create a platform account.
2. `TestLedgerObjectsBelongToTheLedgerOwner` — every table and function in `atlas_ledger` is owned by `atlas_ledger_owner`; that role cannot log in; `atlas_migration`'s membership has `inherit_option = false` and `set_option = true`.
3. `TestPostedRowsCannotChangeEvenForTheOwner` — after `SET ROLE atlas_ledger_owner`: `UPDATE` and `DELETE` on `journals` and on `postings`, and `TRUNCATE atlas_ledger.postings`, fail with `AL005`; `TRUNCATE atlas_ledger.journals` fails with `0A000`, because PostgreSQL refuses to truncate a table that other tables reference before it runs any trigger. The trigger on `journals` is proved as the admin, who passes every privilege check: `TRUNCATE atlas_ledger.journals CASCADE` fails with `AL005` and a message that names `journals`. With `CASCADE` PostgreSQL adds the referencing tables itself, whichever exist by then (P3-1 adds `transfers`), and fires the truncate triggers in the order of that list, the named table first; changing an account's `currency`, `normal_side`, `allow_negative` or `owner_id` fails with `AL005`; deleting an account fails with `AL005`; changing its `status` succeeds.
4. `TestOpenWalletAccountIsIdempotent` — twice for one owner and currency returns one identifier and leaves one `accounts` and one `balances` row; eight goroutines at once do the same.
5. `TestDepositCreditsTheWalletAndDebitsTheReceivable` (worker) — deposit `250000` NGN: wallet posted `250000`, available `250000`; provider receivable up by `250000`; two postings with `account_seq` 1 on the wallet and the expected `balance_after_minor`; the journal row has type `deposit`, the reference, both times, `actor_id` NULL and the correlation identifier from the context scope.
6. `TestTransferMovesMoneyBetweenWallets` — after a deposit of `1000`, transfer `400`: balances `600` and `400`; sender `account_seq` 2 with `balance_after_minor` `600`; each touched `balances.version` rose by exactly one.
7. `TestPostingTheSameReferenceTwicePostsOnce` — the second call returns the first `JournalID`; one journal row; balances unchanged.
8. `TestSameReferencePostedConcurrentlyPostsOnce` — eight goroutines, one reference: all return one identifier; one journal. `TestSameReferenceWithOtherContentIsAnError` — after a deposit, the same reference with another amount, with another wallet, and with a third line: each fails with SQLSTATE `AL007` and posts nothing; the first call repeated exactly still answers with the first journal.
9. `TestTransferWithoutFundsIsRefused` — `ErrInsufficientFunds`; no row written; versions unchanged; a further statement in the same transaction succeeds.
10. `TestConcurrentDebitsNeverOverdraw` — balance `100`, twenty concurrent transfers of `10` to twenty different accounts: exactly ten succeed, ten return `ErrInsufficientFunds`, balance `0`.
11. `TestOppositeTransfersDoNotDeadlockConcurrently` — fifty A→B and fifty B→A across eight workers, each in a plain `Begin`/`Commit` (not `pg.InTx`, so a deadlock cannot hide behind a retry): every one commits; final balances are the literals the arithmetic gives.
12. `TestRolledBackPostLeavesNothing` — post, roll back: no journal, no posting, balances and versions as before.
13. `TestRetriedTransactionPostsOnce` — inside `pg.InTx`, post and then fail the first attempt with a retryable error: one journal after the retry.
14. `TestPostingToAFrozenOrClosedAccountIsRefused` — for each status and for the account on either side: `ErrAccountNotActive`, nothing written; `Balances` reports the status of each.
15. `TestOnlyTheWorkerRoleMayPostADeposit` — `PostDeposit` as `atlas_api` fails with SQLSTATE `42501` and writes nothing; as `atlas_worker` it posts.
16. `TestDatabaseRefusesMalformedJournals` — calling `atlas_ledger.post_journal` directly as `atlas_api`, one row per case with its SQLSTATE, each leaving no row: one line (`AL001`); arrays of different lengths (`AL001`); a NULL element (`AL001`); zero, negative and above-maximum amount (`AL001`); the same account twice (`AL001`); effective time after posting time (`AL001`); type `reversal` (`AL001`); debits not equal to credits (`AL004`); unknown account (`AL002`); unknown type (`AL002`); a transfer that debits the settlement bank (`AL003`); an NGN wallet to a USD wallet (`AL006`).
17. `TestBalanceConstraintsRefuseInconsistentRows` — as the owner, updating a balance row so that available would be negative fails with `23514` on `balances_available_check`; changing `balance_minor` alone fails on `balances_balance_minor_check`; changing `allow_negative` alone fails on the foreign key.
18. `TestAmountsUpToTheMaximumPostWithoutOverflow` — `MaxLineMinor` posts; one more is `ErrInvalidAmount`; with a balance row arranged just below the top of `bigint`, a further deposit fails with `22003` and changes nothing.
19. `TestEffectiveTimeMayPrecedePostingTime` — a deposit effective `2026-12-31T23:59:59.999Z` posted `2027-01-01T00:00:00.001Z` stores both exactly; effective after posted is an error and posts nothing.
20. `TestSequenceOrdersEntriesWithEqualTimestamps` — three transfers with one `At`: the sender's `account_seq` is 2, 3, 4 in commit order.
21. `TestProviderReceivableExistsForEverySupportedCurrency` — `Open` succeeds and the currencies it found equal `money.SupportedCurrencies()`.
22. `BenchmarkPostTransfer` and `BenchmarkPostTransferParallel` (disjoint pairs; then every transfer sharing one account). Not gated. Paste the output into the pull request: it is the first measurement of the hot-row cost.

**Steps**

1. Start the test database. Read §5: it says what is already known of the draft on a real server, and which two checks are this package's.
2. Write tests 1–3 and the `db_test.go` changes; add the roles and the migration; make them pass.
3. Write tests 4–21 in order, adding Go only as each one demands it.
4. Run every concurrency test twenty times: `task test:db:repeat PKG=./internal/ledger RUN='Concurrently|Overdraw'`. A plain `go test -count=20` skips every database test and reports success.
5. Write ADR 0019.

**Accept** `task check`; `task test:db`; `task test:db:repeat PKG=./internal/ledger RUN='Concurrently|Overdraw'`; `task db:drill`.

**Do not** add an HTTP route, a wallet table, a fee, a hold, a metadata column, a currency table, an index the draft does not have, or an exported function that takes accounts and sides. Do not grant any write privilege on a ledger table to make a test easier.

**Commit** `ledger: balanced, immutable posting enforced by the database`

---

## P1-2 · Reversal

**Goal** A posted journal can be undone exactly once, by a new journal, and only when the money is still there.

**Requirements** LED-003 (correction path), LED-020, LED-021.

**Needs** P1-1.

**Create** `db/migrations/NNNN_ledger_reversal.sql` (the `'reversal'` row and `reverse_journal`, with its `REVOKE` and `GRANT`); `internal/ledger/reversal.go`:

```go
// Reversal asks for a posted journal to be undone.
type Reversal struct {
	Journal JournalID
	Actor   [16]byte
	At      time.Time
}

// Reverse posts the mirror image of r.Journal. A journal is reversed at most
// once: asking again returns the first reversal. It returns
// ErrInsufficientFunds when an account can no longer give the money back.
func (l *Ledger) Reverse(ctx context.Context, tx pgx.Tx, r Reversal) (JournalID, error)
```

**Modify** `db/db_test.go` `TestRolePrivileges`: `EXECUTE` on `reverse_journal` for `atlas_worker`, and none for `atlas_api`. Reversal takes money back, deposits included, and no API use case needs it before P6; that package grants it and adds `atlas_api` to the journal type's row. The tests of this slice post and reverse as the worker.

**Tests first**

1. `TestReverseRestoresBothBalances` — deposit `1000`, transfer `400`, reverse the transfer: `1000` and `0`; five postings on the two wallets (three and two); versions rose by one each.
2. `TestReversingTwiceReturnsTheFirstReversal`.
3. `TestConcurrentReversalsPostOnce` — eight goroutines.
4. `TestAReversalCannotBeReversed` — SQLSTATE `AL001`; nothing written.
5. `TestReversalIsRefusedWhenTheRecipientSpentTheMoney` — recipient has moved the `400` on: `ErrInsufficientFunds`; no balance goes negative; nothing written.
6. `TestReversalPostsToAFrozenAccountButNotAClosedOne`.
7. `TestReversalLinksToItsOriginal` — type `reversal`, `reversal_of` and the reference are the original journal, every line mirrored.
8. `TestApplicationRolesCannotPostAReversalDirectly` — `post_journal` with type `reversal`: `AL001`. `TestTheAPIRoleCannotReverse` — `reverse_journal` as `atlas_api`: `42501`.

**Accept** `task check`, `task test:db`, `task db:drill`.

**Do not** add partial reversal, a reason column, an approval check or an endpoint. Who may reverse, and why, belongs to the use case that calls this (P6).

**Commit** `ledger: reversal as a linked, once-only journal`

---

## P1-3 · Verification

**Goal** The books can be recomputed from the postings at any time, by something that shares no code with posting, and a disagreement stops the accounts involved.

**Requirements** LED-032, LED-033; LED-012, 015, 016 re-proven from outside.

**Needs** P1-2.

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_ledger_verification.sql` | the two verification tables, their grants, `verify` and its `REVOKE`/`GRANT` |
| `internal/ledger/verify.go` | below |
| `internal/ledger/model_test.go` | the model and tests 6 and 7 |
| `internal/ledger/ledgertest/ledgertest.go` | `AssertConsistent(t testing.TB, db *pgtest.DB)`: runs `ledger.Verify` as `atlas_worker` and fails the test on any variance. For other modules' tests. Inside `internal/ledger` the same check is the unexported `assertConsistent` in `verify_test.go` |
| `docs/runbooks/LEDGER_VARIANCE.md` | one page: what the alert means; the accounts are already frozen; read `verification_variances` for the run; never edit a row; the fix is a reviewed correction journal or a fixed function plus a clean re-run; who decides to unfreeze (owner), and that unfreezing is a migration-role statement until P6 gives it an operation |

```go
type runKind struct{}

func (runKind) Prefix() string { return "vrf" }

// RunID identifies one verification run.
type RunID = id.ID[runKind]

// Variance is one disagreement between the stored balances and the postings.
type Variance struct {
	Kind    string
	Account AccountID // zero when the variance is about a journal
	Journal JournalID // zero when the variance is about an account
}

// Report is the result of one verification run.
type Report struct {
	Run       RunID
	Accounts  int64
	Variances []Variance
}

// Verify recomputes every balance from the postings. It records what does not
// match, freezes the accounts involved and returns the findings. Only the
// worker's database role may run it.
func Verify(ctx context.Context, tx pgx.Tx, at time.Time) (Report, error)
```

**Modify**

- `cmd/dbctl`: sub-command `verify`. It connects as the worker role with `ATLAS_WORKER_DATABASE_URL`, runs `ledger.Verify` in one `pg.InTx`, prints one line per variance and exits 1 when there is any. Add the variable to `cmd/dbctl/config.go` and, if it is not there yet, to `deploy/local/dev.env` (R2-8 reads the same line for the worker process).
- `Taskfile.yml`: `ledger:verify` runs it against the development database.
- `db/recovery/verify-restore.sh`: the drill verifies the restored ledger too. The restored server cannot be reached from outside its network, so the script calls the database function itself, as the migration user: `SET ROLE atlas_ledger_owner; SELECT o_variances FROM atlas_ledger.verify(uuidv7(), clock_timestamp());` must answer `0`. It is the function `ledger.Verify` calls.
- `db/db_test.go` `TestRolePrivileges`: `EXECUTE` on `verify` for `atlas_worker` only.
- Every test written in P1-1 and P1-2 that posts, and does not tamper on purpose, gains `assertConsistent(t, db)` as its last line.
- Delete Part A from [ledger_draft.sql](ledger_draft.sql): the migrations are now the only copy.

**Tests first**

1. `TestVerifyOfACleanLedgerReportsNothing` — after a short history: zero variances, the run row counts every account, no account frozen.
2. `TestVerifyFindsEachKindOfTampering` — one row per case, tampered as the owner (with the trigger disabled where a posting must change, and re-enabled before `Verify`). Each case asserts that the report contains the kind named; it may contain others. A balance row's credit or debit total raised, with `balance_minor` moved to match so that the row's own check accepts it → `credit_total` or `debit_total` for that account; `posting_seq` changed → `sequence`; a posting that is not its account's last deleted, and the balance row's total lowered by its amount → `sequence_gap` for that account (the totals agree again, so only the count can tell) and `journal` for its journal; `balance_after_minor` of one posting changed → `running_balance`; a posting's amount changed → `journal` for its journal; an account's balance row deleted → `missing_balance` for that account. In every case the accounts involved are frozen and no other account is.
3. `TestAccountWithAVarianceStopsPosting` — after test 2's first case, `PostTransfer` from that account is `ErrAccountNotActive`.
4. `TestVerifyWhilePostingSeesWholeJournals` — four goroutines post transfers while `Verify` runs twenty times: every run reports zero variances.
5. `TestOnlyTheWorkerRoleMayVerify` — `atlas_api`: SQLSTATE `42501`.
6. `TestRandomHistoryMatchesModelProperty` (`rapid`; one database for the test, and four wallet accounts opened anew for each case, so cases cannot see each other and no case costs a database) — over those four accounts, a random sequence of deposit, transfer, reversal of an earlier journal, and repeat of an earlier reference. The model is a map of balances and a set of reversed journals, written in the test without reading the ledger's code. After the sequence: each call's result is the model's; `Balances` equal the model; total debit-normal balance equals total credit-normal balance; `Verify` reports nothing.
7. `TestSuiteDetectsMutatedLedgerFunctions` — in a scratch database, replace `_post` with its own definition (`pg_get_functiondef`) changed in one place, and show the named detector fires: the balance sign flipped → the model comparison of test 6 fails within a hundred cases, or the balance constraint raises; the funds check removed → `23514` on `balances_available_check`; the balance check removed and an unbalanced journal posted → `Verify` reports `journal`. Each mutation must be detected; a mutation that the replacement text does not match fails the test.
8. `TestDbctlVerifyExitsNonZeroOnAVariance`.

**Steps**

1. Write tests 1–5, the migration and `verify.go`.
2. Write the model and test 6. Run it with `-rapid.checks=1000` once and record the time in the pull request.
3. Write test 7. If a mutation is not detected, that is a finding: stop and report it.
4. Add the `dbctl` command, the tasks and the runbook. Remove Part A from the draft.

**Accept** `task check`; `task test:db`; `task ledger:verify` against the development database; `task db:drill`.

**Do not** add a scheduled run here: the worker loop, its metric and its alert arrive in P3-4, when the worker has work to schedule. Do not verify in pieces here; P7-3 decides that from a measurement (D-44).

**Commit** `ledger: independent verification that freezes what it cannot explain`

---

## 5. What a real server has shown

On 2026-12-25 both parts of the draft were applied, unchanged, to PostgreSQL 18.4: as `atlas_migration`, in one transaction each, in a database with the roles of `db/roles.sql` and the settings of `db/database.sql`. The functions were then called from `psql` as `atlas_api`, `atlas_worker` and the owner role, and the Go of section 3 was run against the same database with pgx 5.14.0 on Go 1.27.5. Every assumption the draft relies on held:

| # | Assumption | What the server did |
|---|---|---|
| 1 | `atlas_migration`, a member of the owner role with `INHERIT FALSE, SET TRUE`, can run `CREATE SCHEMA … AUTHORIZATION atlas_ledger_owner` and `SET LOCAL ROLE atlas_ledger_owner` | Part A applied. Its 9 tables, 17 indexes and 8 functions belong to `atlas_ledger_owner`, and `atlas_migration` itself can read none of them (`42501`) |
| 2 | after `RESET ROLE` the same transaction can still record the file in `atlas_platform.schema_migrations` | it can. **P1's to make:** the same through the runner |
| 3 | `GET DIAGNOSTICS … ROW_COUNT` after `PERFORM … FOR NO KEY UPDATE` is the number of rows locked | a journal that names an account which does not exist is refused with `AL002` |
| 4 | the `RETURNING` of the balance update carries the new sequence and balance into the posting insert | every posting carries its account's next `account_seq` and the balance after it |
| 5 | inside a `SECURITY DEFINER` function `session_user` is the login role | `atlas_worker` posts a deposit; `atlas_api` is refused with `42501` |
| 6 | `ON CONFLICT ON CONSTRAINT` works on a `NULLS NOT DISTINCT` constraint | a second `open_account` answers `exists` with the first identifier, for a wallet account and for a platform account, whose owner is `NULL` |
| 7 | pgx sends `[]id.ID[K]` as `uuid[]`, `money.Currency` as `text`, and scans a NULL `uuid` into a zero `id.ID` | `Open`, `OpenWalletAccount`, `PostDeposit`, `PostTransfer`, `Balances` and `Entries` ran as written, and a refusal's NULL journal identifier scanned as the zero value. This needs pgx's default execution mode (`go.md` §8) |
| 8 | the role's `lock_timeout` ends a wait for a balance row with `55P03`, which `pg.IsLockTimeout` recognises | the wait ended after about 260 ms with `55P03`, and `pg.IsLockTimeout` was true of the error `PostTransfer` returned |
| 9 | a refusal outcome leaves the transaction usable | after `insufficient_funds` the same transaction ran its next statement and committed |
| 10 | a role that is a member of the owner with `SET TRUE` can call `atlas_ledger.verify` after `SET ROLE atlas_ledger_owner` | it can. **P1's to make:** the same in a restored cluster, by `task db:drill` after P1-3. The drill restores a physical base backup and replays the log, so owners, grants and function settings come back as they were |
| 11 | `pg_has_role(session_user, 'atlas_ledger_owner', 'SET')` is true for `atlas_migration`, also while it runs under `SET LOCAL ROLE`, and false for `atlas_api` and `atlas_worker` | true, true, false, false; false for `atlas_reporting_read` as well |
| 12 | `_same_journal`, a `LANGUAGE sql` function with a `SET search_path` clause, is accepted with its body checked, runs as the ledger owner when `_post` calls it, and cannot be called by an application role | accepted. A repeated journal answers `duplicate` whatever the order of its lines, and `AL007` when an amount or a side differs. A direct call as `atlas_api` is refused with `42501`, and so is one of `_post` |
| 13 | `TRUNCATE … CASCADE` runs the truncate trigger of the table it names before those of the tables it adds, so the refusal names `journals`; and without `CASCADE` the foreign-key check comes before any trigger (`0A000`) | both, as written |

What else was run, so that nobody runs it again to find out:

- **Every refusal in the draft, with the SQLSTATE the draft gives it.** `AL001`: a journal of one line, one effective after now, an owned account without an owner, a reversal through `post_journal`, a reversal of a reversal. `AL002`: an unknown account code, journal type, account, journal, hold and verification run. `AL003`: a platform leg on a transfer. `AL004`. `AL005`: `UPDATE`, `DELETE` and `TRUNCATE` on postings and journals, `DELETE` and a change of currency or owner on accounts, each tried as the owner role itself. `AL006`. `AL007`: a journal, a hold and a capture.
- **The constraints hold without the functions.** As the owner role, an `UPDATE` of `balances` that would overdraw fails `balances_available_check`, and one that leaves the balance different from its two totals fails `balances_balance_minor_check`.
- **Verification finds what it should.** A balance row altered by the owner role gave one `credit_total` variance and froze the account. A transfer that touched the frozen account answered `account_not_active`, and a reversal still posted to it. A history whose running balance no longer followed from its postings gave a `running_balance` variance.
- **Concurrency.** Sixteen connections as `atlas_api` posted random transfers among eight wallets for fifteen seconds: 9,047 journals, no deadlock, no lock timeout, no error. Afterwards the wallets' balances summed to exactly what the settlement account held, and `verify` took 100 ms over 18,128 postings. The server kept its data in memory and never flushed, so the rate, 603 a second, measures nothing; P3-6 measures.
- **Part B, the holds.** Place, the same again (`duplicate`), the same reference with another amount (`AL007`); a hold, and a transfer, of one more than is available (`insufficient_funds`); a capture in two parts, with the balance and the held amount right after each; a repeated capture (`duplicate`), its identifier used with another amount (`AL007`), more than is left of the hold, and a journal that does not take the captured amount from the held account (both `AL001`); a captured hold asked for again (`hold_not_active`); release and expiry (`not_due`, `resolved`, `already_resolved`); another flow's purpose (`AL001`); and `verify_holds` as the worker (no variance) and as the API (`42501`).

What is left for P1 needs what P1 builds: the two checks marked above, the race detector, and every numbered test of the three slices. If a server ever disagrees with the draft, the design does not change: find the equivalent that gives the same behaviour, and write down what replaced it.

---

## 6. Risks, named

- **Hot rows.** Every deposit locks the currency's provider receivable account, so deposits in one currency run one at a time. The receivable is where a deposit is booked until a settlement moves it to the bank account, which P5 adds (`DECISIONS.md` 5.8, D-33). Transfers between wallets do not touch it. P1-1's parallel benchmark gives the first number; P7 decides whether it matters. The known remedy, if it does, is several settlement sub-accounts chosen by hash, which changes no interface.
- **Verification reads everything.** Three scans of `postings` per run. Fine at the size this project will reach; P7 measures and, if needed, verifies from a stored watermark.
- **The application clock is trusted.** `posted_at` and `effective_at` come from the caller. Order is carried by `account_seq`, never by time, so skew between two API processes cannot reorder history.
- **A second copy of the rules.** `balances` repeats an account's `normal_side` and `allow_negative` so that two constraints can be written. The foreign key and the identity trigger make the copies unable to differ.
