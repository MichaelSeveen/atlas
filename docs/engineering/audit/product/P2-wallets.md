# P2 · Wallets

A wallet is a name an organization can use for one ledger account. P2 adds that name, the three read operations the contract already describes, and the first screens that show money.

It is deliberately small. Holds are not here: they arrive with payouts (P4-1), their first caller, because the shape of a hold depends on the flow that captures it. Freezing, restriction and closure are not here either: they arrive with the operation that sets them (P6). History is in [P3-3](P3-transfers.md), when there is something besides an opening balance to show.

**Needs** [P1](P1-ledger.md); R3 and R4 complete (tag `v0.1.0`); D-11 (contract split), D-17 (who owns a wallet). P2-2 also needs R5-4, whose first journey it extends.

Two slices: **P2-1** wallets and their read operations, **P2-2** the wallet screens.

---

## 1. Requirements

| Requirement | Met by | Proven by |
|---|---|---|
| WAL-001 creation idempotent per owner, product and currency | unique `(owner_id, currency)`; the ledger account is unique the same way. There is one product, so no product column | P2-1 test 2 |
| WAL-002 creation provisions the ledger account and completes durably | one transaction opens the account and inserts the wallet | P2-1 tests 1, 3 |
| WAL-003 stable rejection | a currency that is not supported cannot be expressed in `money.Currency`; any actor but the system is refused | P2-1 tests 4, 5 |
| WAL-010 the API returns posted, held, available, currency, as-of and version | `WalletBalance`, from one `ledger.Balances` read | P2-1 tests 6, 13, 14 |
| WAL-011 available changes atomically with postings | it is computed from the row the posting updated | P1 |
| WAL-012 pending money is never shown as available | `pending_in` and `pending_out` are zero: money set aside for a payout is shown as `held` (P4-1), and no package makes anything else pending; `available` is posted less held | P2-1 test 6 |
| WAL-013 balance reads never depend on Redis | the read is two PostgreSQL queries | P2-1 test 11 |
| WAL-014 no negative available | P1 (`balances_available_check`) | P1 |

**Not in P2**: WAL-004, 005 (closing), WAL-020…023 (freeze matrix) → P6, with the operations that cause them. HLD-001…015 → P4-1. `wallet.created.v1` and the other wallet events of `EVENT_CATALOG.md` are not published: nothing consumes them, and an event arrives with its first consumer ([PLAN-PRODUCT](../PLAN-PRODUCT.md) §2, rule 10).

PRD "tests most agents will skip" for wallets: 10 and 14 are below. 1–6, 9, 12, 13 are about holds (P4-1). 7, 8, 11, 15 are about freezing and closing (P6).

---

## 2. Decisions this package relies on

**D-17: the owner of a wallet is an organization.** Every customer and every merchant already acts inside an organization (the tenant of their session). Making that the owner means one rule covers both: you may read a wallet when it belongs to your active organization and your role holds `wallet.read`. `owner_type` is the organization's type, copied once because it never changes. `owner_id` on the wire is the organization's identifier, exactly as the organization operations return it.

**Nobody creates a wallet over HTTP.** The contract has no such operation and P2 does not add one. `wallet.Service.Open` is a system action. Today its only callers are the development seed and tests, because every principal in this system is seeded. When onboarding exists it will call the same function.

**Ratified schemas are kept whole; what cannot vary yet is a truthful constant.** `Wallet.version` is `1` for every wallet, because no operation changes a wallet record; `pending_in` and `pending_out` are zero. Neither is stored. P6 adds the columns when an operation can change them. Parameters are different: a filter that is accepted and ignored is a lie, so only implemented parameters move to `openapi.yaml`.

**A wallet's status is its ledger account's status.** It is not stored twice. Every wallet is `active` unless verification has frozen its account (`frozen`), in which case the ledger refuses to move its money and the API must not claim otherwise. `closed` is reported if the account is ever closed. `pending`, `restricted` and `closing` arrive with the operations that cause them (P6).

**What the balance fields mean.** `ledger` is the posted balance. `as_of_sequence` is `balances.version`, which rises by one on every change to posted or held. `calculated_at` is the time of that last change, not the time of the request, so two reads of an unchanged balance are identical.

