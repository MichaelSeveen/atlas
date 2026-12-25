# P3 · Internal transfers

The first money a person moves: from one wallet to another wallet of the same currency, inside Atlas, in one database transaction. When the response is written the transfer has happened completely, or it has not happened at all. There is no state in between, so P3 builds no state machine.

**Needs** [P2-1](P2-wallets.md). P3-0, P3-4 and P3-6 need R2-8 (the worker). P3-1 needs P3-0. P3-5 needs P3-2, P3-3 and P2-2. P3-6 needs P3-1.

Seven slices, one pull request each:

| Slice | Delivers | Operations |
|---|---|---|
| **P3-0** Confirm the recipient | the module; a masked look at who owns a wallet; the token a transfer names its recipient by | `resolveRecipient` |
| **P3-1** Create and read a transfer | the use case, its limits, the daily total of a wallet (which P4-4 widens to payouts), step-up for large amounts | `createTransfer`, `getTransfer` |
| **P3-2** List transfers | keyset pages | `listTransfers` |
| **P3-3** Wallet history | every posting on a wallet, in exact order | `listWalletTransactions` |
| **P3-4** Scheduled verification | the worker re-proves the books on an interval | none |
| **P3-5** Send-money screens | recipient check, form, step-up, history | none |
| **P3-6** First measurement | what a transfer costs under three shapes of load, and how fast the worker drains a burst (D-09) | none |

---

## 1. Requirements

| Requirement | Met by | Proven by |
|---|---|---|
| ITR-001 recipient by explicit wallet identifier | `resolveRecipient` takes a wallet identifier; identifiers carry 74 random bits; every way a recipient can be unusable gives one answer | P3-0 tests 4, 5 |
| ITR-002 minimal confirmation data, masked | the answer holds the first character of each word of the owner's name, the currency, and nothing else about the owner | P3-0 tests 1, 6 |
| ITR-003 recipient is not the source | refused when the recipient is resolved; `CHECK` on both tables | P3-0 test 3 |
| ITR-004 currency and eligibility match | checked when the recipient is resolved; the ledger checks again when the money moves | P3-0 test 4; P3-1 tests 7, 8, 10 |
| ITR-005 a stale confirmation cannot misdirect | the token is good for ten minutes, for the organization and the source wallet it was issued for; the destination is checked again in the transaction that posts | P3-0 test 7; P3-1 tests 6, 8 |
| ITR-010 required fields | contract; strict decoding | P3-1 test 18 |
| ITR-011 zero, negative, malformed and above-policy amounts refused | `Money` pattern; `IsPositive`; limits | P3-1 tests 11, 18 |
| ITR-012 narration normalised | `clean` | P3-1 test 15 |
| ITR-013 step-up by amount | a large transfer is a different permission, whose rule needs a step-up | P3-1 tests 4, 5 |
| ITR-014 everything commits together | one transaction holds the idempotency key, the decision, the limit check, the journal, both balances, the transfer and the audit entry | P3-1 tests 1, 2, 19 |
| ITR-015 a completed transfer has exactly one journal | `journal_id NOT NULL UNIQUE` | P3-1 test 1 |
| ITR-030 cancellation only before posting, if such a state exists | no such state exists: the operation is not implemented | — |
| ITR-040, 041 customer timeline from durable records | history is read from the postings themselves | P3-3 |
| LIM-001 amount limits by scope | per transfer; per wallet per 24 hours, for everything that leaves it (D-41) | P3-1 tests 11, 12 |
| LIM-002 UTC rolling window | the 24 hours before the application clock's now | P3-1 test 12 |
| LIM-003 when capacity is consumed or released | consumed when the transfer completes; released when it is reversed, which nothing can do before P6-3 | P3-1 test 12 |
| LIM-004 two commands cannot both pass a limit meant for one | the sum is read after the posting, which holds the balance row of the source wallet's account until the transaction ends | P3-1 test 13 |
| LIM-005 counters can be rebuilt | there is no counter: the sum is read from the transfers, through one view | P3-1 test 29 |
| LIM-006, RSK-004 no retroactive change; policy version stored | `policy_version` on every transfer | P3-1 test 1 |
| RSK-010 decision inside the command, on a consistent view | same transaction, under the lock | P3-1 test 13 |
| RSK-013 decision idempotent | a repeat returns the stored response; nothing is decided twice | P3-1 test 19 |

**Not in P3, and why**

| Item | Where it goes |
|---|---|
| ITR-001's alias flow | Atlas has no alias: a recipient is named by wallet identifier. An alias is a product decision nobody has made |
| ITR-014's notification record | nothing would read it. Atlas sends one kind of notice, the one about a new bank account (D-40), and [P4-8](P4-payouts.md) builds it; a notice of a transfer is not planned. It arrives with its first reader, written in this same transaction |
| The transfer events of `EVENT_CATALOG.md` (`transfer.created.v1`, `transfer.completed.v1` and the rest) | nothing consumes them, and P4 to P7 add no consumer. The package that adds the first one writes the event to the outbox in the transaction that changes the transfer; transfers made before then are not announced afterwards ([PLAN-PRODUCT](../PLAN-PRODUCT.md) §2, rule 10) |
| ITR-020…023 review; RSK rules; count limits; limit tiers | not on the roadmap: review waits for the rules engine (D-36) |
| ITR-031…034 reversal, disputes; ITR-042 workforce timeline | P6 |
| `requestTransferCancellation` | stays planned: a transfer has no state it can be cancelled from. A payout has its own cancellation (P4-4) |
| `beneficiary` destinations, quotes, fees, `202` | never on a transfer. A payout to a bank account is a resource of its own, with its own operations, in [P4](P4-payouts.md) (D-32) |

PRD "tests most agents will skip" for transfers: 1, 2, 3, 4, 12, 13 and 15 are named below. 5, 6 and 7 are written for aliases, which Atlas does not have. What they protect is covered by P3-0 tests 3 and 7 and P3-1 tests 6 and 8: a transfer goes to the wallet a token names and never to a piece of text, the token goes stale, the source cannot be its own recipient, and the server checks the destination again when the money moves. 8 needs review; 9 needs notifications; 10, 11, 14 and 16 need reversal, workforce lookup and disputes (P6).

---

## 2. Decisions this package relies on

**A transfer is complete or absent.** The row is inserted in the transaction that posts the journal. The API answers `status: "completed"`, `version: 1`, and `updated_at` and `completed_at` equal to `created_at`; none of those is a column. No later package gives a transfer an asynchronous state: a payout is another resource (D-32). P6-3 adds the two columns that record a reversal, and from then on the status is `reversal_pending` or `reversed` when they say so.

**A refused request creates no transfer.** Its record is the audit entry and the response stored under its idempotency key.

**A refusal ends its key.** The stored refusal is what that key answers from then on. After topping up or stepping up, the client sends the request again under a new key. A key is repeated only when the client does not know what happened: a timeout, a dropped connection, a 5xx.

**A large transfer is a different permission.** `transfer.create` has no extra condition. `transfer.create_large` needs a step-up for that permission in the last five minutes. The use case picks the permission from the amount, so the authorizer stays a table of rules and the audit trail says which one was used.

**Limits are code.** `internal/transfer/policy.go` holds the numbers of a transfer and one version constant; `internal/wallet/limit.go` holds the daily total of a wallet. A change to a number in either is a change to the version, reviewed like any other code. Every transfer records the version that allowed it.

**The daily total belongs to the wallet, not to transfers (D-41).** A wallet has one total for everything that leaves it in 24 hours, transfers and payouts together. In P3 only transfers leave a wallet. So that P4 adds payouts and changes nothing here, the total is a sum over one view, `atlas_wallet.outgoing`, which lists what left each wallet and when. P3-1 creates it over the transfers; P4-4 replaces it with the same view over transfers and payouts. The function that sums it, its caller here and its number do not change then. Neither module reads the other's tables or imports the other: both ask the wallet module. A payout has a lower daily total of its own inside this one, which is P4's.

**What counts towards the daily total.** A transfer counts from the moment it completes. The PRD says that a reversal gives the capacity back, exactly once (`PHASE-05`, second test of "tests most agents will skip"): P6-3 builds reversal, and in the same migration takes reversed transfers out of the view. Exactly once needs no further care, because nothing is counted up or down: a total that is read cannot be corrected twice.

**The sender learns one thing about a destination that cannot be used.** Unknown wallet, wrong currency, frozen, closed: `TRANSFER_DESTINATION_UNAVAILABLE`. About their own wallet they are told the truth.

**A transfer names its recipient by a token (D-21).** The sender first asks who owns a wallet (`resolveRecipient`, P3-0) and is shown the first character of each word of the owner's name. The answer carries a recipient token, and `createTransfer` accepts nothing else. The token is not a secret and gives no permission: it is the identifier of a stored row that says which wallet this organization was shown for this source wallet, and until when. It is good for ten minutes and for any number of transfers in them. A token the server cannot use (unknown, expired, another organization's, another source wallet's) is one more destination that cannot be used, and gets the same answer.

**The recipient sees the transfer in their history, not as a resource.** `getTransfer` and `listTransfers` answer for the organization that sent it.

**`client_reference` is a label.** It is not unique; the idempotency key is what prevents a double effect. Making it unique per organization would be a product rule with its own error code, and is the owner's call.

---

## P3-0 · Confirm the recipient

**Goal** Before sending, a member names a wallet and is shown just enough of its owner to notice a mistake, and receives the token a transfer names that wallet by.

**Needs** P2-1, R2-8.

**Read first** `go.md` G-14…G-30, §13; `http.md` H-1…H-14, §5; `sql.md` §1, §3; `testing.md` §3 (the use-case checklist); `docs/engineering/DECISIONS.md` 3.4 and 6.14; PRD `02-phases/PHASE-06_INTERNAL_TRANSFERS.md`, "Recipient resolution"; `internal/wallet/` as P2-1 left it; `createTransfer` and the schemas `TransferDestination`, `WalletId` and `OpaqueId` in `openapi.planned.yaml`.

**Contract first** Neither contract file has this operation. Add it to `openapi.yaml`:

- The path `/v1/recipient-resolutions` with one operation, `resolveRecipient`: tag `Transfers`; the security and the `IdempotencyKey` parameter that `createTransfer` has in `openapi.planned.yaml`, and the `XAtlasCSRFToken` parameter; summary "Show who owns a wallet, masked, and issue the token a transfer names it by"; a required JSON body, `ResolveRecipientRequest`; `201` with `RecipientResolution` and the `Idempotency-Replayed` header, written as `createTransfer` writes its own, and no `Location`; and by `$ref` the responses H-14 asks for: `400`, `401`, `403` (`Forbidden`), `404` (`NotFoundOrConcealed`), `409` (`Conflict`), `413`, `415`, `422` (`ValidationFailed`) and `503`. No `423` and no `429`: a frozen wallet may still ask, and session routes have no rate limit.
- `TransferDestination` moves from `openapi.planned.yaml` with its `atlas_wallet` member only.
- Three schemas, beside `TransferDestination`:

  ```yaml
      RecipientToken:
        allOf: [{$ref: '#/components/schemas/OpaqueId'}]
        examples: [rct_01JAT1AS00000000000001]
      ResolveRecipientRequest:
        type: object
        additionalProperties: false
        required: [source_wallet_id, destination]
        properties:
          source_wallet_id: {$ref: '#/components/schemas/WalletId'}
          destination: {$ref: '#/components/schemas/TransferDestination'}
      RecipientResolution:
        type: object
        additionalProperties: false
        required: [recipient_token, recipient, currency, expires_at]
        properties:
          recipient_token: {$ref: '#/components/schemas/RecipientToken'}
          recipient:
            type: object
            additionalProperties: false
            required: [name_masked]
            properties:
              name_masked: {type: string, minLength: 4, maxLength: 400}
          currency: {$ref: '#/components/schemas/Currency'}
          expires_at: {type: string, format: date-time}
  ```
- `Problem.code` gains `TRANSFER_DESTINATION_UNAVAILABLE` (422, not retryable). Add its row to the transfer table of `docs/atlas-prd/03-contracts/ERROR_CATALOG.md` in this pull request, with the meaning "The destination cannot receive this transfer; the reason is not disclosed".

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_transfer_resolutions.sql` | below |
| `db/migrations/NNNN_identity_transfer_resolve_permission.sql` | `transfer.resolve_recipient` for `customer_self`, `merchant_operator` and `merchant_admin` |
| `internal/transfer/transfer.go` | package comment, two errors, `Service`, `New` |
| `internal/transfer/recipient.go` | `RecipientToken`, `Recipient`, `Resolve`, `mask` |
| `cmd/api/internal/server/recipients.go` | wire types, one handler |
| tests | below |

```sql
-- file: db/migrations/NNNN_transfer_resolutions.sql
CREATE SCHEMA atlas_transfer AUTHORIZATION atlas_migration;
REVOKE ALL ON SCHEMA atlas_transfer FROM PUBLIC;
GRANT USAGE ON SCHEMA atlas_transfer TO atlas_api, atlas_worker, atlas_reporting_read;

-- Which wallet an organization was shown the owner of, for which of its own
-- wallets, and until when. The key is the recipient token.
CREATE TABLE atlas_transfer.resolutions (
    resolution_id         uuid        NOT NULL,
    owner_id              uuid        NOT NULL,  -- the organization that asked
    source_wallet_id      uuid        NOT NULL,
    destination_wallet_id uuid        NOT NULL,
    created_by            uuid        NOT NULL,
    created_at            timestamptz NOT NULL,
    expires_at            timestamptz NOT NULL,
    CONSTRAINT resolutions_pkey PRIMARY KEY (resolution_id),
    CONSTRAINT resolutions_source_wallet_id_fkey FOREIGN KEY (source_wallet_id) REFERENCES atlas_wallet.wallets (wallet_id),
    CONSTRAINT resolutions_destination_wallet_id_fkey FOREIGN KEY (destination_wallet_id) REFERENCES atlas_wallet.wallets (wallet_id),
    CONSTRAINT resolutions_source_wallet_id_destination_wallet_id_check CHECK (source_wallet_id <> destination_wallet_id),
    CONSTRAINT resolutions_expires_at_check CHECK (expires_at > created_at)
);
-- The purge takes the oldest first.
CREATE INDEX resolutions_expires_at_idx ON atlas_transfer.resolutions (expires_at);

GRANT SELECT, INSERT ON atlas_transfer.resolutions TO atlas_api;
GRANT SELECT, DELETE ON atlas_transfer.resolutions TO atlas_worker;
GRANT SELECT ON atlas_transfer.resolutions TO atlas_reporting_read;
```

```go
// file: internal/transfer/transfer.go

// Package transfer moves money between two wallets inside Atlas.
package transfer

var (
	// ErrSameWallet reports a transfer from a wallet to itself.
	ErrSameWallet = errors.New("transfer: source and destination are the same wallet")
	// ErrDestinationUnavailable reports a destination that cannot receive this
	// transfer. It does not say why: the sender may not learn that.
	ErrDestinationUnavailable = errors.New("transfer: destination unavailable")
)

// Service holds what transfer use cases depend on.
type Service struct {
	now   func() time.Time
	authz *identity.Authorizer
}

func New(now func() time.Time, authz *identity.Authorizer) *Service {
	return &Service{now: now, authz: authz}
}
```

```go
// file: internal/transfer/recipient.go

type recipientKind struct{}

func (recipientKind) Prefix() string { return "rct" }

// RecipientToken names a wallet whose owner its holder has been shown. It is
// not a secret and gives no permission: it is good only for the organization
// and the source wallet it was issued for, until it expires.
type RecipientToken = id.ID[recipientKind]

// recipientTokenLife is how long a sender may take between seeing a recipient
// and sending to it.
const recipientTokenLife = 10 * time.Minute