---

## P2-1 · Wallets and their read operations

**Goal** A signed-in customer or merchant member can list their organization's wallets and read each balance; nobody can learn that another organization's wallet exists.

**Read first** `go.md` §13 and G-14…G-18; `http.md` H-1…H-8, §2, §4; `sql.md` §1, §3; `testing.md` §3, §5; [P1-ledger.md](P1-ledger.md) §3; the operations `listWallets`, `getWallet`, `getWalletBalance` and the schemas `Wallet`, `WalletBalance`, `WalletStatus`, `Money`, `SignedMoney` in `docs/atlas-prd/03-contracts/openapi.planned.yaml`.

**Contract first** Move the three operations and their schemas from `openapi.planned.yaml` to `openapi.yaml`, unchanged except: `listWallets` moves without its `page_size`, `cursor`, `currency` and `status` parameters (an organization has at most one wallet per currency; the response still carries `page` with `has_more: false`); `getWallet` moves without its `ETag` header, which returns with the first operation that takes `If-Match`. Give each the responses `http.md` H-14 requires, by `$ref`: all three gain `400`, `403` (`Forbidden`) and `503`; `getWallet` and `getWalletBalance` gain `401`. Regenerate the web types.

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_wallet.sql` | below |
| `db/migrations/NNNN_identity_wallet_permissions.sql` | rows for `wallet.read` and `wallet.open` in the permission catalogue, in the form the identity baseline uses; `wallet.read` granted to `customer_self`, `merchant_viewer`, `merchant_operator`, `merchant_admin`; `wallet.open` granted to no role |
| `internal/wallet/wallet.go` | types, `Service`, `New`, `Open` |
| `internal/wallet/read.go` | `Get`, `List`, the row readers |
| `cmd/api/internal/server/wallets.go` | wire types and three handlers |
| `cmd/dbctl/seed.go` | the development wallets (below) |
| tests | below |

```sql
-- file: db/migrations/NNNN_wallet.sql
SET LOCAL ROLE atlas_ledger_owner;
-- Accounts are never deleted, so another module's table may point at one.
GRANT REFERENCES (account_id) ON atlas_ledger.accounts TO atlas_migration;
RESET ROLE;

CREATE SCHEMA atlas_wallet AUTHORIZATION atlas_migration;
REVOKE ALL ON SCHEMA atlas_wallet FROM PUBLIC;
GRANT USAGE ON SCHEMA atlas_wallet TO atlas_api, atlas_worker, atlas_reporting_read;

CREATE TABLE atlas_wallet.wallets (
    wallet_id  uuid        NOT NULL,
    owner_id   uuid        NOT NULL,  -- the organization that owns it
    owner_type text        NOT NULL,
    currency   text        NOT NULL,
    account_id uuid        NOT NULL,  -- its account in the ledger
    created_at timestamptz NOT NULL,
    CONSTRAINT wallets_pkey PRIMARY KEY (wallet_id),
    CONSTRAINT wallets_owner_id_currency_key UNIQUE (owner_id, currency),
    CONSTRAINT wallets_account_id_key UNIQUE (account_id),
    CONSTRAINT wallets_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES atlas_identity.organizations (tenant_id),
    CONSTRAINT wallets_account_id_fkey FOREIGN KEY (account_id) REFERENCES atlas_ledger.accounts (account_id),
    CONSTRAINT wallets_owner_type_check CHECK (owner_type IN ('customer', 'merchant')),
    CONSTRAINT wallets_currency_check CHECK (currency ~ '^[A-Z]{3}$')
);

GRANT SELECT, INSERT ON atlas_wallet.wallets TO atlas_api, atlas_worker;
GRANT SELECT ON atlas_wallet.wallets TO atlas_reporting_read;
```

Organizations and ledger accounts are never deleted, so `sql.md` §3 allows the two foreign keys; they can never block anything, and they stop a wallet from naming an owner or an account that is not there. The organization table's key is `tenant_id` (the baseline of R4-7 keeps that name). `owner_id` is also the `owner_id` of the ledger account, so the ledger's own uniqueness gives one account per organization and currency even if two `Open` calls race.

```go
// file: internal/wallet/wallet.go

// Package wallet gives an organization a store of value in one currency. A
// wallet is a name for a ledger account; the money is in the ledger.
package wallet

type kind struct{}

func (kind) Prefix() string { return "wal" }

// ID identifies a wallet.
type ID = id.ID[kind]

// OwnerType says what kind of organization owns a wallet.
type OwnerType string

const (
	OwnerCustomer OwnerType = "customer"
	OwnerMerchant OwnerType = "merchant"
)

// ErrNotFound reports a wallet that does not exist.
var ErrNotFound = errors.New("wallet: not found")

// Wallet is a store of value in one currency, owned by an organization.
type Wallet struct {
	ID        ID
	Owner     identity.TenantID
	OwnerType OwnerType
	Currency  money.Currency
	Account   ledger.AccountID
	CreatedAt time.Time
}

// View is a wallet with its balance.
type View struct {
	Wallet
	Balance ledger.Balance
}

// Service holds what wallet use cases depend on. It holds no pool: callers
// supply the transaction or the connection.
type Service struct {
	now   func() time.Time
	authz *identity.Authorizer
}

func New(now func() time.Time, authz *identity.Authorizer) *Service {
	return &Service{now: now, authz: authz}
}

// OpenWallet is the input to Open.
type OpenWallet struct {
	Owner     identity.TenantID
	OwnerType OwnerType
	Currency  money.Currency
}

const insertWallet = `
	INSERT INTO atlas_wallet.wallets (wallet_id, owner_id, owner_type, currency, account_id, created_at)
	VALUES ($1, $2, $3, $4, $5, $6)
	ON CONFLICT ON CONSTRAINT wallets_owner_id_currency_key DO NOTHING`

// Open gives an organization a wallet in a currency, or returns the one it
// has. Nobody asks for a wallet over HTTP: onboarding does, as the system actor.
func (s *Service) Open(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd OpenWallet) (Wallet, error) {
	w := Wallet{ID: id.New[kind](), Owner: cmd.Owner, OwnerType: cmd.OwnerType, Currency: cmd.Currency, CreatedAt: s.now()}
	allowed, err := s.authz.Require(ctx, tx, actor, identity.WalletOpen, w.resource())
	if err != nil {
		return Wallet{}, err
	}
	w.Account, err = ledger.OpenWalletAccount(ctx, tx, cmd.Owner.Bytes(), cmd.Currency, w.CreatedAt)
	if err != nil {
		return Wallet{}, err
	}
	tag, err := tx.Exec(ctx, insertWallet, w.ID, w.Owner, w.OwnerType, w.Currency, w.Account, w.CreatedAt)
	if err != nil {
		return Wallet{}, fmt.Errorf("insert wallet: %w", err)
	}
	if tag.RowsAffected() == 0 {
		return walletOf(ctx, tx, cmd.Owner, cmd.Currency) // it existed already
	}
	if err := allowed.Audit(ctx, tx, w.CreatedAt); err != nil {
		return Wallet{}, err
	}
	return w, nil
}

func (w Wallet) resource() identity.Resource {
	return identity.Resource{Type: "wallet", ID: w.ID.Bytes(), Tenant: w.Owner}
}
```

```go
// file: internal/wallet/read.go

// Get returns a wallet the actor may read, with its balance. A wallet that
// does not exist and a wallet of another organization are refused alike: one
// query, then a concealed refusal that the edge answers and audits the same way.
func (s *Service) Get(ctx context.Context, db pg.DB, actor identity.Actor, id ID) (View, error) {
	w, err := walletByID(ctx, db, id)
	if errors.Is(err, ErrNotFound) {
		return View{}, s.authz.Missing(ctx, db, actor, identity.WalletRead, identity.Resource{Type: "wallet", ID: id.Bytes()})
	}
	if err != nil {
		return View{}, err
	}
	if _, err := s.authz.Require(ctx, db, actor, identity.WalletRead, w.resource()); err != nil {
		return View{}, err
	}
	balances, err := ledger.Balances(ctx, db, w.Account)
	if err != nil {
		return View{}, err
	}
	if len(balances) != 1 {
		return View{}, fmt.Errorf("wallet %s: ledger account has no balance row", w.ID)
	}
	return View{Wallet: w, Balance: balances[0]}, nil
}