// Recipient is what a sender may see of a wallet before sending to it.
type Recipient struct {
	Token      RecipientToken
	MaskedName string // the first character of each word of the owner's name
	Currency   money.Currency
	ExpiresAt  time.Time
}

// Resolve is the input to Service.Resolve.
type Resolve struct {
	Source      wallet.ID
	Destination wallet.ID
}

const insertResolution = `
	INSERT INTO atlas_transfer.resolutions
		(resolution_id, owner_id, source_wallet_id, destination_wallet_id, created_by, created_at, expires_at)
	VALUES ($1, $2, $3, $4, $5, $6, $7)`

// Resolve shows the sender who owns the wallet they are about to send to and
// issues the token a transfer names that wallet by. It moves nothing.
func (s *Service) Resolve(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd Resolve) (Recipient, error) {
	src, err := wallet.Find(ctx, tx, cmd.Source)
	if errors.Is(err, wallet.ErrNotFound) {
		return Recipient{}, s.authz.Missing(ctx, tx, actor, identity.TransferResolveRecipient, identity.Resource{Type: "wallet", ID: cmd.Source.Bytes()})
	}
	if err != nil {
		return Recipient{}, err
	}
	allowed, err := s.authz.Require(ctx, tx, actor, identity.TransferResolveRecipient, src.Resource())
	if err != nil {
		return Recipient{}, err
	}
	if cmd.Destination == cmd.Source {
		return Recipient{}, allowed.Refuse(ErrSameWallet)
	}
	dst, err := wallet.Find(ctx, tx, cmd.Destination)
	if errors.Is(err, wallet.ErrNotFound) {
		return Recipient{}, allowed.Refuse(ErrDestinationUnavailable)
	}
	if err != nil {
		return Recipient{}, err
	}
	usable, err := receives(ctx, tx, dst, src.Currency)
	if err != nil {
		return Recipient{}, err
	}
	if !usable {
		return Recipient{}, allowed.Refuse(ErrDestinationUnavailable)
	}
	name, err := identity.OrganizationName(ctx, tx, dst.Owner)
	if err != nil {
		return Recipient{}, err
	}

	at := s.now()
	r := Recipient{
		Token: id.New[recipientKind](), MaskedName: mask(name),
		Currency: dst.Currency, ExpiresAt: at.Add(recipientTokenLife),
	}
	_, err = tx.Exec(ctx, insertResolution, r.Token, src.Owner, src.ID, dst.ID, actor.PrincipalID, at, r.ExpiresAt)
	if err != nil {
		return Recipient{}, fmt.Errorf("insert recipient resolution: %w", err)
	}
	if err := allowed.Audit(ctx, tx, at); err != nil {
		return Recipient{}, err
	}
	return r, nil
}

// receives reports whether dst can be sent money in currency now.
func receives(ctx context.Context, db pg.DB, dst wallet.Wallet, currency money.Currency) (bool, error) {
	if dst.Currency != currency {
		return false, nil
	}
	balances, err := ledger.Balances(ctx, db, dst.Account)
	if err != nil {
		return false, err
	}
	return len(balances) == 1 && balances[0].Status == ledger.Active, nil
}

// mask reduces a name to the first character of each word: enough to notice
// a wrong recipient, too little to learn who owns a wallet.
func mask(name string) string {
	words := strings.Fields(name)
	for i, w := range words {
		first, _ := utf8.DecodeRuneInString(w)
		words[i] = string(first) + "***"
	}
	return strings.Join(words, " ")
}
```

The row is the record of who asked about which wallet. The audit entry names the source wallet, as every decision about a transfer does, and the row names the destination; both carry the actor and the time. The worker deletes a row seven days after it expired:

```go
// file: internal/transfer/recipient.go, continued

// The subquery has no locking clause. PostgreSQL gives a row lock only to a
// role that may update the table, and the worker may read and delete here and
// nothing else: with FOR UPDATE SKIP LOCKED this statement fails with 42501.
// Two passes at once choose the same rows; the second waits for the first and
// deletes what is left.
const purgeResolutions = `
	DELETE FROM atlas_transfer.resolutions
	WHERE resolution_id IN (
		SELECT resolution_id
		FROM atlas_transfer.resolutions
		WHERE expires_at < $1
		ORDER BY expires_at
		LIMIT $2)`

// PurgeResolutions deletes up to limit resolutions that expired before the
// given time, oldest first, and reports how many it deleted. A resolution is
// the record of who asked about which wallet, so the worker keeps each one
// for a while after it has expired.
func PurgeResolutions(ctx context.Context, db pg.DB, before time.Time, limit int) (int64, error) {
	tag, err := db.Exec(ctx, purgeResolutions, before, limit)
	if err != nil {
		return 0, fmt.Errorf("purge recipient resolutions: %w", err)
	}
	return tag.RowsAffected(), nil
}
```

```go
// file: cmd/api/internal/server/recipients.go

// destinationBody is how a wallet is named as a destination: in this request,
// and in every transfer the API shows (P3-1).
type destinationBody struct {
	Type     string    `json:"type"`
	WalletID wallet.ID `json:"wallet_id"`
}

type resolveRecipientRequest struct {
	SourceWalletID wallet.ID       `json:"source_wallet_id"`
	Destination    destinationBody `json:"destination"`
}

func (q resolveRecipientRequest) command() (transfer.Resolve, error) {
	switch {
	case q.SourceWalletID.IsZero():
		return transfer.Resolve{}, invalidField("source_wallet_id")
	case q.Destination.Type != "atlas_wallet":
		return transfer.Resolve{}, invalidField("destination/type")
	case q.Destination.WalletID.IsZero(), q.Destination.WalletID == q.SourceWalletID:
		return transfer.Resolve{}, invalidField("destination/wallet_id")
	}
	return transfer.Resolve{Source: q.SourceWalletID, Destination: q.Destination.WalletID}, nil
}

type maskedRecipient struct {
	NameMasked string `json:"name_masked"`
}

type recipientResponse struct {
	RecipientToken transfer.RecipientToken `json:"recipient_token"`
	Recipient      maskedRecipient         `json:"recipient"`
	Currency       string                  `json:"currency"`
	ExpiresAt      time.Time               `json:"expires_at"`
}

func (a *API) resolveRecipient(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
	req, raw, err := decode[resolveRecipientRequest](w, r)
	if err != nil {
		return err
	}
	cmd, err := req.command()
	if err != nil {
		return err
	}
	return a.command(w, r, actor, raw, func(ctx context.Context, tx pgx.Tx) (result, error) {
		found, err := a.transfers.Resolve(ctx, tx, actor, cmd)
		if err != nil {
			return result{}, err
		}
		return result{status: http.StatusCreated, body: recipientResponse{
			RecipientToken: found.Token,
			Recipient:      maskedRecipient{NameMasked: found.MaskedName},
			Currency:       found.Currency.Code(),
			ExpiresAt:      found.ExpiresAt,
		}}, nil
	})
}
```

The answer is `201` without a `Location`, as the contract's quote is: a resolution is made, and it cannot be fetched again. Its replay under the same idempotency key is the stored response, token included; the token is not a secret (§2).

**Modify**

- `internal/wallet`: export `Wallet.Resource()`; add the function other modules use to look at a wallet, with this comment:

  ```go
  // Find returns the wallet without locking it. It does not authorize: it is
  // for use cases of other modules, which must.
  func Find(ctx context.Context, db pg.DB, id ID) (Wallet, error)
  ```

  It returns `ErrNotFound` when there is no row.
- `internal/identity`: one function, in the file that holds the organization queries, with this comment:

  ```go
  // OrganizationName returns the name an organization shows to others. It
  // does not authorize, and the name is another tenant's data: the one caller
  // is the recipient confirmation of a transfer, which shows it masked.
  func OrganizationName(ctx context.Context, db pg.DB, tenant TenantID) (string, error)
  ```

  It selects `display_name` by `tenant_id`. A tenant that does not exist is an error of the system here, because a wallet's owner always exists.
- `internal/identity/permissions.go`: `TransferResolveRecipient Permission = "transfer.resolve_recipient"` with its rule. Kinds: customer and merchant; no purpose; no step-up; the scope the wallet permissions of P2-1 use. The migration grants it to `customer_self`, `merchant_operator` and `merchant_admin`. The three matrix tests of R4-3 (`TestRolePermissionMatrix`, `TestRoleGrantsAreAsRatified`, `TestEveryPermissionHasARule`) gain it.
- `cmd/api/internal/server/errors.go`, one line each: `transfer.ErrDestinationUnavailable` → 422 `TRANSFER_DESTINATION_UNAVAILABLE`; `transfer.ErrSameWallet` → 422 `VALIDATION_FAILED` (the handler refuses it first, naming the member; the line is for any other caller). Neither is retryable.
- `routes.go`: one line, `a.session`. `server.New` builds `transfer.New`.
- `internal/layout_test.go`: `transfer: {identity, ledger, wallet}`.
- `cmd/worker/main.go`: the purge loop of R2-8 calls `transfer.PurgeResolutions` beside the other two purges, with the time seven days before now and the same 1,000 rows a pass. The seven days are a constant beside the loop's other numbers, `resolutionsKept = 7 * 24 * time.Hour`.
- `db/db_test.go` `TestRolePrivileges`: `atlas_api` holds `SELECT` and `INSERT` on `atlas_transfer.resolutions`; `atlas_worker` holds `SELECT` and `DELETE`; `atlas_reporting_read` holds `SELECT`; no role may `UPDATE` a resolution.

**Tests first**

`internal/transfer` (real database; two organizations, each with wallets opened through `wallet.Service.Open`; the clock is a variable the test sets; a refusal made after authorization, in tests 3 and 4, is also asserted to be a `*identity.RefusedError` whose target is the source wallet):

1. `TestResolveShowsInitialsAndIssuesAToken` — the owner of wallet B is named `Acme Trading Ltd`; A's member resolves B: `MaskedName` is `A*** T*** L***`, the currency is B's, `ExpiresAt` is the clock's time plus ten minutes; one `allowed` audit entry for `transfer.resolve_recipient` on wallet A by that actor.
2. `TestResolveFollowsTheRole` — `customer_self`, `merchant_operator` and `merchant_admin` may; `merchant_viewer` and a machine credential may not (`identity.ErrDenied`, not concealed).
3. `TestTheSourceWalletIsNotARecipient` — `ErrSameWallet`; no row.
4. `TestUnusableRecipientsGetOneAnswer` — table: an identifier that matches no wallet; a wallet of another currency; a frozen one; a closed one. Each is `ErrDestinationUnavailable`, and no row is written.
5. `TestResolvingFromAnotherOrganizationsWalletLooksMissing` — another organization's wallet as the source, and an identifier that matches nothing, both give a concealed `*identity.DeniedError`.
6. `TestMaskKeepsTheFirstCharacterOfEachWord` — table of name and result: `Acme Trading Ltd` → `A*** T*** L***`; `ada   obi` → `a*** o***`; `Ünal` → `Ü***`; `Q` → `Q***`; `株式会社 東京` → `株*** 東***`.
7. `TestAResolutionRecordsWhoAskedAndWhenItEnds` — the row holds the asking organization, the source, the destination, the actor, the clock's time and that time plus ten minutes. Resolving the same pair again gives another token and a second row.
8. `TestPurgeRemovesOnlyResolutionsLongExpired` — the purge runs as `atlas_worker`. Of three resolutions, expired eight days ago, expired six days ago and still good, a purge for the clock's time minus seven days removes the first and reports 1. With two rows that old and `limit` 1, one pass removes one. The same call as `atlas_api` fails with `42501`.

`cmd/api/internal/server` (through `apitest`):

9. `TestResolveRecipientRefusesMalformedRequests` — two tables, and no row has any effect. *What cannot be decoded* is 400 `REQUEST_MALFORMED`: an unknown member at the top level, and one inside `destination`; a `wallet_id` that is not an identifier. *What decodes and is not allowed* is 422 `VALIDATION_FAILED` with one entry in `errors`: `source_wallet_id` missing (`/source_wallet_id`); `destination` missing, or its `type` `beneficiary` (`/destination/type`); a destination without `wallet_id`, or one that is the source wallet (`/destination/wallet_id`).
10. `TestSameKeyResolvesOnce` — the second response is byte-identical and carries `Idempotency-Replayed: true`; one row.
11. `TestAResolutionShowsInitialsAndCurrencyOnly` — the owner's name and its organization identifier appear nowhere in the response's bytes or headers.
12. `TestAnUnusableRecipientIsRefusedAndAudited` — an identifier that matches nothing: 422 `TRANSFER_DESTINATION_UNAVAILABLE`, and exactly one `refused` audit entry with that reason, whose target is the source wallet and which names a decision.
13. The conformance suite gains the operation, every documented error with its code, and its case of `TestOthersResourcesLookLikeMissingOnes` (another organization's wallet as the source).

**Steps**

1. Contract and generated types.
2. The identity permission and `OrganizationName`. Wallet `Find` and `Resource`.
3. Migrations; `internal/transfer` with tests 1–8, in order; the worker's purge call.
4. The handler and the error mappings with tests 9–13.

**Accept** `task check`; `task test:db`; `task db:drill`; by hand on `task up`: sign in as the seeded merchant and take its NGN wallet's identifier from `GET /v1/wallets`; sign in as the seeded customer and resolve that wallet with `curl`: the answer shows the merchant's initials and `NGN`.

**Do not** add an alias, a search by name, phone or email, an address book, a `GET` for a resolution, a way to list them, a used-once flag, a loop of its own for the purge, or the owner's full name anywhere in the answer. Do not check the organization's status: what makes a wallet unusable is the wallet's own state.

**Commit** `transfer: confirm a recipient before sending`

---

## P3-1 · Create and read a transfer

**Goal** A signed-in customer or merchant member can send money to a wallet they have confirmed, exactly once per request, within limits, with a second factor for large amounts, and nothing about a failure is ambiguous.

**Needs** P3-0.

**Read first** `go.md` G-14…G-30, §13; `http.md` H-1…H-14, §5, §6; `sql.md` §1, §3; `testing.md` §3 (the use-case checklist); [P1-ledger.md](P1-ledger.md) §2, §3; `internal/transfer/` as P3-0 left it; the operations `createTransfer`, `getTransfer` and the schemas `Transfer`, `CreateTransferRequest`, `TransferStatus` in `openapi.planned.yaml`.

**Contract first** Move the two operations and three schemas to `openapi.yaml`, changed only as follows:

- `CreateTransferRequest` moves without `quote_id`, and its `destination` refers to a new schema, placed beside `TransferDestination`:

  ```yaml
      TransferRecipient:
        oneOf:
          - type: object
            additionalProperties: false
            required: [type, recipient_token]
            properties:
              type: {const: atlas_wallet}
              recipient_token: {$ref: '#/components/schemas/RecipientToken'}
  ```

  A request names its recipient by the token of P3-0 and by nothing else (D-21): a `wallet_id` there is an unknown member. The `internal` example's destination becomes `{type: atlas_wallet, recipient_token: rct_01JAT1AS00000000000001}`.
- `Transfer` moves with one member added, `description: {type: string, maxLength: 280}`, not required: the description the transfer was created with, as it is stored (D-21). `TransferStatus` moves whole. The server omits the optional members it has nothing to say for.
- `createTransfer`: add the `XAtlasCSRFToken` parameter; remove the `202` response and the `external` example; remove the `429` response, because session routes have no rate limit (`http.md` H-12) and an operation documents only what it can answer (H-14); add, by `$ref`, the responses H-14 requires and the operation lacks: `400`, `401`, `404` (`NotFoundOrConcealed`), `413`, `415` and `503`; add `423` by `$ref` to a new shared response `Locked`, written like `Conflict` beside it (the description "The resource cannot be used in its present state", and `application/problem+json` with `Problem`). Its `403` stays `StepUpRequired`.
- `getTransfer`: remove the `ETag` header. It returns with the first operation that takes `If-Match`. Add `400`, `401`, `403` (`Forbidden`) and `503`.
- `Problem.code` gains three codes. All are in `docs/atlas-prd/03-contracts/ERROR_CATALOG.md` already and are used with its statuses (`http.md` H-13): `INSUFFICIENT_AVAILABLE_BALANCE` (422), `TRANSACTION_LIMIT_EXCEEDED` (422) and `WALLET_FROZEN` (423). `TRANSFER_DESTINATION_UNAVAILABLE` is there since P3-0.
- `StepUpChallengeRequest.action` gains `transfer.create_large`.

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_transfer.sql` | below |
| `db/migrations/NNNN_identity_transfer_permissions.sql` | `transfer.create`, `transfer.create_large` for `customer_self`, `merchant_operator`, `merchant_admin`; `transfer.read` for those and `merchant_viewer` |
| `internal/transfer/transfer.go` | exists since P3-0 and is shown whole below, as this slice leaves it: it gains `ID`, three errors, `Transfer`, the ledger in `Service` and `New`, and `Create` |
| `internal/transfer/recipient.go` | exists since P3-0; gains `recipient`, below |
| `internal/transfer/policy.go` | the limits of a transfer |
| `internal/wallet/limit.go` | the daily total of a wallet |
| `internal/transfer/text.go` | `clean` |
| `internal/transfer/read.go` | `Get`, the row reader |
| `cmd/api/internal/server/transfers.go` | wire types, two handlers |
| tests | below |

```sql
-- file: db/migrations/NNNN_transfer.sql
SET LOCAL ROLE atlas_ledger_owner;
-- Journals are never deleted, so another module's table may point at one.
GRANT REFERENCES (journal_id) ON atlas_ledger.journals TO atlas_migration;
RESET ROLE;

-- The schema exists since the migration of P3-0.
CREATE TABLE atlas_transfer.transfers (
    transfer_id           uuid        NOT NULL,
    owner_id              uuid        NOT NULL,  -- the organization that sent it
    source_wallet_id      uuid        NOT NULL,
    destination_wallet_id uuid        NOT NULL,
    amount_minor          bigint      NOT NULL,
    currency              text        NOT NULL,
    client_reference      text        NOT NULL,  -- the sender's own label; not unique
    description           text,                  -- NULL when the sender gave none
    journal_id            uuid        NOT NULL,  -- the posting that moved the money
    policy_version        integer     NOT NULL,  -- the limits it was checked against
    created_by            uuid        NOT NULL,
    created_at            timestamptz NOT NULL,
    CONSTRAINT transfers_pkey PRIMARY KEY (transfer_id),
    CONSTRAINT transfers_journal_id_key UNIQUE (journal_id),
    CONSTRAINT transfers_source_wallet_id_fkey FOREIGN KEY (source_wallet_id) REFERENCES atlas_wallet.wallets (wallet_id),
    CONSTRAINT transfers_destination_wallet_id_fkey FOREIGN KEY (destination_wallet_id) REFERENCES atlas_wallet.wallets (wallet_id),
    CONSTRAINT transfers_journal_id_fkey FOREIGN KEY (journal_id) REFERENCES atlas_ledger.journals (journal_id),
    CONSTRAINT transfers_source_wallet_id_destination_wallet_id_check CHECK (source_wallet_id <> destination_wallet_id),
    CONSTRAINT transfers_amount_minor_check CHECK (amount_minor > 0),
    CONSTRAINT transfers_currency_check CHECK (currency ~ '^[A-Z]{3}$'),
    CONSTRAINT transfers_client_reference_check CHECK (char_length(client_reference) BETWEEN 1 AND 100),
    CONSTRAINT transfers_description_check CHECK (char_length(description) BETWEEN 1 AND 280),
    CONSTRAINT transfers_policy_version_check CHECK (policy_version >= 1)
);

-- The newest transfers of an organization, and the same narrowed to one reference.
CREATE INDEX transfers_owner_id_transfer_id_idx
    ON atlas_transfer.transfers (owner_id, transfer_id);
CREATE INDEX transfers_owner_id_client_reference_transfer_id_idx
    ON atlas_transfer.transfers (owner_id, client_reference, transfer_id);
-- What a wallet has sent since a moment, answered from the index alone, for
-- the view below.
CREATE INDEX transfers_source_wallet_id_created_at_idx
    ON atlas_transfer.transfers (source_wallet_id, created_at) INCLUDE (amount_minor);
CREATE INDEX transfers_destination_wallet_id_idx
    ON atlas_transfer.transfers (destination_wallet_id);

GRANT SELECT, INSERT ON atlas_transfer.transfers TO atlas_api;
GRANT SELECT ON atlas_transfer.transfers TO atlas_worker, atlas_reporting_read;

-- What left each wallet, and when: the rows the daily total of a wallet is the
-- sum of. A module that adds a way for money to leave a wallet replaces this
-- view with one that lists its rows too, in the migration that creates them.
-- security_invoker: the reader needs its own right to every table underneath.
CREATE VIEW atlas_wallet.outgoing WITH (security_invoker = true) AS
SELECT source_wallet_id AS wallet_id, amount_minor, created_at
FROM atlas_transfer.transfers;

GRANT SELECT ON atlas_wallet.outgoing TO atlas_api;
```

The view is an ordinary one: it stores nothing, so it needs no line in `DECISIONS.md` (S-8 asks for one only for a materialised view), and it cannot be behind. Its columns are the contract between the modules: a later `CREATE OR REPLACE VIEW` must give the same three, with the same names, types and order, and must repeat `WITH (security_invoker = true)`.

Wallets and journals are never deleted, so the foreign keys can never block anything; they exist so that a transfer cannot name a wallet or a journal that is not there.

```go
// file: internal/transfer/policy.go

// limits is what one currency allows, in minor units.
type limits struct {
	perTransfer int64 // the most one transfer may move
	stepUpFrom  int64 // from this amount the sender must have stepped up
}

// policyVersion names the numbers below and the wallet's daily total
// (internal/wallet/limit.go), and is stored on every transfer. Raise it
// whenever a number in either place changes.
const policyVersion = 1

var policy = map[string]limits{
	"NGN": {perTransfer: 500_000_000, stepUpFrom: 50_000_000}, // ₦5m, ₦500k
	"USD": {perTransfer: 500_000, stepUpFrom: 50_000},         // $5k, $500
}

// permissionFor returns the permission a transfer of amount needs. A currency
// with no limits needs the stricter one and is then over every limit.
func permissionFor(amount money.Amount) identity.Permission {
	if amount.MinorUnits() >= policy[amount.Currency().Code()].stepUpFrom {
		return identity.TransferCreateLarge
	}
	return identity.TransferCreate
}

// tooLarge reports whether amount is more than one transfer may move.
func tooLarge(amount money.Amount) bool {
	return amount.MinorUnits() > policy[amount.Currency().Code()].perTransfer
}
```

```go
// file: internal/wallet/limit.go

package wallet

// dailyTotal is the most that may leave one wallet in any 24 hours, in minor
// units, by every way out together. Every module that moves money out of a
// wallet stores a policy version with what it moved: whoever changes a number
// here raises all of them.
var dailyTotal = map[string]int64{
	"NGN": 2_000_000_000, // ₦20m
	"USD": 2_000_000,     // $20k
}

const sentSince = `
	SELECT COALESCE(sum(amount_minor), 0)::bigint
	FROM atlas_wallet.outgoing
	WHERE wallet_id = $1 AND created_at > $2`

// WithinDailyTotal reports whether amount may still leave the wallet at the
// moment at, on top of what left it in the 24 hours before. A currency with no
// number may send nothing.
//
// Call it after the ledger has moved or reserved the money, and before the row
// that records it is inserted. The ledger holds the balance row of the wallet's
// account from then until the transaction ends, so nothing else that leaves the
// wallet is between its own ledger call and its commit, and two of them cannot
// both read the same total.
func WithinDailyTotal(ctx context.Context, tx pgx.Tx, source ID, amount money.Amount, at time.Time) (bool, error) {
	var sent int64
	if err := tx.QueryRow(ctx, sentSince, source, at.Add(-24*time.Hour)).Scan(&sent); err != nil {
		return false, fmt.Errorf("sum what left the wallet: %w", err)
	}
	return sent <= dailyTotal[amount.Currency().Code()]-amount.MinorUnits(), nil
}
```

**A wallet has no lock of its own.** What keeps two transfers from one wallet apart is the row the ledger locks anyway: the posting takes the balance row of the source account and holds it until the transaction ends. A payout's reservation (P4-1) takes the same row first, which is what will keep a transfer and a payout apart too. The order, in both, is: the ledger's row, then the total, then the row that will count. So the daily total is read after the posting, and a transfer that is over it is refused then; the refusal ends the transaction's work, and the posting goes with it (`http.md` §5; test 13 and test 28). The limit on one transfer needs no read and is checked before anything is written. A transfer that is over the daily limit and is also more than the wallet holds is refused for the funds, because the ledger looks first.

This was run on PostgreSQL 18.4 as `atlas_api`, under the role's own limits: twenty transfers of 100 at once from one wallet, with a daily limit of 1,000. Ten committed, the wallet had sent exactly 1,000, and the ten that were refused left no journal. With the total read through the view, transfers and payouts together were raced on PostgreSQL 18.7; [P4](P4-payouts.md) §2 says what was run.

Two other ways of holding a wallet were tried and are not used. The wallet's own row cannot be locked by the API role: PostgreSQL gives `FOR NO KEY UPDATE`, and `FOR KEY SHARE` too, only to a role that may update the table (`42501`), and no role may update a wallet. An advisory lock named for the wallet works, but its queue is one wait: `lock_timeout` covers the whole of it. With the role's 250 ms, of twenty transactions that each held the lock for 15 ms, four ended in a lock timeout, and at 25 ms ten did. A row lock is handed over at each commit and the limit starts again for each wait: the same twenty waited up to a second for the balance row and none timed out. Do not add either.

```go
// file: internal/transfer/transfer.go

// Package transfer moves money between two wallets inside Atlas.
package transfer

type kind struct{}

func (kind) Prefix() string { return "trf" }

// ID identifies a transfer.
type ID = id.ID[kind]

var (
	// ErrSameWallet reports a transfer from a wallet to itself.
	ErrSameWallet = errors.New("transfer: source and destination are the same wallet")
	// ErrCurrencyMismatch reports an amount that is not in the source wallet's currency.
	ErrCurrencyMismatch = errors.New("transfer: amount is not in the wallet's currency")
	// ErrLimitExceeded reports a transfer above what the policy allows.
	ErrLimitExceeded = errors.New("transfer: limit exceeded")
	// ErrSourceNotActive reports that the sender's wallet cannot move money.
	ErrSourceNotActive = errors.New("transfer: source wallet not active")
	// ErrDestinationUnavailable reports a destination that cannot receive this
	// transfer. It does not say why: the sender may not learn that.
	ErrDestinationUnavailable = errors.New("transfer: destination unavailable")
)

// Transfer is money moved from one wallet to another. It exists only once the
// movement has been posted.
type Transfer struct {
	ID          ID
	Owner       identity.TenantID // the organization that sent it
	Source      wallet.ID
	Destination wallet.ID
	Amount      money.Amount
	Reference   string // the sender's own label
	Description string
	Journal     ledger.JournalID
	CreatedBy   identity.PrincipalID
	CreatedAt   time.Time
}

// Service holds what transfer use cases depend on.
type Service struct {
	now    func() time.Time
	authz  *identity.Authorizer
	ledger *ledger.Ledger
}

func New(now func() time.Time, authz *identity.Authorizer, l *ledger.Ledger) *Service {
	return &Service{now: now, authz: authz, ledger: l}
}

// Create is the input to Service.Create.
type Create struct {
	Source      wallet.ID
	Recipient   RecipientToken // from Service.Resolve, for this source wallet
	Amount      money.Amount
	Reference   string
	Description string
}

// Create moves money between two wallets of one currency. When it returns
// without an error the money has moved. When it returns an error the
// transaction must end without committing, as the caller's does: the daily
// total is checked after the posting, so a refusal can follow a posting.
func (s *Service) Create(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd Create) (Transfer, error) {
	perm := permissionFor(cmd.Amount)
	src, err := wallet.Find(ctx, tx, cmd.Source)
	if errors.Is(err, wallet.ErrNotFound) {
		return Transfer{}, s.authz.Missing(ctx, tx, actor, perm, identity.Resource{Type: "wallet", ID: cmd.Source.Bytes()})
	}
	if err != nil {
		return Transfer{}, err
	}
	allowed, err := s.authz.Require(ctx, tx, actor, perm, src.Resource())
	if err != nil {
		return Transfer{}, err
	}

	at := s.now()
	if cmd.Amount.Currency() != src.Currency {
		return Transfer{}, allowed.Refuse(ErrCurrencyMismatch)
	}
	if tooLarge(cmd.Amount) {
		return Transfer{}, allowed.Refuse(ErrLimitExceeded)
	}
	dst, confirmed, err := recipient(ctx, tx, cmd.Recipient, src, at)
	if err != nil {
		return Transfer{}, err
	}
	if !confirmed {
		return Transfer{}, allowed.Refuse(ErrDestinationUnavailable)
	}

	t := Transfer{
		ID: id.New[kind](), Owner: src.Owner, Source: src.ID, Destination: dst.ID, Amount: cmd.Amount,
		Reference: cmd.Reference, Description: clean(cmd.Description),
		CreatedBy: actor.PrincipalID, CreatedAt: at,
	}
	t.Journal, err = s.ledger.PostTransfer(ctx, tx, ledger.Transfer{
		Reference: t.ID.Bytes(), From: src.Account, To: dst.Account,
		Amount: t.Amount, Actor: actor.Subject(), At: at,
	})
	if errors.Is(err, ledger.ErrAccountNotActive) {
		return Transfer{}, notActive(ctx, tx, allowed, src)
	}
	if errors.Is(err, ledger.ErrInsufficientFunds) {
		return Transfer{}, allowed.Refuse(err)
	}
	if err != nil {
		return Transfer{}, err
	}
	// The posting now holds the source account's balance row, so nothing else
	// can leave this wallet until this transaction ends.
	within, err := wallet.WithinDailyTotal(ctx, tx, src.ID, cmd.Amount, at)
	if err != nil {
		return Transfer{}, err
	}
	if !within {
		return Transfer{}, allowed.Refuse(ErrLimitExceeded)
	}
	if err := insert(ctx, tx, t); err != nil {
		return Transfer{}, err
	}
	if err := allowed.Audit(ctx, tx, at); err != nil {
		return Transfer{}, err
	}
	return t, nil
}

// notActive returns the refusal for a transfer the ledger stopped because one
// of its accounts cannot move money. The ledger does not say which. The sender
// may learn about their own wallet; about the recipient's, only that the
// transfer cannot be made.
func notActive(ctx context.Context, db pg.DB, allowed identity.Decision, src wallet.Wallet) error {
	balances, err := ledger.Balances(ctx, db, src.Account)
	if err != nil {
		return err
	}
	if len(balances) == 1 && balances[0].Status != ledger.Active {
		return allowed.Refuse(ErrSourceNotActive)
	}
	return allowed.Refuse(ErrDestinationUnavailable)
}
```