// List returns the wallets of the actor's organization, oldest first.
func (s *Service) List(ctx context.Context, db pg.DB, actor identity.Actor) ([]View, error)
```

`List` requires `identity.WalletRead` on the actor's organization, `identity.Resource{Type: "organization", ID: actor.TenantID.Bytes(), Tenant: actor.TenantID}`: a list has no one wallet to name, and an audit entry needs a target with an identifier (`audit_entries_target_check`, R2-6). It selects by `owner_id` ordered by `wallet_id`, reads all balances with one `ledger.Balances` call and pairs them by account. `walletByID`, `walletOf` and the list reader share one `scanWallet`.

```go
// file: cmd/api/internal/server/wallets.go

type balanceResponse struct {
	Currency     string       `json:"currency"`
	Ledger       money.Amount `json:"ledger"`
	PendingIn    money.Amount `json:"pending_in"`
	PendingOut   money.Amount `json:"pending_out"`
	Held         money.Amount `json:"held"`
	Available    money.Amount `json:"available"`
	AsOfSequence string       `json:"as_of_sequence"`
	CalculatedAt time.Time    `json:"calculated_at"`
}

type walletResponse struct {
	ID        wallet.ID         `json:"id"`
	OwnerType string            `json:"owner_type"`
	OwnerID   identity.TenantID `json:"owner_id"`
	Currency  string            `json:"currency"`
	Status    string            `json:"status"`
	Balance   balanceResponse   `json:"balance"`
	Version   int64             `json:"version"`
	CreatedAt time.Time         `json:"created_at"`
}

func toBalanceResponse(b ledger.Balance) balanceResponse {
	nothing := money.Zero(b.Posted.Currency()) // no money is pending until external movement exists
	return balanceResponse{
		Currency: b.Posted.Currency().Code(), Ledger: b.Posted, PendingIn: nothing, PendingOut: nothing,
		Held: b.Held, Available: b.Available,
		AsOfSequence: strconv.FormatInt(b.Version, 10), CalculatedAt: b.UpdatedAt,
	}
}

// A wallet's status is its ledger account's. The record itself never changes
// yet, so every wallet is at version 1.
func toWalletResponse(v wallet.View) walletResponse {
	return walletResponse{
		ID: v.ID, OwnerType: string(v.OwnerType), OwnerID: v.Owner, Currency: v.Currency.Code(),
		Status: string(v.Balance.Status), Balance: toBalanceResponse(v.Balance), Version: 1, CreatedAt: v.CreatedAt,
	}
}