```go
// file: internal/transfer/recipient.go, added

const confirmedDestination = `
	SELECT destination_wallet_id
	FROM atlas_transfer.resolutions
	WHERE resolution_id = $1 AND owner_id = $2 AND source_wallet_id = $3 AND expires_at > $4`

// recipient returns the wallet a token names. A token counts only for the
// organization and the source wallet it was issued for, and only until it
// expires. Any other token is reported as not confirmed, with no reason.
func recipient(ctx context.Context, db pg.DB, token RecipientToken, src wallet.Wallet, at time.Time) (wallet.Wallet, bool, error) {
	var to wallet.ID
	err := db.QueryRow(ctx, confirmedDestination, token, src.Owner, src.ID, at).Scan(&to)
	if errors.Is(err, pgx.ErrNoRows) {
		return wallet.Wallet{}, false, nil
	}
	if err != nil {
		return wallet.Wallet{}, false, fmt.Errorf("load recipient resolution: %w", err)
	}
	// A resolution's wallet always exists: the foreign key says so, and
	// wallets are never deleted. A missing one is a fault, not an answer.
	dst, err := wallet.Find(ctx, db, to)
	if err != nil {
		return wallet.Wallet{}, false, fmt.Errorf("load confirmed recipient: %w", err)
	}
	return dst, true, nil
}
```

`Create` does not compare currencies or wallets with the destination. A resolution is issued only for another wallet of the source's currency, a wallet's currency never changes, and both tables carry the `CHECK` that source and destination differ. What can change in ten minutes is whether the destination may receive money, and the ledger decides that under its own locks when it posts: that is the revalidation ITR-005 asks for.

Every refusal `Create` makes after `Require` has allowed the action goes through `allowed.Refuse` (`go.md` G-18). The audit entry of a refused transfer then names the source wallet and the decision, and that entry is the record of the attempt (§2): without the wrapping it would say that something was refused and not what. A failure of the system (a query that did not run) is returned as it is and is never wrapped.

`insert` writes the row with `policyVersion` and `NULLIF($n, '')` for the description; readers select `COALESCE(description, '')`. One `scanTransfer` serves every query.

`Get(ctx, db, actor, id)` in `read.go`: load; if there is no row, return `s.authz.Missing(…, identity.TransferRead, identity.Resource{Type: "transfer", ID: id.Bytes()})`; otherwise `Require` `identity.TransferRead` on `identity.Resource{Type: "transfer", ID: t.ID.Bytes(), Tenant: t.Owner}` and return the transfer.

```go
// file: internal/transfer/text.go

// clean makes text safe to store and show anywhere: control characters and
// characters that reorder text become spaces, and runs of space collapse.
// It does not escape anything. Escaping belongs to whatever renders the text.
func clean(s string) string {
	s = strings.Map(func(r rune) rune {
		if unicode.IsControl(r) || unicode.Is(unicode.Bidi_Control, r) {
			return ' '
		}
		return r
	}, s)
	return strings.Join(strings.Fields(s), " ")
}
```

```go
// file: cmd/api/internal/server/transfers.go

// recipientBody is how a request says where the money goes: by the token of
// a recipient the sender has been shown (recipients.go), never by a wallet.
type recipientBody struct {
	Type           string                  `json:"type"`
	RecipientToken transfer.RecipientToken `json:"recipient_token"`
}

type createTransferRequest struct {
	SourceWalletID  wallet.ID     `json:"source_wallet_id"`
	Destination     recipientBody `json:"destination"`
	Amount          money.Amount  `json:"amount"`
	ClientReference string        `json:"client_reference"`
	Description     string        `json:"description,omitzero"`
}

// command checks presence and ranges (label is in request.go). Rules that need
// the wallets belong to the use case.
func (q createTransferRequest) command() (transfer.Create, error) {
	switch {
	case q.SourceWalletID.IsZero():
		return transfer.Create{}, invalidField("source_wallet_id")
	case q.Destination.Type != "atlas_wallet":
		return transfer.Create{}, invalidField("destination/type")
	case q.Destination.RecipientToken.IsZero():
		return transfer.Create{}, invalidField("destination/recipient_token")
	case !q.Amount.IsPositive():
		return transfer.Create{}, invalidField("amount")
	case !label(q.ClientReference, 1, 100):
		return transfer.Create{}, invalidField("client_reference")
	case utf8.RuneCountInString(q.Description) > 280:
		return transfer.Create{}, invalidField("description")
	}
	return transfer.Create{
		Source: q.SourceWalletID, Recipient: q.Destination.RecipientToken, Amount: q.Amount,
		Reference: q.ClientReference, Description: q.Description,
	}, nil
}

type transferResponse struct {
	ID              transfer.ID        `json:"id"`
	SourceWalletID  wallet.ID          `json:"source_wallet_id"`
	Destination     destinationBody    `json:"destination"`
	Amount          money.Amount       `json:"amount"`
	Status          string             `json:"status"`
	ClientReference string             `json:"client_reference"`
	Description     string             `json:"description,omitzero"`
	JournalIDs      []ledger.JournalID `json:"journal_ids"`
	CreatedAt       time.Time          `json:"created_at"`
	UpdatedAt       time.Time          `json:"updated_at"`
	CompletedAt     time.Time          `json:"completed_at"`
	Version         int64              `json:"version"`
}

// A transfer exists only once it has been posted, so every one is completed,
// at version 1, and was last changed when it was created.
func toTransferResponse(t transfer.Transfer) transferResponse {
	return transferResponse{
		ID:              t.ID,
		SourceWalletID:  t.Source,
		Destination:     destinationBody{Type: "atlas_wallet", WalletID: t.Destination},
		Amount:          t.Amount,
		Status:          "completed",
		ClientReference: t.Reference,
		Description:     t.Description,
		JournalIDs:      []ledger.JournalID{t.Journal},
		CreatedAt:       t.CreatedAt,
		UpdatedAt:       t.CreatedAt,
		CompletedAt:     t.CreatedAt,
		Version:         1,
	}
}

func (a *API) createTransfer(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
	req, raw, err := decode[createTransferRequest](w, r)
	if err != nil {
		return err
	}
	cmd, err := req.command()
	if err != nil {
		return err
	}
	return a.command(w, r, actor, raw, func(ctx context.Context, tx pgx.Tx) (result, error) {
		created, err := a.transfers.Create(ctx, tx, actor, cmd)
		if errors.Is(err, transfer.ErrCurrencyMismatch) {
			// Only the use case knows the wallet's currency. The field error is
			// the caller's answer; err carries the decision to the audit entry.
			return result{}, errors.Join(invalidField("amount/currency"), err)
		}
		if err != nil {
			return result{}, err
		}
		return result{
			status: http.StatusCreated,
			header: map[string]string{"Location": "/v1/transfers/" + created.ID.String()},
			body:   toTransferResponse(created),
		}, nil
	})
}
```

`invalidField` takes the path of the field inside the body, as the other handlers in this package pass it. `destinationBody`, which the response uses, is in `recipients.go` since P3-0.

**Modify**

- `internal/identity/permissions.go`: `TransferCreate`, `TransferCreateLarge`, `TransferRead`, with their rules. Kinds: customer and merchant; no purpose. Only `TransferCreateLarge` needs a step-up: a tenth `StepUp` constant, `StepUpTransferLarge StepUp = "transfer.create_large"`, which `Known()` now accepts and which is the rule's `stepUp`. The migration that adds the three permissions grants `transfer.create` and `transfer.create_large` to `customer_self`, `merchant_operator` and `merchant_admin`, and `transfer.read` to those and `merchant_viewer`. The three matrix tests of R4-3 (`TestRolePermissionMatrix`, `TestRoleGrantsAreAsRatified`, `TestEveryPermissionHasARule`) gain the three permissions.
- `cmd/api/internal/server/errors.go`, one line each: `ledger.ErrInsufficientFunds` → 422 `INSUFFICIENT_AVAILABLE_BALANCE`; `ledger.ErrInvalidAmount` → 422 `VALIDATION_FAILED` (the handler refuses it first, naming the member; the line is for any other caller); `transfer.ErrLimitExceeded` → 422 `TRANSACTION_LIMIT_EXCEEDED`; `transfer.ErrSourceNotActive` → 423 `WALLET_FROZEN`. None is retryable.
- `routes.go`: two lines, both `a.session`. `server.New` calls `ledger.Open` and passes the ledger to `transfer.New`. The tests of P3-0 that build the service pass it too.
- `.agents/skills/atlas-house-rules/references/http.md` §5: replace the illustrative transfer handler with the file above and take *(illustrative)* out of the block's header, so the template and the code agree.
- `db/db_test.go` `TestRolePrivileges`: `atlas_api` holds `SELECT` and `INSERT` on `atlas_transfer.transfers`; `atlas_worker` and `atlas_reporting_read` hold `SELECT`; no role may `UPDATE` or `DELETE` a transfer. `atlas_api` alone holds `SELECT` on the view `atlas_wallet.outgoing`, and no role holds anything else on it.

**Tests first**

`internal/transfer` (real database; wallets opened and funded through `wallet.Service.Open` and `Ledger.PostDeposit`; the clock is a variable the test sets; unless a test says otherwise, the sender takes a recipient token from `Service.Resolve` just before sending, and an amount at or above the step-up threshold is sent by an actor whose step-up the helper renews whenever the clock moves; every test ends with `ledgertest.AssertConsistent`; a refusal made after authorization, in tests 6, 7, 8, 10, 11, 12, 14 and 28, is also asserted to be a `*identity.RefusedError` whose target is the source wallet):

1. `TestCreateMovesMoneyAndRecordsIt` — A holds `1000000`, sends `250000` to B: balances `750000` and `250000`; one transfer row with the journal, `policy_version` 1, the actor and the clock's time; one journal whose reference is the transfer; one `allowed` audit entry for `transfer.create` on wallet A by that actor.
2. `TestFailureAfterPostingLeavesNothing` — the transaction is rolled back after `Create` returns: no transfer, no journal, balances unchanged.
3. `TestCreateFollowsTheRole` — `customer_self`, `merchant_operator`, `merchant_admin` may; `merchant_viewer` and a machine credential may not (`identity.ErrDenied`, not concealed).
4. `TestLargeTransferNeedsAStepUp` — `50000000` NGN without a step-up: denied with reason `step_up_required`; `49999999` goes through; with a step-up for `transfer.create_large` inside five minutes it goes through and the audit entry names `transfer.create_large`.
5. `TestStepUpForAnotherPermissionOrTooOldDoesNotCount`.
6. `TestATokenCountsOnlyWhereAndWhileItWasIssued` — table: a token that matches no resolution; a token at the moment it expires (the clock stands at its `ExpiresAt`); a token another organization was issued for the same destination; a token this organization was issued for another of its own wallets. Each is `ErrDestinationUnavailable`, and nothing is written. One second before its end the token sends, and it sends a second transfer too.
7. `TestAmountMustBeInTheWalletsCurrency` — `ErrCurrencyMismatch`.
8. `TestADestinationThatStoppedReceivingIsRefused` — table: the destination is frozen after the token was issued; it is closed after the token was issued. Each is `ErrDestinationUnavailable`, and nothing is written.
9. `TestSourceOfAnotherOrganizationLooksMissing` — another organization's wallet and an identifier that matches nothing both give a concealed `*identity.DeniedError`.
10. `TestFrozenSourceIsNamed` — `ErrSourceNotActive`.
11. `TestTransferAboveTheLimitIsRefused` — `500000001` NGN with a balance that covers it: `ErrLimitExceeded`; `500000000` goes through.
12. `TestDailyLimitIsARollingWindow` — the wallet holds enough for six. Four transfers of `500000000` at 09:00 go through; a fifth at 09:01 is `ErrLimitExceeded`; at 09:00:01 the next day one goes through. The clock is the only thing that changes.
13. `TestConcurrentTransfersCannotPassTheDailyLimitTogether` — the wallet has sent `1900000000` today and holds enough; eight goroutines each send `100000000`: exactly one succeeds, seven are `ErrLimitExceeded`, the wallet has sent `2000000000`, and there is one journal more than before.
14. `TestConcurrentTransfersCannotSpendTheSameMoney` — balance `100`, twenty concurrent transfers of `10` to twenty wallets: exactly ten succeed, ten are `ledger.ErrInsufficientFunds`, the balance is `0`, and there are ten transfer rows.
15. `TestDescriptionIsCleaned` — table of input and stored value: a newline and a tab become single spaces; an escape character and a right-to-left override each become a space; leading, trailing and repeated spaces collapse; `<script>alert(1)</script>` and `=HYPERLINK("x")` are stored unchanged; an emoji joined with U+200D is unchanged.
16. `TestRandomTransfersMatchModelProperty` (`rapid`) — one database for the whole property and, for each case, four fresh wallets in one currency (`testing.md` §5); random transfers including ones that must fail: after each, the result and every balance equal a model kept in the test; at the end `ledger.Verify` reports nothing and the wallets' total equals what was deposited.
17. `TestEverySupportedCurrencyHasLimits` — here and in `internal/wallet`, for each module's own numbers. `TestTransferLimitsAreTheirVersion` (here) and `TestDailyTotalIsPinned` (`internal/wallet`) — the numbers equal a table of literals written in the test, the first with version 1 beside them. The message of each says what to do when it fails on purpose: raise `policyVersion` in every module that stores one, then change the table.
28. `TestATransferOverTheDailyLimitLeavesNoPosting` — the wallet has sent `2000000000` today and holds enough. Inside `pg.InTx`, `Create` for `1` returns `ErrLimitExceeded`; afterwards there is no journal for it, both balances are what they were, and there is no transfer row. `TestFundsAreLookedAtBeforeTheDailyLimit` — the same wallet holding `0`: `ledger.ErrInsufficientFunds`.
29. `TestTheDailyTotalIsTheSumOfTheTransfers` — two wallets of one organization, with transfers from each to the other at different times: for each wallet, the view's rows are exactly its own outgoing transfers, with their amounts and times, and what it received is not among them. `TestTheOutgoingViewUsesItsReadersRights` — the view's options hold `security_invoker=true`; `atlas_worker` reading the view gets `42501`.

`cmd/api/internal/server` (through `apitest`):

18. `TestCreateTransferRefusesMalformedRequests` — two tables, and no row has any effect.
    - *What cannot be decoded* is 400 `REQUEST_MALFORMED` with no `errors` member, because the decoder stops at the first thing it cannot read: an unknown member at the top level, and one inside `amount`; a destination that names a `wallet_id`, with or without a token beside it; a `recipient_token` that is a wallet identifier; `amount_minor` as a number, as `"1.5"` and as twenty digits; a lower-case currency; an `amount` without its `currency`.
    - *What decodes and is not allowed* is 422 `VALIDATION_FAILED` with one entry in `errors`, whose pointer is given here: `source_wallet_id` missing (`/source_wallet_id`); `destination` missing, or its `type` `beneficiary` (`/destination/type`); a destination without `recipient_token` (`/destination/recipient_token`); `amount` missing, or its `amount_minor` `"0"` or `"-1"` (`/amount`); an amount in a currency other than the source wallet's (`/amount/currency`); `client_reference` missing, empty, 101 characters long, or holding a newline (`/client_reference`); a 281-character description (`/description`).
19. `TestSameKeyAndBodyCreatesOneTransfer` — the second response is byte-identical and carries `Idempotency-Replayed: true`; one transfer, one journal.
20. `TestSameKeySentConcurrentlyCreatesOneTransfer` — eight goroutines against two handlers that share the database: one transfer; every response is the 201 or 409 `IDEMPOTENCY_REQUEST_IN_PROGRESS`.
21. `TestSameKeyWithADifferentBodyIsRefused` — a different amount, then a different description: 409 `IDEMPOTENCY_KEY_REUSED_WITH_DIFFERENT_REQUEST`; one transfer.
22. `TestRetryAfterALostResponseReturnsTheFirstTransfer` — the first request's response writer fails after the handler commits; the retry returns the original 201.
23. `TestRefusalIsStoredForItsKey` — insufficient funds; the wallet is then funded; the same key still answers 422; a new key succeeds. `TestARefusedTransferIsAuditedWithItsWallet` — one request for each refusal the use case makes after authorization (an amount in another currency, an amount above the limit, a token that has expired, a frozen source, insufficient funds, a wallet that has reached its daily limit): each leaves exactly one `refused` audit entry, whose reason is the response's code, whose target is the source wallet and which names a decision. The last of them had posted before it was refused: afterwards the ledger holds no journal for it and both balances are what they were.
24. `TestCreatedTransferReadsBackTheSame` — the body of the 201 and the body of `GET` at its `Location` are byte-identical. Its `destination` names the wallet the token stood for. A transfer created with the description `" rent \n share "` shows `"rent share"` in both; one created without a description has no `description` member.
25. `TestRecipientCannotReadTheTransfer` — 404, the same bytes as an unknown identifier apart from the request identifier.
26. The conformance suite gains both operations, every documented error with its code, and the wallet and transfer cases of `TestOthersResourcesLookLikeMissingOnes`.
27. `BenchmarkCreateTransfer` — through the handler, parallel, distinct wallet pairs. Not gated. Put the figures and the `EXPLAIN (ANALYZE, BUFFERS)` of `sentSince` for a wallet with 10,000 transfers in the pull request.

**Steps**

1. Contract and generated types.
2. Identity permissions and the step-up action.
3. Migration; `internal/wallet/limit.go`; `internal/transfer` with tests 1–17, 28 and 29, in order.
4. Handlers and error mappings with tests 18–26. Run the concurrency tests twenty times: `task test:db:repeat PKG=./internal/transfer RUN=Concurrent` and `task test:db:repeat PKG=./cmd/api/internal/server RUN=Concurrently`. A plain `go test -count=20` skips every database test and reports success.
5. The benchmark and the query plan.

**Accept** `task check`; `task test:db`; the two `task test:db:repeat` runs of step 4; `task db:drill`; by hand on `task up`: sign in as the seeded merchant and take its NGN wallet's identifier from `GET /v1/wallets`; sign in as the seeded customer, resolve that wallet, send NGN 1,000.00 (`"amount_minor": "100000"`) to the token with `curl`, and read both balances.

**Do not** add a status or version column, a cancel operation, an outbox message, a fee, a hold, a counter table, a second sum of transfers beside `wallet.WithinDailyTotal`, a `wallet_id` in the request's destination, a way to send without a token, a used-once mark on a token, or a retry inside the use case. Do not catch `ledger.ErrInsufficientFunds` to check the balance first: the ledger is the only judge of funds.

**Commit** `transfer: atomic wallet-to-wallet transfers with limits and step-up`

---

## P3-2 · List transfers

**Goal** An organization pages through what it has sent, newest first, and can find a transfer by its own reference.

**Needs** P3-1.

**Contract first** Move `listTransfers` with `page_size`, `cursor` and `client_reference`. The `status` parameter stays planned. Add `400`, `401`, `403` (`Forbidden`) and `503` (`http.md` H-14).

**Create / Modify**

- `listTransfers` in `cmd/api/internal/server/transfers.go` is the list handler of `http.md` §8, as written there.
- `internal/transfer/read.go`:

  ```go
  // List is the input to Service.List.
  type List struct {
  	Before    ID // the last transfer already seen; zero for the newest
  	Limit     int
  	Reference string // empty for any
  }

  // List returns transfers the actor's organization sent, newest first.
  func (s *Service) List(ctx context.Context, db pg.DB, actor identity.Actor, q List) ([]Transfer, error)
  ```

  It requires `identity.TransferRead` on the actor's organization, `identity.Resource{Type: "organization", ID: actor.TenantID.Bytes(), Tenant: actor.TenantID}`, as `wallet.List` does (P2-1). Two query constants, with and without the reference, each `WHERE owner_id = $1 AND transfer_id < $2 … ORDER BY transfer_id DESC LIMIT $3`. A zero `Before` is sent as the largest identifier (sixteen `0xff` bytes), so there is one query shape.

**Tests first**

1. `TestListReturnsOnlyTheActorsOrganizationsTransfers` — sent transfers appear; received ones do not.
2. `TestListPagesNewestFirstWithoutGapsOrRepeats` — 55 transfers, pages of 25: 25, 25, 5; `has_more` true, true, false; `next_cursor` null on the last; every identifier once.
3. `TestListIsStableWhileTransfersAreCreated` — a goroutine creates transfers while another pages to the end: no identifier appears twice, and every transfer committed before the first page was read appears once.
4. `TestListFiltersByClientReference` — two transfers share a reference: both are returned, and nothing else.
5. `TestListRefusesBadPageParameters` — `page_size` 0, 101 and `x`; a cursor that is not base64url: 400 with the parameter named.
6. `TestListUsesItsIndexes` — `EXPLAIN` of both queries for an organization with 10,000 transfers shows an index scan and no sort.

**Accept** `task check`, `task test:db`, `task db:drill`.

**Do not** add offset pagination, a total count, sorting options or a date filter.

**Commit** `transfer: list by organization with keyset pages`

---

## P3-3 · Wallet history

**Goal** The owner of a wallet reads everything that changed its balance, newest first, in an order that never shifts.

**Needs** P3-1.

History is read from the postings. Each posting carries the wallet account's own sequence number, assigned under the balance row's lock, so numbers are visible in commit order with no gaps. A page therefore never skips or repeats an entry, whatever is happening at the same time.

**Contract first** Move `listWalletTransactions` and `TransactionSummary` with `page_size` and `cursor`. `from`, `to` and `type` stay planned. Add `400`, `401`, `403` (`Forbidden`) and `503` (`http.md` H-14); its `404` is already there.

**Create / Modify**

- `internal/ledger/entries.go`:

  ```go
  // Entry is one posting on an account, with the journal it belongs to.
  type Entry struct {
  	Seq         int64 // the account's own sequence: gap-free, newest is highest
  	Journal     JournalID
  	Kind        string   // the journal type
  	Reference   [16]byte // the business object the journal records
  	Amount      money.Amount
  	Increase    bool // whether it raised the account's balance
  	EffectiveAt time.Time
  	PostedAt    time.Time
  }

  // Entries returns up to limit postings on account with a sequence below
  // before, newest first.
  func Entries(ctx context.Context, db pg.DB, account AccountID, before int64, limit int) ([]Entry, error)
  ```

  One query: `postings` joined to `journals` and `accounts`, `WHERE p.account_id = $1 AND p.account_seq < $2 ORDER BY p.account_seq DESC LIMIT $3`; `Increase` is `p.side = a.normal_side`. It is served by `postings_account_id_account_seq_key` read backwards.
- `internal/wallet/read.go`: `History(ctx, db, actor, q History) ([]ledger.Entry, error)` with `History{Wallet ID; Before int64; Limit int}`. Same load, `Missing` and `Require` (`identity.WalletRead`) as `Get`, then `ledger.Entries`. A zero `Before` is sent as `math.MaxInt64`.
- `internal/transfer/read.go`:

  ```go
  // Descriptions returns what the sender wrote on each of the given transfers
  // that moved money into or out of w. It does not authorize: the caller has
  // already been allowed to read w's history, and nothing about a transfer
  // that did not touch w is returned.
  func Descriptions(ctx context.Context, db pg.DB, w wallet.ID, transfers [][16]byte) (map[[16]byte]string, error)
  ```

  `WHERE transfer_id = ANY($1) AND $2 IN (source_wallet_id, destination_wallet_id) AND description IS NOT NULL`.
- `cmd/api/internal/server/wallets.go`: `listWalletTransactions` calls `a.wallets.History`, then `transfer.Descriptions` for the entries of kind `transfer`, and maps each entry:

  | `TransactionSummary` | From |
  |---|---|
  | `id` | the journal identifier (`jrn_…`). A transfer lists the same identifier in `journal_ids` |
  | `type` | the journal type: `deposit`, `transfer`, `reversal` |
  | `direction` | `in` when the entry raised the balance, otherwise `out` |
  | `amount` | the posting's amount |
  | `status` | `posted` |
  | `description` | the transfer's description; omitted when there is none |
  | `effective_at`, `posted_at` | the journal's |

  The cursor is the last entry's sequence as twenty digits with leading zeros:

  ```go
  type transactionResponse struct {
  	ID          ledger.JournalID `json:"id"`
  	Type        string           `json:"type"`
  	Direction   string           `json:"direction"`
  	Amount      money.Amount     `json:"amount"`
  	Status      string           `json:"status"`
  	Description string           `json:"description,omitzero"`
  	EffectiveAt time.Time        `json:"effective_at"`
  	PostedAt    time.Time        `json:"posted_at"`
  }

  type transactionPage struct {
  	Data []transactionResponse `json:"data"`
  	Page pageInfo              `json:"page"`
  }

  func toTransactionResponse(e ledger.Entry, description string) transactionResponse {
  	direction := "out"
  	if e.Increase {
  		direction = "in"
  	}
  	return transactionResponse{
  		ID:          e.Journal,
  		Type:        e.Kind,
  		Direction:   direction,
  		Amount:      e.Amount,
  		Status:      "posted",
  		Description: description,
  		EffectiveAt: e.EffectiveAt,
  		PostedAt:    e.PostedAt,
  	}
  }

  func (a *API) listWalletTransactions(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
  	var walletID wallet.ID
  	if err := pathID(r, "wallet_id", &walletID); err != nil {
  		return err
  	}
  	page, err := readPage(r)
  	if err != nil {
  		return err
  	}
  	q := wallet.History{Wallet: walletID, Limit: page.size + 1}
  	if page.after != "" {
  		if q.Before, err = strconv.ParseInt(page.after, 10, 64); err != nil || q.Before < 1 {
  			return invalidParameter("cursor")
  		}
  	}
  	ctx := r.Context()
  	entries, err := a.wallets.History(ctx, a.pool, actor, q)
  	if err != nil {
  		return err
  	}
  	body := transactionPage{}
  	if len(entries) > page.size { // the extra row only says that more exist
  		entries = entries[:page.size]
  		body.Page = nextPage(fmt.Sprintf("%020d", entries[page.size-1].Seq))
  	}
  	var transfers [][16]byte
  	for _, e := range entries {
  		if e.Kind == "transfer" {
  			transfers = append(transfers, e.Reference)
  		}
  	}
  	descriptions, err := transfer.Descriptions(ctx, a.pool, walletID, transfers)
  	if err != nil {
  		return err
  	}
  	body.Data = make([]transactionResponse, len(entries))
  	for i, e := range entries {
  		body.Data[i] = toTransactionResponse(e, descriptions[e.Reference])
  	}
  	return respond(w, http.StatusOK, body)
  }
  ```

  `transfer.Descriptions` returns a nil map, without a query, when it is given no transfers; indexing a nil map gives the empty description. This handler makes two reads and joins them; that is composition, which belongs at the edge, and it adds no rule of its own.

**Tests first**

1. `TestEntriesAreNewestFirstAndComplete` — deposit, two transfers out, one in: four entries with sequences 4, 3, 2, 1, the right amounts and `Increase` values.
2. `TestHistoryPagesNeverSkipOrRepeat` — a goroutine sends and receives while another pages to the end: the sequences seen are exactly `n…1` for the `n` of the first page.
3. `TestHistoryShowsTheDescriptionToBothSides` — sender and recipient each see `transfer`, `out` and `in`, and the cleaned description.
4. `TestDescriptionsNeverLeakAnotherWalletsTransfers` — asking for a transfer that did not touch the wallet returns nothing for it.
5. `TestHistoryOfAnotherOrganizationsWalletLooksMissing`.
6. `TestHistoryEntryMatchesTheTransfer` — the `id` of the sender's history row is the single element of the transfer's `journal_ids`.
7. `TestHistoryUsesTheSequenceIndex` — `EXPLAIN` for an account with 10,000 postings: a backward index scan, no sort.
8. Conformance entries for the operation.

**Accept** `task check`, `task test:db`, `task db:drill`.

**Do not** add a counterparty name, a running balance, a date filter, a search or an export. Do not read `atlas_ledger` tables from the wallet or server packages.

**Commit** `wallet: history read from the postings in exact order`

---

## P3-4 · Scheduled verification

**Goal** While the system runs, the books are recomputed from the postings every fifteen minutes, by one worker at a time, and a disagreement cannot go unnoticed.

**Needs** [P1-3](P1-ledger.md), R2-8.

**Modify**

- `cmd/worker/config.go`: `ATLAS_LEDGER_VERIFY_INTERVAL` (duration, default `15m`, minimum `1m`).
- `cmd/worker/main.go`: a third loop beside the outbox and purge loops. On each tick, in one `pg.InTx`: take `pg_try_advisory_xact_lock(7238003)`; if another worker holds it, do nothing; otherwise call `ledger.Verify(ctx, tx, now)`. After the transaction commits, record the result and log one line: `ledger verified` with the run, the number of accounts and the number of variances, at error level when there is any.

- Metrics, registered once in `cmd/worker`: counter `atlas.ledger.verify.runs` with `outcome` = `clean`, `variance` or `error`; gauge `atlas.ledger.verify.variances` (the last finished run); gauge `atlas.ledger.verify.last_run` (Unix seconds of the last finished run).
- `docs/runbooks/LEDGER_VARIANCE.md`: add the two conditions that need a person: `variances` above zero, and `last_run` older than three intervals.
- `deploy/local/dev.env`: the variable, set to `1m` for development.

The local stack has no rule engine, so no alert rule is written here. No later package adds one (`DECISIONS.md` 10.9); the conditions are already written down, and P7 adds the gauges they read.

Verification runs under the worker role's statement timeout. If a run ever approaches it, the answer is verification in pieces (P7-3, D-44), not a longer timeout.

**Tests first** (in `cmd/worker`; the loop takes its ticks from a channel the test owns)

1. `TestVerificationRunsOnEachTick` — two ticks: two rows in `verification_runs`.
2. `TestTwoWorkersVerifyOnceBetweenThem` — two loops, one tick each, the first held inside its transaction: one run row; the other loop returns without waiting.
3. `TestVarianceIsCountedAndLogged` — a tampered balance: `variances` is 1, the `variance` counter rose, the log line is at error level, and the account is frozen.
4. `TestVerificationFailureIsCountedAndTheLoopContinues` — the database is unreachable for one tick: `outcome=error` rose; the next tick runs.
5. `TestWorkerStopsCleanlyDuringVerification` — cancelling the context ends the loop and leaves no open connection.

**Accept** `task check`; `task test:db`; `task up && task run:worker`, then `ledger verified` appears within a minute.

**Do not** add a scheduler library, a cron expression, a leader-election table, or a second way to run verification. `dbctl verify` stays for drills.

**Commit** `worker: verify the ledger on an interval`

---

## P3-5 · Send-money screens

**Goal** A person checks who they are about to pay, sends money, sees exactly why when they cannot, and sees the result in the wallet's history.

**Needs** P3-0, P3-1, P3-2, P3-3, P2-2.

**Read first** `frontend.md` in full; `apps/web/src/features/wallets/`; `apps/web/src/app/principal.ts` and the rules of R5-3 it follows; `apps/web/src/app/shell.tsx` and `apps/web/src/routes/signed-out/page.tsx`.

**Create** `apps/web/src/features/transfers/`: `standing.ts` (below, verbatim), `queries.ts` (`useSendTransfer`, exactly as `frontend.md` §3 gives it; `useResolveRecipient`, below; `useWalletHistory`; and `useTransferCheck`, described under Behaviour), `send-money.tsx`, `history.tsx`, their tests. `src/api/keys.ts` gains `walletKeys.history` and `transferKeys`. `src/api/operations.ts` gains `resolveRecipient`, `createTransfer`, `listTransfers` and `listWalletTransactions`, written as R5-2 writes the others. `money.ts` gains `parseAmount`, exactly as `frontend.md` §3 gives it: it turns what a person types (`1500`, `1,500.50`) into minor units using the currency's exponent and string arithmetic only, and returns `null` for anything else, including more decimals than the currency has.