func (a *API) getWallet(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
	var walletID wallet.ID
	if err := pathID(r, "wallet_id", &walletID); err != nil {
		return err
	}
	found, err := a.wallets.Get(r.Context(), a.pool, actor, walletID)
	if err != nil {
		return err
	}
	return respond(w, http.StatusOK, toWalletResponse(found))
}
```

`getWalletBalance` is the same with `toBalanceResponse(found.Balance)`. `listWallets` answers `{"data": […], "page": {"next_cursor": null, "has_more": false}}`: the zero `pageInfo` of `http.md` §8.

**Modify**

- `internal/platform/money`: add `func Zero(c Currency) Amount` with a test.
- `internal/identity/permissions.go`: constants `WalletRead`, `WalletOpen` and their rules. `WalletRead`: kinds customer and merchant, no purpose, no step-up. `WalletOpen`: kind system only.
- `internal/identity/actor.go`, `authorize.go`: add `KindSystem`, `AssuranceNone Assurance = "none"` ("the assurance of an actor that did not sign in"; the audit table already accepts it) and `func System() Actor`, "the actor for work no person asked for": kind system, assurance none, no principal, tenant, session or purpose. `Require` allows a system actor exactly the permissions whose rule lists `KindSystem`, without a tenant or role check; it denies it everything else. Tests: `TestSystemActorHoldsOnlySystemPermissions`; the three matrix tests of R4-3 gain the two new permissions.
- `cmd/api/internal/server`: three lines in `routes.go` (all `a.session`); `server.New` calls `wallet.New`. No new line in `errors.go`: a wallet the caller may not see reaches the edge as a concealed `*identity.DeniedError`, which it already answers with 404.
- `internal/layout_test.go`: `wallet: {identity, ledger}`.
- `db/db_test.go` `TestRolePrivileges`: `atlas_api` and `atlas_worker` hold `SELECT` and `INSERT` on `atlas_wallet.wallets` and nothing else; `atlas_reporting_read` holds `SELECT`.
- `cmd/dbctl` `seed`: after the SQL personas, as the worker role. Build the ledger once with `ledger.Open` (its meter comes from `go.opentelemetry.io/otel/metric/noop`: the seed counts nothing) and the wallet service with `wallet.New`. Then, for each development organization: `Open` an NGN and a USD wallet as `identity.System()`, and call the ledger's `PostDeposit` with an opening balance of `200000000` NGN and `100000` USD with a fixed reference per wallet (NGN 2,000,000.00: four times the amount from which P3 asks for a step-up, so a journey can send a large transfer after a small one). Fixed references make a second run change nothing. An opening amount changed here under the same reference is refused by the ledger (`AL007`, P1-1) and stops the seed, on purpose: the development database is emptied and built again (`task down`, `task up`), never corrected in place. The list of organizations is a literal table in `seed.go`, using the identifiers in `db/seeds/dev.sql`. `seed` still refuses every environment but `local`.
- `.agents/skills/atlas-house-rules/references/http.md` §4: replace the illustrative wallet response with the one above and take *(illustrative)* out of the block's header, so the template and the code agree.

**Tests first**

`internal/wallet` (every test that posts ends with `ledgertest.AssertConsistent`):

1. `TestOpenCreatesAWalletWithALedgerAccount` — one wallet row; a ledger account of code `wallet` whose owner is the organization; balance zero at version 1; one `allowed` audit entry for `wallet.open` by the system actor naming the wallet.
2. `TestOpenIsIdempotentPerOwnerAndCurrency` — twice returns one identifier and writes one audit entry; eight goroutines at once return one identifier.
3. `TestOpenRollsBackWholly` — the transaction fails after `Open`: no wallet, no ledger account, no audit entry.
4. `TestOpenRefusesTheZeroCurrency` — an error; nothing written.
5. `TestOnlyTheSystemMayOpenAWallet` — a customer and a merchant administrator are each refused with `identity.ErrDenied`.
6. `TestGetReturnsTheWalletWithItsBalance` — after a deposit of `250000`: status `active`, posted `250000`, held `0`, available `250000`, version 2, updated at the deposit's time. After the account is frozen: status `frozen`, the same figures.
7. `TestGetConcealsAnotherOrganizationsWallet` — a concealed `*identity.DeniedError`.
8. `TestGetOfAnUnknownWalletLooksTheSame` — the same error type with `Concealed` true, for a member of an organization and for a signed-in principal with no active organization.
9. `TestListReturnsOnlyTheActorsOrganizationsWallets` — two organizations, two wallets each: each sees its own two, oldest first.
10. `TestWalletReadFollowsTheRole` — `merchant_viewer` may read; a machine credential and `merchant_security_admin` may not.

`cmd/api/internal/server` (through `apitest`):

11. `TestWalletBalanceIsServedWhenRedisIsDown` — with Redis unreachable the balance still answers 200 with the right figures.
12. The conformance suite gains its entries: each new operation's happy path; anonymous refusal; `TestOthersResourcesLookLikeMissingOnes` gains the wallet case, comparing the two 404 bodies byte for byte apart from the request identifier.
13. `TestWalletAmountsAreDecimalStrings` — `amount_minor` is a JSON string; a posted balance of `9007199254740993` (above 2^53) is returned exactly.
14. `TestBalanceSequenceRisesWithEveryChange` — `as_of_sequence` is `"1"` after opening and `"2"` after one deposit; `calculated_at` is the deposit's time; two reads without a change are byte-identical.

`cmd/dbctl`:

15. `TestSeedOpensWalletsOnce` — `seed` twice: every development organization has one NGN and one USD wallet with the opening balance, not twice it.

**Steps**

1. Contract, then regenerate types. `TestRoutesMatchContract` now fails; leave it failing until step 4.
2. Identity: permissions, system actor, their tests.
3. Migration and `internal/wallet`, tests 1–10.
4. Handlers and routes, tests 11–14.
5. Seed, test 15. Run `task db:dev` and read a seeded balance with `curl` through a signed-in session.

**Accept** `task check`; `task test:db`; `task db:dev` twice in a row; `task db:drill`.

**Do not** add a create, freeze, close or history operation; a `status`, `version`, `name` or `product` column; a cache; a balance column on the wallet. Do not read `atlas_ledger` tables from the wallet package: call `ledger.Balances`.

**Commit** `wallet: organization wallets and balances, read through the contract`

---

## P2-2 · Wallet screens

**Goal** A customer and a merchant member see their wallets and exact balances after signing in.

**Needs** P2-1, R5-4.

**Read first** `frontend.md` in full; `apps/web/src/features/` as R5-3 left it.

**Create** `apps/web/src/money.ts` with `Minor`, `parseMinor` and `formatMoney` exactly as `frontend.md` §3 gives them (`parseAmount` arrives with P3-5), and `money.test.ts`; `apps/web/src/features/wallets/`: `queries.ts` (`useWallets`), `wallet-list.tsx`, `wallet-card.tsx`, their tests. `src/api/keys.ts` gains `walletKeys` with `all` and `detail`, as `frontend.md` §3 gives it: query keys have that one home, and `queries.ts` imports them. Add `WalletList` to the customer and merchant pages.

**Behaviour**

- One card per wallet: currency, **available** as the main figure; the wallet's identifier (`wal_…`) as text that can be selected and copied, because it is what a sender types to pay this wallet (P3-5); "posted" and "held" beneath it only when held is not zero; "as of" the balance's `calculated_at` in the reader's locale. A wallet whose status is not `active` says so in words beside the currency ("Frozen: this wallet cannot move money").
- Every amount goes from the response string to `Minor` (`parseMinor`) to `formatMoney`. No `Number`, no `parseFloat`: the lint rule from R5-1 enforces it.
- The query is read again when the page becomes visible again (the library's default, which R5-2 leaves on; it listens to `visibilitychange`, not to `focus`) and after any mutation that moves money (P3 invalidates its key). There is no polling.
- Loading, empty ("No wallets yet") and failure states; a failure shows a generic message and the request identifier (`frontend.md` F-8: `ApiError` carries the code and the identifier, never the server's prose).

**Tests first**

1. `money.test.ts` — `parseMinor` reads `"0"`, `"-5"` and `"123456789012345678901234567890"`, and throws on `""`, `"01"`, `"1.0"`, `"1e3"`, `" 1"`, `"+1"`, `"NaN"` and full-width digits; `formatMoney` gives `NGN 1,500.50` for `150050`, `USD 0.00`, `USD 0.05`, `-USD 0.05`, `NGN 999.99`, `NGN 1,000.00`, `NGN 90,071,992,547,409.93` for `9007199254740993`, and throws for a currency it does not know.
2. `shows each wallet's available balance exactly` — a response with `amount_minor` `"9007199254740993"` in NGN renders `NGN 90,071,992,547,409.93`, and the card shows the wallet's identifier as text.
3. `shows posted and held only when something is held`.
4. `shows the empty state when the organization has no wallet`.
5. `shows the request identifier when the request fails`.
6. `reads the wallets again when the page becomes visible` — the test dispatches a `visibilitychange` event on `window`, and a second request for the wallets follows.
7. End to end, added to the customer journey of R5-4, which runs first and before anything moves money: after sign-in the seeded wallets are visible with `NGN 2,000,000.00` and `USD 1,000.00`.

**Accept** `task check:web`; `task e2e`.

**Do not** add a send button, a history list, a currency converter, a chart or client-side arithmetic on balances beyond formatting.

**Commit** `web: wallet balances`