```ts
// src/features/transfers/standing.ts
import { useSyncExternalStore } from "react";
import { sessionToken } from "../../api/client";
import { type ApiError, isApiError } from "../../api/error";
import { createTransfer } from "../../api/operations";
import type { components } from "../../generated/openapi";

type TransferRequest = components["schemas"]["CreateTransferRequest"];
type Transfer = components["schemas"]["Transfer"];

/** Who the money goes to, as the person saw it when they confirmed it. The request names it by token only. */
export type Recipient = {
  /** The wallet identifier the person entered. */
  readonly wallet: string;
  /** The owner's masked name, as the API gave it. */
  readonly name: string;
};

/** One request to move money, with what makes every repeat the same request in the same session. */
export type Attempt = {
  /** Who sent it and in which organization: a key counts only there. */
  readonly principal: string;
  readonly organization: string;
  /** The Idempotency-Key. */
  readonly key: string;
  /** The CSRF token of the session that sent it first. */
  readonly csrfToken: string;
  readonly recipient: Recipient;
  readonly body: TransferRequest;
};

/**
 * Where a transfer stands between Send and an end the person has seen.
 *
 *   sending  a request is on its way; doubt: an earlier one got no usable answer
 *   unknown  no usable answer yet; repeatable is false once the session that sent it is gone
 *   refused  the API did not make the transfer; the form shows why until the next Send
 *   sent     the API made the transfer, and the receipt is on the screen
 */
export type Standing =
  | { readonly status: "sending"; readonly attempt: Attempt; readonly doubt: boolean }
  | { readonly status: "unknown"; readonly attempt: Attempt; readonly repeatable: boolean }
  | { readonly status: "refused"; readonly attempt: Attempt; readonly error: ApiError }
  | { readonly status: "sent"; readonly attempt: Attempt; readonly transfer: Transfer };

// This page's transfers that the person has not seen the end of, at most one
// for each person and organization. They are kept here and not in a component,
// because a security boundary renders the page again while a request may still
// be unanswered (frontend.md F-6 names this exception). Memory only: nothing
// is stored (F-2).
let standing: readonly Standing[] = [];
// Whose transfer of unknown outcome went when a session ended. Only the
// identifier is kept: the transfer itself is forgotten with the session. The
// signed-out page says that one went, and so does the form when the same
// person is signed in again on this page.
let lost: string | undefined;
const listeners = new Set<() => void>();

// Nothing here outlives the page, so while a transfer has no known outcome
// the browser asks before the page is left.
function ask(event: BeforeUnloadEvent): void {
  event.preventDefault();
}

function publish(next: readonly Standing[]): void {
  standing = next;
  if (unconfirmed()) window.addEventListener("beforeunload", ask);
  else window.removeEventListener("beforeunload", ask);
  for (const listener of listeners) listener();
}

function subscribe(listener: () => void): () => void {
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
}

function inDoubt(entry: Standing): boolean {
  return entry.status === "sending" || entry.status === "unknown";
}

function find(principal: string, organization: string): Standing | undefined {
  return standing.find((entry) => entry.attempt.principal === principal && entry.attempt.organization === organization);
}

/** A new attempt: a new key, and the CSRF token of the session as it is now. */
export function newAttempt(principal: string, organization: string, recipient: Recipient, body: TransferRequest): Attempt {
  return { principal, organization, key: crypto.randomUUID(), csrfToken: sessionToken(), recipient, body };
}

/**
 * Sends an attempt and records where the transfer then stands. It sends a new
 * attempt only while no transfer of the same person and organization is on
 * its way, unknown or on a receipt, and sends one again only if it is the
 * very attempt whose outcome is unknown. Anything else is rejected unsent: a
 * second key while the first has no end is how one payment becomes two.
 */
export async function send(attempt: Attempt): Promise<Transfer> {
  const earlier = find(attempt.principal, attempt.organization);
  const again = earlier?.status === "unknown" && earlier.repeatable && earlier.attempt === attempt;
  if (earlier && earlier.status !== "refused" && !again) {
    throw new Error("a transfer of this organization has no end yet");
  }
  publish([...standing.filter((entry) => entry !== earlier), { status: "sending", attempt, doubt: again }]);
  try {
    const transfer = await createTransfer(attempt.body, {
      idempotencyKey: attempt.key,
      csrfToken: attempt.csrfToken,
    });
    settle(attempt, { status: "sent", attempt, transfer });
    return transfer;
  } catch (cause) {
    settle(attempt, afterFailure(attempt, again, cause));
    throw cause;
  }
}

/** Where a transfer stands after a request for it failed; doubt says the request was a repeat. */
export function afterFailure(attempt: Attempt, doubt: boolean, cause: unknown): Standing {
  // Only a refusal in the API's own form says anything about the transfer. A
  // lost answer, an answer from something in between and a server failure do not.
  if (!isApiError(cause) || cause.retryable || cause.code === "UNKNOWN" || cause.status >= 500) {
    return { status: "unknown", attempt, repeatable: true };
  }
  // The refusal of a first request, or the answer the API keeps under the key.
  if (!doubt || cause.recorded) return { status: "refused", attempt, error: cause };
  // A repeat refused before it ran says nothing about the first request. One
  // such refusal is final all the same: the CSRF token names the session that
  // sent the transfer, and the API no longer knows that session.
  return { status: "unknown", attempt, repeatable: cause.code !== "CSRF_VALIDATION_FAILED" };
}

// settle records where an attempt stands once its request has ended, unless
// the transfer was forgotten meanwhile: an answer must not bring it back.
function settle(attempt: Attempt, now: Standing): void {
  const was = standing.find((entry) => entry.attempt === attempt);
  if (was?.status !== "sending") return;
  publish([...standing.filter((entry) => entry !== was), now]);
}

/** Takes away what the person has seen the end of: a receipt, a refusal, or an unknown outcome they chose to leave. */
export function dismiss(attempt: Attempt): void {
  publish(standing.filter((entry) => entry.attempt !== attempt || entry.status === "sending"));
}

/**
 * Forgets every transfer because the session ended. If one of unknown outcome
 * goes with them, whose it was is kept, however often the end is reported.
 */
export function forgetTransfers(): void {
  lost ??= standing.find(inDoubt)?.attempt.principal;
  publish([]);
}

/**
 * Forgets what belongs to anyone but the person who is signed in now: their
 * transfers, and that one of theirs went unconfirmed.
 */
export function forgetPerson(present: string): void {
  if (lost !== present) lost = undefined;
  publish(standing.filter((entry) => entry.attempt.principal === present));
}

/** The person has read that a transfer of theirs went unconfirmed with a session. */
export function dismissLost(): void {
  lost = undefined;
  publish(standing);
}

/** Whether this page sent a transfer whose outcome it does not know. */
export function unconfirmed(): boolean {
  return standing.some(inDoubt);
}

/** Where this person's transfer in this organization stands, if one does. */
export function useStanding(principal: string, organization: string): Standing | undefined {
  return useSyncExternalStore(subscribe, () => find(principal, organization));
}

/** Whether this person has a transfer of unknown outcome in another organization. */
export function useUnconfirmedElsewhere(principal: string, organization: string): boolean {
  return useSyncExternalStore(subscribe, () =>
    standing.some(
      (entry) => entry.attempt.principal === principal && entry.attempt.organization !== organization && inDoubt(entry),
    ),
  );
}

/** Whether a session ended while this page had a transfer of unknown outcome, and nobody has yet said they read so. */
export function useLostTransfer(): boolean {
  return useSyncExternalStore(subscribe, () => lost !== undefined);
}
```

`createTransfer` is the operation's function in `src/api/operations.ts`; it passes `idempotencyKey` and `csrfToken` on to `api` as its options.

```ts
// src/features/transfers/queries.ts
type Resolution = components["schemas"]["ResolveRecipientRequest"];

/** Asks who owns a wallet before money is sent to it. */
export function useResolveRecipient() {
  return useMutation({
    // The key is made when the person presses Check recipient. A check that
    // got no answer is made again under a new key: a resolution moves nothing,
    // and one that was made unseen expires by itself.
    mutationFn: (input: { key: string; body: Resolution }) => resolveRecipient(input.body, { idempotencyKey: input.key }),
  });
}
```

```tsx
// src/features/transfers/send-money.tsx
type Resolved = components["schemas"]["RecipientResolution"];
type Check = ReturnType<typeof useResolveRecipient>;

/**
 * The recipient the person may send to now: the answer of the last check,
 * while the form still names the two wallets that check named, and unless a
 * transfer sent with its token was refused because the token could not be
 * used. Nothing remembers a confirmation: it is worked out on every render.
 */
function confirmedRecipient(
  check: Pick<Check, "data" | "variables">,
  source: string,
  wallet: string,
  standing: Standing | undefined,
): Resolved | undefined {
  const asked = check.variables?.body;
  if (check.data === undefined || asked === undefined) return undefined;
  if (asked.source_wallet_id !== source || asked.destination.wallet_id !== wallet) return undefined;
  const spent =
    standing?.status === "refused" &&
    standing.error.code === "TRANSFER_DESTINATION_UNAVAILABLE" &&
    standing.attempt.body.destination.recipient_token === check.data.recipient_token;
  return spent ? undefined : check.data;
}
```

**Modify**

- `src/app/principal.ts` (R5-3): two lines.
  - In `ended`, after `forgetSession();`, the line `forgetTransfers();`. Two tabs that both notice the end report it to each other, so this call can come more than once for one end: that is why the function keeps what it noted the first time.
  - In `readPrincipal`, before `known` is set, the line `if (known?.principal !== now.id) forgetPerson(now.id);`. The first principal a page reads, and the first after a session's end, count as another one, because `known` is undefined then. `forgetPerson` keeps what is that person's own, so a person who is signed in again on this page is still told that a transfer of theirs went unconfirmed (below).

  A switch of organization, a membership change and a page restored from the browser's history call neither: the transfers of the person who is still signed in stay.
- `src/routes/signed-out/page.tsx`: while `useLostTransfer()` is true the page says, above everything else, "A transfer you sent was not confirmed. It may have gone through. After you sign in, look for it in your transfers before you send it again." That is all the page can say: by then the transfer itself is forgotten.
- `src/app/shell.tsx`: **Sign out** asks first while `unconfirmed()` is true. A dialog says "A transfer you sent is not confirmed. It may have gone through. If you sign out now, this page can no longer check it.", with **Sign out** and **Go back**. With no transfer in doubt the button signs out at once, as before.
- `src/routes/customer/page.tsx` and `src/routes/merchant/page.tsx`: under the wallets, `<SendMoney … />` and the history, for a principal that has an `active_tenant_id` (every customer and every merchant member has one, D-17). The form gets no `key` of its own: the shell builds the whole page from nothing for another person and for another organization (R5-3), so nothing typed for one is left in the form for another.

The form and the history get no path of their own: a step-up returns the browser to exactly `/customer` or `/merchant`, the only return targets the API accepts, and that must be where the form is.

**Behaviour**

- The form: source wallet (the organization's wallets; it also fixes the currency of the amount), recipient wallet identifier with **Check recipient** beside it, amount, reference, optional description. Each has a label and its own error text. The submit button shows the formatted amount.
- **The recipient is confirmed before anything is sent (D-21).**
  - **Check recipient** first looks at the field itself: what was typed, without the space around it, has the form of a wallet identifier (`wal_` and 26 characters) and is not the source wallet. Otherwise the field shows its message and nothing is asked.
  - Then it calls `useResolveRecipient` with a key made in that handler (`crypto.randomUUID()`) and the body `{ source_wallet_id, destination: { type: "atlas_wallet", wallet_id } }`. While the check is unanswered the button says "Checking…" and does nothing (`aria-disabled`, F-9).
  - Answered, the form says under the field "Sending to", followed by the masked name as the API gave it, rendered as text.
  - Refused, the field shows why, by `code` (F-8): `TRANSFER_DESTINATION_UNAVAILABLE` is "This wallet cannot receive money from the wallet you chose. Check the identifier and the currency."; `VALIDATION_FAILED` is the field's own message; `CSRF_VALIDATION_FAILED` and `CSRF_TOKEN_UNAVAILABLE` are "Your session changed. Check the recipient again."; anything else, a lost answer included, is the generic failure with the request identifier. This is the check's own mutation: its `error` is shown as it is, because a check that is lost with its form has cost nothing.
  - What is confirmed is what `confirmedRecipient` returns, and the form keeps no state for it. Typing in the recipient field or choosing another source wallet takes the confirmation away, and so does a transfer that was refused because its token could not be used; a form that is rendered anew has none. Until there is one, **Send** does nothing (`aria-disabled`, F-9) and the form says under the recipient field "Check the recipient before you send."
  - The form does not read `expires_at`: the browser's clock decides nothing. A token that has gone stale is refused when it is sent, and that refusal asks for a new check.
- The form checks what else it can before it sends: the amount parses and is above zero, the reference has 1 to 100 characters, the description at most 280. The API checks all of it again. A member it cannot read at all is answered 400 `REQUEST_MALFORMED` with no member named, which is why the form must not send one.
- **One key per transfer, kept until the transfer has an end the person has seen.** What stands between **Send** and that end is not the form's own state. `standing.ts` holds it, in the page's memory and nowhere else (F-2), at most one transfer for each person and organization. Three things about it are deliberate:
  - *It is outside the component.* A switch of organization or a membership change in another tab, and a page restored from the browser's history, render the page again while a request may still be unanswered. A form that kept the key in `useState` would come back empty with no warning, and the next **Send** would be a second payment. This is the one named exception to `frontend.md` F-6.
  - *It holds everything the person must still see, a refusal included.* The form shows nothing from the mutation: not its `error`, not its `data`. A mutation's result belongs to the component that started it, and that component may be gone when the answer comes.
  - *It keeps the CSRF token with the key, and every repeat is sent with that token.* A key counts only for the person and the organization that used it (`http.md` §5): under another organization the same key is a new request, and what that request is answered says nothing about this transfer. The page cannot know which session a later request will run in, because another tab can switch organization at any moment. The API can: it accepts a CSRF token only in the session that issued it, as that session was then (R3-3), and refuses anything else before the command runs. So a repeat either reaches the key it was first sent under, or is refused with `CSRF_VALIDATION_FAILED` and changes nothing. The form never compares principals or organizations to decide whether a repeat is safe.

  The form reads `useStanding(principal, organization)`. What the person types is the form's own state (`useState`). When the form is rendered while a transfer stands, that state starts from the attempt (the recipient field from `recipient.wallet`; the amount as `formatMoney` shows it, without the currency code), so that the fields then hold what was sent. While a transfer is `sending` or `unknown`, the line under the recipient field is "Sending to" and the attempt's `recipient.name`, and **Check recipient** does nothing (`aria-disabled`).
  - *Nothing stands.* The person fills in the fields and checks the recipient. **Send** checks the other fields and calls the mutation with `newAttempt(principal, organization, recipient, body)`: `recipient` is the wallet identifier that was checked and the masked name that was shown, and the body's destination is `{ type: "atlas_wallet", recipient_token }` from the same answer.
  - *`sending`.* The fields are read-only and no button on the form does anything (`aria-disabled`, F-9): **Send**, and when the request is a repeat, **Try again** and **Start a new transfer**. The form takes this from the standing, which `send` sets before the request leaves, and it treats a mutation that is still pending the same way (F-9). The mutation's own state reaches React a moment after the click; the standing does not wait.
  - *`unknown`.* The fields are read-only. While `repeatable`, the form says "We could not confirm this transfer. Try again: it cannot be sent twice." and offers **Try again**, which calls the mutation with the same attempt, and **Start a new transfer**. Once it is not, the form says "This transfer can no longer be confirmed from this page, because you have signed in again, verified or changed organization since you sent it. It may have gone through." and offers **Start a new transfer** only.
  - *`refused`.* The transfer was not made. The fields can be edited again and hold what was sent, and the refusal (`standing.error`) is shown as the table below says. It stays until the next **Send**, whose attempt replaces it, or until the person closes it where the table makes it a dialog (`dismiss`).
  - *`sent`.* The receipt (amount, the recipient's masked name and wallet identifier, reference, time, transfer identifier) in place of the form, with **Send another**, which calls `dismiss` and empties the fields.

  Which answer ends a transfer's standing is decided in `afterFailure` and nowhere in the form:
  - a 201 is the receipt;
  - a refusal in the API's own form that answers the first request, or that the API kept under the key (`ApiError.recorded`: the response carried `Idempotency-Replayed`), means the transfer was not made: `refused`;
  - a lost answer, a 5xx, and an answer that is not the API's own (code `UNKNOWN`: something between the browser and the API answered) leave the outcome unknown, whichever request they answer;
  - a repeat refused before it ran (a 400, a 401) says nothing about the first request: still unknown, still repeatable. A 401 also makes the app read the session again (R5-3). If the session has ended, the page forgets the transfer and the signed-out page says so (below);
  - a repeat refused with `CSRF_VALIDATION_FAILED` is the one exception: still unknown, and never repeatable again, because the session that sent the transfer is gone.

  **Start a new transfer** is the only other way to a new key. Its handler opens a dialog and asks the API what it has. The read is `useTransferCheck` in `queries.ts`, a query that runs only when the person asks:
  - Its key (`transferKeys.check`) ends with a value the handler makes anew on every click (`crypto.randomUUID()`, kept in the form's state), and the query is enabled only once there is one. Every click therefore starts a read of its own, after the click. None is answered from a cache, and none joins a read that was already running. No effect.
  - Its function asks two things at once (`Promise.all`): the source wallet (`getWallet`), and the organization's transfers that carry the reference that was sent (`listTransfers` with `client_reference` and `page_size` 5, P3-2). It returns that page of transfers.
  - The wallet is asked for one reason. A wallet can be read only by a session of the organization that owns it, while the list answers for whatever organization the session is in. If another tab has changed the organization since this page was drawn, the wallet's read is refused, and then the dialog must show nothing: the list would be another organization's, it would be empty, and it would look like proof that nothing was sent.
  - Its options are `staleTime: 0`, `gcTime: 0`, `retry: false` and `networkMode: "always"`: a failure is shown at once, and without a network the read fails instead of waiting for one.

  The dialog says "We could not confirm the last transfer. It may have gone through. Look for it below before you send it again.", then what was sent (amount, recipient and reference), then the transfers the read returned, newest first, each with its amount, recipient, status and time. When the page says there are more: "Older transfers with this reference are not shown." When there are none: "No transfer with this reference was found. It may still be on its way." While the read runs the dialog says "Looking for the transfer…" in their place; if either half of it fails, "Your transfers could not be read. Go back and try again." **Go back** closes the dialog. The dialog's **Start a new transfer** does nothing (`aria-disabled`) until the read has succeeded; then it calls `dismiss` and empties the fields.

  A key is given up in five places only: on the receipt's **Send another**, on the refusal of a first request, on a recorded refusal of a repeat, in that dialog, and when the session ends or another person signs in (`forgetTransfers`, `forgetPerson`). The person sees each of the first four happen. The signed-out page says the fifth when it was the session that ended, and the form says it again if the same person is then signed in on this page. A key given up anywhere else is how one click becomes two transfers.
- **An unknown outcome is not lost without a word.** While a transfer is `sending` or `unknown`, the page speaks up wherever the person could lose it:
  - *Leaving the page* (a reload, a closed tab, a link, and **Verify** in any panel, which sends the browser to the provider): the browser asks first. `standing.ts` holds a `beforeunload` listener exactly while `unconfirmed()` is true. The browser shows its own words there, and no page may change them.
  - *Signing out:* **Sign out** asks first (Modify, above).
  - *The session ending by itself* (its idle or absolute limit, a revocation, a sign-out in another tab): the signed-out page says that a transfer was not confirmed (Modify, above).
  - *The same person signed in again on this page.* The page can outlive the end of its session: the person signs in again in another tab, comes back to this one, and `GET /v1/me` names them again. The form would then be empty and silent, and its next **Send** would be the second payment. So while `useLostTransfer()` is true the form says, above its fields, "A transfer you sent before you were signed out was not confirmed. It may have gone through. Look for it in your transfers before you send it again.", with **I have checked**, which calls `dismissLost()`. Until then **Send** does nothing (`aria-disabled`, F-9).
  - *Being in another organization:* while `useUnconfirmedElsewhere(principal, organization)` is true the form shows, above its fields, "A transfer you sent from another organization is not confirmed. Switch back to that organization to check it." It is a notice and stops nothing. Without it, the browser's question on leaving would have no visible reason.

  Another person signing in is the one case with no words: the transfer is forgotten, and nothing about it is shown to the newcomer, not even that there was one (`forgetPerson` drops that note with the transfer).
- Branch on `code` (F-8) for a refusal that ended a transfer's standing. An answer that left the outcome unknown is shown as above, whatever its code:

  | Code | The person sees |
  |---|---|
  | `INSUFFICIENT_AVAILABLE_BALANCE` | "This wallet does not have enough available." under the amount |
  | `TRANSACTION_LIMIT_EXCEEDED` | "This is above what this wallet may send right now." under the amount |
  | `TRANSFER_DESTINATION_UNAVAILABLE` | "This recipient can no longer be used. Check the recipient again." under the recipient. The confirmation is gone (`confirmedRecipient`), so **Send** does nothing until the recipient has been checked again; that check says whether the wallet can still receive |
  | `WALLET_FROZEN` | a notice on the form, "This wallet is frozen and cannot send money." The form shows the same notice, and **Send** does nothing (`aria-disabled`, F-9), whenever the chosen wallet's `status` in the wallets query is `frozen`, whether or not anything was sent. That query is read again after every request for a transfer and when the page becomes visible again (the library's default, which R5-2 leaves on; it listens to `visibilitychange`, not to `focus`), so the form recovers when the wallet does, also for a person who has one wallet |
  | `VALIDATION_FAILED` | the message beside each field named in `errors`; if none is named, the generic failure |
  | `STEP_UP_REQUIRED` | a dialog: "Sending this amount needs you to verify it's you. After you verify, you will come back to this page: enter the transfer again within five minutes." with **Verify** and **Go back**. Closing it, by **Go back** or Escape, calls `dismiss` |
  | `CSRF_VALIDATION_FAILED`, `CSRF_TOKEN_UNAVAILABLE` | a notice on the form: "Your session changed, so nothing was sent. Send again." The mutation stays pending until the app has read the session again (R5-3), and **Send** does nothing while it is, so the next **Send** carries the present token |
  | anything else | the generic failure with the request identifier |

- **Verify** creates a step-up challenge for `transfer.create_large` and sends the browser to its `authorization_url`. The browser does not ask before this one: the transfer was refused, so nothing is in doubt. The browser comes back to the page it left (`/customer` or `/merchant`) with an empty form and no notice. The dialog said what would happen before the person left, because afterwards the page has nothing to go on: `Principal` carries the session's assurance, not which action was verified or when, so a "verified" notice would be a guess that the page could not take down after five minutes. The draft is not kept: it would have to live in browser storage or the address bar, and neither may hold it (F-2).
- The wallet and history queries are invalidated whenever a request for a transfer ends, whatever its answer (`onSettled` in `useSendTransfer`): a lost answer may hide a transfer that was made, and the history is where the person will look for it. The hook does not return that invalidation: a returned promise would keep the mutation pending, and **Send** inert, until every one of those reads had ended. The history's query key begins with the wallet's (`walletKeys.history(id)` is `["wallets", id, "history"]`), so the one invalidation of `walletKeys.all` covers both.
- History: one row per entry with direction, formatted amount, type, description and time; "Load more" while `has_more`. The description is rendered as text.

**Tests first**

Three modules keep state between tests (`frontend.md` §4). Every test file of this package that renders the form or calls `send` puts them back in `afterEach`: `forgetPerson("")`, `forgetSession()`, and the function `connect` returned where the file connected.

1. `parseAmount` — table: `"1500"` NGN → `150000n`; `"1,500.50"` → `150050n`; `"0.5"` → `50n`; `" 2 "` → `200n`; `"90071992547409.93"` → `9007199254740993n`; `""`, `"abc"`, `"1.505"`, `"-1"`, `"+1"`, `"1e3"`, `"１２"`, `".5"`, `"5."`, `"01"`, `"1,5"`, `"12,34"`, `"1 500"` → `null`; and what it reads from `formatMoney`'s output without the currency code is the amount that was formatted.
2. `standing.test.ts`: `afterFailure`, one table. For a first request: a lost answer (`RESPONSE_LOST`), a 404 with code `UNKNOWN`, a 500 that is not marked retryable and a value that is not an `ApiError` give `unknown`, repeatable; a 422 `INSUFFICIENT_AVAILABLE_BALANCE`, a 400 `REQUEST_MALFORMED`, a 403 `CSRF_VALIDATION_FAILED` and the client's own `CSRF_TOKEN_UNAVAILABLE` give `refused` with that error. For a repeat: the lost answer, the `UNKNOWN` 404 and the 400, which is not recorded, give `unknown`, repeatable; a recorded 422 and a recorded 404 `NOT_FOUND_OR_CONCEALED` give `refused`; the 403 `CSRF_VALIDATION_FAILED` gives `unknown`, not repeatable.
3. `standing.test.ts`: `send` and what it keeps, with `fetch` replaced. An attempt keeps the recipient it was made with. A 201 stands as `sent` until `dismiss`. A refusal stands as `refused`, with its error, until `dismiss` or the next `send`, which may carry a new key. After a lost answer the same attempt is sent again with the same `Idempotency-Key` and the CSRF token of the first request, although an answer of `GET /v1/me` has given the client a newer token in between. While a transfer of the same person and organization is on its way, unknown or on a receipt, `send` with another key, and with another object that carries the same key, rejects and no request is made; so does a second `send` of an attempt that is on its way, and a `send` after a repeat was answered `CSRF_VALIDATION_FAILED`. Another organization and another person see nothing of it, and each may have one of its own. An answer that arrives after `forgetTransfers()` leaves nothing standing. `dismiss` does nothing to a request that is on its way. While a transfer is `sending` or `unknown`, `unconfirmed()` is true and a cancelable `beforeunload` event dispatched on `window` is prevented; after a 201, after a refusal, after `dismiss`, after `forgetTransfers()` and after `forgetPerson` for another person neither holds, while `forgetPerson` for the person whose transfer stands changes nothing. `useLostTransfer` is false after a `forgetTransfers()` that dropped nothing, a receipt or a refusal; it is true after one that dropped a transfer of unknown outcome, and still true after a second `forgetTransfers()` and after `forgetPerson` for the person who sent that transfer; `dismissLost()` then makes it false. `forgetPerson` for anyone else makes it false at once, and one that drops another person's transfer of unknown outcome leaves it false. `useUnconfirmedElsewhere` is true only for the same person asking from another organization while the outcome is unknown. The three hooks are read through `renderHook` and give the new value after each change. `newAttempt` gives two different keys of the form the contract asks for, and the client's present token.
4. `the recipient is confirmed before anything can be sent` — with every other field filled in, **Send** carries `aria-disabled` and a click on it sends nothing. **Check recipient** with text that is not a wallet identifier, and with the source wallet's own identifier, shows the field's message and makes no request. With another wallet's identifier it posts `source_wallet_id` and the destination's `wallet_id` to `/v1/recipient-resolutions` with an `Idempotency-Key`; while the test holds the answer the button says "Checking…" and a second click sends nothing. Answered, the form shows "Sending to" and the masked name, and **Send** works. A character typed in the recipient field takes the line away and **Send** is inert again; so does choosing another source wallet. A check answered 422 `TRANSFER_DESTINATION_UNAVAILABLE` shows its message under the field, and one whose answer is lost shows the generic failure; after each, a second check carries another key. The masked name `<b>A***</b>` appears as characters and creates no element.
5. `sends what the person entered, once` — the request body carries `amount_minor` as a string, names the recipient by the token the check returned and carries no wallet identifier for it, and has the `Idempotency-Key` header; two clicks in one tick, and a click while the request is unanswered, send nothing more.
6. `keeps one key until the outcome is known` — after a network failure, after a 201 whose body is cut off, after a 503 and after a 404 that is not a problem document, and after an answer of `GET /v1/me` has then given the client a newer token: the fields are read-only, and **Try again** sends the same body, the same `Idempotency-Key` and the CSRF token the first request carried, not the newer one. From there, each in its own case: a 400 without `Idempotency-Replayed` leaves the form as it was, and the next **Try again** sends the same key again; a 422 carrying `Idempotency-Replayed` shows its refusal, the fields can be edited and still hold what was sent, and the next submission has a new key; a 201 shows the receipt; a 403 `CSRF_VALIDATION_FAILED` takes **Try again** away, shows the "can no longer be confirmed" message and leaves **Start a new transfer**. While a repeat is unanswered both buttons carry `aria-disabled` and a click on either sends nothing and opens nothing. A 422 answered to a first request returns to the fields, and the next submission has a new key.
7. `the warning shows what the API has after the click` — the replaced `fetch` counts the requests to `GET /v1/transfers`; until the click there is none. The transfer's answer is lost. **Start a new transfer** makes exactly one such request, with the reference that was sent, and one for the source wallet, and the test holds both answers. Until they are released the dialog says "Looking for the transfer…", lists nothing, and its **Start a new transfer** carries `aria-disabled`: a click on it changes nothing. Released with one transfer: the dialog lists its amount, recipient and time, and only then does confirming empty the form, and the next submission has a new key. Released with an empty page: the "No transfer with this reference was found" line, and confirming works. In two further cases the list is answered 503, and the wallet is answered 404 while the list answers with an empty page: each time the button stays inert and the dialog says the transfers could not be read. **Go back** changes nothing, and a second **Start a new transfer** makes a second request.
8. `an unconfirmed transfer outlives the form` — with the outcome unknown, the form is unmounted and rendered again, as a security boundary does: the same read-only fields, the recipient's masked name under its field, and **Try again** sends the same key and the same token. Unmounted while the request is unanswered and rendered again after its 201 arrived: the receipt. The same after its 422 arrived: the fields hold what was sent and the refusal is shown. Rendered for another organization: empty fields, the notice that a transfer of another organization is not confirmed, and a submission there carries a new key and never the first one; rendered for the first organization again: the read-only fields, and no such notice.
9. `shows each refusal where it belongs` — one case per row of the table above. For the frozen wallet also: with `status` `frozen` in the wallets answer, the notice is shown and **Send** is inert before anything was sent; after a wallets answer with `active`, it sends. For the recipient that can no longer be used also: the "Sending to" line is gone and **Send** is inert; after a new check has answered with another token, **Send** sends that token under a new key.
10. `offers verification for a large amount and starts the step-up` — the dialog says the transfer must be entered again; **Verify** posts a challenge for `transfer.create_large` (the test leaves that request unanswered, as R5-3 test 10 does, so the document never leaves the page); **Go back** closes the dialog, the fields keep what was typed and nothing stands; a page rendered afresh, as after the return, shows no notice.
11. `shows the receipt and reads balances and history again` — after a 201, and after a request that failed as well. The receipt names the recipient by the masked name and the wallet identifier, and it is on the screen while those reads are still unanswered.
12. `renders a hostile description as text` — `<img src=x onerror=alert(1)>` appears as characters and creates no element.
13. `pages history with Load more`.
14. `does not send a zero amount or an empty reference` — with a confirmed recipient, each shows its own message and no request is made.
15. `an unknown outcome is not lost without a word` — with the outcome unknown: **Sign out** opens its question and no logout is sent; **Go back** leaves everything as it was; the question's **Sign out** sends the logout. When the session then ends (`GET /v1/me` refused twice, R5-3), the signed-out page shows the notice about the unconfirmed transfer, and still shows it after another tab has reported the same end; when it ends with nothing in doubt, the page shows none. When `GET /v1/me` then names the same person again, the form shows its notice above empty fields and a click on **Send** sends nothing; after **I have checked** the notice is gone and **Send** sends. When `GET /v1/me` names another person of the same organization, in place of that end or after it, nothing about the transfer is on the page, and the form that person gets is empty, has no notice and sends.
16. End to end, two journeys added after those of R5-4. Each reads the balances first and asserts the change it caused. The journey first reads the merchant's NGN wallet identifier from the merchant's wallet card (P2-2). The seeded customer enters it, checks the recipient and sees the first character of each word of the seeded merchant's name, then sends `1,000.00` NGN: the customer's balance falls by exactly `NGN 1,000.00` and their history shows it; the merchant, signed in separately, sees it arrive with the description. Then the customer sends `500,000.00` NGN: the form offers verification, the customer completes the step-up, enters the transfer again, checks the recipient again, and the balance falls by exactly `NGN 500,000.00`.

**Accept** `task check:web`; `task e2e`.

**Do not** keep a draft, a key or an attempt in `localStorage`, `sessionStorage` or the URL; keep the key in a component's state; show the mutation's `error` or `data` in the form; give the form a `key` of its own; let **Send** work while the form's notice of an unconfirmed transfer is unanswered; decide in the browser whether a repeat is safe by comparing principals or organizations; send a repeat with the session's present token; answer the dialog's question from a cache or from the wallet's history, which names neither the recipient nor the reference; return the wallet invalidation from `onSettled`; put anything but transfers in `standing.ts`; keep a confirmation or a recipient token in state, in a ref or in the query cache; compare `expires_at` with the browser's clock; check the recipient without being asked, in an effect or while the person types; open the step-up in a pop-up; compute fees or balances in the browser; add a recipient search or an address book.

**Commit** `web: send money and wallet history`

---

## P3-6 · First measurement

**Goal** One command measures what a transfer costs when the wallets are disjoint, when every transfer goes into one wallet and when every transfer leaves one wallet, and how fast the worker empties a burst. The numbers are written down beside the machine they came from. Nothing that `DECISIONS.md` 3.2 defers is built unless a number here says it is needed (D-09).

**Needs** P3-1, R2-8.

**Read first** `docs/engineering/DECISIONS.md` 1.5 and 3.2; `testing.md` T-5, T-6, T-7; `deploy/local/compose.test.yaml`; the benchmarks that exist (P1-1 test 22, R3-3 test 16, P3-1 test 27); `apitest` (R3-5).

**Why a server of its own** The test PostgreSQL keeps its data in memory and never flushes (`fsync=off`). A commit costs nothing there, and a row lock is held until the commit, so a benchmark on it flatters exactly the case this slice is about: many transfers through one row. `task bench` therefore runs on a second server that flushes every commit to a volume, as a real one does.

**Modify**

- `deploy/local/compose.test.yaml`: one more service and its volume, and the file's first comment becomes "Throwaway services for tests. No variables, and nothing worth keeping."

  ```yaml
  services:
    # Flushes every commit, as a real server does. Only task bench starts it.
    postgres-durable:
      profiles: [bench]
      image: <the same image reference as the postgres service above>
      environment:
        POSTGRES_PASSWORD: postgres
      command: ["postgres", "-c", "max_connections=300"]
      volumes:
        - bench-data:/var/lib/postgresql
      ports:
        - "127.0.0.1:55433:5432"
      healthcheck:
        test: ["CMD-SHELL", "pg_isready -h 127.0.0.1 -U postgres"]
        interval: 1s
        timeout: 3s
        retries: 60

  volumes:
    bench-data:
  ```

- `Taskfile.yml`: one task, and `down` names the profile so that the new container and its volume go with the rest (`{{.COMPOSE_TEST}} --profile bench down --volumes`).

  ```yaml
    bench:
      desc: Benchmarks on a PostgreSQL that flushes every commit. task bench BENCH=CreateTransfer PKG=./cmd/api/internal/server TIME=20s
      cmds:
        - '{{.COMPOSE_TEST}} --profile bench up --detach --wait postgres-durable redis'
        - go test -run '^$' -bench '{{.BENCH | default "."}}' -benchtime {{.TIME | default "10s"}} -count 1 -timeout 30m {{.PKG | default "./..."}}
      env:
        ATLAS_TEST_DATABASE_URL: postgres://postgres:postgres@127.0.0.1:55433/postgres?sslmode=disable
        ATLAS_TEST_REQUIRE_SERVICES: '1'
  ```

- `cmd/api/internal/server/transfers_bench_test.go`: `BenchmarkCreateTransfer` of P3-1 becomes three benchmarks in one, below.
- `docs/engineering/STATUS.md`: a section **Measured**, below.
- `docs/engineering/audit/TESTING-AND-CI.md` §5: the task, in the Taskfile and in the notes under it.

**Create** `internal/platform/outbox/outbox_bench_test.go`.

**The transfer benchmark**

```go
// file: cmd/api/internal/server/transfers_bench_test.go

// senders is how many requests are in flight at once.
const senders = 64

// BenchmarkCreateTransfer measures one transfer through the handler, from the
// request to the committed answer, under three shapes of load. The recipient
// tokens are resolved before the clock starts.
func BenchmarkCreateTransfer(b *testing.B) {
	shapes := []struct {
		name string
		from func(i int) int // which funded wallet request stream i sends from
		to   func(i int) int // which other wallet it sends to
	}{
		{"disjoint", func(i int) int { return i }, func(i int) int { return i }},
		{"one-recipient", func(i int) int { return i }, func(int) int { return 0 }},
		{"one-sender", func(int) int { return 0 }, func(i int) int { return i }},
	}
	for _, shape := range shapes {
		b.Run(shape.name, func(b *testing.B) {
			streams := arrangeStreams(b, shape.from, shape.to)
			before := databaseSize(b, streams[0].api)

			var next atomic.Int64
			took := make([][]time.Duration, senders)
			var wg sync.WaitGroup
			b.ResetTimer()
			for i, s := range streams {
				wg.Go(func() {
					for next.Add(1) <= int64(b.N) {
						start := time.Now()
						resp := s.client.Post("/v1/transfers", s.body, apitest.Key(uuid.NewV4().String()))
						took[i] = append(took[i], time.Since(start))
						if resp.Status != http.StatusCreated {
							b.Errorf("status = %d, want 201: %s", resp.Status, resp.Body)
							return
						}
					}
				})
			}
			wg.Wait()
			b.StopTimer()

			all := slices.Concat(took...)
			slices.Sort(all)
			b.ReportMetric(float64(len(all))/b.Elapsed().Seconds(), "transfers/s")
			b.ReportMetric(milliseconds(all[len(all)/2]), "p50-ms")
			b.ReportMetric(milliseconds(all[len(all)*99/100]), "p99-ms")
			b.ReportMetric(float64(databaseSize(b, streams[0].api)-before)/float64(len(all)), "db-bytes/op")
		})
	}
}

func milliseconds(d time.Duration) float64 { return float64(d) / float64(time.Millisecond) }
```

`arrangeStreams` and `databaseSize` are in the same file. `arrangeStreams` starts one `apitest.New(b)`; signs in 64 customers who send and 64 who receive; opens an NGN wallet for each and funds every sending wallet with `1000000000`, as the handler tests of P3-1 arrange theirs; resolves, for each stream, the recipient its shape names; and returns 64 streams, each with the API, the client that sends, and the request body: `amount_minor` `"1"`, a `client_reference` of its own, the token. In `one-sender` every stream holds the first customer's client. `databaseSize` reads `pg_database_size(current_database())` through `api.DB()`.

What the arrangement makes true, and why it matters:

- **One minor unit a transfer.** No limit is reached, however long the benchmark runs: the daily limit is 2,000,000,000 minor units.
- **The clock does not move.** The harness owns it, so no token expires and no session is refreshed during the run: a session's row is written at most once a minute of that clock (R3-3).
- **A client is used by many goroutines in `one-sender`.** `apitest.Client` must allow that; if it does not, make it safe in this slice and say so in the pull request.
- **The harness checks every exchange against the contract.** That costs the same in all three shapes and is part of every number. The numbers compare the shapes; they are not what an API process serves.
- **In two of the shapes sixty-four requests wait for one row.** `one-recipient` queues on the recipient's balance row and `one-sender` on the sender's. A request that waits longer than the API role's statement timeout, two seconds, is answered 503, and the benchmark reports it as an error. If that happens, the machine's disk commits too slowly for sixty-four at once: write that down as the result for the shape. Do not raise a timeout or lower `senders` to make it pass.

**The outbox benchmark**

`BenchmarkWorkerDrainsABurst`, in package `outbox_test`. Before the clock starts it adds `b.N` messages of one topic as `atlas_api`, a thousand to a transaction. Then it starts a worker as `atlas_worker` with the `Lease`, `MaxAttempts` and `Idle` that `cmd/worker` uses and a handler that counts and returns nil, and stops the clock when the count reaches `b.N`. It reports `messages/s`. The handler does nothing on purpose: this is what the outbox itself can carry, the ceiling under every handler that will ever be written.

**Running it**

`task bench` with no arguments runs every benchmark in the module once, ten seconds each. Before the run, close what else is busy on the machine; run it twice and keep the second run. Record under **Measured** in `STATUS.md`:

- the date, the commit, and the command;
- the machine: processor, cores, memory, operating system, and how PostgreSQL runs (image tag, in which container runtime, on what kind of disk);
- one row for each line of output: benchmark, `ns/op`, and every reported metric, exactly as printed.

Then, in the pull request and in the same section of `STATUS.md`, one sentence for each of the four things `DECISIONS.md` 3.2 defers, saying what was measured about it:

| Deferred | What to read |
|---|---|
| table partitioning | `db-bytes/op` of `disjoint`: the database's growth for a million transfers, and for a year at the measured rate |
| a message broker | `messages/s` of the outbox beside `transfers/s` of `disjoint`: whether the worker can carry one message for every transfer |
| a cache | `p50-ms` of `disjoint`: the whole cost of a request, authentication and authorization from PostgreSQL included (`BenchmarkAuthenticate` has the share of the first) |
| a feature-flag framework | nothing here measures it; say so |

`one-recipient` and `one-sender` against `disjoint` are the measured price of an exact balance on one row (§3, "A busy wallet is one row"). Write the two ratios down. They are expected to be well above one. That is a finding for P7-2 and not a defect, and nothing is changed here because of it.

If a number seems to call for one of the four, stop: write the number and the reasoning in the pull request and ask the owner. Adding any of them is a line in `DECISIONS.md` first.

**Tests first** There is no new behaviour, so there is no new test. `task check` compiles the two benchmark files, and `go vet` reads them.

**Steps**

1. The compose service and the task. `task bench BENCH=PostTransfer PKG=./internal/ledger` runs P1's benchmark on the new server.
2. The three shapes. Run each for one second first (`TIME=1s`) and read the output for errors before a full run.
3. The outbox benchmark.
4. Two full runs; `STATUS.md`.

**Accept** `task check`; `task test:db`; `task bench` ends with exit code 0 and prints the four metrics for each shape and `messages/s` for the outbox; `task down` leaves no container and no volume of the project `atlas-test`.

**Do not** assert on a number, add a threshold, or run a benchmark in CI: a shared runner measures its neighbours. Do not run the benchmarks on the memory-backed server and write the numbers down. Do not add a load-testing tool, a second process, a metrics dashboard or a profile-guided build; P7-1 drives a running API over the network, and this slice does not. Do not tune PostgreSQL, the pool or the worker to improve a number: the defaults are what is being measured.

**Commit** `test: measure transfers under three shapes of load and an outbox burst`

---

## 3. Risks, named

- **Whoever holds a wallet identifier can ask whose it is, and is told initials.** That is the confirmation ITR-002 asks for, and it is all it tells: the first character of each word of the owner's name, the number of words, the wallet's currency, and that the wallet can receive. Identifiers carry 74 random bits and cannot be guessed. Every question is authorized, is audited under the asker's identity, and leaves a row that names the wallet asked about for seven days after it expired. An owner who wants less shown changes `mask`, and nothing else.
- **A recipient token is not used up.** For ten minutes it sends any number of transfers from the wallet it was issued for to the wallet it names. Each of them is a request of its own, with its own key, its own limit check and its own audit entry. What stops one click from becoming two transfers is the idempotency key, not the token.
- **A signed-in person can send requests as fast as the server answers.** Session routes have no rate limit (`http.md` H-12). What a session can move is bounded by the amount limits and what it tries is audited, but nothing slows it down. Limits on the number of transfers and velocity rules arrive in P6 (LIM, RSK). If P7's load test shows that one session can slow the others, the remedy is the limiter the credential routes already use, keyed by principal, in front of `a.command`; `createTransfer` regains its `429` in that change.
- **The daily total is read on every transfer.** It is one index-only range scan per transfer, proportional to what the wallet sent in 24 hours, and from P4-4 a second one over its payouts. P3-1 records the plan at 10,000 rows. If P7 finds a sender for whom this matters, the remedy is an hourly bucket table maintained in the same transaction.
- **The view is replaced whole by each migration that touches it.** P4-4 and P6-3 each write `CREATE OR REPLACE VIEW atlas_wallet.outgoing`; the one that runs last decides what counts. A migration that forgets an arm would quietly raise the limit. The tests of the earlier packages are what stop it: they stay in the suite, and each asserts that its own rows count.
- **A busy wallet is one row.** Every transfer into or out of a wallet updates that wallet's balance row, so transfers that share a wallet run one at a time. That is the cost of a balance that is always exact, and for the sender it is also what makes the daily limit hold. Each waits at most 250 ms for whoever holds the row, and two seconds in all; past either it is answered with a 503 the client repeats under the same key. P1's benchmark and P3-6 measure it; P7 decides whether a merchant needs sub-accounts.
- **An idempotency key is kept for 24 hours** (`idempotency.Retention`, R2-7). The form's "it cannot be sent twice" does not depend on that number or on the page's clock: a repeat is accepted only in the session that sent the transfer, and no session lasts longer than 12 hours (R4-1 has the test that holds the two numbers apart). An API client that repeats a request with the same key more than 24 hours later makes a new transfer.
- **An unknown outcome does not survive the page, and cannot be repeated after the session has changed.** The attempt is kept in the page's memory, because nothing about it may be stored in the browser (F-2). It survives the page being rendered again and a switch of organization and back. It does not survive the page: a reload, a closed tab, or a step-up started in this tab, which leaves the page as a reload does. The browser asks before each of those, but a person can say yes, and some mobile browsers do not ask at all. The form the person returns to is then empty, with no warning, and whether the transfer went through is read from the organization's transfers and the wallet's history, which are the record. A second tab knows nothing of the first one's transfer and warns of nothing. When the session ends under a page that stays open, the signed-out page says that a transfer was not confirmed, and that sentence is all that is left of it; it stays on that page for whoever sits down next, which is why it names no amount and no recipient. The page keeps one more thing, in memory: whose transfer it was. If that person is signed in again on the same page, the form repeats the sentence and waits for **I have checked** before it sends anything; for anyone else the note is dropped unseen. Once the session has changed under a page that stays open (a new sign-in or a step-up in another tab, a switch of organization in either) the transfer can only be looked up, not repeated: that is the price of letting the API, and not the page, decide which session a repeat belongs to. A warning that outlives the page would need the server to keep each person's unanswered attempts, or to refuse a second transfer with the same `client_reference` for an organization. The reference is a label today (P3-1), and making it unique is a contract decision for the owner; neither is built.
- **`transfer.Descriptions` and `wallet.Find` do not authorize.** They exist for other modules' use cases. A handler that called one directly would skip authorization; `http.md` H-3 and review are what prevent that.
