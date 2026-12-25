# P4 · Payouts and the hostile simulator

Money leaves Atlas for the first time: from a wallet to a bank account, through a provider that answers late, twice, wrongly or not at all. The provider is a simulator and every number in this package is synthetic. What is real is the problem. A transfer inside Atlas happens or does not happen in one transaction (P3); a payout is asked for in one transaction, done by somebody else, and settled in another. Between the two its money is set aside, and when nobody knows whether the bank has paid, the payout says so and waits.

**Needs** [P3-1](P3-transfers.md), P3-2, P3-4 (the worker's verification loop) and R2-8. P4-1 also needs [P1-3](P1-ledger.md). P4-5 needs only R2. P4-7 needs P3-5. P4-8 needs P4-2, P4-5 and P4-6, and its journey needs P4-7.

Eight slices, one pull request each:

| Slice | Delivers | Operations |
|---|---|---|
| **P4-1** Holds | money set aside, then taken by one journal or given back; the accounts a payout books to | none |
| **P4-2** Beneficiaries | saved bank accounts, sealed by an API that cannot open them, with a cooling-off time; re-sealing under a new key; a keyed hash of every command | `listBeneficiaries`, `createBeneficiary`, `getBeneficiary`, `deactivateBeneficiary` |
| **P4-3** Quotes and fees | the price of a payout, fixed for five minutes | `createExternalTransferQuote` |
| **P4-4** Create, read, list, cancel | a payout with its money reserved | `createExternalTransfer`, `getExternalTransfer`, `listExternalTransfers`, `requestExternalTransferCancellation` |
| **P4-5** The simulator | a provider that fails on demand, the same way every time | none of Atlas's |
| **P4-6** Submission and outcome | the payout is sent, and ends when the provider has said how | none |
| **P4-7** Screens | save an account, see the cost, pay, follow | none |
| **P4-8** Notice of a new bank account | the people who can stop a fraud are told, by simulated mail, that an account was saved | none |

P4-5 can be built at any time. The others follow each other: P4-1 and P4-2 side by side, then P4-3, P4-4, P4-6, P4-7, P4-8. P4-8 comes after P4-6 because its messages need the worker's first handler and the queue's metrics, and last because its journey starts from the page of P4-7. Nothing in P4-7 waits for it.

---

## 1. Requirements

| Requirement | Met by | Proven by |
|---|---|---|
| HLD-001 what a hold names | purpose, amount, currency, expiry, actor, correlation; the payout is its idempotency | P4-1 test 1 |
| HLD-002 lock, check, hold, project, in one transaction | `place_hold`; the audit entry is the use case's | P4-1 tests 1, 3; P4-4 tests 1, 2 |
| HLD-003 not above available funds or limits | the ledger judges funds; `policy.go` and `wallet.WithinDailyTotal` the limits | P4-1 tests 2, 3; P4-4 tests 9, 10, 24, 25 |
| HLD-004 a repeat reserves nothing more | one hold for each payout, ever | P4-1 test 4; P4-4 tests 6, 18 |
| HLD-005 expiry by the server's clock, safe with several workers | the time is a parameter; the sweep locks each payout and looks again | P4-1 test 9; P4-6 test 21 |
| HLD-010, 011, 012 capture and release | `capture_hold`, `resolve_hold` | P4-1 tests 5, 7, 8 |
| HLD-013 idempotent | by the payout | P4-1 tests 6, 7 |
| HLD-014 capture, release and expiry take turns | the hold's and the balance's rows are locked | P4-1 test 10 |
| HLD-015 a hold of another purpose cannot be captured | purpose and payout are compared under the lock | P4-1 test 11 |
| WAL-020, 021, 023 what a freeze does to holds | a frozen wallet places no hold; a hold that exists is captured or released | P4-1 test 12; P4-4 test 11; P4-6 test 20 |
| EXT-001 what a beneficiary is | `atlas_payout.beneficiaries`; its provider metadata is the institution | P4-2 tests 1, 2 |
| EXT-002 creating one needs a step-up | permission `beneficiary.create`; risk evaluation is deferred (D-36) | P4-2 test 6 |
| EXT-003 cooling-off | 24 hours, computed when read (D-27) | P4-2 test 2; P4-4 test 4 |
| EXT-004 encrypted and masked | AES-256-GCM under numbered keys (D-25), sealed by the API and opened only by the worker; the last four digits | P4-2 tests 1, 10, 15, 21 |
| EXT-005 a change is a new version; payouts keep what was confirmed | a beneficiary cannot be edited: a change is a new one, and the old one is deactivated. A payout carries its own copy | P4-4 test 14; P4-6 test 24 |
| EXT-010 what is checked | `Service.Create` | P4-4 tests 3–11 |
| EXT-011 atomic acceptance | one transaction; the message joins it in P4-6 | P4-4 tests 1, 2; P4-6 test 8 |
| EXT-012 durable acceptance, no waiting | `202` always | P4-4 test 19 |
| EXT-013 the provider's own idempotency key | the payout's identifier, the same for every submission; each attempt has an identifier of its own | P4-6 tests 6, 12 |
| EXT-014 every attempt is stored | `atlas_payout.attempts`; the raw answer is kept as a hash only (§2) | P4-6 tests 8, 9 |
| EXT-020 classification | six words; only a missing connection is "not sent" | P4-6 tests 1–4 |
| EXT-021 no failover | there is one provider | — |
| EXT-022 ask before sending again | `begin`; sending again ends 24 hours after the first send (D-42) | P4-6 tests 12, 13 |
| EXT-023 funds stay reserved and the status says why | `outcome_unknown` | P4-6 tests 11, 22; P4-7 test 9 |
| EXT-034, 035 completion captures once, failure releases once | `complete`, `fail`, for answers instead of callbacks | P4-6 tests 13, 14, 18, 26 |
| EXT-050 the fee before the confirmation | a quote is required (D-32) | P4-3 test 1; P4-7 test 5 |
| EXT-051 fee policy stored | the quote names the band; the payout names the quote | P4-3 tests 1, 3 |
| EXT-053 fees when nothing was paid | the whole hold is released; no fee is taken (D-26) | P4-6 test 10 |
| IAM-006 step-up for payouts and beneficiaries | three permissions, each with a step-up of its own | P4-2 test 6; P4-4 test 3 |
| LIM-001, 002, 003, 004 for payouts | per payout; per wallet per rolling 24 hours, for payouts alone and for everything that leaves the wallet (D-41); a payout that failed or was cancelled gives its room back | P4-4 tests 10, 24, 25, 26 |
| D-43 after a restore nothing is paid a second time by accident | creating a payout is refused until people have looked | P4-6 tests 25, 34–38 |
| D-40 an organization is told of a new beneficiary | a notice written with the beneficiary, delivered at least once and received once | P4-8 |

**Not in P4, and why**

| Item | Where it goes |
|---|---|
| EXT-030…033, provider callbacks | not built: Atlas asks (`DECISIONS.md` 9.5) |
| EXT-040…045 cash-in; `settlement_bank`, `suspense` | P5 |
| EXT-052 the provider's expense account | P5, with the first line that charges Atlas. Fee revenue has its account here |
| EXT-024 aged unknown payouts, EXT-025 manual resolution, "query provider now", the transaction inspector | P6-8. P4 measures the age and keeps every attempt |
| Events for payouts, and notices of anything but a new beneficiary | nothing reads the events. [PLAN-PRODUCT](../PLAN-PRODUCT.md) §2 rule 10: an event arrives with its first consumer. [P3](P3-transfers.md) expected that consumer in P4; P4 has none. The one notice Atlas sends is P4-8's (D-40); another kind needs a decision of its own |
| A page or an operation to read notices; choosing what to be told | the PRD has no operation for it, and D-40 asks for a message |
| Lifting the pause after a restore with two signed-in people | P6, as an approval. Until then a command does it (P4-6) |
| Holds and captures over HTTP; `atlas_wallet` beneficiaries; `beneficiary` destinations of `createTransfer`; `requestTransferCancellation` | not implemented: a hold belongs to the flow that made it, and a payout has its own operations (D-32) |
| `activation-requests` and `PATCH` of beneficiaries | no step in between needs them: a beneficiary becomes active by waiting, and a change is a new one |
| Limits on a beneficiary beyond their number; risk rules | deferred with the rules engine (D-36) |
| Raw evidence | only its hash is kept (§2) |
| A second provider | there is no routing to test |
| HLD's `products` limits; wallet closing (PHASE-04 test 8, ADV-WAL-010) | P6 |

PRD "tests most agents will skip", PHASE-04: 1 (P4-1 test 3), 2 (P4-4 test 18), 3 (P4-1 test 10), 4, 5, 6 (P4-1 tests 7, 8), 7 (P4-1 test 12, P4-6 test 20), 9 (P4-1 test 15), 12 (P4-1 test 9: a hold's time is compared with the caller's, so a clock that jumps back makes nothing expire early) and 14 (nothing in P4 uses Redis) are covered. 13 is covered for a held amount without a hold (P4-1 test 14) and not for a hold whose payout does not exist: that check would have to read two modules, and it is P6-8's integrity check (P6-8 test 11). 8 and 11 need closing and restrictions (P6); 10 was P2's; 15 is P5's.

PHASE-07: 1, 2, 4, 7 (P4-6 tests 11, 17, 18 and the rule that an ended payout never changes; there is no callback in any of them), 8, 9 (P4-6 tests 13, 21), 10 (P4-4 test 14), 11 (P4-2 test 11), 13, 14, 15, 18 (P4-6 tests 2, 3, 9, 28), 16 (P4-6 test 25) and 17 (P4-4 test 8). 3, 5 and 6 are about callbacks; 12 is P5's.

Catalogue: ADV-WAL-001…005 (P4-1), 006 (P4-4 test 11), 007 (no cache exists), 008 (P4-1 test 14), 009 (nothing pending is ever counted as available: only a posted journal adds). ADV-TRF-001, 002, 006, 007, 008, 010, 011, 012, 015 (P4-6 tests 11, 18, 19, 2, 13, 13, 17, 9), 013 and 014 (P4-4 tests 7, 5), 003 (P4-6 test 9, scenario 6). 004 and 005 are about callbacks; 009: no time of the provider's is read. ADV-DR-001 and 004 (P4-6 test 25; P4-2 test 13).

---

## 2. Decisions this package relies on

**A payout is a resource of its own (D-32).** It is not a transfer with another destination. It names a saved beneficiary and a quote, both required, and D-21 stands untouched: a transfer inside Atlas still names its recipient by a token.

**The states, and every way between them.** Each row is one guarded `UPDATE … WHERE status IN (…)` while the payout's row is locked, raises `version` by one, and is audited in the same transaction. There is no other.

| From | Event | To | Ledger | Who may cause it |
|---|---|---|---|---|
| nothing | the payout is created | `funds_reserved` | hold of amount and fee | a member with `payout.create` and a fresh step-up |
| `funds_reserved` | a submission begins | `submitted` | the hold is committed | the worker |
| `funds_reserved` | the database was restored, so nobody knows what this payout did after the backup | `submitted` | the hold is committed | `dbctl recheck-payouts` |
| `submitted` | no connection was made, and no other submission can have arrived | `funds_reserved` | the commitment is taken back | the worker |
| `submitted` | anything that proves nothing: no answer, a damaged one, one about something else, `pending`, `not_found`, a busy provider | `outcome_unknown` | none | the worker |
| `submitted`, `outcome_unknown` | the provider accepted | `completed` | capture: debit wallet amount and fee, credit `provider_payable` amount, credit `fee_revenue` fee | the worker; P5 with a settlement line |
| `submitted`, `outcome_unknown` | the provider declined | `failed`, `destination_rejected` or `provider_declined` | release | the worker; P5 with a settlement line |
| `funds_reserved` | the owner cancels, naming the version | `cancelled` | release | a member with `payout.cancel` |
| `funds_reserved` | fifteen minutes have passed | `failed`, `not_submitted` | expiry | the worker |
| `completed`, `failed`, `cancelled` | anything | unchanged | none | nobody; what contradicts it is kept as an attempt |

Asking again while the outcome is unknown moves `next_inquiry_at` and changes neither status nor version.

**Unknown ends only by evidence (`DECISIONS.md` 5.10).** No age, no number of attempts and no person ends a payout that was sent. "Not found" is not a decline. It is the provider's promise that nothing was paid, so the same request is sent again under the same key. If the promise was false, the key still makes it one payment.

**A payout is sent again for 24 hours and no longer (D-42).** The key protects only while the provider remembers it. A provider that has forgotten a payment answers "not found" and would pay a second time. The 24 hours run from the moment its first submission was begun, `submitted_at`. From then on it is only asked about: it stays `outcome_unknown`, with its money set aside, until an answer or a settlement file (P5) ends it. The simulator promises to remember for thirty days (P4-5), on purpose longer than Atlas relies on, so that a test which fails at the boundary has found Atlas's mistake and not the simulator's. Opening a case for such a payout is P6-8's; before P6 the age in `atlas.payout.unknown.oldest_age` is what shows it.

**After a restore no payout is created until people have looked (D-43).** A payout that was created and paid between the backup and the loss is not in the restored database. Neither is its idempotency key, so the customer's app that repeats the request would be paid out twice. So the first command that runs against a restored database writes a row that says payouts are paused, and `Create` refuses while that row is open. The row is in PostgreSQL: every API process reads the same one, in the transaction that would create the payout, and a restart changes nothing. It is lifted when the provider's settlement evidence for the lost interval is there and two people say so. Everything that moves no new money goes on: quotes, reading, cancelling, asking, and sending what was reserved before, after the recheck.

**Chosen by the plan: what a paused payout answers.** `PAYOUTS_PAUSED`, 409, not retryable. The catalogue has no code for it, so it gains one (`http.md` H-13). A 503 would be wrong twice. It says "try again soon", and this ends when two people have finished a check, perhaps tomorrow. It also says that the outcome is unknown, and here it is known: nothing was made. The catalogue's `FINANCIAL_INVARIANT_UNAVAILABLE` has the same fault.

**Chosen by the plan: a quote is still given while payouts are paused.** It moves no money and reserves none, and it ends by itself in five minutes.

**A hold is committed before money can leave (P4-1).** A payout is `submitted` or `outcome_unknown` exactly while its hold is active and committed. The ledger then guarantees two things that no row of this module could: what the provider is asked for is reserved, and no process but the worker can give it back.

**Atlas asks (9.5).** The provider is never given an address to call.

**What a payout costs (D-26).** A flat fee by amount band, on top of the amount, to `fee_revenue`. The provider's own charge is another matter and arrives with settlement.

**What Atlas owes (D-33).** A completed payout credits `provider_payable`: the provider has paid and Atlas has not yet paid the provider. Settlement clears it (P5).

**A frozen wallet pays what was sent.** The capture follows a payment that has been made. Refusing it would leave the books wrong and the wallet richer than it is. A freeze stops everything that has not been sent: no new hold is placed. A payout that is reserved when the freeze comes is still sent, because its money was set aside before; its owner can cancel it.

**The account number (D-25).** Sealed in the row, opened only by the worker in the moment before it is sent, shown as its last four digits. AES-256-GCM is the cipher that protects the number. The keys are a numbered set in the configuration: the newest version seals, and every listed version opens.

**Chosen by the plan: the key agreement.** D-25 names the cipher and not how the cipher gets its key. A numbered key is a pair (X25519). AES-256-GCM encrypts each number under a key of its own, which HPKE derives from the pair (RFC 9180, base mode, HKDF-SHA256; `crypto/hpke` in the standard library). The API is given public halves only, so it seals a number and can never open one. The private halves are with the worker, which sends the number to the provider, and with `dbctl`, which seals old values again under a new key. The API holds one other key, `ATLAS_PAYOUT_DIGEST_KEY`. It opens nothing and finds an account that is saved twice. The API's role writes a digest and may not read one; §3 says what is left for somebody who takes over the API.

**Chosen by the plan: the hash of a request is keyed.** The idempotency table keeps a hash of every command, and the command that saves an account contains its number. P4-2 makes that hash an HMAC, for every operation, before the first number arrives.

**One order of locks.** The grant, the pause (P4-6), the beneficiary, the quote, the payout, then the ledger's rows through one call. Every transaction in this package takes a part of that list and never goes back in it. A transfer (P3-1) takes the grant and then the ledger's rows, so the two flows meet only at the source wallet's balance row, and each reads the wallet's daily total after it holds that row.

**Chosen by the plan: the lifetimes.** A quote stands for five minutes. A payout that could not be sent within fifteen is given up and its money returned. One that was sent is sent again for 24 hours at most (D-42). An unused quote is deleted seven days after it ended.

**Three limits, all checked in the transaction that reserves the money (D-41).** The most one payout may send. The most one wallet may pay out in 24 hours. The most that may leave one wallet in 24 hours, transfers and payouts together: that one is the wallet module's, exists since P3-1, and P4-4 only adds payouts to what it sums. The day is P3's: the 24 hours before the application clock's now.

**Chosen by the plan: the numbers.** NGN 5,000,000.00 a payout and 10,000,000.00 of payouts in 24 hours, inside the 20,000,000.00 for everything; USD 5,000.00 and 10,000.00 inside 20,000.00. Payouts get half of the whole, which is two payouts of the largest size, because money sent to a bank cannot be taken back. Fees are not counted, in any of them. An organization has at most 50 active beneficiaries.

**Chosen by the plan: when a payout counts.** From the moment its money is reserved, in both daily totals. One that failed, which includes one that was never sent in time, or was cancelled no longer counts. One whose outcome is unknown counts, because it may have been paid.

**Chosen by the plan: who is told of a new bank account, and what.** The PRD names no recipient. D-40 is there so that someone who can stop a fraud hears of it while the account cannot be paid yet. Whoever holds the permission `beneficiary.notice` is told: `merchant_security_admin`, who can remove the member that saved it; `merchant_admin`, who can remove the account; and `customer_self`. So is the member who saved it, whatever their role, because a stolen session acts in their name. The notice names who saved it, when, the bank, the last four digits, when the account can be paid and how to stop it. It does not repeat the beneficiary's name, which is free text typed by whoever saved it and would carry a stranger's sentence into a message from Atlas.

**No real email is sent (D-40).** The mail service is the simulator. Atlas keeps no address that can be read back (`DECISIONS.md` 6.15), so it names the recipient by principal, and the mail service is the one who knows the mailbox. A real service would need an address, and where Atlas gets it from is a decision for that day.

**Chosen by the plan: what an account number is.** Digits; ten of them at an institution that holds NGN, six to seventeen at any other. The institutions are four, invented, and each holds one currency.

**Chosen by the plan: only the hash of an answer is kept.** EXT-014 asks for a reference to raw evidence. The answer's body is written by somebody else and may hold anything, there is no store for it with access of its own, and what matters of it is kept in checked columns. The hash proves later which body it was.

**Chosen by the plan: the request's checksum covers the masked number.** A hash of the whole request would let anyone who reads the table try all account numbers against it.

**Chosen by the plan: a failed payout says one of three things.** `destination_rejected`, `provider_declined`, `not_submitted`. The provider's own words reach neither the customer, the log nor the database.

**Chosen by the plan: how often the bank is asked.** After 5 seconds, then after twice as long each time, up to ten minutes, for ever.

**Chosen by the plan: names.** `/v1/external-transfers/{transfer_id}/cancellations`, the identifiers `ben_`, `quo_` and `pay_`, `TransferQuote.total_debit` and `source_wallet_id`, and the permissions `beneficiary.read`, `.create`, `.deactivate`, `.reseal`, `.notice`, `payout.quote`, `.create`, `.read`, `.cancel`, `.settle`, `.pause`, `.resume` and `notice.deliver`, `.resend`. The roles are those of P3's transfer permissions.

**What has been tried, and what has not.** On 2026-12-25 every migration in this document was applied to PostgreSQL 18.7 on top of [ledger_draft.sql](ledger_draft.sql), with stand-ins for the organization and outbox tables. The Go of `internal/ledger/hold.go`, `internal/payout`, its provider client and `internal/simulator` was compiled, with stand-ins for the platform packages and for the authorizer, which allowed everything within one organization and recorded nothing. Run against that database, all 21 scenarios ended as the table of P4-5 says, a payout survived a worker lost before and after the call, 40 races between a cancellation and four deliveries each had one winner, and both verifications were clean. `standing.ts` was type-checked against stand-ins for the generated types and one short test of it passed. The sealing by key pairs came later the same day, and all of that was run again with it, on the same version of PostgreSQL and with Go 1.27.5. Every bit of a sealed value was flipped in turn and none opened; a value written over another row's did not open; the fuzz test ran for 20 seconds; numbers in both tables were sealed again and one of each opened with the new key alone; the pair of `dev.env` and one made with the runbook's commands match. Sealing takes 0.4 ms and opening 0.2 ms on a laptop. The keyed hash, a trial version of `env.Keys` and the statement of the restore drill were run on their own. Not compiled: the handlers in `cmd/`, the changes to the idempotency edge, the authorizer, `dbctl`, the outbox and `pgtest` in place, and the rest of the web code. A review of the same day then attacked the result as the API's role. Before holds could be committed, a payout at the provider could have its money released again and again: from a wallet of 10,000,000 the provider paid 27,000,006; an amount 400,000 times the hold, and a cancelled payout, were paid too. With the document as it now stands none of these is paid. The commitment, the seven days, `Recheck`, the sweep past 101 broken payouts, the unreadable digest, eight creations on one quote and eight at the edge of the daily limit were each run on PostgreSQL 18.7, and the earlier runs repeated. The rule that no connection means "not sent" was also tried over TLS and HTTP/2. The command `recheck-payouts` was not compiled. None of the tests listed below exists in the repository yet.

*After the owner's answers D-40 to D-43, the same day.* The migrations of P3-0 and P3-1 and all of P4's, the new ones of P4-4, P4-6 and P4-8 included, were applied to PostgreSQL 18.7. The Go of `internal/transfer`, `internal/wallet/limit.go`, `internal/payout` with `pause.go`, `internal/notification`, `internal/identity/recipients.go` and `internal/simulator` with `mail.go` was compiled with Go 1.27.5 against the same kind of stand-ins; the authorizer again recorded nothing, so no audit entry was looked at. Run against that database: six rounds of eight transfers and eight payouts at the edge of the daily total let exactly five through each time, in four different mixes; the sum over 10,000 rows of each kind used both indexes and no table scan; a submission followed "not found" one microsecond before 24 hours and an inquiry at 24 hours; no payout was created after a pause had returned, in twenty rounds of eight creations; `atlas_api` could write no column of `pauses`; eight handlers of one notice made one mail; revoked and demoted members were skipped; a failing mail service left every delivery open, and `Resend` brought them. The earlier runs were repeated on it and passed. Not compiled: `dbctl`, the handlers, the worker's and the simulator's `main`, and `identity.ActiveStaff` in place.

---

## P4-1 · Holds

**Goal** Money can be set aside for a payout, taken later by exactly one journal, or given back, and no race or repeat can spend it twice or strand it.

**Needs** [P1-3](P1-ledger.md), P2-1, P3-4.

**Read first** `sql.md` §1, §2, §4; `go.md` G-14…G-30; `testing.md` §1, §3, §4; [P1-ledger.md](P1-ledger.md) §2 and §3; [ledger_draft.sql](ledger_draft.sql) Part B in full; `internal/ledger/` and `internal/ledger/ledgertest/` as P1 left them; the verification loop in `cmd/worker/main.go` (P3-4); `db/recovery/verify-restore.sh`.

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_ledger_holds.sql` | Part B of the draft, with the three changes below |
| `internal/ledger/hold.go` | below |
| `internal/ledger/hold_test.go`, `hold_model_test.go` | the tests below |

The migration is Part B as it stands in the draft, from its `SET LOCAL ROLE atlas_ledger_owner;` to its `RESET ROLE;`, under a first line `-- NNNN_ledger_holds.sql`. Three things differ.

*The grants are narrower.* The API places and releases a hold and never captures one: only the worker hears from the provider. The draft's three lines after `REVOKE ALL … FROM PUBLIC;` that grant `EXECUTE` become:

```sql
-- The API reserves (a payout is created) and releases (it is cancelled). The
-- worker expires, releases, commits and captures. Only the worker verifies.
GRANT EXECUTE ON FUNCTION atlas_ledger.place_hold, atlas_ledger.resolve_hold TO atlas_api, atlas_worker;
GRANT EXECUTE ON FUNCTION atlas_ledger.commit_hold, atlas_ledger.capture_hold, atlas_ledger.verify_holds TO atlas_worker;
```

*A hold can be committed.* The API's role may release holds and may write payouts. With the draft alone, somebody who takes over the API could give back the money of a payout that is at the provider and spend it again, as often as they like, or put a payout of millions over a hold of ten naira. Money would then leave that no wallet ever had. So the worker commits a hold before it asks the provider to pay: the ledger confirms that everything the provider is about to be asked for is reserved on the paying account, and from then on the API cannot release it and it cannot expire. In `CREATE TABLE atlas_ledger.holds`, directly after `expires_at`:

```sql
    committed_at   timestamptz,           -- set while a request to pay it out may be on its way: only the worker can then end it
```

In `resolve_hold`, directly after the block that answers `already_resolved`:

```sql
    -- The money may have left. Whoever may not capture may not give it back
    -- either, and time alone gives it back to nobody. session_user is the role
    -- that logged in.
    IF v_hold.committed_at IS NOT NULL THEN
        IF NOT pg_has_role(session_user, 'atlas_worker', 'MEMBER') THEN
            RAISE EXCEPTION 'ledger: this role may not release a committed hold' USING ERRCODE = '42501';
        END IF;
        IF p_status = 'expired' THEN
            RAISE EXCEPTION 'ledger: a committed hold does not expire' USING ERRCODE = 'AL001';
        END IF;
    END IF;
```

Directly before `REVOKE ALL ON FUNCTION`, whose list gains `atlas_ledger.commit_hold`:

```sql
-- Commits an active hold, or takes that back (p_committed false) when the
-- request it was committed for cannot have arrived. What is left of the hold
-- must be exactly what the caller is about to have paid out. Only the hold's
-- row is locked: nothing about the balance changes, and a caller takes no
-- balance row after it.
-- o_outcome: 'committed' | 'hold_not_active'.
CREATE FUNCTION atlas_ledger.commit_hold(
    p_hold_id      uuid,
    p_purpose      text,
    p_reference_id uuid,
    p_account_id   uuid,
    p_amount_minor bigint,
    p_currency     text,
    p_committed    boolean,
    p_now          timestamptz,
    OUT o_outcome text
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_hold atlas_ledger.holds%ROWTYPE;
BEGIN
    IF p_committed IS NULL OR p_now IS NULL THEN
        RAISE EXCEPTION 'ledger: malformed hold commitment' USING ERRCODE = 'AL001';
    END IF;
    SELECT h.* INTO v_hold FROM atlas_ledger.holds h WHERE h.hold_id = p_hold_id FOR NO KEY UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'ledger: unknown hold' USING ERRCODE = 'AL002';
    END IF;
    IF v_hold.purpose IS DISTINCT FROM p_purpose OR v_hold.reference_id IS DISTINCT FROM p_reference_id
       OR v_hold.account_id IS DISTINCT FROM p_account_id OR v_hold.currency IS DISTINCT FROM p_currency
    THEN
        RAISE EXCEPTION 'ledger: this hold was made for something else' USING ERRCODE = 'AL001';
    END IF;
    IF v_hold.status <> 'active' THEN
        o_outcome := 'hold_not_active';
        RETURN;
    END IF;
    IF v_hold.amount_minor - v_hold.captured_minor IS DISTINCT FROM p_amount_minor THEN
        RAISE EXCEPTION 'ledger: the hold is for another amount' USING ERRCODE = 'AL001';
    END IF;

    UPDATE atlas_ledger.holds h
       SET committed_at = CASE WHEN p_committed THEN p_now END
     WHERE h.hold_id = p_hold_id;
    o_outcome := 'committed';
END;
$$;
```

*What a payout books to arrives in the same file*, directly before `RESET ROLE;`:

```sql
-- What Atlas owes the provider for payouts it accepted (credited here, cleared
-- by the settlement of P5), and the fees senders paid. One of each per currency.
INSERT INTO atlas_ledger.account_templates (code, account_class, normal_side, allow_negative, owned) VALUES
    ('provider_payable', 'liability', 'credit', false, false),
    ('fee_revenue',      'revenue',   'credit', false, false);

-- A payout posts to a frozen wallet: its journal is written after the provider
-- has paid, so refusing it would only make the books wrong. A frozen wallet
-- still places no new hold and makes no transfer.
INSERT INTO atlas_ledger.journal_types (journal_type, posts_to_frozen, posted_by) VALUES
    ('payout', true, ARRAY['atlas_worker']);

INSERT INTO atlas_ledger.journal_legs (journal_type, side, account_code) VALUES
    ('payout', 'debit',  'wallet'),
    ('payout', 'credit', 'provider_payable'),
    ('payout', 'credit', 'fee_revenue');

SELECT atlas_ledger.open_account('018f6b1c-0000-7000-8000-00000000a003', 'provider_payable', 'NGN', NULL, '2026-01-01T00:00:00Z');
SELECT atlas_ledger.open_account('018f6b1c-0000-7000-8000-00000000a004', 'provider_payable', 'USD', NULL, '2026-01-01T00:00:00Z');
SELECT atlas_ledger.open_account('018f6b1c-0000-7000-8000-00000000a005', 'fee_revenue', 'NGN', NULL, '2026-01-01T00:00:00Z');
SELECT atlas_ledger.open_account('018f6b1c-0000-7000-8000-00000000a006', 'fee_revenue', 'USD', NULL, '2026-01-01T00:00:00Z');
```

`atlas_worker` keeps `EXECUTE` on `place_hold` although nothing in P4 places a hold from the worker: the design grants both roles both ends of a hold. A payout of amount A with fee F posts one journal: debit the wallet A + F, credit `provider_payable` A, credit `fee_revenue` F. With no fee the third line is absent.

```go
// file: internal/ledger/hold.go

type holdKind struct{}

func (holdKind) Prefix() string { return "hld" }

// HoldID identifies a hold: money of an account that is set aside and has not
// moved yet.
type HoldID = id.ID[holdKind]

// ErrHoldNotActive reports a hold that was captured, released or expired
// before: it reserves nothing any more.
var ErrHoldNotActive = errors.New("ledger: hold not active")

// payoutPurpose is the purpose of every hold a payout makes and the reference
// type of the journal that captures one.
const payoutPurpose = "payout"

// PayoutHold asks for the money of a payout to be set aside.
type PayoutHold struct {
	Payout  [16]byte // the payout it is for: one hold for each, ever
	Account AccountID
	Amount  money.Amount // everything the payout will take, its fee included
	Expires time.Time    // from when the hold may be expired; after At
	Actor   [16]byte
	At      time.Time
}

// The zero actor and an empty correlation identifier are stored as NULL.
const placeHold = `
	SELECT o_outcome, o_hold_id
	FROM atlas_ledger.place_hold(
		$1, $2, $3, $4, $5, $6, $7, $8,
		NULLIF($9, '00000000-0000-0000-0000-000000000000'::uuid), NULLIF($10, ''))`

// ReservePayout sets the money of a payout aside. The account keeps it and can
// no longer spend it. Reserving the same payout again changes nothing and
// returns the first hold while that is active; it returns ErrHoldNotActive
// once it is not, because nothing is then reserved.
func (l *Ledger) ReservePayout(ctx context.Context, tx pgx.Tx, h PayoutHold) (HoldID, error) {
	if err := checkAmount(h.Amount); err != nil {
		return HoldID{}, err
	}
	scope, _ := logx.ScopeFrom(ctx)
	var (
		outcome string
		placed  HoldID
	)
	err := tx.QueryRow(ctx, placeHold,
		id.New[holdKind](), h.Account, payoutPurpose, h.Payout, h.Amount.MinorUnits(), h.Amount.Currency(),
		h.Expires, h.At, h.Actor, scope.CorrelationID,
	).Scan(&outcome, &placed)
	if err != nil {
		return HoldID{}, fmt.Errorf("place payout hold: %w", err)
	}
	if err := refusal(outcome); err != nil {
		return HoldID{}, err
	}
	return placed, nil
}

// PayoutCommit names what a payout is about to have paid out, or has not after
// all.
type PayoutCommit struct {
	Hold    HoldID
	Payout  [16]byte
	Account AccountID    // the account that pays
	Amount  money.Amount // everything the payout will take, its fee included
	At      time.Time
}

const commitHold = `SELECT o_outcome FROM atlas_ledger.commit_hold($1, $2, $3, $4, $5, $6, $7, $8)`

// CommitPayout keeps the money of a payout for a request to pay that is about
// to be made. It fails unless exactly Amount is reserved for this payout on
// Account, and returns ErrHoldNotActive when nothing is. Afterwards only the
// worker's database role can end the hold, and only that role may call this.
func (l *Ledger) CommitPayout(ctx context.Context, tx pgx.Tx, c PayoutCommit) error {
	return commit(ctx, tx, c, true)
}

// UncommitPayout takes CommitPayout back: the request cannot have arrived.
func (l *Ledger) UncommitPayout(ctx context.Context, tx pgx.Tx, c PayoutCommit) error {
	return commit(ctx, tx, c, false)
}

func commit(ctx context.Context, tx pgx.Tx, c PayoutCommit, committed bool) error {
	var outcome string
	err := tx.QueryRow(ctx, commitHold, c.Hold, payoutPurpose, c.Payout, c.Account,
		c.Amount.MinorUnits(), c.Amount.Currency(), committed, c.At).Scan(&outcome)
	if err != nil {
		return fmt.Errorf("commit payout hold: %w", err)
	}
	return refusal(outcome)
}

// PayoutCapture asks for the money set aside for a payout to be taken.
type PayoutCapture struct {
	Hold    HoldID
	Payout  [16]byte
	Account AccountID    // the account the hold is on
	Amount  money.Amount // what the provider paid out
	Fee     money.Amount // what the sender pays for it; may be zero
	At      time.Time
}

// CapturePayout takes everything the hold reserved, in one journal: the amount
// is then owed to the provider and the fee is revenue. Amount and Fee together
// must be what was reserved. Only the worker's database role may call it.
// Capturing the same payout again changes nothing and returns the first
// journal. It posts to a frozen account, because the provider has already paid.
func (l *Ledger) CapturePayout(ctx context.Context, tx pgx.Tx, c PayoutCapture) (JournalID, error) {
	if err := checkAmount(c.Amount); err != nil {
		return JournalID{}, err
	}
	if c.Fee.MinorUnits() < 0 {
		return JournalID{}, ErrInvalidAmount
	}
	total, err := c.Amount.Add(c.Fee)
	if err != nil {
		return JournalID{}, fmt.Errorf("add payout fee: %w", err)
	}
	currency := c.Amount.Currency()
	lines := []line{
		{c.Account, debit, total.MinorUnits()},
		{l.payable[currency], credit, c.Amount.MinorUnits()},
	}
	if !c.Fee.IsZero() {
		lines = append(lines, line{l.fees[currency], credit, c.Fee.MinorUnits()})
	}
	return l.capture(ctx, tx, c.Hold, c.Payout, total.MinorUnits(), journal{
		kind: "payout", refType: payoutPurpose, refID: c.Payout,
		currency: currency, effective: c.At, at: c.At, lines: lines,
	})
}

const captureHold = `
	SELECT o_outcome, o_journal_id
	FROM atlas_ledger.capture_hold(
		$1, $2, $3, $4, $5, $6, $7, $8,
		NULLIF($9, '00000000-0000-0000-0000-000000000000'::uuid), NULLIF($10, ''),
		$11, $12, $13)`

// capture posts j and takes minor from the hold, both or neither. The hold must
// have been made for j.refType and reference. j.refID names this capture: it is
// reference when a hold is captured once.
func (l *Ledger) capture(ctx context.Context, tx pgx.Tx, hold HoldID, reference [16]byte, minor int64, j journal) (JournalID, error) {
	accounts, sides, amounts := columns(j.lines)
	scope, _ := logx.ScopeFrom(ctx)
	var (
		outcome string
		posted  JournalID
	)
	err := tx.QueryRow(ctx, captureHold,
		hold, j.refType, reference, j.refID, minor,
		id.New[journalKind](), j.kind, j.at, j.actor, scope.CorrelationID,
		accounts, sides, amounts,
	).Scan(&outcome, &posted)
	if err != nil {
		return JournalID{}, fmt.Errorf("capture %s hold: %w", j.kind, err)
	}
	l.count(ctx, j.kind, outcome)
	if err := refusal(outcome); err != nil {
		return JournalID{}, err
	}
	return posted, nil
}

// HoldEnd is how a hold ends without a journal.
type HoldEnd string

const (
	Released HoldEnd = "released" // the payout will not be made
	Expired  HoldEnd = "expired"  // nobody used it in time
)

// PayoutRelease asks for the money set aside for a payout to be given back.
type PayoutRelease struct {
	Hold   HoldID
	Payout [16]byte
	End    HoldEnd
	At     time.Time
}

const resolveHold = `SELECT o_outcome FROM atlas_ledger.resolve_hold($1, $2, $3, $4, $5)`

// ReleasePayout gives back what the hold still reserves. It returns
// ErrHoldNotActive when the hold had already ended: the caller holds the
// payout's row, so for a payout that has not ended this is a fault and not a
// repeat. Expiring a hold before its time is an error. So is expiring a
// committed one, and releasing it as any role but the worker's.
func (l *Ledger) ReleasePayout(ctx context.Context, tx pgx.Tx, r PayoutRelease) error {
	var outcome string
	err := tx.QueryRow(ctx, resolveHold, r.Hold, payoutPurpose, r.Payout, string(r.End), r.At).Scan(&outcome)
	if err != nil {
		return fmt.Errorf("release payout hold: %w", err)
	}
	return refusal(outcome)
}
```

**Modify**

- `internal/ledger/ledger.go`: `Ledger` holds the platform accounts of three codes, and `Open` reads them with one query. These replace `Ledger`, `selectReceivables` and `Open`:

  ```go
  // Ledger posts journals. It holds the platform accounts, which a migration
  // creates and nothing changes.
  type Ledger struct {
  	receivable map[money.Currency]AccountID // what the provider owes Atlas
  	payable    map[money.Currency]AccountID // what Atlas owes the provider
  	fees       map[money.Currency]AccountID // fees senders paid
  	journals   metric.Int64Counter
  }

  const selectPlatformAccounts = `
  	SELECT code, currency, account_id
  	FROM atlas_ledger.accounts
  	WHERE owner_id IS NULL AND code = ANY($1)`

  // Open reads the platform accounts. It fails when a supported currency lacks one.
  func Open(ctx context.Context, db pg.DB, meter metric.Meter) (*Ledger, error) {
  	journals, err := meter.Int64Counter("atlas.ledger.journals",
  		metric.WithDescription("Posting attempts by journal type and outcome."))
  	if err != nil {
  		return nil, fmt.Errorf("open ledger: %w", err)
  	}
  	l := &Ledger{
  		receivable: make(map[money.Currency]AccountID),
  		payable:    make(map[money.Currency]AccountID),
  		fees:       make(map[money.Currency]AccountID),
  		journals:   journals,
  	}
  	platform := map[string]map[money.Currency]AccountID{
  		"provider_receivable": l.receivable, "provider_payable": l.payable, "fee_revenue": l.fees,
  	}
  	rows, err := db.Query(ctx, selectPlatformAccounts, slices.Sorted(maps.Keys(platform)))
  	if err != nil {
  		return nil, fmt.Errorf("open ledger: %w", err)
  	}
  	var (
  		code     string
  		currency money.Currency
  		account  AccountID
  	)
  	if _, err := pgx.ForEachRow(rows, []any{&code, &currency, &account}, func() error {
  		platform[code][currency] = account
  		return nil
  	}); err != nil {
  		return nil, fmt.Errorf("open ledger: %w", err)
  	}
  	for code, accounts := range platform {
  		for _, c := range money.SupportedCurrencies() {
  			if _, ok := accounts[c]; !ok {
  				return nil, fmt.Errorf("open ledger: no %s account for %s", code, c.Code())
  			}
  		}
  	}
  	return l, nil
  }
  ```

- `internal/ledger/post.go`: the loop that turns lines into three arrays and the counter call leave `post` and become two functions it shares with `capture`; `refusal` learns the outcomes of a hold:

  ```go
  // columns turns lines into the three arrays the database functions take.
  func columns(lines []line) (accounts []AccountID, sides []string, amounts []int64) {
  	for _, ln := range lines {
  		accounts = append(accounts, ln.account)
  		sides = append(sides, string(ln.side))
  		amounts = append(amounts, ln.minor)
  	}
  	return accounts, sides, amounts
  }

  func (l *Ledger) count(ctx context.Context, kind, outcome string) {
  	l.journals.Add(ctx, 1, metric.WithAttributes(
  		attribute.String("type", kind), attribute.String("outcome", outcome)))
  }

  // refusal turns the outcome of a ledger function into an error. "duplicate"
  // is success: the same business event is the same journal, or the same hold.
  func refusal(outcome string) error {
  	switch outcome {
  	case "posted", "duplicate", "placed", "resolved", "committed":
  		return nil
  	case "insufficient_funds":
  		return ErrInsufficientFunds
  	case "account_not_active":
  		return ErrAccountNotActive
  	case "hold_not_active", "already_resolved":
  		return ErrHoldNotActive
  	default:
  		return fmt.Errorf("ledger: unexpected outcome %q", outcome)
  	}
  }
  ```

  `not_due` stays an unexpected outcome: only a caller with a wrong clock can meet it.
- `internal/ledger/verify.go`: the second half of a run.

  ```go
  const (
  	verifyHolds     = `SELECT o_variances FROM atlas_ledger.verify_holds($1)`
  	selectHeldTotal = `
  		SELECT account_id
  		FROM atlas_ledger.verification_variances
  		WHERE run_id = $1 AND kind = 'held_total'
  		ORDER BY account_id`
  )

  // VerifyHolds is the second half of the run that Verify began: every
  // account's held amount against its active holds. Call it in a transaction of
  // its own, after the one that ran Verify has committed. It freezes the
  // accounts that do not match and returns them.
  func VerifyHolds(ctx context.Context, tx pgx.Tx, run RunID) ([]Variance, error) {
  	var found int64
  	if err := tx.QueryRow(ctx, verifyHolds, run).Scan(&found); err != nil {
  		return nil, fmt.Errorf("verify holds: %w", err)
  	}
  	if found == 0 {
  		return nil, nil
  	}
  	rows, err := tx.Query(ctx, selectHeldTotal, run)
  	if err != nil {
  		return nil, fmt.Errorf("list held variances: %w", err)
  	}
  	accounts, err := pgx.CollectRows(rows, pgx.RowTo[AccountID])
  	if err != nil {
  		return nil, fmt.Errorf("list held variances: %w", err)
  	}
  	variances := make([]Variance, len(accounts))
  	for i, account := range accounts {
  		variances[i] = Variance{Kind: "held_total", Account: account}
  	}
  	return variances, nil
  }
  ```

- Every caller of `ledger.Verify` calls `VerifyHolds` with the report's `Run` in a second `pg.InTx`, and treats what it returns like the first half's variances: `ledgertest.AssertConsistent`, the unexported `assertConsistent`, `dbctl verify`, and the worker's loop. In the loop the second transaction starts only when the first one ran the verification, and it takes no advisory lock: two runs that overlap there lock balance rows in one order and each writes its own run. The metrics and the log line of P3-4 are written once, after both, with the sum.
- `db/recovery/verify-restore.sh`: the restored ledger's holds are verified too. The statement of P1-3 becomes three, each a transaction of its own because `psql` commits every statement:

  ```sql
  SET ROLE atlas_ledger_owner;
  SELECT uuidv7() AS run \gset
  SELECT o_variances FROM atlas_ledger.verify(:'run', clock_timestamp());
  SELECT o_variances FROM atlas_ledger.verify_holds(:'run');
  ```

  Both must answer `0`.
- `docs/runbooks/LEDGER_VARIANCE.md`: one paragraph for `held_total`: the account's held amount is not the sum of its active holds; the account is frozen; the fix is found by comparing `holds` and `hold_captures` with the payouts that made them, and is never an edit of `balances`.
- `db/db_test.go` `TestRolePrivileges`: `SELECT` on `holds` and `hold_captures` for the three roles and nothing else; `EXECUTE` as granted above.
- `internal/ledger` tests of P1-1: `TestProviderReceivableExistsForEverySupportedCurrency` becomes `TestPlatformAccountsExistForEverySupportedCurrency` and checks the three codes.
- [ledger_draft.sql](ledger_draft.sql): delete the file. Its last part is now a migration, and the migrations are the only copy. No link may point at it afterwards, so the same pull request changes every one of these. `git grep -n ']([^)]*ledger_draft\.sql)' -- docs` prints them now and nothing at the end.
  - [audit/README.md](../README.md), the table of documents: delete the row of `product/ledger_draft.sql`.
  - [P1-ledger.md](P1-ledger.md), three links: the paragraph at the top that begins "The SQL is in", **Read first** of P1-1, and the item of P1-3 that deletes Part A. Each becomes the plain name `ledger_draft.sql`.
  - This file, three links: "What has been tried, and what has not" in §2, **Read first** of P4-1, and this item. The same.

No wallet code changes. `ledger.Balances` has returned `Held` since P1-1 and the wallet API has shown it since P2-1; it was always zero, and from now on it is not.

**Lock order** `ReservePayout` and `ReleasePayout` take the balance row of the wallet's account, then the hold. `CapturePayout` takes the balance rows of the wallet's account, `provider_payable` and `fee_revenue` in ascending account identifier, then the hold. `CommitPayout` and `UncommitPayout` take the hold alone. A caller that has a row of its own to lock locks it before any of these (`go.md` G-29) and makes one ledger write call in its transaction.

**A bet:** `provider_payable` and `fee_revenue` are one row each per currency, so every capture in one currency waits for the one before it to commit. Captures happen in the worker, sixteen or fewer at a time per loop, and never while anybody waits for a response. `BenchmarkCapturePayout` measures it (captures per second, distinct wallets, one currency), and `atlas.outbox.wait` (P4-6) shows it in a running system. If captures become the limit, the change is several accounts of each code per currency: a `shard smallint` column in `atlas_ledger.accounts` and in its key `accounts_code_currency_owner_id_key`, the two maps hold a slice per currency, and `CapturePayout` picks by the last byte of the payout's identifier. Nothing outside `internal/ledger` changes.

**Tests first** (in `internal/ledger`; two wallet accounts A and B; `atlas_api` places and releases, `atlas_worker` captures, expires and deposits; the clock is a variable the test sets; every test ends with `assertConsistent`)

1. `TestReservingMovesMoneyFromAvailableToHeld` — A holds `100000`; a hold of `60000` for a payout: posted `100000`, held `60000`, available `40000`; `balances.version` rose by one; the hold row has purpose `payout`, the payout, the expiry, the actor and the correlation identifier of the context.
2. `TestAHoldCannotExceedWhatIsAvailable` — available `40000` after test 1's hold: a second hold of `40001` is `ErrInsufficientFunds` and writes nothing; `40000` is placed. `TestAHoldNeedsAPositiveAmount` — zero, and one above `MaxLineMinor`: `ErrInvalidAmount`.
3. `TestConcurrentHoldsNeverReserveMoreThanIsThere` — A holds `100`, twenty goroutines each reserve `10` for twenty payouts: ten succeed, ten are `ErrInsufficientFunds`, held is `100`, available `0` (PHASE-04 test 1, ADV-WAL-001). `TestHoldsAndTransfersCompeteForOneBalanceConcurrently` — A holds `100`; ten holds of `10` and ten transfers of `10` to B at once: held plus what B received is exactly `100`.
4. `TestReservingTheSamePayoutTwiceReservesOnce` — the second call returns the first `HoldID`, held is unchanged; eight goroutines at once: one hold. `TestTheSamePayoutWithAnotherAmountIsAnError` — SQLSTATE `AL007`, held unchanged (PHASE-04 test 2). `TestAnEndedHoldIsNotReservedAgain` — after a release, the same request is `ErrHoldNotActive` and held stays `0`.
5. `TestCaptureTakesTheAmountAndTheFee` — A holds `100000`; hold `26000` and capture amount `25000` fee `1000` for NGN: A posted `74000`, held `0`, available `74000`; `provider_payable` NGN `25000`; `fee_revenue` NGN `1000`; one journal of type `payout`, reference type `payout`, reference the payout, three postings; one `hold_captures` row of `26000`; the hold is `captured`. `TestCaptureWithoutAFeePostsTwoLines` — fee zero: two postings, `fee_revenue` unchanged.
6. `TestCaptureRepeatedReturnsTheFirstJournal` — the same call twice, and eight goroutines at once: one journal, one identifier (PHASE-04 test 4, ADV-WAL-003). `TestCaptureOfAnotherTotalIsAnError` — amount and fee that add up to more than the hold: SQLSTATE `AL001`; the same payout captured again with a different fee: `AL007`; nothing is written either time.
7. `TestReleaseGivesTheMoneyBackOnce` — release: held `0`, available as before; a second release is `ErrHoldNotActive` and changes nothing. After a capture a release is `ErrHoldNotActive` and the captured money stays taken (PHASE-04 test 6).
8. `TestCaptureInPartsNeverExceedsTheHold` — through `(*Ledger).capture`: hold `100`; captures of `40` and `40` under two capture identifiers post; one of `30` fails with `AL001`; the first repeated with its identifier returns its journal and captures nothing more; expiring the hold gives back `20` and nothing else (PHASE-04 tests 4 and 5, ADV-WAL-004).
9. `TestExpiryNeedsTheHoldToBeDue` — a hold that expires at `10:15:00`: expiring it at `10:14:59.999999` fails and changes nothing, at `10:15:00` it is `expired`. With the clock set back to `10:00:00` the hold stays expired, and expiring it again is `ErrHoldNotActive` (PHASE-04 test 12: time moves a hold one way only).
10. `TestCaptureAndExpiryRaceConcurrentlyWithOneWinner` — one hundred rounds. Each round makes a hold that is due and starts one capture and one expiry together: exactly one succeeds and the other is `ErrHoldNotActive`; the wallet has lost the amount in the first case and nothing in the second; held is `0` after every round (PHASE-04 test 3, ADV-WAL-002). `TestCaptureAndReleaseRaceConcurrentlyWithOneWinner` — the same with a release (ADV-WAL-005).
11. `TestAHoldBelongsToItsPurposeAndPayout` — `resolve_hold` called with purpose `card`, with another payout's identifier, and `capture_hold` with each: SQLSTATE `AL001`, nothing changes (HLD-015).
12. `TestAFrozenWalletPlacesNoHoldAndStillPaysOut` — the hold is placed, then A is frozen: a new hold is `ErrAccountNotActive`, a transfer from A is `ErrAccountNotActive`, and the capture of the first hold posts (PHASE-04 test 7).
13. `TestTheAPIRoleCannotCapture` — `CapturePayout` as `atlas_api`: SQLSTATE `42501`; so do `commit_hold` and `verify_holds`. `INSERT`, `UPDATE` and `DELETE` on both new tables fail with `42501` for both roles. `TestACommittedHoldIsOutOfTheAPIsReach` — after `CommitPayout` as the worker, `ReleasePayout` as `atlas_api` is SQLSTATE `42501`, for `Released` and for `Expired` past its time, and held is unchanged; as the worker `Expired` past its time is `AL001` and `Released` gives the money back; another one the worker captures; a third is uncommitted and the API releases it. `TestOnlyWhatIsReservedIsCommitted` — a hold of `26000` committed for `26001`, for `25999`, for B's account, for another payout: SQLSTATE `AL001`, `committed_at` stays null; after a release: `ErrHoldNotActive`. `TestCommitAndReleaseRaceConcurrentlyWithOneWinner` — one hundred rounds: either the hold is released and the commitment is `ErrHoldNotActive`, or it is committed and active and the release is `42501`.
14. `TestVerificationFindsAHeldAmountWithoutAHold` — as the owner, `held_minor` of A raised by `5`; `Verify` reports nothing, `VerifyHolds` reports `held_total` for A, A is frozen, B is not, and the run row's `variances` is 1. The same after an active hold's row was set to `released` by hand (PHASE-04 test 13, its half that the ledger can see).
15. `TestRandomHoldsMatchModelProperty` (`rapid`; one database for the property, four new wallet accounts for each case) — a random sequence of deposit, reserve, capture of part, capture of the rest, release, expiry with a clock that jumps forward and back, a repeat of an earlier command, and a transfer. The model holds, for each account, what is posted, and for each hold its amount, what was captured and whether it has ended. After every step: the result is the model's; posted, held and available equal the model; each hold's `captured_minor` equals the sum of its `hold_captures`; each account's `held_minor` equals the sum of what its active holds have left. At the end both halves of the verification report nothing (PHASE-04 test 9).
16. `TestWorkerVerifiesHoldsToo` (in `cmd/worker`) — one tick on a database with a tampered `held_minor`: one run row with one variance, `atlas.ledger.verify.variances` is 1, the log line is at error level. `TestDbctlVerifyReportsAHeldVariance` (in `cmd/dbctl`) — one line naming `held_total` and exit code 1.
17. `BenchmarkCapturePayout` — parallel, distinct wallets, one currency. Not gated: the figures go in the pull request and under **Measured** in `docs/engineering/STATUS.md`.

**Steps**

1. Write the first test of 13 and the `db_test.go` rows; add the migration; make them pass.
2. `Open`, `columns`, `count`, `refusal`; the tests of P1 pass unchanged.
3. `hold.go` with tests 1–13, in order. Then the model, test 15.
4. `VerifyHolds` and its callers with tests 14 and 16; the drill script and the runbook.
5. Delete the draft. Run the benchmark and record it.

**Accept** `task check`; `task test:db`; `task test:db:repeat PKG=./internal/ledger RUN=Concurrently`; `task ledger:verify`; `task db:drill`.

**Do not** add an exported function that takes a purpose, accounts or sides, a hold operation in the API, a second purpose, an extension of a hold's expiry, a sweep (P4-6 owns it, because only the payout knows whether its hold may end), or a change to `internal/wallet`. Do not capture part of a payout: that path exists in the database and is exercised by tests only.

**Commit** `ledger: holds that a payout reserves, captures or releases`

---
## P4-2 · Beneficiaries

**Goal** An organization keeps the bank accounts it pays, each number sealed the moment it arrives, by a process that cannot open it, and never shown again. A new one cannot be paid for 24 hours.

**Needs** P2-1, R2-4, R2-8, R4-3.

**Read first** `go.md` G-14…G-37, §13; `http.md` H-1…H-14, §5, §6, §8; `sql.md` §1, §3, §5; `testing.md` §3; `DECISIONS.md` 6.9…6.12, 9.7, 9.8; `internal/transfer/recipient.go` (P3-0) as the pattern for a first slice of a module; `internal/platform/env`; `cmd/dbctl`; `cmd/api/internal/server/command.go` (R3-3); `internal/identity/authorize.go` (R4-3); `go doc crypto/hpke`; the four operations and the schemas `Beneficiary`, `BeneficiaryStatus`, `CreateBeneficiaryRequest` in `openapi.planned.yaml`.

**A number is sealed by a process that cannot open it.** Each setting is given to the processes that need it and to no other:

| Setting | Holds | Given to | What for |
|---|---|---|---|
| `ATLAS_PAYOUT_ACCOUNT_SEALING_KEYS` | numbered public keys | the API; `dbctl` | sealing a number when it is saved; sealing it again under a newer key |
| `ATLAS_PAYOUT_ACCOUNT_OPENING_KEYS` | numbered private keys, secret | the worker (P4-6); `dbctl` | sending the number to the provider; opening an old value to seal it again |
| `ATLAS_PAYOUT_DIGEST_KEY` | one key, secret | the API; `dbctl seed` (P4-7) | finding a second beneficiary for the same account when one is saved. The worker saves none and never has it |
| `ATLAS_IDEMPOTENCY_HASH_KEY` | one key, secret | the API | the hash of a command that is kept with its idempotency key |

On a developer's machine every process sees all of `dev.env`. What holds there and everywhere is that `cmd/api` never reads the opening keys (test 21).

**Contract first** Move `listBeneficiaries`, `createBeneficiary`, `getBeneficiary` and `deactivateBeneficiary` from `openapi.planned.yaml` to `openapi.yaml`, with the path parameter `BeneficiaryId`, the header parameter `IfMatch`, the header `ETag` and the response `PreconditionFailed` where the file lacks them, unchanged except:

- `listBeneficiaries`: add, by `$ref`, `400`, `401`, `403` (`Forbidden`) and `503`.
- `createBeneficiary`: add the `XAtlasCSRFToken` parameter and, by `$ref`, `400`, `401`, `413`, `415` and `503`. Its `403` stays `StepUpRequired`. Give the `201` the `ETag` header.
- `getBeneficiary`: add `400`, `401`, `403` (`Forbidden`) and `503`.
- `deactivateBeneficiary`: add the `XAtlasCSRFToken` and `IdempotencyKey` parameters, the `Idempotency-Replayed` header on the `204`, and `400`, `401`, `404` (`NotFoundOrConcealed`), `409` (`Conflict`, for its idempotency key), `422` (`ValidationFailed`) and `503`.
- `Beneficiary` and `BeneficiaryStatus` move whole. `type` is always `bank_account`; of the statuses the server answers `cooling_off`, `active` and `deactivated`.
- `CreateBeneficiaryRequest` moves with its bank member only, as a `oneOf` of one, so that the second kind can join without breaking a client. The number is digits:

  ```yaml
      CreateBeneficiaryRequest:
        oneOf:
          - type: object
            title: Synthetic bank beneficiary
            additionalProperties: false
            required: [type, institution_code, account_number, display_name]
            properties:
              type: {const: bank_account}
              institution_code: {type: string, minLength: 2, maxLength: 64}
              account_number:
                type: string
                pattern: '^[0-9]{6,17}$'
                writeOnly: true
                description: A synthetic account number. Ten digits for an institution that holds NGN. It is never returned.
              display_name: {type: string, minLength: 1, maxLength: 200}
  ```

  The `Atlas wallet beneficiary` member stays in the planned file.
- `Problem.code` gains `BENEFICIARY_NOT_ACTIVE` (422, not retryable), which `ERROR_CATALOG.md` already has. `PRECONDITION_FAILED`, `CONFLICT` and `TRANSACTION_LIMIT_EXCEEDED` are there since R4-5, R3-5 and P3-1.
- `StepUpChallengeRequest.action` gains `beneficiary.create` and `beneficiary.deactivate`.

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_payout_beneficiaries.sql` | below |
| `db/migrations/NNNN_identity_beneficiary_permissions.sql` | `beneficiary.create` and `beneficiary.deactivate` for `customer_self`, `merchant_operator` and `merchant_admin`; `beneficiary.read` for those and `merchant_viewer`; `beneficiary.reseal` in the catalogue and granted to no role |
| `internal/payout/payout.go` | package comment, `Service`, `New` |
| `internal/payout/seal.go` | `SealingKeys` and `OpeningKeys` |
| `internal/payout/beneficiary.go` | the resource, its three commands' use cases and reads |
| `internal/payout/reseal.go` | `Reseal`, `KeyVersions` |
| `cmd/api/internal/server/beneficiaries.go` | wire types, four handlers |
| `docs/runbooks/PAYOUT_KEYS.md` | one page, below |
| tests | below |

```sql
-- file: db/migrations/NNNN_payout_beneficiaries.sql
CREATE SCHEMA atlas_payout AUTHORIZATION atlas_migration;
REVOKE ALL ON SCHEMA atlas_payout FROM PUBLIC;
GRANT USAGE ON SCHEMA atlas_payout TO atlas_api, atlas_worker, atlas_reporting_read;

-- The synthetic institutions the simulator pays to. Only migrations fill it.
CREATE TABLE atlas_payout.institutions (
    institution_code text NOT NULL,
    name             text NOT NULL,
    currency         text NOT NULL,  -- the one currency its accounts hold
    CONSTRAINT institutions_pkey PRIMARY KEY (institution_code),
    CONSTRAINT institutions_institution_code_check CHECK (institution_code ~ '^[A-Z0-9]{2,64}$'),
    CONSTRAINT institutions_name_check CHECK (char_length(name) BETWEEN 1 AND 200),
    CONSTRAINT institutions_currency_check CHECK (currency ~ '^[A-Z]{3}$')
);
INSERT INTO atlas_payout.institutions (institution_code, name, currency) VALUES
    ('SIM001', 'Simulated Bank One',   'NGN'),
    ('SIM002', 'Simulated Bank Two',   'NGN'),
    ('SIM101', 'Simulated Bank Three', 'USD'),
    ('SIM102', 'Simulated Bank Four',  'USD');

-- A bank account an organization pays. A row changes once, when it is
-- deactivated, and is never deleted.
CREATE TABLE atlas_payout.beneficiaries (
    beneficiary_id   uuid        NOT NULL,
    owner_id         uuid        NOT NULL,  -- the organization that saved it
    display_name     text        NOT NULL,
    institution_code text        NOT NULL,
    account_sealed   bytea       NOT NULL,  -- key version, encapsulated key, ciphertext and tag of the number
    -- The version is read from the value itself, so the two cannot disagree.
    key_version      integer     NOT NULL GENERATED ALWAYS AS (substring(account_sealed FROM 1 FOR 4)::integer) STORED,
    account_digest   bytea       NOT NULL,  -- keyed; finds a second row for one account
    account_last4    text        NOT NULL,
    version          bigint      NOT NULL,
    created_by       uuid        NOT NULL,
    created_at       timestamptz NOT NULL,
    deactivated_by   uuid,
    deactivated_at   timestamptz,
    CONSTRAINT beneficiaries_pkey PRIMARY KEY (beneficiary_id),
    CONSTRAINT beneficiaries_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES atlas_identity.organizations (tenant_id),
    CONSTRAINT beneficiaries_institution_code_fkey FOREIGN KEY (institution_code) REFERENCES atlas_payout.institutions (institution_code),
    CONSTRAINT beneficiaries_display_name_check CHECK (char_length(display_name) BETWEEN 1 AND 200),
    -- 4 bytes of version, 32 of encapsulated key and 16 of tag around 6 to 17 digits.
    CONSTRAINT beneficiaries_account_sealed_check CHECK (octet_length(account_sealed) BETWEEN 58 AND 69),
    CONSTRAINT beneficiaries_key_version_check CHECK (key_version >= 1),
    CONSTRAINT beneficiaries_account_digest_check CHECK (octet_length(account_digest) = 32),
    CONSTRAINT beneficiaries_account_last4_check CHECK (account_last4 ~ '^[0-9]{4}$'),
    CONSTRAINT beneficiaries_version_check CHECK (version >= 1),
    CONSTRAINT beneficiaries_deactivated_at_check CHECK ((deactivated_at IS NULL) = (deactivated_by IS NULL))
);

-- One active beneficiary for each account of an organization.
CREATE UNIQUE INDEX beneficiaries_owner_id_institution_code_account_digest_key
    ON atlas_payout.beneficiaries (owner_id, institution_code, account_digest) WHERE deactivated_at IS NULL;
-- The newest beneficiaries of an organization, and how many it has.
CREATE INDEX beneficiaries_owner_id_beneficiary_id_idx ON atlas_payout.beneficiaries (owner_id, beneficiary_id);
CREATE INDEX beneficiaries_institution_code_idx ON atlas_payout.beneficiaries (institution_code);
-- What an older key sealed, for re-sealing and for the check of the keys.
CREATE INDEX beneficiaries_key_version_beneficiary_id_idx ON atlas_payout.beneficiaries (key_version, beneficiary_id);

GRANT SELECT ON atlas_payout.institutions TO atlas_api, atlas_worker, atlas_reporting_read;
-- The API writes a digest and cannot read one. The unique index finds the
-- duplicate for it, so an API that was taken over has no digest to try numbers
-- against.
GRANT SELECT (beneficiary_id, owner_id, display_name, institution_code, account_sealed, key_version, account_last4,
              version, created_by, created_at, deactivated_by, deactivated_at),
      INSERT
    ON atlas_payout.beneficiaries TO atlas_api;
GRANT UPDATE (version, deactivated_by, deactivated_at) ON atlas_payout.beneficiaries TO atlas_api;
GRANT SELECT ON atlas_payout.beneficiaries TO atlas_worker;
GRANT UPDATE (account_sealed) ON atlas_payout.beneficiaries TO atlas_worker;  -- re-sealing
-- Reports never need the sealed number or its digest.
GRANT SELECT (beneficiary_id, owner_id, display_name, institution_code, key_version, account_last4,
              version, created_by, created_at, deactivated_by, deactivated_at)
    ON atlas_payout.beneficiaries TO atlas_reporting_read;
```

```go
// file: internal/payout/payout.go

// Package payout sends money from a wallet to a bank account through a
// provider. The provider answers late, twice or not at all, so a payout has a
// state, and only evidence from the provider ends one that was submitted.
package payout

// Service holds what the API's payout use cases depend on. It holds no pool:
// callers supply the transaction or the connection.
type Service struct {
	now    func() time.Time
	authz  *identity.Authorizer
	keys   *SealingKeys // it can seal an account number and open none
	digest logx.Secret  // 32 bytes; keys the digest that finds a duplicate account
}

func New(now func() time.Time, authz *identity.Authorizer, keys *SealingKeys, digest logx.Secret) *Service {
	return &Service{now: now, authz: authz, keys: keys, digest: digest}
}
```

```go
// file: internal/payout/seal.go

var (
	// ErrKeyMissing reports a value sealed with a key this process was not given.
	ErrKeyMissing = errors.New("payout: the key that sealed this account number is not configured")
	// ErrSealBroken reports a sealed value that was altered, or moved from the
	// beneficiary it was made for.
	ErrSealBroken = errors.New("payout: sealed account number does not open")
)

// An account number is encrypted with AES-256-GCM under a key made for that
// number alone. HPKE (RFC 9180, base mode) derives the key from a key pair:
// who has the public half can seal and can open nothing, not even what it has
// just sealed.
var (
	kem  = hpke.DHKEM(ecdh.X25519())
	kdf  = hpke.HKDFSHA256()
	aead = hpke.AES256GCM()
)

// A sealed value is the version of the key pair, big-endian, then the
// encapsulated key, then the ciphertext with its 16-byte tag.
const (
	versionSize = 4
	headSize    = versionSize + 32
)

// SealingKeys seals account numbers under the newest of its public keys.
type SealingKeys struct {
	version uint32
	key     hpke.PublicKey
}

// NewSealingKeys takes 32-byte X25519 public keys by version. A version is a
// positive number and is never used again for another key.
func NewSealingKeys(keys map[int]logx.Secret) (*SealingKeys, error) {
	if len(keys) == 0 {
		return nil, errors.New("payout: no account sealing key")
	}
	s := &SealingKeys{}
	for version, raw := range keys {
		if version < 1 || version > math.MaxInt32 {
			return nil, fmt.Errorf("payout: account sealing key version %d is out of range", version)
		}
		key, err := kem.NewPublicKey([]byte(raw.Reveal()))
		if err == nil {
			// A few values have the right length and are no key: zero is one. The
			// agreement fails with them, and it has to fail now, not at the first number.
			_, _, err = hpke.NewSender(key, kdf, aead, nil)
		}
		if err != nil {
			return nil, fmt.Errorf("payout: account sealing key %d: %w", version, err)
		}
		if v := uint32(version); v > s.version {
			s.version, s.key = v, key
		}
	}
	return s, nil
}

// seal encrypts number and binds it to its beneficiary and owner: the result
// opens for no other.
func (s *SealingKeys) seal(number logx.Secret, b BeneficiaryID, owner identity.TenantID) ([]byte, error) {
	encapsulated, sender, err := hpke.NewSender(s.key, kdf, aead, purpose(s.version))
	if err != nil {
		return nil, fmt.Errorf("seal account number: %w", err)
	}
	ciphertext, err := sender.Seal(bound(b, owner), []byte(number.Reveal()))
	if err != nil {
		return nil, fmt.Errorf("seal account number: %w", err)
	}
	head := binary.BigEndian.AppendUint32(make([]byte, 0, headSize+len(ciphertext)), s.version)
	return append(append(head, encapsulated...), ciphertext...), nil
}

// OpeningKeys opens what was sealed for any of its private keys. The worker
// and dbctl have one. The API never does.
type OpeningKeys struct {
	byVersion map[int]hpke.PrivateKey
}

// NewOpeningKeys takes 32-byte X25519 private keys by version.
func NewOpeningKeys(keys map[int]logx.Secret) (*OpeningKeys, error) {
	if len(keys) == 0 {
		return nil, errors.New("payout: no account opening key")
	}
	o := &OpeningKeys{byVersion: make(map[int]hpke.PrivateKey, len(keys))}
	for version, raw := range keys {
		if version < 1 || version > math.MaxInt32 {
			return nil, fmt.Errorf("payout: account opening key version %d is out of range", version)
		}
		key, err := kem.NewPrivateKey([]byte(raw.Reveal()))
		if err != nil {
			return nil, fmt.Errorf("payout: account opening key %d: %w", version, err)
		}
		o.byVersion[version] = key
	}
	return o, nil
}

// open returns the number that was sealed for this beneficiary and owner.
func (o *OpeningKeys) open(sealed []byte, b BeneficiaryID, owner identity.TenantID) (logx.Secret, error) {
	if len(sealed) < headSize {
		return logx.Secret{}, ErrSealBroken
	}
	version := binary.BigEndian.Uint32(sealed)
	key, ok := o.byVersion[int(version)]
	if !ok {
		return logx.Secret{}, ErrKeyMissing
	}
	recipient, err := hpke.NewRecipient(sealed[versionSize:headSize], key, kdf, aead, purpose(version))
	if err != nil {
		return logx.Secret{}, ErrSealBroken // the cause says nothing more
	}
	number, err := recipient.Open(bound(b, owner), sealed[headSize:])
	if err != nil {
		return logx.Secret{}, ErrSealBroken
	}
	return logx.NewSecret(string(number)), nil
}

// Match returns an error unless o opens what s seals. The two halves of a key
// are configured apart, so a number sealed under a public key whose private
// half nobody has would be lost.
func (o *OpeningKeys) Match(s *SealingKeys) error {
	key, ok := o.byVersion[int(s.version)]
	if !ok {
		return fmt.Errorf("payout: no opening key for version %d, which seals new account numbers", s.version)
	}
	if !bytes.Equal(key.PublicKey().Bytes(), s.key.Bytes()) {
		return fmt.Errorf("payout: the opening key and the sealing key of version %d are not a pair", s.version)
	}
	return nil
}

// Lacks returns the versions in use that o does not hold.
func (o *OpeningKeys) Lacks(used []int) []int {
	return slices.DeleteFunc(slices.Clone(used), func(v int) bool {
		_, held := o.byVersion[v]
		return held
	})
}

// purpose is the info of every seal: what the key is used for, and its version.
func purpose(version uint32) []byte {
	return fmt.Appendf(nil, "atlas/payout/account-number/%d", version)
}

// bound is the additional data of every seal: 16 bytes of beneficiary, then 16
// of owner.
func bound(b BeneficiaryID, owner identity.TenantID) []byte {
	id, tenant := b.Bytes(), owner.Bytes()
	return append(id[:], tenant[:]...)
}

// accountDigest finds a second beneficiary for the same account. It is keyed,
// because there are few enough account numbers to try them all against a plain
// hash. It counts inside one organization only.
func accountDigest(key logx.Secret, owner identity.TenantID, institution string, number logx.Secret) []byte {
	tenant := owner.Bytes()
	mac := hmac.New(sha256.New, []byte(key.Reveal()))
	mac.Write(tenant[:])
	mac.Write([]byte(institution + "\x00" + number.Reveal()))
	return mac.Sum(nil)
}
```

```go
// file: internal/payout/beneficiary.go

type beneficiaryKind struct{}

func (beneficiaryKind) Prefix() string { return "ben" }

// BeneficiaryID identifies a saved bank account.
type BeneficiaryID = id.ID[beneficiaryKind]

const (
	// coolingOff is how long a new beneficiary waits before it can be paid (D-27).
	coolingOff = 24 * time.Hour
	// maxBeneficiaries is how many active ones an organization may have.
	maxBeneficiaries = 50
)

var (
	errBeneficiaryNotFound = errors.New("payout: beneficiary not found")
	// ErrUnknownInstitution reports an institution code that is not known.
	ErrUnknownInstitution = errors.New("payout: unknown institution")
	// ErrAccountNumber reports a number that is not an account number of its institution.
	ErrAccountNumber = errors.New("payout: malformed account number")
	// ErrDuplicateBeneficiary reports an account the organization has saved already.
	ErrDuplicateBeneficiary = errors.New("payout: beneficiary exists")
	// ErrTooManyBeneficiaries reports an organization at its limit.
	ErrTooManyBeneficiaries = errors.New("payout: too many beneficiaries")
	// ErrBeneficiaryNotActive reports a beneficiary that was deactivated.
	ErrBeneficiaryNotActive = errors.New("payout: beneficiary not active")
	// ErrStaleVersion reports a change based on a version that is no longer current.
	ErrStaleVersion = errors.New("payout: stale version")
)

// BeneficiaryStatus says whether a beneficiary can be paid.
type BeneficiaryStatus string

const (
	CoolingOff  BeneficiaryStatus = "cooling_off" // too new to be paid
	Active      BeneficiaryStatus = "active"
	Deactivated BeneficiaryStatus = "deactivated"
)

// Institution is a bank the provider pays to.
type Institution struct {
	Code     string
	Name     string
	Currency money.Currency
}

// Beneficiary is a bank account an organization pays. Only the last four
// digits of its number can be read.
type Beneficiary struct {
	ID            BeneficiaryID
	Owner         identity.TenantID
	Name          string
	Institution   Institution
	Last4         string
	Version       int64
	CreatedAt     time.Time
	DeactivatedAt time.Time // zero while it is active

	sealed []byte
}

// PayableFrom returns when the cooling-off time ends. From that moment on the
// beneficiary can be paid.
func (b Beneficiary) PayableFrom() time.Time { return b.CreatedAt.Add(coolingOff) }

// Status returns what the beneficiary is at a moment. It is computed and not
// stored: nothing has to run for a cooling-off time to end.
func (b Beneficiary) Status(at time.Time) BeneficiaryStatus {
	switch {
	case !b.DeactivatedAt.IsZero():
		return Deactivated
	case at.Before(b.PayableFrom()):
		return CoolingOff
	}
	return Active
}

func (b Beneficiary) resource() identity.Resource {
	return identity.Resource{Type: "beneficiary", ID: b.ID.Bytes(), Tenant: b.Owner}
}

// CreateBeneficiary is the input to Service.CreateBeneficiary.
type CreateBeneficiary struct {
	Institution string
	Account     logx.Secret // digits
	Name        string
}

const (
	// Two requests of one organization count its beneficiaries one after the
	// other. The lock ends with the transaction (sql.md §5).
	lockBeneficiaries  = `SELECT pg_advisory_xact_lock(hashtextextended('payout.beneficiaries:' || $1::uuid::text, 0))`
	countBeneficiaries = `
		SELECT count(*)
		FROM atlas_payout.beneficiaries
		WHERE owner_id = $1 AND deactivated_at IS NULL`
	// The conflict is that of the one active beneficiary for each account. The
	// statement does not name its columns, because naming them needs the right
	// to read them, and the API may not read a digest.
	insertBeneficiary = `
		INSERT INTO atlas_payout.beneficiaries
			(beneficiary_id, owner_id, display_name, institution_code, account_sealed,
			 account_digest, account_last4, version, created_by, created_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, 1, $8, $9)
		ON CONFLICT DO NOTHING`
	selectInstitution = `
		SELECT institution_code, name, currency
		FROM atlas_payout.institutions
		WHERE institution_code = $1`
)

// CreateBeneficiary saves a bank account to pay. The number is sealed before it
// is written and is in no other part of the row, the audit entry or an error.
func (s *Service) CreateBeneficiary(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd CreateBeneficiary) (Beneficiary, error) {
	at := s.now()
	b := Beneficiary{ID: id.New[beneficiaryKind](), Owner: actor.TenantID, Name: cmd.Name, Version: 1, CreatedAt: at}
	allowed, err := s.authz.Require(ctx, tx, actor, identity.BeneficiaryCreate, b.resource())
	if err != nil {
		return Beneficiary{}, err
	}
	err = tx.QueryRow(ctx, selectInstitution, cmd.Institution).
		Scan(&b.Institution.Code, &b.Institution.Name, &b.Institution.Currency)
	if errors.Is(err, pgx.ErrNoRows) {
		return Beneficiary{}, allowed.Refuse(ErrUnknownInstitution)
	}
	if err != nil {
		return Beneficiary{}, fmt.Errorf("load institution: %w", err)
	}
	number := cmd.Account.Reveal()
	if !accountNumber(number, b.Institution.Currency) {
		return Beneficiary{}, allowed.Refuse(ErrAccountNumber)
	}
	b.Last4 = number[len(number)-4:]

	if _, err := tx.Exec(ctx, lockBeneficiaries, b.Owner); err != nil {
		return Beneficiary{}, fmt.Errorf("lock beneficiaries: %w", err)
	}
	var active int
	if err := tx.QueryRow(ctx, countBeneficiaries, b.Owner).Scan(&active); err != nil {
		return Beneficiary{}, fmt.Errorf("count beneficiaries: %w", err)
	}
	if active >= maxBeneficiaries {
		return Beneficiary{}, allowed.Refuse(ErrTooManyBeneficiaries)
	}
	b.sealed, err = s.keys.seal(cmd.Account, b.ID, b.Owner)
	if err != nil {
		return Beneficiary{}, err
	}
	tag, err := tx.Exec(ctx, insertBeneficiary,
		b.ID, b.Owner, b.Name, b.Institution.Code, b.sealed,
		accountDigest(s.digest, b.Owner, b.Institution.Code, cmd.Account), b.Last4, actor.PrincipalID, at)
	if err != nil {
		return Beneficiary{}, fmt.Errorf("insert beneficiary: %w", err)
	}
	if tag.RowsAffected() == 0 {
		return Beneficiary{}, allowed.Refuse(ErrDuplicateBeneficiary)
	}
	if err := allowed.Audit(ctx, tx, at); err != nil {
		return Beneficiary{}, err
	}
	return b, nil
}

// accountNumber reports whether s can be an account number at an institution
// that holds currency: ten digits for NGN, six to seventeen for any other.
func accountNumber(s string, currency money.Currency) bool {
	if currency.Code() == "NGN" && len(s) != 10 {
		return false
	}
	return len(s) >= 6 && len(s) <= 17 && strings.Trim(s, "0123456789") == ""
}

// Every query of a beneficiary selects these columns, in the order
// scanBeneficiary reads them.
const beneficiaryRows = `
	SELECT b.beneficiary_id, b.owner_id, b.display_name, i.institution_code, i.name, i.currency,
	       b.account_last4, b.version, b.created_at, b.deactivated_at, b.account_sealed
	FROM atlas_payout.beneficiaries b
	JOIN atlas_payout.institutions i ON i.institution_code = b.institution_code `

const (
	selectBeneficiary = beneficiaryRows + `WHERE b.beneficiary_id = $1`
	// FOR NO KEY UPDATE waits for payouts that are being made to it and stops new ones.
	lockBeneficiary       = selectBeneficiary + ` FOR NO KEY UPDATE OF b`
	deactivateBeneficiary = `
		UPDATE atlas_payout.beneficiaries
		SET version = version + 1, deactivated_by = $3, deactivated_at = $4
		WHERE beneficiary_id = $1 AND version = $2 AND deactivated_at IS NULL`
	listBeneficiaries = beneficiaryRows + `
		WHERE b.owner_id = $1 AND b.beneficiary_id < $2
		ORDER BY b.beneficiary_id DESC
		LIMIT $3`
)

// beneficiary loads one row with one of the queries above.
func beneficiary(ctx context.Context, db pg.DB, query string, args ...any) (Beneficiary, error) {
	b, err := scanBeneficiary(db.QueryRow(ctx, query, args...))
	if errors.Is(err, pgx.ErrNoRows) {
		return Beneficiary{}, errBeneficiaryNotFound
	}
	if err != nil {
		return Beneficiary{}, fmt.Errorf("load beneficiary: %w", err)
	}
	return b, nil
}

func scanBeneficiary(row pgx.Row) (Beneficiary, error) {
	var (
		b     Beneficiary
		ended *time.Time
	)
	err := row.Scan(&b.ID, &b.Owner, &b.Name, &b.Institution.Code, &b.Institution.Name, &b.Institution.Currency,
		&b.Last4, &b.Version, &b.CreatedAt, &ended, &b.sealed)
	if ended != nil {
		b.DeactivatedAt = *ended
	}
	return b, err
}

// GetBeneficiary returns a beneficiary of the actor's organization. One that
// does not exist and one of another organization are refused alike.
func (s *Service) GetBeneficiary(ctx context.Context, db pg.DB, actor identity.Actor, ben BeneficiaryID) (Beneficiary, error) {
	b, _, err := s.authorizedBeneficiary(ctx, db, actor, identity.BeneficiaryRead, ben)
	return b, err
}

// authorizedBeneficiary loads a beneficiary without a lock and decides about it.
// Its owner never changes, so the decision still stands once the row is locked.
func (s *Service) authorizedBeneficiary(ctx context.Context, db pg.DB, actor identity.Actor, p identity.Permission, ben BeneficiaryID) (Beneficiary, identity.Decision, error) {
	b, err := beneficiary(ctx, db, selectBeneficiary, ben)
	if errors.Is(err, errBeneficiaryNotFound) {
		return Beneficiary{}, identity.Decision{}, s.authz.Missing(ctx, db, actor, p, identity.Resource{Type: "beneficiary", ID: ben.Bytes()})
	}
	if err != nil {
		return Beneficiary{}, identity.Decision{}, err
	}
	allowed, err := s.authz.Require(ctx, db, actor, p, b.resource())
	if err != nil {
		return Beneficiary{}, identity.Decision{}, err
	}
	return b, allowed, nil
}

// ListBeneficiaries is the input to Service.ListBeneficiaries.
type ListBeneficiaries struct {
	Before BeneficiaryID // the last one already seen; zero for the newest
	Limit  int
}

// ListBeneficiaries returns the beneficiaries of the actor's organization,
// newest first, deactivated ones included.
func (s *Service) ListBeneficiaries(ctx context.Context, db pg.DB, actor identity.Actor, q ListBeneficiaries) ([]Beneficiary, error) {
	_, err := s.authz.Require(ctx, db, actor, identity.BeneficiaryRead,
		identity.Resource{Type: "organization", ID: actor.TenantID.Bytes(), Tenant: actor.TenantID})
	if err != nil {
		return nil, err
	}
	rows, err := db.Query(ctx, listBeneficiaries, actor.TenantID, before(q.Before.Bytes()), q.Limit)
	if err != nil {
		return nil, fmt.Errorf("list beneficiaries: %w", err)
	}
	found, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (Beneficiary, error) { return scanBeneficiary(row) })
	if err != nil {
		return nil, fmt.Errorf("list beneficiaries: %w", err)
	}
	return found, nil
}

// before is the key a list page starts below. The zero key means the newest,
// so it becomes the largest identifier and there is one query shape.
func before(key [16]byte) [16]byte {
	if key == ([16]byte{}) {
		return [16]byte(bytes.Repeat([]byte{0xff}, 16))
	}
	return key
}

// DeactivateBeneficiary is the input to Service.DeactivateBeneficiary.
type DeactivateBeneficiary struct {
	ID      BeneficiaryID
	Version int64
}

// DeactivateBeneficiary ends a beneficiary. Payouts already made to it go on:
// each carries its own copy of the destination.
func (s *Service) DeactivateBeneficiary(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd DeactivateBeneficiary) error {
	_, allowed, err := s.authorizedBeneficiary(ctx, tx, actor, identity.BeneficiaryDeactivate, cmd.ID)
	if err != nil {
		return err
	}
	b, err := beneficiary(ctx, tx, lockBeneficiary, cmd.ID)
	if err != nil {
		return err
	}
	at := s.now()
	if b.Version != cmd.Version {
		return allowed.Refuse(ErrStaleVersion)
	}
	if b.Status(at) == Deactivated {
		return allowed.Refuse(ErrBeneficiaryNotActive)
	}
	tag, err := tx.Exec(ctx, deactivateBeneficiary, b.ID, b.Version, actor.PrincipalID, at)
	if err != nil {
		return fmt.Errorf("deactivate beneficiary: %w", err)
	}
	if tag.RowsAffected() != 1 {
		return fmt.Errorf("deactivate beneficiary %s: the locked row did not change", b.ID)
	}
	return allowed.Audit(ctx, tx, at)
}
```

**Authorize, then lock.** `DeactivateBeneficiary` reads the row without a lock, authorizes, and only then locks it and reads it again. The authorizer takes a shared lock on the grant (`DECISIONS.md` 6.11). A use case that already held a row would wait for that lock behind a revocation, while the revocation waited for another request that held the grant and wanted the row. Every use case in P4 therefore takes its locks in one order: the grant, the beneficiary, the quote, the payout, then the ledger's rows. What the decision used, the owner, never changes; what can change, the version and the state, is read under the lock.

```go
// file: internal/payout/reseal.go

const (
	sealedBeneficiaries = `
		SELECT beneficiary_id, beneficiary_id, owner_id, account_sealed
		FROM atlas_payout.beneficiaries
		WHERE key_version < $1
		ORDER BY key_version, beneficiary_id
		LIMIT $2
		FOR NO KEY UPDATE`
	resealBeneficiary = `
		UPDATE atlas_payout.beneficiaries
		SET account_sealed = $2
		WHERE beneficiary_id = $1`
	usedKeyVersions = `SELECT DISTINCT key_version FROM atlas_payout.beneficiaries ORDER BY key_version`
)

// sealedTables are the places a sealed number is kept: how to take the rows an
// older key sealed, and how to write one back.
var sealedTables = []struct{ resource, older, save string }{
	{"beneficiary", sealedBeneficiaries, resealBeneficiary},
}

// KeyVersions returns the versions that stored account numbers were sealed
// with. A process that lacks one of them cannot open those numbers.
func KeyVersions(ctx context.Context, db pg.DB) ([]int, error) {
	rows, err := db.Query(ctx, usedKeyVersions)
	if err != nil {
		return nil, fmt.Errorf("list key versions: %w", err)
	}
	versions, err := pgx.CollectRows(rows, pgx.RowTo[int])
	if err != nil {
		return nil, fmt.Errorf("list key versions: %w", err)
	}
	return versions, nil
}

// Reseal opens up to limit account numbers of older keys and seals each again
// under the newest one. It reports how many it did; 0 means none is left. It
// stops at the first number it cannot open and changes nothing then, and it
// does not begin unless opening holds the private half of the key it seals under.
func Reseal(ctx context.Context, tx pgx.Tx, authz *identity.Authorizer, opening *OpeningKeys, sealing *SealingKeys, at time.Time, limit int) (int, error) {
	if err := opening.Match(sealing); err != nil {
		return 0, err
	}
	type row struct {
		ID          [16]byte
		Beneficiary BeneficiaryID
		Owner       identity.TenantID
		Sealed      []byte
	}
	done := 0
	for _, t := range sealedTables {
		rows, err := tx.Query(ctx, t.older, sealing.version, limit-done)
		if err != nil {
			return 0, fmt.Errorf("list older seals: %w", err)
		}
		old, err := pgx.CollectRows(rows, pgx.RowToStructByPos[row])
		if err != nil {
			return 0, fmt.Errorf("list older seals: %w", err)
		}
		for _, r := range old {
			allowed, err := authz.Require(ctx, tx, identity.System(), identity.BeneficiaryReseal,
				identity.Resource{Type: t.resource, ID: r.ID, Tenant: r.Owner})
			if err != nil {
				return 0, err
			}
			number, err := opening.open(r.Sealed, r.Beneficiary, r.Owner)
			if err != nil { // somebody has to look at this row, so say which it is
				return 0, fmt.Errorf("reseal %s %x: %w", t.resource, r.ID, err)
			}
			sealed, err := sealing.seal(number, r.Beneficiary, r.Owner)
			if err != nil {
				return 0, fmt.Errorf("reseal a %s: %w", t.resource, err)
			}
			if _, err := tx.Exec(ctx, t.save, r.ID, sealed); err != nil {
				return 0, fmt.Errorf("reseal a %s: %w", t.resource, err)
			}
			if err := allowed.Audit(ctx, tx, at); err != nil {
				return 0, err
			}
		}
		done += len(old)
	}
	return done, nil
}
```

`Reseal` leaves `version` alone: the beneficiary an `ETag` names has not changed. The table of one entry gets its second in P4-4, where a payout keeps its own copy of the number.

```go
// file: cmd/api/internal/server/beneficiaries.go

type createBeneficiaryRequest struct {
	Type            string `json:"type"`
	InstitutionCode string `json:"institution_code"`
	AccountNumber   string `json:"account_number"`
	DisplayName     string `json:"display_name"`
}

func (q createBeneficiaryRequest) command() (payout.CreateBeneficiary, error) {
	switch {
	case q.Type != "bank_account":
		return payout.CreateBeneficiary{}, invalidField("type")
	case len(q.InstitutionCode) < 2 || len(q.InstitutionCode) > 64:
		return payout.CreateBeneficiary{}, invalidField("institution_code")
	case len(q.AccountNumber) < 6 || len(q.AccountNumber) > 17:
		return payout.CreateBeneficiary{}, invalidField("account_number")
	case !label(q.DisplayName, 1, 200):
		return payout.CreateBeneficiary{}, invalidField("display_name")
	}
	return payout.CreateBeneficiary{
		Institution: q.InstitutionCode, Account: logx.NewSecret(q.AccountNumber), Name: q.DisplayName,
	}, nil
}

type bankDestination struct {
	InstitutionCode string `json:"institution_code"`
	InstitutionName string `json:"institution_name"`
	MaskedLabel     string `json:"masked_label"`
}

type beneficiaryResponse struct {
	ID               payout.BeneficiaryID     `json:"id"`
	Type             string                   `json:"type"`
	DisplayName      string                   `json:"display_name"`
	Destination      bankDestination          `json:"destination"`
	Status           payout.BeneficiaryStatus `json:"status"`
	CoolingOffEndsAt time.Time                `json:"cooling_off_ends_at,omitzero"`
	CreatedAt        time.Time                `json:"created_at"`
	Version          int64                    `json:"version"`
}

// mask is all that is ever shown of an account number.
func mask(last4 string) string { return "****" + last4 }

func toBeneficiaryResponse(b payout.Beneficiary, at time.Time) beneficiaryResponse {
	r := beneficiaryResponse{
		ID: b.ID, Type: "bank_account", DisplayName: b.Name,
		Destination: bankDestination{
			InstitutionCode: b.Institution.Code, InstitutionName: b.Institution.Name, MaskedLabel: mask(b.Last4),
		},
		Status: b.Status(at), CreatedAt: b.CreatedAt, Version: b.Version,
	}
	if r.Status == payout.CoolingOff {
		r.CoolingOffEndsAt = b.PayableFrom()
	}
	return r
}

func (a *API) createBeneficiary(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
	req, raw, err := decode[createBeneficiaryRequest](w, r)
	if err != nil {
		return err
	}
	cmd, err := req.command()
	if err != nil {
		return err
	}
	return a.command(w, r, actor, raw, func(ctx context.Context, tx pgx.Tx) (result, error) {
		saved, err := a.payouts.CreateBeneficiary(ctx, tx, actor, cmd)
		switch {
		// Only the use case knows the institutions. The field error is the
		// caller's answer; err carries the decision to the audit entry.
		case errors.Is(err, payout.ErrUnknownInstitution):
			return result{}, errors.Join(invalidField("institution_code"), err)
		case errors.Is(err, payout.ErrAccountNumber):
			return result{}, errors.Join(invalidField("account_number"), err)
		case err != nil:
			return result{}, err
		}
		return result{
			status: http.StatusCreated,
			header: map[string]string{"Location": "/v1/beneficiaries/" + saved.ID.String(), "ETag": etag(saved.Version)},
			body:   toBeneficiaryResponse(saved, saved.CreatedAt),
		}, nil
	})
}

func (a *API) getBeneficiary(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
	var ben payout.BeneficiaryID
	if err := pathID(r, "beneficiary_id", &ben); err != nil {
		return err
	}
	found, err := a.payouts.GetBeneficiary(r.Context(), a.pool, actor, ben)
	if err != nil {
		return err
	}
	w.Header().Set("ETag", etag(found.Version))
	return respond(w, http.StatusOK, toBeneficiaryResponse(found, a.now()))
}

func (a *API) deactivateBeneficiary(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
	var cmd payout.DeactivateBeneficiary
	if err := pathID(r, "beneficiary_id", &cmd.ID); err != nil {
		return err
	}
	version, err := ifMatch(r)
	if err != nil {
		return err
	}
	cmd.Version = version
	return a.command(w, r, actor, nil, func(ctx context.Context, tx pgx.Tx) (result, error) {
		if err := a.payouts.DeactivateBeneficiary(ctx, tx, actor, cmd); err != nil {
			return result{}, err
		}
		return result{status: http.StatusNoContent}, nil
	})
}
```

**The runbook,** `docs/runbooks/PAYOUT_KEYS.md`, says:

- *What the keys are,* and who has which half: the table above.
- *How to make a pair.* In a directory only the operator can read; the first line of output is the opening key, the second the sealing key:

  ```sh
  openssl genpkey -algorithm X25519 -outform DER -out key.der
  tail -c 32 key.der | basenc --base64url | tr -d '='
  openssl pkey -in key.der -inform DER -pubout -outform DER | tail -c 32 | basenc --base64url | tr -d '='
  ```

- *How to change to a new key, in this order.* A number must never be sealed for a private half that nobody has.
  1. Append `<next version>:<opening key>` to `ATLAS_PAYOUT_ACCOUNT_OPENING_KEYS` of the worker and of `dbctl`. Restart the worker.
  2. Append `<next version>:<sealing key>` to `ATLAS_PAYOUT_ACCOUNT_SEALING_KEYS` of `dbctl`, and run `dbctl check-payout-keys`. It fails if the two halves are not a pair.
  3. Append the same to the API's setting and restart the API. From now on new numbers name the new version.
  4. Run `dbctl reseal-beneficiaries`.
  5. Remove the old opening key from `dbctl` and run `dbctl check-payout-keys` again. When it passes, no row needs the old version: remove it from the worker, and its public half from the API and `dbctl`.
- *A restored database* needs the opening key of every version its rows name, so those keys are backed up, and apart from the database. Before the worker or the API of a restored system starts, `dbctl check-payout-keys` is run against it, and from P4-6 on `dbctl recheck-payouts` after that (`PAYOUTS.md`).
- *What a missing version looks like:* `atlas.payout.unsealable` rises and payouts are not submitted. Nothing is lost while the opening key can still be found.

`listBeneficiaries` is the list handler of `http.md` §8 with `payout.ListBeneficiaries` and `toBeneficiaryResponse(b, a.now())`. `a.now` is the server's clock; add the field if R3 did not leave one.

**Modify**

- `internal/platform/env`: a reader for a numbered set of keys. It is the kernel's because the format is, and `cmd/api`, `cmd/worker` and `cmd/dbctl` all read one. Both halves of an X25519 pair are 32 bytes, so one reader serves both settings:

  ```go
  // Keys returns a required, comma-separated set of numbered keys, each
  // "<version>:<key>" with the key in the form Key takes, for example
  // "1:dev-only:AAAA…,2:dev-only:BBBB…". A version is a whole number from 1 up
  // and appears once.
  func (r *Reader) Keys(name string) map[int]logx.Secret
  ```

  It splits with `List`, cuts each item at its first colon, reads the version with `strconv.Atoi` and the key with the function `Key` uses. A problem names the variable and the version and never the value. `RefuseDevValues` covers it, because `List` recorded the raw value.
- `cmd/api/config.go`: `ATLAS_PAYOUT_ACCOUNT_SEALING_KEYS` (`Keys`), `ATLAS_PAYOUT_DIGEST_KEY` (`Key`) and `ATLAS_IDEMPOTENCY_HASH_KEY` (`Key`), all required. It does not name the opening keys. `cmd/dbctl/config.go` reads `ATLAS_PAYOUT_ACCOUNT_SEALING_KEYS` and `ATLAS_PAYOUT_ACCOUNT_OPENING_KEYS` for the two commands below. `cmd/worker/config.go` takes the opening keys in P4-6, with the code that uses them.
- `deploy/local/dev.env` gets four lines. The two account keys are the halves of one pair, whose private half is the text `atlas-development-payout-key-001`. The public half carries the mark as well, although it is no secret: outside `local` nothing may be sealed for a private key that is in the repository.

  ```sh
  ATLAS_PAYOUT_ACCOUNT_SEALING_KEYS=1:dev-only:FqoWU32D82t757eW6fqJO5bFLe47ISOV06GQkDvWRA8
  ATLAS_PAYOUT_ACCOUNT_OPENING_KEYS=1:dev-only:YXRsYXMtZGV2ZWxvcG1lbnQtcGF5b3V0LWtleS0wMDE
  ATLAS_PAYOUT_DIGEST_KEY=dev-only:YXRsYXMtZGV2ZWxvcG1lbnQtcGF5b3V0LWRpZ2VzdDE
  ATLAS_IDEMPOTENCY_HASH_KEY=dev-only:YXRsYXMtZGV2ZWxvcG1lbnQtcmVxdWVzdC1oYXNoLTE
  ```

- `cmd/api/internal/server/command.go`: the hash of a request is keyed, for every command. The body of `createBeneficiary` holds an account number, and there are few enough of those to try them all against a plain hash. `server.Config` gains `IdempotencyHashKey logx.Secret`, `API` keeps it as `hashKey`, `command` passes `requestHash(a.hashKey, r, raw)`, and `apitest.New` gives it 32 bytes of its own.

  ```go
  // requestHash covers what decides the effect of a command: its path, its
  // If-Match precondition and its body. The first two are written with their
  // lengths, so that no two requests get one hash by moving bytes between parts.
  // It is keyed, because a body may hold something that can be guessed, such as
  // an account number, and the hash is stored.
  func requestHash(key logx.Secret, r *http.Request, raw []byte) [sha256.Size]byte {
  	h := hmac.New(sha256.New, []byte(key.Reveal()))
  	for _, part := range []string{r.URL.Path, r.Header.Get("If-Match")} {
  		h.Write([]byte(strconv.Itoa(len(part)) + ":" + part))
  	}
  	h.Write(raw)
  	return [sha256.Size]byte(h.Sum(nil))
  }
  ```

  Every API process of one environment has the same key. The three house-rule files that describe the hash change with it: the two code blocks of `http.md` §5 that name `requestHash`; in `go.md` §10 the comment of `Key.Hash`, "keyed digest of the request path, If-Match and body"; in `sql.md` §5 the comment of `request_hash`, "HMAC-SHA-256 of the request (http.md §5)". The table does not change: an HMAC-SHA-256 is 32 bytes as well.
- `internal/identity/authorize.go`: a resource without an identifier becomes an entry without a target. `audit_entries_target_check` (R2-6) takes a target's type only together with its identifier. The lists of this package name the actor's organization, and an actor who has none, such as a member of the workforce, would leave a type alone: the refusal would be answered and its audit entry lost. Every place in the file that builds an `audit.Target` from a `Resource` calls this instead:

  ```go
  // target names res in an audit entry. A resource without an identifier is no
  // single thing, and the entry then names none.
  func (res Resource) target() audit.Target {
  	if res.ID == ([16]byte{}) {
  		return audit.Target{}
  	}
  	return audit.Target{Type: res.Type, ID: res.ID}
  }
  ```

- `cmd/dbctl`: two commands, both as the worker role with `ATLAS_WORKER_DATABASE_URL`, as `verify` is. Both build `payout.NewOpeningKeys` and `payout.NewSealingKeys`.
  - `check-payout-keys`: `KeyVersions`, then `Lacks`, then `Match`. It prints one line, `account keys missing: 1, 3`, and exits 1 when the opening keys lack a version that a row needs. It prints the error of `Match` and exits 1 when the newest sealing key has no opening key that belongs to it. Otherwise it prints how many versions are in use and exits 0. A restored database is checked with it before the worker starts (ADV-DR-004).
  - `reseal-beneficiaries`: refuses to begin when `Lacks` returns anything or `Match` fails; then calls `Reseal` with a limit of 100, one `pg.InTx` each, until it returns 0; prints the total. A second run prints 0.
- `Taskfile.yml`: `payout:reseal` and `payout:check-keys` run them.
- `cmd/api/internal/server/request.go`: the two helpers for a version. R4-5's `ETag` of an approval has the same form; its private parser is deleted and it uses these. A membership keeps its own form.

  ```go
  // etag is the entity tag of a resource that is at version.
  func etag(version int64) string { return `"` + strconv.FormatInt(version, 10) + `"` }

  // ifMatch reads the version a change is based on. It accepts one strong tag
  // in the form etag writes: no list, no wildcard, no weak tag.
  func ifMatch(r *http.Request) (int64, error) {
  	values := r.Header.Values("If-Match")
  	if len(values) != 1 {
  		return 0, invalidParameter("If-Match")
  	}
  	version, err := strconv.ParseInt(strings.Trim(values[0], `"`), 10, 64)
  	if err != nil || version < 1 || values[0] != etag(version) {
  		return 0, invalidParameter("If-Match")
  	}
  	return version, nil
  }
  ```

- `internal/identity/permissions.go`: `BeneficiaryRead`, `BeneficiaryCreate`, `BeneficiaryDeactivate` with kinds customer and merchant and no purpose; the last two each need a step-up of their own (`StepUpBeneficiaryCreate StepUp = "beneficiary.create"`, `StepUpBeneficiaryDeactivate StepUp = "beneficiary.deactivate"`), which `Known()` accepts. `BeneficiaryReseal` with kind system only. The three matrix tests of R4-3 gain the four permissions.
- `cmd/api/internal/server/errors.go`: `payout.ErrStaleVersion` → 412 `PRECONDITION_FAILED`; `payout.ErrBeneficiaryNotActive` → 422 `BENEFICIARY_NOT_ACTIVE`; `payout.ErrDuplicateBeneficiary` → 409 `CONFLICT`; `payout.ErrTooManyBeneficiaries` → 422 `TRANSACTION_LIMIT_EXCEEDED`, whose meaning in the catalogue is "Amount/count/balance limit exceeded"; `payout.ErrUnknownInstitution` and `payout.ErrAccountNumber` → 422 `VALIDATION_FAILED` for any caller but the handler. None is retryable.
- `routes.go`: four lines, all `a.session`; `listBeneficiaries` declares `page_size` and `cursor`. `server.New` builds `payout.NewSealingKeys` and `payout.New`.
- `internal/layout_test.go`: `payout: {identity}`. P4-3 and P4-4 widen it as they import more.
- `.agents/skills/atlas-house-rules/references/sql.md` §5: "Three callers lock a 64-bit hash" becomes four, with "saving a beneficiary, of the organization (P4-2)".
- `db/db_test.go` `TestRolePrivileges`: the grants above, column by column.

**Tests first**

`internal/payout` (two organizations; the clock is a variable the test sets; numbers are `0123456789` at `SIM001` and `000123456` at `SIM101`; the actor has a fresh step-up unless the test says otherwise):

1. `TestABeneficiaryIsSavedSealed` — status `cooling_off`, last four `6789`, version 1; the row's `account_sealed` is 62 bytes and does not contain the digits; `key_version` is the newest version; one `allowed` audit entry for `beneficiary.create` naming the beneficiary; the text of every column of the row and of the audit entry is searched for `0123456789` and has none. `TestTheSameNumberIsSealedDifferentlyEachTime` — two organizations save one number: the sealed values and the digests both differ.
2. `TestCoolingOffEndsAfterADay` — created at `2027-01-15T10:00:00Z`: at `2027-01-16T09:59:59.999999Z` it is `cooling_off`, at `2027-01-16T10:00:00Z` it is `active`; nothing was written in between.
3. `TestAnAccountNumberMustFitItsInstitution` — for `SIM001`: 9 and 11 digits, `01234 6789`, `012345678x`, and ten digits in another script (`٠١٢٣٤٥٦٧٨٩`) are `ErrAccountNumber`; for `SIM101`: 5 and 18 digits are, 6 and 17 are accepted. `TestAnInstitutionMustBeKnown` — `SIM999` is `ErrUnknownInstitution`. The errors' texts contain no digit of the input.
4. `TestAnAccountIsSavedOncePerOrganization` — the second time is `ErrDuplicateBeneficiary`; another organization may save it; after deactivation it can be saved again and is a new beneficiary that cools off again. `TestTheSameAccountSavedConcurrentlyIsSavedOnce` — eight goroutines: one row, seven refusals. `TestTheAPICannotReadADigest` — `SELECT account_digest`, `SELECT *` and an insert that names the digest in `ON CONFLICT`, each as `atlas_api`: SQLSTATE `42501`.
5. `TestAnOrganizationHasAtMostFiftyBeneficiariesConcurrently` — 49 active and eight goroutines with eight numbers: one is saved, seven are `ErrTooManyBeneficiaries`; after one is deactivated another can be saved.
6. `TestBeneficiaryCommandsFollowTheRole` — `customer_self`, `merchant_operator`, `merchant_admin` may create and deactivate; `merchant_viewer` may only read; a machine credential may do nothing. `TestSavingABeneficiaryNeedsItsOwnStepUp` — none, one for `beneficiary.deactivate`, and one five minutes and one second old are each denied with `step_up_required`; the same for deactivation with the two exchanged.
7. `TestDeactivationNeedsTheCurrentVersion` — version 2 of a beneficiary at version 1 is `ErrStaleVersion`; version 1 ends it, at version 2 with the actor and the time; version 2 again is `ErrBeneficiaryNotActive`. `TestDeactivatedConcurrentlyEndsOnce` — eight goroutines with version 1: one succeeds, seven are `ErrStaleVersion`.
8. `TestBeneficiariesOfOthersLookMissing` — get, deactivate and list from the other organization: the first two are concealed like an unknown identifier, the list is empty.
9. `TestListPagesBeneficiariesNewestFirst` — 30 of them, pages of 25: 25 and 5, every identifier once, deactivated ones included.
10. `TestASealOpensOnlyForItsBeneficiary` — a value sealed for one beneficiary fails with `ErrSealBroken` for another beneficiary, for another owner, cut to every shorter length, and with a byte added. In the database: the sealed value of one row, written over another's by the admin, does not open there. `TestTamperingWithAnyByteFails` — every bit of a sealed value flipped, one at a time: `ErrKeyMissing` in the four bytes of the version, `ErrSealBroken` in all others; and with one private key listed as versions 1 and 3, a value of version 1 renamed to 3 is `ErrSealBroken`. `TestTheNewestKeySeals` — keys 1 and 3: new values name 3, values sealed before 3 was added still open; without key 1 those are `ErrKeyMissing`. `TestKeySetsAreChecked` — for both kinds of set: empty, version 0, and keys of 31 and 33 bytes are errors that do not contain the key; so is a sealing key of 32 zero bytes. `TestTheTwoHalvesOfAKeyMustMatch` — `Match` accepts a pair, and refuses a newest sealing version that has no opening key and one whose opening key is another's.
11. `TestResealMovesEveryNumberToTheNewestKey` — 250 beneficiaries under key 1; with keys 1 and 2, `Reseal` with a limit of 100 returns 100, 100, 50, 0; every row names key 2, opens to its number with key 2 alone, and kept its version; there are 250 audit entries by the system actor (PHASE-07 test 11). `TestResealStopsWithoutTheOldKey` — with key 2 only: `ErrKeyMissing`, no row changed; with a sealing key 2 that is not the pair of opening key 2: the error of `Match`, no row changed.
12. `FuzzOpenNeverPanics` — arbitrary bytes as a sealed value: an error, never a panic, never a success.

`cmd/dbctl`:

13. `TestCheckPayoutKeysNamesWhatIsMissing` — rows under versions 1 and 3, configuration with 3: exit code 1 and `account keys missing: 1`; with both: exit code 0; with both and a newest sealing key that belongs to neither: exit code 1. `TestResealCommandRunsUntilNothingIsLeft`.

`cmd/api/internal/server` (through `apitest`):

14. `TestCreateBeneficiaryRefusesMalformedRequests` — *cannot be decoded*, 400: an unknown member; `account_number` as a number; a body of 17 KiB is 413. *Not allowed*, 422 with its pointer: `type` missing or `atlas_wallet` (`/type`); an institution code of one character, and `SIM999` (`/institution_code`); 5 digits, 18 digits, and nine at `SIM001` (`/account_number`); a display name that is empty, 201 characters long, or holds a newline (`/display_name`).
15. `TestAnAccountNumberNeverComesBack` — one test saves, saves again under the same key, saves a duplicate, sends a malformed one, reads, lists and deactivates, with the server's log captured at `debug`: neither `0123456789` nor the malformed number is in any response body, response header, log line, audit entry or stored idempotency response, and no stored `request_hash` is the plain SHA-256 of the parts `requestHash` covers.
16. `TestABeneficiaryCarriesItsVersion` — the `201` and the `GET` have `ETag: "1"`; a `DELETE` without `If-Match`, with `*`, with `W/"1"`, with `1` and with `"1", "2"` is 400 naming `If-Match`; with `"2"` it is 412; with `"1"` it is 204 with no body, and again under the same key it is the same 204 with `Idempotency-Replayed: true`.
17. `TestSameKeySavesOneBeneficiary` — the same key and body twice give the same bytes; the same key with another number is 409 `IDEMPOTENCY_KEY_REUSED_WITH_DIFFERENT_REQUEST`.
18. The conformance suite gains the four operations, each documented error, and the beneficiary cases of `TestOthersResourcesLookLikeMissingOnes`.

`internal/platform/env`: 19. `TestKeysReadsANumberedSet` — two keys; then, each an error that names the variable and shows no key: a version `0`, `x` and one twice, a key of 31 bytes, an item without a colon, an empty item.

`cmd/api/internal/server`: 20. `TestRequestHashIsKeyed` — one request under two keys has two hashes, under one key the same hash twice, and neither is the plain SHA-256 of the same parts. `TestRequestHashKeepsItsPartsApart` (R3-3) passes a key and is otherwise unchanged.

`cmd/api`: 21. `TestTheAPIHoldsNoKeyThatOpensAnAccountNumber` — `load` runs over `deploy/local/dev.env` with a lookup that records every name it is asked for. `ATLAS_PAYOUT_ACCOUNT_OPENING_KEYS` is not among them. Every 32-byte value the lookup gave out, alone or as an item of a list, is then tried as the opening key of the newest sealing version: `Match` refuses each. The control: it accepts the opening key of `dev.env`.

`cmd/api/internal/server`: 22. `TestADeniedListIsAudited` — `GET /v1/beneficiaries` by a `merchant_security_admin`, whose role does not grant `beneficiary.read`: 403 and one `denied` entry with reason `permission_denied`, whose target is the organization. The same by a workforce principal, who has no organization: 403 and one `denied` entry with reason `kind_not_allowed` and no target.

**Steps**

1. Contract and generated types. `env.Keys` with test 19. `etag` and `ifMatch`. The keyed hash with test 20, and `Resource.target`.
2. Permissions and the two step-up actions.
3. Migration; `seal.go` with tests 10 and 12; `beneficiary.go` with tests 1–9, in order.
4. `reseal.go`, the two commands, the runbook, tests 11 and 13.
5. Handlers with tests 14–18, 21 and 22. Run the concurrency tests twenty times.

**When this is deployed** the idempotency keys of the last 24 hours still have a plain hash. They stay as they are and expire. A command that was answered before the deployment and is repeated after it gets 409 `IDEMPOTENCY_KEY_REUSED_WITH_DIFFERENT_REQUEST`. That is safe: nothing runs twice, and the web app does not take a refusal of a repeat for a refusal of the payment (P3-5): it goes on saying that the outcome is unknown, and the sender finds the payment in the list. Do not delete the rows to avoid the 409: a repeated transfer would then be made a second time. Do not accept the plain hash beside the keyed one: that keeps the old code for the sake of one day. No plain hash of an account number ever exists, because no operation took one before this deployment. Changing `ATLAS_IDEMPOTENCY_HASH_KEY` later has the same effect for a day.

**Accept** `task check`; `task test:db`; `task test:db:repeat PKG=./internal/payout RUN=Concurrently`; `task db:drill`; by hand on `task up`: step up for `beneficiary.create`, save `0123456789` at `SIM001` with `curl`, read it back as `****6789`, and find no `0123456789` in the API's output.

**Do not** add a `PATCH`, an activation request, a verification of the name with the bank, a list of institutions in the API, a status column, a way to read the number, or a log line that says which account was saved. Do not write the key agreement by hand, choose a nonce, or seal a second number with one `hpke.Sender`. Do not give the API an opening key, for a check or for anything else. Do not store a plain hash of the number.

**Commit** `payout: beneficiaries with sealed account numbers and a cooling-off time`

---
## P4-3 · Quotes and fees

**Goal** Before anything is sent a member sees what it costs, and the price they saw is the price they pay or nothing is sent.

**Needs** P4-2, P3-0 (`wallet.Find`, `Wallet.Resource`).

**Read first** `DECISIONS.md` 3.11, 5.4, 5.9; `internal/payout/` as P4-2 left it; `internal/transfer/recipient.go` and its purge (P3-0); `internal/transfer/policy.go` (P3-1); `createExternalTransferQuote` and `TransferQuote` in `openapi.planned.yaml`.

**Contract first** Delete the path `/v1/external-transfer-quotes` from `openapi.planned.yaml` and add this one to `openapi.yaml`. The path is the PRD's (D-32); the operation keeps its name. `TransferQuote` leaves the planned file and joins `openapi.yaml` as below: `rate` goes, because nothing is exchanged, and `total_debit` and `source_wallet_id` are new.

```yaml
  /v1/external-transfers/quotes:
    post:
      operationId: createExternalTransferQuote
      tags: [Transfers]
      summary: Quote the fee of a payout to a beneficiary, good for one payout and five minutes
      parameters:
        - $ref: '#/components/parameters/IdempotencyKey'
        - $ref: '#/components/parameters/XAtlasCSRFToken'
      requestBody:
        required: true
        content:
          application/json:
            schema:
              $ref: '#/components/schemas/CreateTransferQuoteRequest'
      responses:
        '201':
          description: Quote
          headers:
            Idempotency-Replayed:
              $ref: '#/components/headers/IdempotencyReplayed'
          content:
            application/json:
              schema:
                $ref: '#/components/schemas/TransferQuote'
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '409': {$ref: '#/components/responses/Conflict'}
        '413': {$ref: '#/components/responses/RequestTooLarge'}
        '415': {$ref: '#/components/responses/UnsupportedMediaType'}
        '422': {$ref: '#/components/responses/ValidationFailed'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}
```

```yaml
    CreateTransferQuoteRequest:
      type: object
      additionalProperties: false
      required: [source_wallet_id, beneficiary_id, send_amount]
      properties:
        source_wallet_id: {$ref: '#/components/schemas/WalletId'}
        beneficiary_id: {$ref: '#/components/schemas/BeneficiaryId'}
        send_amount: {$ref: '#/components/schemas/Money'}
    TransferQuote:
      type: object
      additionalProperties: false
      required: [id, source_wallet_id, bound_beneficiary_id, send_amount, fee, total_debit, receive_amount, expires_at]
      properties:
        id: {$ref: '#/components/schemas/QuoteId'}
        source_wallet_id: {$ref: '#/components/schemas/WalletId'}
        bound_beneficiary_id: {$ref: '#/components/schemas/BeneficiaryId'}
        send_amount: {$ref: '#/components/schemas/Money'}
        fee: {$ref: '#/components/schemas/Money'}
        total_debit:
          allOf: [{$ref: '#/components/schemas/Money'}]
          description: What the wallet pays, the amount and the fee together.
        receive_amount: {$ref: '#/components/schemas/Money'}
        expires_at: {type: string, format: date-time}
    QuoteId:
      allOf: [{$ref: '#/components/schemas/OpaqueId'}]
      examples: [quo_01JAT1AS00000000000001]
```

No `Location`: a quote cannot be fetched again. No `423`: a frozen wallet may still ask. `Problem.code` gains `CURRENCY_MISMATCH` (422, not retryable), which `ERROR_CATALOG.md` has.

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_payout_quotes.sql` | below |
| `db/migrations/NNNN_identity_payout_quote_permission.sql` | `payout.quote` for `customer_self`, `merchant_operator` and `merchant_admin` |
| `internal/payout/fee.go`, `policy.go`, `quote.go` | below |
| `cmd/api/internal/server/payouts.go` | wire types, one handler |
| tests | below |

```sql
-- file: db/migrations/NNNN_payout_quotes.sql
-- What a payout costs (D-26). A schedule is all rows of one currency with one
-- effective_from. The newest one that has begun counts, and a new schedule is a
-- migration that adds rows: no row is ever changed, so an old quote can always
-- be explained.
CREATE TABLE atlas_payout.fee_bands (
    fee_band_id    uuid        NOT NULL,
    currency       text        NOT NULL,
    effective_from timestamptz NOT NULL,
    up_to_minor    bigint,               -- the largest amount in the band; NULL for no limit
    fee_minor      bigint      NOT NULL,
    CONSTRAINT fee_bands_pkey PRIMARY KEY (fee_band_id),
    -- Also the index of the lookup: a currency, its newest schedule, its bands in order.
    CONSTRAINT fee_bands_currency_effective_from_up_to_minor_key
        UNIQUE NULLS NOT DISTINCT (currency, effective_from, up_to_minor),
    CONSTRAINT fee_bands_currency_check CHECK (currency ~ '^[A-Z]{3}$'),
    CONSTRAINT fee_bands_up_to_minor_check CHECK (up_to_minor > 0),
    CONSTRAINT fee_bands_fee_minor_check CHECK (fee_minor >= 0)
);
INSERT INTO atlas_payout.fee_bands (fee_band_id, currency, effective_from, up_to_minor, fee_minor) VALUES
    ('018f6b1c-0000-7000-8000-00000000f001', 'NGN', '2026-01-01T00:00:00Z',  500000, 1000),
    ('018f6b1c-0000-7000-8000-00000000f002', 'NGN', '2026-01-01T00:00:00Z', 5000000, 2500),
    ('018f6b1c-0000-7000-8000-00000000f003', 'NGN', '2026-01-01T00:00:00Z',    NULL, 5000),
    ('018f6b1c-0000-7000-8000-00000000f004', 'USD', '2026-01-01T00:00:00Z',    NULL,   50);

-- A price for one payout: from this wallet, to this beneficiary, of this amount.
CREATE TABLE atlas_payout.quotes (
    quote_id            uuid        NOT NULL,
    owner_id            uuid        NOT NULL,  -- the organization that asked
    source_wallet_id    uuid        NOT NULL,
    beneficiary_id      uuid        NOT NULL,
    beneficiary_version bigint      NOT NULL,
    currency            text        NOT NULL,
    amount_minor        bigint      NOT NULL,
    fee_minor           bigint      NOT NULL,
    fee_band_id         uuid        NOT NULL,  -- the rule that gave the fee
    created_by          uuid        NOT NULL,
    created_at          timestamptz NOT NULL,
    expires_at          timestamptz NOT NULL,
    CONSTRAINT quotes_pkey PRIMARY KEY (quote_id),
    CONSTRAINT quotes_source_wallet_id_fkey FOREIGN KEY (source_wallet_id) REFERENCES atlas_wallet.wallets (wallet_id),
    CONSTRAINT quotes_beneficiary_id_fkey FOREIGN KEY (beneficiary_id) REFERENCES atlas_payout.beneficiaries (beneficiary_id),
    CONSTRAINT quotes_fee_band_id_fkey FOREIGN KEY (fee_band_id) REFERENCES atlas_payout.fee_bands (fee_band_id),
    CONSTRAINT quotes_currency_check CHECK (currency ~ '^[A-Z]{3}$'),
    CONSTRAINT quotes_amount_minor_check CHECK (amount_minor > 0),
    CONSTRAINT quotes_fee_minor_check CHECK (fee_minor >= 0),
    CONSTRAINT quotes_expires_at_check CHECK (expires_at > created_at)
);
CREATE INDEX quotes_source_wallet_id_idx ON atlas_payout.quotes (source_wallet_id);
CREATE INDEX quotes_beneficiary_id_idx ON atlas_payout.quotes (beneficiary_id);
CREATE INDEX quotes_fee_band_id_idx ON atlas_payout.quotes (fee_band_id);
-- The purge takes the oldest first.
CREATE INDEX quotes_expires_at_idx ON atlas_payout.quotes (expires_at);

GRANT SELECT ON atlas_payout.fee_bands TO atlas_api, atlas_worker, atlas_reporting_read;
GRANT SELECT, INSERT ON atlas_payout.quotes TO atlas_api;
GRANT SELECT, DELETE ON atlas_payout.quotes TO atlas_worker;  -- the purge
GRANT SELECT ON atlas_payout.quotes TO atlas_reporting_read;
```

```go
// file: internal/payout/fee.go

type feeBandKind struct{}

func (feeBandKind) Prefix() string { return "fee" }

// FeeBandID identifies one row of a fee schedule.
type FeeBandID = id.ID[feeBandKind]

const selectFee = `
	SELECT fee_band_id, fee_minor
	FROM atlas_payout.fee_bands
	WHERE currency = $1
	  AND effective_from = (
		SELECT max(effective_from)
		FROM atlas_payout.fee_bands
		WHERE currency = $1 AND effective_from <= $3)
	  AND (up_to_minor >= $2 OR up_to_minor IS NULL)
	ORDER BY up_to_minor NULLS LAST
	LIMIT 1`

// feeFor returns what a payout of amount costs at a moment and the band that
// says so. A currency without a schedule is a fault, not an answer.
func feeFor(ctx context.Context, db pg.DB, amount money.Amount, at time.Time) (money.Amount, FeeBandID, error) {
	var (
		band  FeeBandID
		minor int64
	)
	err := db.QueryRow(ctx, selectFee, amount.Currency(), amount.MinorUnits(), at).Scan(&band, &minor)
	if err != nil {
		return money.Amount{}, FeeBandID{}, fmt.Errorf("load payout fee: %w", err)
	}
	fee, err := money.New(minor, amount.Currency())
	return fee, band, err
}
```

```go
// file: internal/payout/policy.go

// limits is what one currency allows, in minor units.
type limits struct {
	perPayout int64 // the most one payout may send, without its fee
}

var policy = map[string]limits{
	"NGN": {perPayout: 500_000_000}, // NGN 5m
	"USD": {perPayout: 500_000},     // USD 5k
}

// tooLarge reports whether amount is more than one payout may send. A currency
// with no limits may send nothing.
func tooLarge(amount money.Amount) bool {
	return amount.MinorUnits() > policy[amount.Currency().Code()].perPayout
}
```

```go
// file: internal/payout/quote.go

type quoteKind struct{}

func (quoteKind) Prefix() string { return "quo" }

// QuoteID identifies a quote.
type QuoteID = id.ID[quoteKind]

// quoteLife is how long a price stands.
const quoteLife = 5 * time.Minute

var (
	// ErrCurrencyMismatch reports an amount that is not in the wallet's currency.
	ErrCurrencyMismatch = errors.New("payout: amount is not in the wallet's currency")
	// ErrBeneficiaryCurrency reports a beneficiary whose account holds another
	// currency than the wallet.
	ErrBeneficiaryCurrency = errors.New("payout: beneficiary holds another currency")
	// ErrLimitExceeded reports a payout above what the policy allows.
	ErrLimitExceeded = errors.New("payout: limit exceeded")
)

// Quote is the price of one payout. It is good until ExpiresAt, for the
// wallet, the beneficiary and the amount it names.
type Quote struct {
	ID                 QuoteID
	Owner              identity.TenantID
	Source             wallet.ID
	Beneficiary        BeneficiaryID
	BeneficiaryVersion int64
	Amount             money.Amount // what the beneficiary gets
	Fee                money.Amount
	Total              money.Amount // what the wallet pays
	ExpiresAt          time.Time
}

// CreateQuote is the input to Service.Quote.
type CreateQuote struct {
	Source      wallet.ID
	Beneficiary BeneficiaryID
	Amount      money.Amount
}

const insertQuote = `
	INSERT INTO atlas_payout.quotes
		(quote_id, owner_id, source_wallet_id, beneficiary_id, beneficiary_version, currency,
		 amount_minor, fee_minor, fee_band_id, created_by, created_at, expires_at)
	VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)`

// Quote prices a payout. It reserves nothing and does not look at the balance:
// only the ledger judges funds, when the payout is made. A beneficiary that is
// still cooling off can be quoted; it cannot be paid.
func (s *Service) Quote(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd CreateQuote) (Quote, error) {
	src, allowed, err := s.authorizedWallet(ctx, tx, actor, identity.PayoutQuote, cmd.Source)
	if err != nil {
		return Quote{}, err
	}
	ben, err := s.ownBeneficiary(ctx, tx, actor, identity.PayoutQuote, src.Owner, selectOwnBeneficiary, cmd.Beneficiary)
	if err != nil {
		return Quote{}, err
	}
	at := s.now()
	switch {
	case cmd.Amount.Currency() != src.Currency:
		return Quote{}, allowed.Refuse(ErrCurrencyMismatch)
	case ben.Status(at) == Deactivated:
		return Quote{}, allowed.Refuse(ErrBeneficiaryNotActive)
	case ben.Institution.Currency != src.Currency:
		return Quote{}, allowed.Refuse(ErrBeneficiaryCurrency)
	case tooLarge(cmd.Amount):
		return Quote{}, allowed.Refuse(ErrLimitExceeded)
	}

	q := Quote{
		ID: id.New[quoteKind](), Owner: src.Owner, Source: src.ID,
		Beneficiary: ben.ID, BeneficiaryVersion: ben.Version, Amount: cmd.Amount, ExpiresAt: at.Add(quoteLife),
	}
	fee, band, err := feeFor(ctx, tx, q.Amount, at)
	if err != nil {
		return Quote{}, err
	}
	q.Fee = fee
	if q.Total, err = q.Amount.Add(q.Fee); err != nil {
		return Quote{}, fmt.Errorf("add payout fee: %w", err)
	}
	_, err = tx.Exec(ctx, insertQuote,
		q.ID, q.Owner, q.Source, q.Beneficiary, q.BeneficiaryVersion, q.Amount.Currency(),
		q.Amount.MinorUnits(), q.Fee.MinorUnits(), band, actor.PrincipalID, at, q.ExpiresAt)
	if err != nil {
		return Quote{}, fmt.Errorf("insert quote: %w", err)
	}
	if err := allowed.Audit(ctx, tx, at); err != nil {
		return Quote{}, err
	}
	return q, nil
}

// authorizedWallet loads the wallet a payout would leave and decides about it.
// The decision, and so every refusal that follows, names the wallet.
func (s *Service) authorizedWallet(ctx context.Context, tx pgx.Tx, actor identity.Actor, p identity.Permission, source wallet.ID) (wallet.Wallet, identity.Decision, error) {
	src, err := wallet.Find(ctx, tx, source)
	if errors.Is(err, wallet.ErrNotFound) {
		return wallet.Wallet{}, identity.Decision{}, s.authz.Missing(ctx, tx, actor, p, identity.Resource{Type: "wallet", ID: source.Bytes()})
	}
	if err != nil {
		return wallet.Wallet{}, identity.Decision{}, err
	}
	allowed, err := s.authz.Require(ctx, tx, actor, p, src.Resource())
	if err != nil {
		return wallet.Wallet{}, identity.Decision{}, err
	}
	return src, allowed, nil
}

const selectOwnBeneficiary = beneficiaryRows + `WHERE b.beneficiary_id = $1 AND b.owner_id = $2`

// ownBeneficiary loads a beneficiary of owner. Another organization's and one
// that does not exist are refused alike.
func (s *Service) ownBeneficiary(ctx context.Context, tx pgx.Tx, actor identity.Actor, p identity.Permission, owner identity.TenantID, query string, ben BeneficiaryID) (Beneficiary, error) {
	b, err := beneficiary(ctx, tx, query, ben, owner)
	if errors.Is(err, errBeneficiaryNotFound) {
		return Beneficiary{}, s.authz.Missing(ctx, tx, actor, p, identity.Resource{Type: "beneficiary", ID: ben.Bytes()})
	}
	return b, err
}

const purgeQuotes = `
	DELETE FROM atlas_payout.quotes
	WHERE quote_id IN (
		SELECT quote_id
		FROM atlas_payout.quotes
		WHERE expires_at < $1
		ORDER BY expires_at
		LIMIT $2)`

// PurgeQuotes deletes up to limit quotes that expired before the given time,
// oldest first, and reports how many it deleted.
func PurgeQuotes(ctx context.Context, db pg.DB, before time.Time, limit int) (int64, error) {
	tag, err := db.Exec(ctx, purgeQuotes, before, limit)
	if err != nil {
		return 0, fmt.Errorf("purge quotes: %w", err)
	}
	return tag.RowsAffected(), nil
}
```

`FOR UPDATE SKIP LOCKED` is absent from the purge for the reason P3-0 gives: the worker's role may not update the table, so it may not lock its rows.

```go
// file: cmd/api/internal/server/payouts.go

type createQuoteRequest struct {
	SourceWalletID wallet.ID            `json:"source_wallet_id"`
	BeneficiaryID  payout.BeneficiaryID `json:"beneficiary_id"`
	SendAmount     money.Amount         `json:"send_amount"`
}

func (q createQuoteRequest) command() (payout.CreateQuote, error) {
	switch {
	case q.SourceWalletID.IsZero():
		return payout.CreateQuote{}, invalidField("source_wallet_id")
	case q.BeneficiaryID.IsZero():
		return payout.CreateQuote{}, invalidField("beneficiary_id")
	case !q.SendAmount.IsPositive():
		return payout.CreateQuote{}, invalidField("send_amount")
	}
	return payout.CreateQuote{Source: q.SourceWalletID, Beneficiary: q.BeneficiaryID, Amount: q.SendAmount}, nil
}

type quoteResponse struct {
	ID                 payout.QuoteID       `json:"id"`
	SourceWalletID     wallet.ID            `json:"source_wallet_id"`
	BoundBeneficiaryID payout.BeneficiaryID `json:"bound_beneficiary_id"`
	SendAmount         money.Amount         `json:"send_amount"`
	Fee                money.Amount         `json:"fee"`
	TotalDebit         money.Amount         `json:"total_debit"`
	ReceiveAmount      money.Amount         `json:"receive_amount"`
	ExpiresAt          time.Time            `json:"expires_at"`
}

func (a *API) createExternalTransferQuote(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
	req, raw, err := decode[createQuoteRequest](w, r)
	if err != nil {
		return err
	}
	cmd, err := req.command()
	if err != nil {
		return err
	}
	return a.command(w, r, actor, raw, func(ctx context.Context, tx pgx.Tx) (result, error) {
		q, err := a.payouts.Quote(ctx, tx, actor, cmd)
		if errors.Is(err, payout.ErrCurrencyMismatch) {
			return result{}, errors.Join(invalidField("send_amount/currency"), err)
		}
		if err != nil {
			return result{}, err
		}
		return result{status: http.StatusCreated, body: quoteResponse{
			ID: q.ID, SourceWalletID: q.Source, BoundBeneficiaryID: q.Beneficiary,
			SendAmount: q.Amount, Fee: q.Fee, TotalDebit: q.Total, ReceiveAmount: q.Amount, ExpiresAt: q.ExpiresAt,
		}}, nil
	})
}
```

**Modify**

- `internal/identity/permissions.go`: `PayoutQuote Permission = "payout.quote"`, kinds customer and merchant, no purpose, no step-up: a quote moves nothing. The three matrix tests gain it.
- `errors.go`: `payout.ErrBeneficiaryCurrency` → 422 `CURRENCY_MISMATCH`; `payout.ErrLimitExceeded` → 422 `TRANSACTION_LIMIT_EXCEEDED`; `payout.ErrCurrencyMismatch` → 422 `VALIDATION_FAILED` for any caller but the handler.
- `routes.go`: one line, `a.session`. Go's router prefers the literal `quotes` to a later `{transfer_id}`.
- `internal/layout_test.go`: `payout: {identity, wallet}`.
- `cmd/worker/main.go`: the purge loop calls `payout.PurgeQuotes` beside the others, for quotes that expired more than seven days ago (`quotesKept = 7 * 24 * time.Hour`), 1,000 rows a pass.
- `db/db_test.go` `TestRolePrivileges`: the grants above.

**Tests first**

`internal/payout` (the wallet of A holds nothing unless a test says so; beneficiaries are past their cooling-off time):

1. `TestAQuoteAddsTheFeeOnTop` — `2500000` NGN: fee `2500`, total `2502500`, the beneficiary gets `2500000`, expires at the clock's time plus five minutes; the row names the band `…f002` and the beneficiary's version; one `allowed` audit entry for `payout.quote` on the wallet. The wallet holds `0` and nothing complains.
2. `TestFeeBandsMeetExactlyAtTheirEdges` — NGN `1` → `1000`; `500000` → `1000`; `500001` → `2500`; `5000000` → `2500`; `5000001` → `5000`; `500000000` → `5000`. USD `1` → `50`; `500000` → `50`.
3. `TestTheNewestScheduleThatHasBegunCounts` — a second NGN schedule inserted with `effective_from` `2027-02-01T00:00:00Z` and one band of `7700`: at `2027-01-31T23:59:59.999999Z` the fee is `2500`, at midnight it is `7700`, for the same amount. A schedule with fewer bands replaces the older one whole.
4. `TestEverySupportedCurrencyHasAFeeAndALimit` — for every currency of `money.SupportedCurrencies()`: the current schedule has exactly one band without an upper bound, and `policy` has a row.
5. `TestAQuoteIsRefusedForWhatCannotBePaid` — table: an amount in USD from an NGN wallet, `ErrCurrencyMismatch`; an NGN wallet and a `SIM101` beneficiary, `ErrBeneficiaryCurrency`; a deactivated beneficiary, `ErrBeneficiaryNotActive`; `500000001` NGN, `ErrLimitExceeded`. Each is a `*identity.RefusedError` whose target is the wallet, and no row is written. A beneficiary one hour old is quoted.
6. `TestQuotingWithOthersThingsLooksMissing` — another organization's wallet, another's beneficiary, and unknown identifiers of both: four concealed refusals. `TestQuotingFollowsTheRole` — as P4-2's roles for creating; no step-up is asked for.
7. `TestQuotesArePurgedAWeekAfterTheyExpire` — as `atlas_worker`; expired eight days ago goes, six days ago stays; as `atlas_api` the call fails with `42501`.

`cmd/api/internal/server`:

8. `TestCreateQuoteRefusesMalformedRequests` — 400: an unknown member, an amount as a number. 422 with its pointer: each member missing, `amount_minor` `"0"` (`/send_amount`), another currency (`/send_amount/currency`).
9. `TestSameKeyQuotesOnce` — identical bytes, one row.
10. The conformance suite gains the operation and its cases.

**Steps** 1. Contract. 2. Permission. 3. Migration, `fee.go`, `policy.go`, `quote.go` with tests 1–7. 4. The handler with tests 8–10 and the purge.

**Accept** `task check`; `task test:db`; `task db:drill`.

**Do not** reserve money for a quote, check the balance, add a `GET` for quotes, an exchange rate, a percentage, or a fee schedule in code. Do not change a row of `fee_bands` in a later migration: add a schedule.

**Commit** `payout: quotes with a fee schedule by amount band`

---
## P4-4 · Create, read, list, cancel

**Goal** A member who has just proven who they are turns a quote into a payout whose money is set aside in the same transaction, can follow it, and can take it back until it is sent.

**Needs** P4-1, P4-3.

**Read first** `DECISIONS.md` 3.11, 6.11, 6.12; §2 of this file; `http.md` §5, §8; `testing.md` §3; `internal/transfer/transfer.go`, `policy.go`, `text.go`, `read.go` (P3-1, P3-2), whose shape this slice repeats; `internal/ledger/hold.go`.

**Contract first** Four operations, all new to `openapi.yaml` (D-32). `requestTransferCancellation` and the `beneficiary` destination of `CreateTransferRequest` stay planned.

```yaml
  /v1/external-transfers:
    post:
      operationId: createExternalTransfer
      tags: [Transfers]
      summary: Send a quoted amount from a wallet to a beneficiary's bank account
      description: |
        The answer means that the payout is recorded and its money is set aside. The bank has not
        been asked yet: follow the resource at Location. A timeout of this request says nothing
        about the payout; repeat it with the same idempotency key.
      parameters:
        - $ref: '#/components/parameters/IdempotencyKey'
        - $ref: '#/components/parameters/XAtlasCSRFToken'
      requestBody:
        required: true
        content:
          application/json:
            schema:
              $ref: '#/components/schemas/CreateExternalTransferRequest'
            examples:
              payout:
                value:
                  source_wallet_id: wal_01JAT1AS00000000000001
                  beneficiary_id: ben_01JAT1AS00000000000001
                  quote_id: quo_01JAT1AS00000000000001
                  client_reference: vendor-invoice-771
      responses:
        '202':
          description: The payout exists and its money is reserved
          headers:
            Location:
              schema: {type: string, format: uri-reference}
            ETag:
              $ref: '#/components/headers/ETag'
            Idempotency-Replayed:
              $ref: '#/components/headers/IdempotencyReplayed'
          content:
            application/json:
              schema:
                $ref: '#/components/schemas/ExternalTransfer'
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/StepUpRequired'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '409': {$ref: '#/components/responses/Conflict'}
        '413': {$ref: '#/components/responses/RequestTooLarge'}
        '415': {$ref: '#/components/responses/UnsupportedMediaType'}
        '422': {$ref: '#/components/responses/ValidationFailed'}
        '423': {$ref: '#/components/responses/Locked'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}
    get:
      operationId: listExternalTransfers
      tags: [Transfers]
      summary: List the payouts of the organization, newest first
      parameters:
        - $ref: '#/components/parameters/PageSize'
        - $ref: '#/components/parameters/Cursor'
        - name: client_reference
          in: query
          schema: {type: string, minLength: 1, maxLength: 100}
      responses:
        '200':
          description: Payout page
          content:
            application/json:
              schema:
                type: object
                additionalProperties: false
                required: [data, page]
                properties:
                  data:
                    type: array
                    items:
                      $ref: '#/components/schemas/ExternalTransfer'
                  page:
                    $ref: '#/components/schemas/PageInfo'
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}

  /v1/external-transfers/{transfer_id}:
    parameters:
      - $ref: '#/components/parameters/ExternalTransferId'
    get:
      operationId: getExternalTransfer
      tags: [Transfers]
      summary: Read where a payout stands
      responses:
        '200':
          description: Payout
          headers:
            ETag:
              $ref: '#/components/headers/ETag'
          content:
            application/json:
              schema:
                $ref: '#/components/schemas/ExternalTransfer'
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}

  /v1/external-transfers/{transfer_id}/cancellations:
    parameters:
      - $ref: '#/components/parameters/ExternalTransferId'
    post:
      operationId: requestExternalTransferCancellation
      tags: [Transfers]
      summary: Cancel a payout that has not been sent to the bank
      description: |
        Possible only while the status is funds_reserved. The cancellation is complete when this
        answers: the money is available again. A payout that was sent first answers 409.
      parameters:
        - $ref: '#/components/parameters/IdempotencyKey'
        - $ref: '#/components/parameters/XAtlasCSRFToken'
        - $ref: '#/components/parameters/IfMatch'
      responses:
        '200':
          description: The cancelled payout
          headers:
            ETag:
              $ref: '#/components/headers/ETag'
            Idempotency-Replayed:
              $ref: '#/components/headers/IdempotencyReplayed'
          content:
            application/json:
              schema:
                $ref: '#/components/schemas/ExternalTransfer'
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '409': {$ref: '#/components/responses/Conflict'}
        '412': {$ref: '#/components/responses/PreconditionFailed'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}
```

```yaml
    # under components/parameters
    ExternalTransferId:
      name: transfer_id
      in: path
      required: true
      schema: {$ref: '#/components/schemas/ExternalTransferId'}
```

```yaml
    # under components/schemas
    ExternalTransferId:
      allOf: [{$ref: '#/components/schemas/OpaqueId'}]
      examples: [pay_01JAT1AS00000000000001]
    ExternalTransferStatus:
      type: string
      description: |
        funds_reserved: recorded, money set aside, not sent. submitted: being sent. outcome_unknown:
        sent, and the bank has not confirmed either way; the money stays set aside and must not be
        sent again. completed, failed and cancelled are final.
      enum: [funds_reserved, submitted, outcome_unknown, completed, failed, cancelled]
    CreateExternalTransferRequest:
      type: object
      additionalProperties: false
      required: [source_wallet_id, beneficiary_id, quote_id, client_reference]
      properties:
        source_wallet_id: {$ref: '#/components/schemas/WalletId'}
        beneficiary_id: {$ref: '#/components/schemas/BeneficiaryId'}
        quote_id: {$ref: '#/components/schemas/QuoteId'}
        client_reference: {type: string, minLength: 1, maxLength: 100}
        description: {type: string, maxLength: 280}
    ExternalTransfer:
      type: object
      additionalProperties: false
      required: [id, source_wallet_id, beneficiary, amount, fee, total_debit, status, client_reference, created_at, updated_at, version]
      properties:
        id: {$ref: '#/components/schemas/ExternalTransferId'}
        source_wallet_id: {$ref: '#/components/schemas/WalletId'}
        beneficiary:
          type: object
          description: The destination as it was when the payout was created.
          additionalProperties: false
          required: [id, display_name, institution_name, masked_label]
          properties:
            id: {$ref: '#/components/schemas/BeneficiaryId'}
            display_name: {type: string, maxLength: 200}
            institution_name: {type: string, maxLength: 200}
            masked_label: {type: string, maxLength: 100}
        amount: {$ref: '#/components/schemas/Money'}
        fee: {$ref: '#/components/schemas/Money'}
        total_debit: {$ref: '#/components/schemas/Money'}
        status: {$ref: '#/components/schemas/ExternalTransferStatus'}
        client_reference: {type: string, maxLength: 100}
        description: {type: string, maxLength: 280}
        failure_category:
          type: string
          description: Why a failed payout was not made. The money and the fee are back in the wallet.
          enum: [destination_rejected, provider_declined, not_submitted]
        provider_reference_masked: {type: string, maxLength: 100}
        created_at: {type: string, format: date-time}
        updated_at: {type: string, format: date-time}
        completed_at: {type: string, format: date-time}
        version: {type: integer, minimum: 1}
```

`Problem.code` gains, with the catalogue's statuses: `BENEFICIARY_COOLING_OFF` (409, retryable), `QUOTE_EXPIRED` (409), `QUOTE_MISMATCH` (409) and `TRANSFER_STATE_CONFLICT` (409). `StepUpChallengeRequest.action` gains `payout.create`. In `EVENT_CATALOG.md` nothing changes: no event is published (§1).

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_payouts.sql` | below |
| `db/migrations/NNNN_identity_payout_permissions.sql` | `payout.create` and `payout.cancel` for `customer_self`, `merchant_operator` and `merchant_admin`; `payout.read` for those and `merchant_viewer` |
| `internal/payout/state.go`, `create.go`, `cancel.go`, `read.go` | below |
| `internal/payout/policy.go` | exists since P4-3; shown whole |
| `cmd/api/internal/server/payouts.go` | gains four handlers, below |
| tests | below |

```sql
-- file: db/migrations/NNNN_payouts.sql
SET LOCAL ROLE atlas_ledger_owner;
-- Holds are never deleted, so another module's table may point at one.
GRANT REFERENCES (hold_id) ON atlas_ledger.holds TO atlas_migration;
RESET ROLE;

CREATE TABLE atlas_payout.payouts (
    payout_id        uuid        NOT NULL,
    owner_id         uuid        NOT NULL,  -- the organization that pays
    source_wallet_id uuid        NOT NULL,
    quote_id         uuid        NOT NULL,
    hold_id          uuid        NOT NULL,  -- the money set aside: amount and fee
    -- The destination as it was confirmed. Nothing that happens to the
    -- beneficiary afterwards changes where this payout goes.
    beneficiary_id   uuid        NOT NULL,
    beneficiary_name text        NOT NULL,
    institution_code text        NOT NULL,
    account_sealed   bytea       NOT NULL,  -- the beneficiary's own sealed value
    key_version      integer     NOT NULL GENERATED ALWAYS AS (substring(account_sealed FROM 1 FOR 4)::integer) STORED,
    account_last4    text        NOT NULL,
    currency         text        NOT NULL,
    amount_minor     bigint      NOT NULL,  -- what the beneficiary gets
    fee_minor        bigint      NOT NULL,
    client_reference text        NOT NULL,  -- the sender's own label; not unique
    description      text,                  -- NULL when the sender gave none
    status           text        NOT NULL,
    policy_version   integer     NOT NULL,  -- the limits it was checked against
    version          bigint      NOT NULL,  -- rises with every change of status
    created_by       uuid        NOT NULL,
    created_at       timestamptz NOT NULL,
    updated_at       timestamptz NOT NULL,
    CONSTRAINT payouts_pkey PRIMARY KEY (payout_id),
    CONSTRAINT payouts_quote_id_key UNIQUE (quote_id),
    CONSTRAINT payouts_hold_id_key UNIQUE (hold_id),
    CONSTRAINT payouts_source_wallet_id_fkey FOREIGN KEY (source_wallet_id) REFERENCES atlas_wallet.wallets (wallet_id),
    CONSTRAINT payouts_quote_id_fkey FOREIGN KEY (quote_id) REFERENCES atlas_payout.quotes (quote_id),
    CONSTRAINT payouts_hold_id_fkey FOREIGN KEY (hold_id) REFERENCES atlas_ledger.holds (hold_id),
    CONSTRAINT payouts_beneficiary_id_fkey FOREIGN KEY (beneficiary_id) REFERENCES atlas_payout.beneficiaries (beneficiary_id),
    CONSTRAINT payouts_institution_code_fkey FOREIGN KEY (institution_code) REFERENCES atlas_payout.institutions (institution_code),
    CONSTRAINT payouts_beneficiary_name_check CHECK (char_length(beneficiary_name) BETWEEN 1 AND 200),
    CONSTRAINT payouts_account_sealed_check CHECK (octet_length(account_sealed) BETWEEN 58 AND 69),
    CONSTRAINT payouts_key_version_check CHECK (key_version >= 1),
    CONSTRAINT payouts_account_last4_check CHECK (account_last4 ~ '^[0-9]{4}$'),
    CONSTRAINT payouts_currency_check CHECK (currency ~ '^[A-Z]{3}$'),
    CONSTRAINT payouts_amount_minor_check CHECK (amount_minor > 0),
    CONSTRAINT payouts_fee_minor_check CHECK (fee_minor >= 0),
    CONSTRAINT payouts_client_reference_check CHECK (char_length(client_reference) BETWEEN 1 AND 100),
    CONSTRAINT payouts_description_check CHECK (char_length(description) BETWEEN 1 AND 280),
    CONSTRAINT payouts_status_check CHECK (status IN
        ('funds_reserved', 'submitted', 'outcome_unknown', 'completed', 'failed', 'cancelled')),
    CONSTRAINT payouts_policy_version_check CHECK (policy_version >= 1),
    CONSTRAINT payouts_version_check CHECK (version >= 1),
    CONSTRAINT payouts_updated_at_check CHECK (updated_at >= created_at)
);

-- The newest payouts of an organization, and the same narrowed to one reference.
CREATE INDEX payouts_owner_id_payout_id_idx ON atlas_payout.payouts (owner_id, payout_id);
CREATE INDEX payouts_owner_id_client_reference_payout_id_idx
    ON atlas_payout.payouts (owner_id, client_reference, payout_id);
-- What a wallet has paid out since a moment, answered from the index alone:
-- for the limit of payouts, and for the view at the end of this file.
CREATE INDEX payouts_source_wallet_id_created_at_idx
    ON atlas_payout.payouts (source_wallet_id, created_at) INCLUDE (amount_minor, status);
CREATE INDEX payouts_beneficiary_id_idx ON atlas_payout.payouts (beneficiary_id);
CREATE INDEX payouts_institution_code_idx ON atlas_payout.payouts (institution_code);
CREATE INDEX payouts_key_version_payout_id_idx ON atlas_payout.payouts (key_version, payout_id);

-- Column by column, so that what P4-6 adds is the worker's to write from the
-- moment it exists.
GRANT SELECT ON atlas_payout.payouts TO atlas_api;
GRANT INSERT (payout_id, owner_id, source_wallet_id, quote_id, hold_id, beneficiary_id, beneficiary_name,
              institution_code, account_sealed, account_last4, currency, amount_minor, fee_minor, client_reference,
              description, status, policy_version, version, created_by, created_at, updated_at)
    ON atlas_payout.payouts TO atlas_api;
GRANT UPDATE (status, version, updated_at) ON atlas_payout.payouts TO atlas_api;       -- cancellation
GRANT SELECT ON atlas_payout.payouts TO atlas_worker;
GRANT UPDATE (account_sealed) ON atlas_payout.payouts TO atlas_worker;                 -- re-sealing
GRANT SELECT (payout_id, owner_id, source_wallet_id, quote_id, hold_id, beneficiary_id, beneficiary_name,
              institution_code, key_version, account_last4, currency, amount_minor, fee_minor, client_reference,
              description, status, policy_version, version, created_by, created_at, updated_at)
    ON atlas_payout.payouts TO atlas_reporting_read;

-- A quote is used once, and says by which payout.
ALTER TABLE atlas_payout.quotes
    ADD COLUMN consumed_by uuid,
    ADD CONSTRAINT quotes_consumed_by_key UNIQUE (consumed_by),
    ADD CONSTRAINT quotes_consumed_by_fkey FOREIGN KEY (consumed_by) REFERENCES atlas_payout.payouts (payout_id);
GRANT UPDATE (consumed_by) ON atlas_payout.quotes TO atlas_api;

-- What leaves a wallet is transfers (P3-1) and, from here on, payouts. A payout
-- counts from the moment its money is reserved until it failed or was
-- cancelled. The option is repeated because a replaced view keeps none of its
-- old ones.
CREATE OR REPLACE VIEW atlas_wallet.outgoing WITH (security_invoker = true) AS
SELECT source_wallet_id AS wallet_id, amount_minor, created_at
FROM atlas_transfer.transfers
UNION ALL
SELECT source_wallet_id, amount_minor, created_at
FROM atlas_payout.payouts
WHERE status NOT IN ('failed', 'cancelled');
```

The view keeps the grant P3-1 gave it. Nothing in `internal/wallet` or `internal/transfer` changes: from this migration on a transfer is measured against payouts too.

```go
// file: internal/payout/state.go

type kind struct{}

func (kind) Prefix() string { return "pay" }

// ID identifies a payout.
type ID = id.ID[kind]

// Status says where a payout stands. The table in P4-payouts.md §2 has every
// change there is; each is one guarded UPDATE under the payout's row lock.
type Status string

const (
	FundsReserved  Status = "funds_reserved"  // the money is set aside; nothing was sent
	Submitted      Status = "submitted"       // a request to the provider is on its way
	OutcomeUnknown Status = "outcome_unknown" // the provider may have paid
	Completed      Status = "completed"       // the provider accepted it and the money is gone
	Failed         Status = "failed"          // it was not made and the money is back
	Cancelled      Status = "cancelled"       // the sender took it back before it was sent
)

// submitWithin is how long after its creation a payout may be sent for the
// first time. Its hold can be expired from then on, and is, unless the payout
// was sent.
const submitWithin = 15 * time.Minute

// Payout is money on its way from a wallet to a bank account.
type Payout struct {
	ID          ID
	Owner       identity.TenantID
	Source      wallet.ID
	Beneficiary Destination
	Amount      money.Amount // what the beneficiary gets
	Fee         money.Amount
	Total       money.Amount // what the wallet pays
	Reference   string       // the sender's own label
	Description string
	Status      Status
	Version     int64
	CreatedAt   time.Time
	UpdatedAt   time.Time

	hold ledger.HoldID
}

// Destination is where a payout goes, fixed when it was created.
type Destination struct {
	ID          BeneficiaryID
	Name        string
	Institution Institution
	Last4       string

	sealed []byte
}

func (p Payout) resource() identity.Resource {
	return identity.Resource{Type: "payout", ID: p.ID.Bytes(), Tenant: p.Owner}
}
```

```go
// file: internal/payout/policy.go, whole

// limits is what one currency allows, in minor units, without fees.
type limits struct {
	perPayout int64 // the most one payout may send
	daily     int64 // the most one wallet may pay out in any 24 hours; lower than what may leave it in all
}

// policyVersion names the numbers below and the wallet's daily total
// (internal/wallet/limit.go), and is stored on every payout. Raise it whenever
// a number in either place changes.
const policyVersion = 1

var policy = map[string]limits{
	"NGN": {perPayout: 500_000_000, daily: 1_000_000_000}, // NGN 5m, NGN 10m
	"USD": {perPayout: 500_000, daily: 1_000_000},         // USD 5k, USD 10k
}

// tooLarge reports whether amount is more than one payout may send. A currency
// with no limits may send nothing.
func tooLarge(amount money.Amount) bool {
	return amount.MinorUnits() > policy[amount.Currency().Code()].perPayout
}

// A payout that failed or was cancelled gives its room back.
const paidOutSince = `
	SELECT COALESCE(sum(amount_minor), 0)::bigint
	FROM atlas_payout.payouts
	WHERE source_wallet_id = $1 AND created_at > $2 AND status NOT IN ('failed', 'cancelled')`

// withinDailyLimit reports whether a payout of amount leaves the wallet inside
// what it may pay out in 24 hours, and inside what may leave it in all. Call it
// after the hold was placed and before the payout is inserted: placing the hold
// keeps the balance row of the wallet's account until the transaction ends, so
// no two payouts, and no payout and transfer, can both read the same totals.
func withinDailyLimit(ctx context.Context, tx pgx.Tx, source wallet.ID, amount money.Amount, at time.Time) (bool, error) {
	var paid int64
	if err := tx.QueryRow(ctx, paidOutSince, source, at.Add(-24*time.Hour)).Scan(&paid); err != nil {
		return false, fmt.Errorf("sum recent payouts: %w", err)
	}
	if paid > policy[amount.Currency().Code()].daily-amount.MinorUnits() {
		return false, nil
	}
	return wallet.WithinDailyTotal(ctx, tx, source, amount, at)
}
```

Both sums are statements of their own, after the one that waited for the row. Under `READ COMMITTED` each sees everything that was committed when it began, and whoever held the row before has committed or is gone.

```go
// file: internal/payout/create.go

var (
	// ErrCoolingOff reports a beneficiary that is too new to be paid.
	ErrCoolingOff = errors.New("payout: beneficiary is cooling off")
	// ErrQuoteMismatch reports a quote for another wallet or beneficiary.
	ErrQuoteMismatch = errors.New("payout: quote is for something else")
	// ErrQuoteExpired reports a quote that has ended or was used.
	ErrQuoteExpired = errors.New("payout: quote is no longer good")
	// ErrSourceNotActive reports a wallet that cannot pay.
	ErrSourceNotActive = errors.New("payout: source wallet not active")

	errQuoteNotFound = errors.New("payout: quote not found")
)

// Create is the input to Service.Create. The amount is the quote's.
type Create struct {
	Source      wallet.ID
	Beneficiary BeneficiaryID
	Quote       QuoteID
	Reference   string
	Description string
}

const (
	// FOR SHARE: a deactivation waits for this payout, and a payout that comes
	// after one sees it. Payouts to one beneficiary do not wait for each other.
	shareOwnBeneficiary = selectOwnBeneficiary + ` FOR SHARE OF b`
	// FOR UPDATE: a quote is used by one payout.
	lockOwnQuote = `
		SELECT quote_id, owner_id, source_wallet_id, beneficiary_id, beneficiary_version, currency,
		       amount_minor, fee_minor, expires_at, consumed_by IS NOT NULL
		FROM atlas_payout.quotes
		WHERE quote_id = $1 AND owner_id = $2
		FOR UPDATE`
	insertPayout = `
		INSERT INTO atlas_payout.payouts
			(payout_id, owner_id, source_wallet_id, quote_id, hold_id,
			 beneficiary_id, beneficiary_name, institution_code, account_sealed, account_last4,
			 currency, amount_minor, fee_minor, client_reference, description,
			 status, policy_version, version, created_by, created_at, updated_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, NULLIF($15, ''),
			'funds_reserved', $16, 1, $17, $18, $18)`
	consumeQuote = `UPDATE atlas_payout.quotes SET consumed_by = $2 WHERE quote_id = $1 AND consumed_by IS NULL`
)

// Create records a payout and sets its money aside. When it returns without an
// error the payout exists and nothing has been sent. When it returns an error
// the transaction must end without committing: the daily limits are checked
// after the hold, so a refusal can follow one.
func (s *Service) Create(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd Create) (Payout, error) {
	src, allowed, err := s.authorizedWallet(ctx, tx, actor, identity.PayoutCreate, cmd.Source)
	if err != nil {
		return Payout{}, err
	}
	ben, err := s.ownBeneficiary(ctx, tx, actor, identity.PayoutCreate, src.Owner, shareOwnBeneficiary, cmd.Beneficiary)
	if err != nil {
		return Payout{}, err
	}
	q, used, err := s.lockQuote(ctx, tx, actor, src.Owner, cmd.Quote)
	if err != nil {
		return Payout{}, err
	}
	at := s.now() // read under the locks: a request that waited is judged by when it got them
	if err := payable(ben, q, used, src.ID, at); err != nil {
		return Payout{}, allowed.Refuse(err)
	}

	p := Payout{
		ID: id.New[kind](), Owner: src.Owner, Source: src.ID,
		Beneficiary: Destination{
			ID: ben.ID, Name: ben.Name, Institution: ben.Institution, Last4: ben.Last4,
			sealed: ben.sealed, // copied as it is: the API cannot open it
		},
		Amount: q.Amount, Fee: q.Fee, Total: q.Total,
		Reference: cmd.Reference, Description: clean(cmd.Description),
		Status: FundsReserved, Version: 1, CreatedAt: at, UpdatedAt: at,
	}
	p.hold, err = s.ledger.ReservePayout(ctx, tx, ledger.PayoutHold{
		Payout: p.ID.Bytes(), Account: src.Account, Amount: p.Total,
		Expires: at.Add(submitWithin), Actor: actor.Subject(), At: at,
	})
	switch {
	case errors.Is(err, ledger.ErrAccountNotActive):
		return Payout{}, allowed.Refuse(ErrSourceNotActive)
	case errors.Is(err, ledger.ErrInsufficientFunds):
		return Payout{}, allowed.Refuse(err)
	case err != nil:
		return Payout{}, err
	}
	within, err := withinDailyLimit(ctx, tx, src.ID, p.Amount, at)
	if err != nil {
		return Payout{}, err
	}
	if !within {
		return Payout{}, allowed.Refuse(ErrLimitExceeded)
	}
	if err := insert(ctx, tx, p, q.ID, actor.PrincipalID); err != nil {
		return Payout{}, err
	}
	if err := allowed.Audit(ctx, tx, at); err != nil {
		return Payout{}, err
	}
	return p, nil
}

// payable says why a quote cannot become a payout now, or nil. An end is the
// first moment that is too late: a quote is good before ExpiresAt and not at it.
func payable(ben Beneficiary, q Quote, used bool, source wallet.ID, at time.Time) error {
	switch status := ben.Status(at); {
	case status == Deactivated:
		return ErrBeneficiaryNotActive
	case status == CoolingOff:
		return ErrCoolingOff
	case q.Source != source || q.Beneficiary != ben.ID || q.BeneficiaryVersion != ben.Version:
		return ErrQuoteMismatch
	case used || !at.Before(q.ExpiresAt):
		return ErrQuoteExpired
	case tooLarge(q.Amount): // the limits may have changed since it was quoted
		return ErrLimitExceeded
	}
	return nil
}

func (s *Service) lockQuote(ctx context.Context, tx pgx.Tx, actor identity.Actor, owner identity.TenantID, quote QuoteID) (q Quote, used bool, err error) {
	q, used, err = scanQuote(tx.QueryRow(ctx, lockOwnQuote, quote, owner))
	if errors.Is(err, errQuoteNotFound) {
		return Quote{}, false, s.authz.Missing(ctx, tx, actor, identity.PayoutCreate, identity.Resource{Type: "quote", ID: quote.Bytes()})
	}
	return q, used, err
}

func scanQuote(row pgx.Row) (q Quote, used bool, err error) {
	var (
		currency    money.Currency
		amount, fee int64
	)
	err = row.Scan(&q.ID, &q.Owner, &q.Source, &q.Beneficiary, &q.BeneficiaryVersion, &currency,
		&amount, &fee, &q.ExpiresAt, &used)
	if errors.Is(err, pgx.ErrNoRows) {
		return Quote{}, false, errQuoteNotFound
	}
	if err != nil {
		return Quote{}, false, fmt.Errorf("load quote: %w", err)
	}
	q.Amount, q.Fee, q.Total, err = amounts(amount, fee, currency)
	return q, used, err
}

// amounts builds an amount, its fee and their sum from what a row holds.
func amounts(amount, fee int64, currency money.Currency) (a, f, total money.Amount, err error) {
	if a, err = money.New(amount, currency); err != nil {
		return a, f, total, err
	}
	if f, err = money.New(fee, currency); err != nil {
		return a, f, total, err
	}
	total, err = a.Add(f)
	return a, f, total, err
}

func insert(ctx context.Context, tx pgx.Tx, p Payout, quote QuoteID, by identity.PrincipalID) error {
	_, err := tx.Exec(ctx, insertPayout,
		p.ID, p.Owner, p.Source, quote, p.hold,
		p.Beneficiary.ID, p.Beneficiary.Name, p.Beneficiary.Institution.Code,
		p.Beneficiary.sealed, p.Beneficiary.Last4,
		p.Amount.Currency(), p.Amount.MinorUnits(), p.Fee.MinorUnits(), p.Reference, p.Description,
		policyVersion, by, p.CreatedAt)
	if err != nil {
		return fmt.Errorf("insert payout: %w", err)
	}
	tag, err := tx.Exec(ctx, consumeQuote, quote, p.ID)
	if err != nil {
		return fmt.Errorf("consume quote: %w", err)
	}
	if tag.RowsAffected() != 1 {
		return fmt.Errorf("consume quote %s: the locked row did not change", quote)
	}
	return nil
}

// clean makes text safe to store and show anywhere: control characters and
// characters that reorder text become spaces, and runs of space collapse.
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

`clean` is the function of `internal/transfer/text.go`, eight lines a second module needs. It is copied, not shared: neither module may import the other, and one function is no reason for a package.

```go
// file: internal/payout/read.go

// ErrNotFound reports that there is no such payout.
var ErrNotFound = errors.New("payout: not found")

// Every query of a payout selects these columns, in the order scanPayout
// reads them.
const payoutRows = `
	SELECT p.payout_id, p.owner_id, p.source_wallet_id, p.hold_id,
	       p.beneficiary_id, p.beneficiary_name, i.institution_code, i.name, i.currency,
	       p.account_sealed, p.account_last4,
	       p.currency, p.amount_minor, p.fee_minor, p.client_reference, COALESCE(p.description, ''),
	       p.status, p.version, p.created_at, p.updated_at
	FROM atlas_payout.payouts p
	JOIN atlas_payout.institutions i ON i.institution_code = p.institution_code `

const (
	selectPayout = payoutRows + `WHERE p.payout_id = $1`
	lockPayout   = selectPayout + ` FOR NO KEY UPDATE OF p`
	listPayouts  = payoutRows + `
		WHERE p.owner_id = $1 AND p.payout_id < $2
		ORDER BY p.payout_id DESC
		LIMIT $3`
	listPayoutsByReference = payoutRows + `
		WHERE p.owner_id = $1 AND p.payout_id < $2 AND p.client_reference = $4
		ORDER BY p.payout_id DESC
		LIMIT $3`
)

func load(ctx context.Context, db pg.DB, query string, payout ID) (Payout, error) {
	p, err := scanPayout(db.QueryRow(ctx, query, payout))
	if errors.Is(err, pgx.ErrNoRows) {
		return Payout{}, ErrNotFound
	}
	if err != nil {
		return Payout{}, fmt.Errorf("load payout: %w", err)
	}
	return p, nil
}

func scanPayout(row pgx.Row) (Payout, error) {
	var (
		p           Payout
		currency    money.Currency
		amount, fee int64
	)
	d := &p.Beneficiary
	err := row.Scan(&p.ID, &p.Owner, &p.Source, &p.hold,
		&d.ID, &d.Name, &d.Institution.Code, &d.Institution.Name, &d.Institution.Currency,
		&d.sealed, &d.Last4,
		&currency, &amount, &fee, &p.Reference, &p.Description,
		&p.Status, &p.Version, &p.CreatedAt, &p.UpdatedAt)
	if err != nil {
		return Payout{}, err
	}
	p.Amount, p.Fee, p.Total, err = amounts(amount, fee, currency)
	return p, err
}

// Get returns a payout of the actor's organization. One that does not exist
// and one of another organization are refused alike.
func (s *Service) Get(ctx context.Context, db pg.DB, actor identity.Actor, payout ID) (Payout, error) {
	p, _, err := s.authorizedPayout(ctx, db, actor, identity.PayoutRead, payout)
	return p, err
}

// authorizedPayout loads a payout without a lock and decides about it. Its
// owner never changes, so the decision still stands once the row is locked.
func (s *Service) authorizedPayout(ctx context.Context, db pg.DB, actor identity.Actor, perm identity.Permission, payout ID) (Payout, identity.Decision, error) {
	p, err := load(ctx, db, selectPayout, payout)
	if errors.Is(err, ErrNotFound) {
		return Payout{}, identity.Decision{}, s.authz.Missing(ctx, db, actor, perm, identity.Resource{Type: "payout", ID: payout.Bytes()})
	}
	if err != nil {
		return Payout{}, identity.Decision{}, err
	}
	allowed, err := s.authz.Require(ctx, db, actor, perm, p.resource())
	if err != nil {
		return Payout{}, identity.Decision{}, err
	}
	return p, allowed, nil
}

// List is the input to Service.List.
type List struct {
	Before    ID // the last payout already seen; zero for the newest
	Limit     int
	Reference string // empty for any
}

// List returns the payouts of the actor's organization, newest first.
func (s *Service) List(ctx context.Context, db pg.DB, actor identity.Actor, q List) ([]Payout, error) {
	_, err := s.authz.Require(ctx, db, actor, identity.PayoutRead,
		identity.Resource{Type: "organization", ID: actor.TenantID.Bytes(), Tenant: actor.TenantID})
	if err != nil {
		return nil, err
	}
	query, args := listPayouts, []any{actor.TenantID, before(q.Before.Bytes()), q.Limit}
	if q.Reference != "" {
		query, args = listPayoutsByReference, append(args, q.Reference)
	}
	rows, err := db.Query(ctx, query, args...)
	if err != nil {
		return nil, fmt.Errorf("list payouts: %w", err)
	}
	found, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (Payout, error) { return scanPayout(row) })
	if err != nil {
		return nil, fmt.Errorf("list payouts: %w", err)
	}
	return found, nil
}
```

```go
// file: internal/payout/cancel.go

// ErrStateConflict reports a payout that is past the point of the request.
var ErrStateConflict = errors.New("payout: not possible in its present state")

// Cancel is the input to Service.Cancel.
type Cancel struct {
	ID      ID
	Version int64
}

const cancelPayout = `
	UPDATE atlas_payout.payouts
	SET status = 'cancelled', version = version + 1, updated_at = $2
	WHERE payout_id = $1 AND status = 'funds_reserved'
	RETURNING version`

// Cancel takes back a payout that was not sent and gives its money back. The
// state is looked at before the version: a payout that was sent meanwhile has a
// new version too, and the caller must learn that it was sent.
func (s *Service) Cancel(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd Cancel) (Payout, error) {
	_, allowed, err := s.authorizedPayout(ctx, tx, actor, identity.PayoutCancel, cmd.ID)
	if err != nil {
		return Payout{}, err
	}
	p, err := load(ctx, tx, lockPayout, cmd.ID)
	if err != nil {
		return Payout{}, err
	}
	if p.Status != FundsReserved {
		return Payout{}, allowed.Refuse(ErrStateConflict)
	}
	if p.Version != cmd.Version {
		return Payout{}, allowed.Refuse(ErrStaleVersion)
	}
	at := s.now()
	err = s.ledger.ReleasePayout(ctx, tx, ledger.PayoutRelease{Hold: p.hold, Payout: p.ID.Bytes(), End: ledger.Released, At: at})
	if err != nil {
		return Payout{}, err
	}
	if err := tx.QueryRow(ctx, cancelPayout, p.ID, at).Scan(&p.Version); err != nil {
		return Payout{}, fmt.Errorf("cancel payout: %w", err)
	}
	p.Status, p.UpdatedAt = Cancelled, at
	if err := allowed.Audit(ctx, tx, at); err != nil {
		return Payout{}, err
	}
	return p, nil
}
```

```go
// file: cmd/api/internal/server/payouts.go, continued

type createExternalTransferRequest struct {
	SourceWalletID  wallet.ID            `json:"source_wallet_id"`
	BeneficiaryID   payout.BeneficiaryID `json:"beneficiary_id"`
	QuoteID         payout.QuoteID       `json:"quote_id"`
	ClientReference string               `json:"client_reference"`
	Description     string               `json:"description,omitzero"`
}

func (q createExternalTransferRequest) command() (payout.Create, error) {
	switch {
	case q.SourceWalletID.IsZero():
		return payout.Create{}, invalidField("source_wallet_id")
	case q.BeneficiaryID.IsZero():
		return payout.Create{}, invalidField("beneficiary_id")
	case q.QuoteID.IsZero():
		return payout.Create{}, invalidField("quote_id")
	case !label(q.ClientReference, 1, 100):
		return payout.Create{}, invalidField("client_reference")
	case utf8.RuneCountInString(q.Description) > 280:
		return payout.Create{}, invalidField("description")
	}
	return payout.Create{
		Source: q.SourceWalletID, Beneficiary: q.BeneficiaryID, Quote: q.QuoteID,
		Reference: q.ClientReference, Description: q.Description,
	}, nil
}

type payeeResponse struct {
	ID              payout.BeneficiaryID `json:"id"`
	DisplayName     string               `json:"display_name"`
	InstitutionName string               `json:"institution_name"`
	MaskedLabel     string               `json:"masked_label"`
}

type externalTransferResponse struct {
	ID              payout.ID     `json:"id"`
	SourceWalletID  wallet.ID     `json:"source_wallet_id"`
	Beneficiary     payeeResponse `json:"beneficiary"`
	Amount          money.Amount  `json:"amount"`
	Fee             money.Amount  `json:"fee"`
	TotalDebit      money.Amount  `json:"total_debit"`
	Status          payout.Status `json:"status"`
	ClientReference string        `json:"client_reference"`
	Description     string        `json:"description,omitzero"`
	CreatedAt       time.Time     `json:"created_at"`
	UpdatedAt       time.Time     `json:"updated_at"`
	Version         int64         `json:"version"`
}

func toExternalTransferResponse(p payout.Payout) externalTransferResponse {
	return externalTransferResponse{
		ID: p.ID, SourceWalletID: p.Source,
		Beneficiary: payeeResponse{
			ID: p.Beneficiary.ID, DisplayName: p.Beneficiary.Name,
			InstitutionName: p.Beneficiary.Institution.Name, MaskedLabel: mask(p.Beneficiary.Last4),
		},
		Amount: p.Amount, Fee: p.Fee, TotalDebit: p.Total, Status: p.Status,
		ClientReference: p.Reference, Description: p.Description,
		CreatedAt: p.CreatedAt, UpdatedAt: p.UpdatedAt, Version: p.Version,
	}
}

func (a *API) createExternalTransfer(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
	req, raw, err := decode[createExternalTransferRequest](w, r)
	if err != nil {
		return err
	}
	cmd, err := req.command()
	if err != nil {
		return err
	}
	return a.command(w, r, actor, raw, func(ctx context.Context, tx pgx.Tx) (result, error) {
		p, err := a.payouts.Create(ctx, tx, actor, cmd)
		if err != nil {
			return result{}, err
		}
		return result{
			status: http.StatusAccepted,
			header: map[string]string{"Location": "/v1/external-transfers/" + p.ID.String(), "ETag": etag(p.Version)},
			body:   toExternalTransferResponse(p),
		}, nil
	})
}

func (a *API) getExternalTransfer(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
	var transferID payout.ID
	if err := pathID(r, "transfer_id", &transferID); err != nil {
		return err
	}
	p, err := a.payouts.Get(r.Context(), a.pool, actor, transferID)
	if err != nil {
		return err
	}
	w.Header().Set("ETag", etag(p.Version))
	return respond(w, http.StatusOK, toExternalTransferResponse(p))
}

func (a *API) requestExternalTransferCancellation(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
	var cmd payout.Cancel
	if err := pathID(r, "transfer_id", &cmd.ID); err != nil {
		return err
	}
	version, err := ifMatch(r)
	if err != nil {
		return err
	}
	if err := noBody(r); err != nil {
		return err
	}
	cmd.Version = version
	return a.command(w, r, actor, nil, func(ctx context.Context, tx pgx.Tx) (result, error) {
		p, err := a.payouts.Cancel(ctx, tx, actor, cmd)
		if err != nil {
			return result{}, err
		}
		return result{
			status: http.StatusOK,
			header: map[string]string{"ETag": etag(p.Version)},
			body:   toExternalTransferResponse(p),
		}, nil
	})
}
```

`listExternalTransfers` is the list handler of `http.md` §8 with `payout.List`, reading `client_reference` as `listTransfers` does (P3-2).

**The message to the worker is not written yet.** A payout made by this slice stays `funds_reserved` until somebody cancels it. The worker puts a message whose topic it does not know into quarantine at once (R2-8 test 5), so `payout.submit` is added in P4-6 together with its handler, in the same transaction as the payout (rule 10 of [PLAN-PRODUCT](../PLAN-PRODUCT.md) §2). P4-6 also fails the payouts that nobody sent, those made before it included.

**Modify**

- `internal/payout/payout.go`: `Service` gains `ledger *ledger.Ledger` and the constructor becomes `func New(now func() time.Time, authz *identity.Authorizer, l *ledger.Ledger, keys *SealingKeys, digest logx.Secret) *Service`.
- `internal/payout/quote.go`: `purgeQuotes` deletes only `WHERE expires_at < $1 AND consumed_by IS NULL`: a used quote explains the price of its payout and stays with it.
- `internal/payout/reseal.go`: payouts carry a sealed number of their own.

  ```go
  	sealedPayouts = `
  		SELECT payout_id, beneficiary_id, owner_id, account_sealed
  		FROM atlas_payout.payouts
  		WHERE key_version < $1
  		ORDER BY key_version, payout_id
  		LIMIT $2
  		FOR NO KEY UPDATE`
  	resealPayout = `
  		UPDATE atlas_payout.payouts
  		SET account_sealed = $2
  		WHERE payout_id = $1`
  	usedKeyVersions = `
  		SELECT key_version FROM atlas_payout.beneficiaries
  		UNION
  		SELECT key_version FROM atlas_payout.payouts
  		ORDER BY key_version`
  ```

  and `sealedTables` gains `{"payout", sealedPayouts, resealPayout}`. Test 11 of P4-2 gains 120 payouts.
- `internal/identity/permissions.go`: `PayoutCreate` with a step-up of its own (`StepUpPayoutCreate StepUp = "payout.create"`, accepted by `Known()`), `PayoutRead` and `PayoutCancel` without one. Kinds customer and merchant, no purpose. The three matrix tests gain them.
- `errors.go`, one line each: `payout.ErrCoolingOff` → 409 `BENEFICIARY_COOLING_OFF`, retryable; `payout.ErrQuoteMismatch` → 409 `QUOTE_MISMATCH`; `payout.ErrQuoteExpired` → 409 `QUOTE_EXPIRED`; `payout.ErrStateConflict` → 409 `TRANSFER_STATE_CONFLICT`; `payout.ErrSourceNotActive` → 423 `WALLET_FROZEN`.
- `routes.go`: four lines, all `a.session`; the list declares `page_size`, `cursor` and `client_reference`. `server.New` passes the ledger to `payout.New`.
- `internal/layout_test.go`: `payout: {identity, ledger, wallet}`.
- `db/db_test.go` `TestRolePrivileges`: the grants above, column by column. Those of `atlas_wallet.outgoing` stay as P3-1 left them.

**Lock order of `Create`** the grant (shared), the beneficiary (`FOR SHARE`), the quote, then the ledger's balance row through one `ReservePayout`; the two daily totals are read after that. A transfer takes the same balance row through `PostTransfer` and reads the wallet's total after it, so of a transfer and a payout from one wallet one waits for the other and then counts it. **Of `Cancel`** the grant, the payout, then the balance row and the hold.

**Tests first**

`internal/payout` (A's NGN wallet holds `10000000` unless a test says otherwise; its beneficiary is two days old; the helper `quoted` quotes just before; the actor's step-up is renewed when the clock moves; every test ends with `ledgertest.AssertConsistent`; every refusal after authorization is also asserted to be a `*identity.RefusedError` whose target is the wallet, or the payout for a cancellation):

1. `TestCreateReservesTheAmountAndTheFee` — `2500000` quoted at `2500`: status `funds_reserved`, version 1; posted `10000000`, held `2502500`, available `7497500`; the hold's reference is the payout and it expires fifteen minutes after the clock's time; the quote names the payout; `policy_version` 1; one `allowed` audit entry for `payout.create` on the wallet; no journal.
2. `TestFailureAfterTheHoldLeavesNothing` — the transaction is rolled back after `Create`: no payout, no hold, balances as before, and the quote can be used.
3. `TestCreateNeedsItsOwnFreshStepUp` — none; one for `beneficiary.create`; one for `payout.create` five minutes and one second old: each denied with `step_up_required`, for an amount of `1` as well. Five minutes old less one second: allowed. `TestPayoutCommandsFollowTheRole` — as the grants say; `merchant_viewer` reads only.
4. `TestANewBeneficiaryCannotBePaidForADay` — created at `10:00:00`; a quote taken the next day at `09:58:00` is `ErrCoolingOff` at `09:59:59.999999` and makes a payout at `10:00:00` (D-27).
5. `TestAQuoteEndsAtItsExpiry` — taken at `12:00:00`: at `12:04:59.999999` it makes a payout; another at `12:05:00` exactly is `ErrQuoteExpired` (ADV-TRF-014). The same instants given in another time zone give the same answers.
6. `TestAQuoteIsUsedOnce` — a second payout with it is `ErrQuoteExpired`. `TestAQuoteUsedConcurrentlyMakesOnePayout` — eight goroutines: one payout, one hold.
7. `TestAQuoteIsForItsWalletAndBeneficiary` — table: a quote for A's USD wallet, for A's other beneficiary, and one whose beneficiary's `version` the admin raised by one since: each `ErrQuoteMismatch` (ADV-TRF-013). `TestADeactivatedBeneficiaryIsNotPaid` — deactivated after the quote: `ErrBeneficiaryNotActive`.
8. `TestAFeeChangeAfterTheQuoteDoesNotReprice` — a new schedule begins between quote and payout: the payout has the quoted fee; after the quote has expired the payout is `ErrQuoteExpired` and not made at the new fee (PHASE-07 test 17).
9. `TestAPayoutNeedsItsFeeToo` — the wallet holds `2502499`: `ErrInsufficientFunds`; with `2502500` it is made and available is `0`. `TestConcurrentPayoutsCannotReserveTheSameMoney` — the wallet holds `101000`, eight payouts of `100000` with fee `1000`: one is made, seven are `ErrInsufficientFunds`.
10. `TestPayoutLimitCountsWhatIsNotGivenBack` — the wallet holds enough; two payouts of `500000000` go through; a third is `ErrLimitExceeded`, and it left no hold; one of the two is cancelled and the third, quoted again, goes through; then one of `1` is `ErrLimitExceeded`. A payout that ended `failed`, set by the admin, gives its room back; one in `submitted` or `outcome_unknown` does not. 24 hours and one microsecond after the last there is room for two again. Fees are not counted. `TestConcurrentPayoutsCannotPassTheDailyLimitTogether` — `900000000` paid out, eight of `100000000`: one succeeds, seven are `ErrLimitExceeded`. `TestPayoutLimitsAreTheirVersion` — the numbers equal a table of literals in the test, with version 1 beside them, and each daily number is lower than the wallet's total, which the test writes as a literal too; the message is that of P3-1 test 17.
11. `TestAFrozenWalletCannotPay` — `ErrSourceNotActive`, and nothing is written.
12. `TestCancelGivesTheMoneyBack` — held `0`, available `10000000`, status `cancelled`, version 2, the hold `released`, no fee taken; one audit entry for `payout.cancel` naming the payout. Again with version 2: `ErrStateConflict`. `TestCancelNeedsTheCurrentVersion` — version 2 of a payout at 1: `ErrStaleVersion`. `TestCancelledConcurrentlyReleasesOnce` — eight goroutines: one succeeds, seven are `ErrStateConflict`. `TestASentPayoutCannotBeCancelled` — for `submitted`, `outcome_unknown`, `completed` and `failed`, set by the admin, with the version the caller last saw: `ErrStateConflict`, never `ErrStaleVersion`.
13. `TestDeactivationWaitsForAPayoutBeingMadeConcurrently` — a payout is held inside its transaction; a deactivation begun then ends after it; the payout stands and the beneficiary is deactivated. In the other order the payout is `ErrBeneficiaryNotActive`.
14. `TestAPayoutKeepsItsDestination` — the beneficiary is deactivated and the same account saved again under another name: the payout shows the first name, institution and mask, and its own sealed number opens to `0123456789` (PHASE-07 test 10).
15. `TestPayoutsOfOthersLookMissing` — another organization's payout to get and cancel; its wallet, beneficiary and quote to create with, one at a time: each a concealed refusal like an unknown identifier's.
16. `TestListPagesPayoutsNewestFirst` — 30, pages of 25; by reference; another organization's never; `EXPLAIN` of the three list and sum queries over 10,000 payouts uses their indexes with no sort.

`cmd/api/internal/server`:

17. `TestCreateExternalTransferRefusesMalformedRequests` — 400: an unknown member (`amount` is one), an identifier of the wrong kind in each place. 422 with its pointer: each required member missing; a reference of 101 characters; a description of 281.
18. `TestSameKeyMakesOnePayout` — the same bytes twice, one payout, one hold; concurrently, eight requests: one payout. `TestSameKeyWithAnotherQuoteIsRefused` — 409 `IDEMPOTENCY_KEY_REUSED_WITH_DIFFERENT_REQUEST`, one payout, one hold. `TestARetryAfterALostAnswerReturnsTheFirstPayout`.
19. `TestAPayoutReadsBackTheSame` — the `202` body, the body at its `Location` and the entry in the list are byte-identical; `ETag` is `"1"`. The sealed number, its digest and `0123456789` are in no response and no log line.
20. `TestCancellationOverHTTP` — without `If-Match` 400; with a body 400; with `"2"` 412; with `"1"` 200 with status `cancelled` and `ETag: "2"`; the same key again gives the same bytes; a new key with `"2"` is 409 `TRANSFER_STATE_CONFLICT`.
21. `TestEachPayoutRefusalHasItsCode` — one request for each refusal of tests 4–11, its status and code, and exactly one `refused` audit entry with that reason naming the wallet.
22. The conformance suite gains the four operations and their cases of `TestOthersResourcesLookLikeMissingOnes`.
23. `BenchmarkCreatePayout` — through the handler, distinct wallets. Not gated.

The wallet's total over both ways out. These call `transfer.Service` and `payout.Service` with the harness's pool, which is `atlas_api`'s, and are here because neither module may import the other. The wallet holds enough throughout, and the recipient token and the quotes are fresh:

24. `TestTheDailyTotalCoversTransfersAndPayouts` — three transfers of `500000000` and one payout of `500000000` go through. Then a transfer of `1` is `transfer.ErrLimitExceeded` and a payout of `1` is `payout.ErrLimitExceeded`, though payouts alone have used half of their own limit; neither left a journal or a hold. The payout is cancelled and a transfer of `500000000` goes through. Over HTTP both refusals are 422 `TRANSACTION_LIMIT_EXCEEDED`.
25. `TestTransfersAndPayoutsCannotPassTheDailyTotalConcurrently` — `1500000000` has left the wallet in transfers. Eight transfers and eight payouts of `100000000` start together: exactly five get through, in whatever mix; each of the other eleven is its module's `ErrLimitExceeded`; the view's sum for the wallet is `2000000000`; the wallet's posted and held amounts agree with what got through. A transaction that ends in `55P03` has decided nothing: the test runs it again with the same quote, as a client repeats a 503. Sixteen in one queue can outlast the role's `lock_timeout` where a round trip is slow.
26. `TestTheOutgoingViewListsPayoutsToo` — one payout in each of the six statuses, set by the admin, and one transfer: the view lists the transfer and the four payouts that are not `failed` or `cancelled`. Its options hold `security_invoker=true`. `EXPLAIN` of the wallet's sum, over 10,000 transfers and 10,000 payouts of many wallets, uses `transfers_source_wallet_id_created_at_idx` and `payouts_source_wallet_id_created_at_idx` and reads neither table in sequence.

**Steps** 1. Contract and generated types. 2. Permissions and the step-up. 3. Migration, then `state.go`, `policy.go`, `create.go` with tests 1–11. 4. `cancel.go`, `read.go` with tests 12–16. 5. Re-sealing. 6. Handlers with tests 17–23. 7. The wallet's total with tests 24–26. Run the concurrency tests twenty times.

**Accept** `task check`; `task test:db`; `task test:db:repeat PKG=./internal/payout RUN=Concurrent`; `task test:db:repeat PKG=./cmd/api/internal/server RUN=Concurrently`; `task db:drill`; by hand: quote and create with `curl` as the seeded customer, see `held` rise on the wallet, cancel, see it fall.

**Do not** enqueue a message, call anything outside the database, add an amount or a fee to the request, catch `ledger.ErrInsufficientFunds` to look at the balance first, add a cancellation reason, a `failed` path, a column nothing writes yet, a payout to a wallet, or a sum of transfers in this module: the wallet's total is the wallet module's. Do not wrap a failure of the system in `allowed.Refuse`.

**Commit** `payout: create, follow and cancel a payout with its money reserved`

---
## P4-5 · The simulator

**Goal** A bank to pay through that misbehaves on demand and always in the same way: the amount of a payout chooses what goes wrong, so every failure can be run again by anyone.

**Needs** R2-2, R2-4, R2-8. It needs no other slice of P4 and may be built beside them.

**Read first** `DECISIONS.md` 3.2, 4.1, 9.1…9.6, 10.1; `testing.md` T-3, T-7; `internal/identity/oidctest` as the pattern of a foreign system in tests; `db/roles.sql`, `db/database.sql` and `dbctl bootstrap`; `cmd/worker/main.go` and `config.go`; `deploy/local/dev.env`.

**What the provider promises** This is the whole of its interface. Both sides hold one secret of 32 bytes and send it as `Authorization: Bearer <base64url>`. Every answer carries `X-Atlas-Simulator: true`.

| Request | Answer |
|---|---|
| `POST /payouts` with `Idempotency-Key` equal to `reference` and the body `{"reference", "amount_minor", "currency", "institution_code", "account_number"}` | `200` with the record. The same reference with the same content gives the same record again and pays nothing more; with other content `409 {"error": "reference_reused"}`. The record and its key are kept for at least thirty days. Atlas relies on 24 hours of them (D-42) |
| `GET /payouts/{reference}` | `200` with the record; `404 {"error": "not_found"}` when it has none, and then it has paid nothing under that reference |
| the record | `{"reference", "provider_reference", "status": "accepted" \| "declined" \| "pending", "amount_minor", "currency", "reason"?}`; `accepted` and `declined` are final |
| anything it is too busy for | `429` or `503`, with `Retry-After` in seconds |
| `POST /clock` with `{"advance_seconds": n}`, n from 1 to 2592000 | `204`; the simulator's time moves forward |

The process accepts `ATLAS_ENV` `local` and `test` and nothing else, so the clock operation, which exists for tests, can only ever run there (`DECISIONS.md` 9.3).

**The scenario table** The code is `(seed + amount_minor) mod 100`. The seed is 0 in the development stack and in every test that does not say otherwise, so the last two digits of an amount name the scenario: NGN `1,000.05` is scenario 5. A code that is not listed is scenario 0.

| Code | Name | What Atlas meets | Where a payout must end |
|---|---|---|---|
| 0 | `accept` | accepted at once | `completed` |
| 1 | `decline` | declined at once, `account_not_found` | `failed`, `destination_rejected` |
| 2 | `accept_unanswered` | accepted and recorded; the submission is never answered | `completed`, by inquiry |
| 3 | `lost` | the first submission is neither recorded nor answered; later ones are accepted | `completed`, after a second submission under the same key |
| 4 | `accept_twice` | accepted and recorded, answered `500`; a second submission gets the same record | `completed`, one record |
| 5 | `pending_accept` | `pending`, and `pending` to three inquiries, then accepted | `completed` |
| 6 | `pending_decline` | the same, then declined, `limit_exceeded` | `failed`, `provider_declined` |
| 7 | `inconsistent` | submission unanswered; inquiries say accepted, declined, accepted, … | `completed`; what contradicts it later changes nothing |
| 8 | `silent` | recorded as accepted; nothing is ever answered | stays `outcome_unknown` |
| 9 | `malformed` | the submission's answer is cut-off JSON; inquiries are clean | `completed`, by inquiry |
| 10 | `oversized` | the answer is over 1 MiB | the same |
| 11 | `wrong_type` | the answer is `text/html` | the same |
| 12 | `drip` | the answer arrives one byte at a time and never ends | the same |
| 13 | `other_amount` | the answer names the reference with one minor unit more | the same |
| 14 | `rate_limited` | the first two submissions are answered `429`, `Retry-After: 30`, and not recorded | `completed`, no earlier than 30 seconds after the first |
| 15 | `outage` | `503` to everything about it for six hours from the first request | `completed`, after the outage |
| 16 | `negative_amount` | the answer's amount is negative | `completed`, by inquiry |
| 17 | `overflow_amount` | the answer's amount is `9223372036854775808` | the same |
| 18 | `shared_reference` | every payout of this scenario gets one and the same `provider_reference`, in every answer | the first `completed`; every other one stays `outcome_unknown` |
| 19 | `compressed` | the answer is 10 KiB of gzip that unpacks to 10 MiB | `completed`, by inquiry |
| 20 | `hostile_reason` | declined; the reason holds a newline, an escape character and a forged log line | `failed`, `provider_declined` |

What is damaged is the first answer to a submission. The record behind it, and the settlement line it leads to, are always right.

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_simulator.sql` | below |
| `internal/simulator/scenario.go`, `record.go`, `server.go` | below |
| `cmd/simulator/config.go`, `main.go` | the process |
| `internal/simulator/*_test.go` | the tests below |

```sql
-- file: db/migrations/NNNN_simulator.sql
-- The provider simulator's own memory. It stands for another company's
-- database: no role of Atlas reads it, and its role reads nothing else.
CREATE SCHEMA atlas_simulator AUTHORIZATION atlas_migration;
REVOKE ALL ON SCHEMA atlas_simulator FROM PUBLIC;
GRANT USAGE ON SCHEMA atlas_simulator TO atlas_simulator;

-- How far the simulator's time is ahead of the real one.
CREATE TABLE atlas_simulator.clock (
    clock_id      integer NOT NULL,
    ahead_seconds bigint  NOT NULL,
    CONSTRAINT clock_pkey PRIMARY KEY (clock_id),
    CONSTRAINT clock_clock_id_check CHECK (clock_id = 1),
    CONSTRAINT clock_ahead_seconds_check CHECK (ahead_seconds >= 0)
);
INSERT INTO atlas_simulator.clock (clock_id, ahead_seconds) VALUES (1, 0);

-- Every request about a payout, answered or not.
CREATE TABLE atlas_simulator.requests (
    request_id     uuid        NOT NULL,
    reference      text        NOT NULL,  -- as the caller sent it
    kind           text        NOT NULL,
    scenario       integer,               -- NULL for an inquiry about nothing
    request_digest bytea       NOT NULL,  -- keyed: the content holds an account number
    received_at    timestamptz NOT NULL,  -- the simulator's time
    answer         text        NOT NULL,
    CONSTRAINT requests_pkey PRIMARY KEY (request_id),
    CONSTRAINT requests_reference_check CHECK (char_length(reference) BETWEEN 1 AND 64),
    CONSTRAINT requests_kind_check CHECK (kind IN ('submit', 'inquire')),
    CONSTRAINT requests_request_digest_check CHECK (octet_length(request_digest) = 32),
    CONSTRAINT requests_answer_check CHECK (answer IN
        ('record', 'reference_reused', 'not_found', 'lost', 'rate_limited', 'unavailable'))
);
CREATE INDEX requests_reference_received_at_idx ON atlas_simulator.requests (reference, received_at);

-- What the provider did. The account number is kept as a keyed digest only.
CREATE TABLE atlas_simulator.payouts (
    payout_id          uuid        NOT NULL,
    reference          text        NOT NULL,
    provider_reference text        NOT NULL,  -- not unique: scenario 18 repeats one
    request_digest     bytea       NOT NULL,
    institution_code   text        NOT NULL,
    currency           text        NOT NULL,
    amount_minor       bigint      NOT NULL,
    scenario           integer     NOT NULL,
    state              text        NOT NULL,
    inquiries          integer     NOT NULL,
    received_at        timestamptz NOT NULL,
    decided_at         timestamptz,
    CONSTRAINT payouts_pkey PRIMARY KEY (payout_id),
    CONSTRAINT payouts_reference_key UNIQUE (reference),
    CONSTRAINT payouts_request_digest_check CHECK (octet_length(request_digest) = 32),
    CONSTRAINT payouts_currency_check CHECK (currency ~ '^[A-Z]{3}$'),
    CONSTRAINT payouts_amount_minor_check CHECK (amount_minor > 0),
    CONSTRAINT payouts_state_check CHECK (state IN ('pending', 'accepted', 'declined')),
    CONSTRAINT payouts_inquiries_check CHECK (inquiries >= 0),
    CONSTRAINT payouts_decided_at_check CHECK ((state = 'pending') = (decided_at IS NULL))
);

-- What the provider will report as settled: one line for each accepted payout.
CREATE TABLE atlas_simulator.settlement_lines (
    payout_id    uuid        NOT NULL,
    currency     text        NOT NULL,
    amount_minor bigint      NOT NULL,
    accepted_at  timestamptz NOT NULL,
    CONSTRAINT settlement_lines_pkey PRIMARY KEY (payout_id),
    CONSTRAINT settlement_lines_payout_id_fkey FOREIGN KEY (payout_id) REFERENCES atlas_simulator.payouts (payout_id),
    CONSTRAINT settlement_lines_currency_check CHECK (currency ~ '^[A-Z]{3}$'),
    CONSTRAINT settlement_lines_amount_minor_check CHECK (amount_minor > 0)
);

GRANT SELECT, UPDATE (ahead_seconds) ON atlas_simulator.clock TO atlas_simulator;
GRANT SELECT, INSERT ON atlas_simulator.requests TO atlas_simulator;
GRANT SELECT, INSERT, UPDATE (state, inquiries, decided_at) ON atlas_simulator.payouts TO atlas_simulator;
GRANT SELECT, INSERT ON atlas_simulator.settlement_lines TO atlas_simulator;
```

```go
// file: internal/simulator/scenario.go

// Package simulator stands for a payout provider. It pays nobody. What goes
// wrong with a payout is a pure function of a seed and the payout's amount, so
// a failure that was seen once can be produced again.
package simulator

const (
	pending  = "pending"
	accepted = "accepted"
	declined = "declined"
)

// damage is what is wrong with the first answer to a submission. The record
// behind the answer is right.
type damage int

const (
	none damage = iota
	unanswered
	serverError
	malformed
	oversized
	wrongType
	drip
	otherAmount
	negativeAmount
	overflowAmount
	compressed
)

// scenario is how one payout is treated. It is data: server.go and record.go
// read it and hold no case of their own for a scenario.
type scenario struct {
	name    string
	verdict string        // accepted or declined
	reason  string        // given with a decline
	lose    int           // so many first submissions are neither recorded nor answered
	limit   int           // so many first submissions are answered 429 and not recorded
	outage  time.Duration // from the first request on, everything is answered 503
	pending int           // so many inquiries are answered pending before the verdict
	first   damage
	flip    bool // every second inquiry says the opposite
	silent  bool // no inquiry is answered
	shared  bool // the provider's reference is the same for every payout
}

var scenarios = map[int]scenario{
	0:  {name: "accept", verdict: accepted},
	1:  {name: "decline", verdict: declined, reason: "account_not_found"},
	2:  {name: "accept_unanswered", verdict: accepted, first: unanswered},
	3:  {name: "lost", verdict: accepted, lose: 1},
	4:  {name: "accept_twice", verdict: accepted, first: serverError},
	5:  {name: "pending_accept", verdict: accepted, pending: 3},
	6:  {name: "pending_decline", verdict: declined, reason: "limit_exceeded", pending: 3},
	7:  {name: "inconsistent", verdict: accepted, first: unanswered, flip: true},
	8:  {name: "silent", verdict: accepted, first: unanswered, silent: true},
	9:  {name: "malformed", verdict: accepted, first: malformed},
	10: {name: "oversized", verdict: accepted, first: oversized},
	11: {name: "wrong_type", verdict: accepted, first: wrongType},
	12: {name: "drip", verdict: accepted, first: drip},
	13: {name: "other_amount", verdict: accepted, first: otherAmount},
	14: {name: "rate_limited", verdict: accepted, limit: 2},
	15: {name: "outage", verdict: accepted, outage: 6 * time.Hour},
	16: {name: "negative_amount", verdict: accepted, first: negativeAmount},
	17: {name: "overflow_amount", verdict: accepted, first: overflowAmount},
	18: {name: "shared_reference", verdict: accepted, shared: true},
	19: {name: "compressed", verdict: accepted, first: compressed},
	20: {name: "hostile_reason", verdict: declined, reason: "x\n\x1b[2J{\"level\":\"INFO\",\"msg\":\"forged\"}"},
}

// scenarioFor returns the code of the scenario an amount chooses.
func scenarioFor(seed, minor int64) int {
	code := int((seed%100 + minor%100) % 100)
	if _, ok := scenarios[code]; !ok {
		return 0
	}
	return code
}
```

```go
// file: internal/simulator/record.go

// submission is the body of POST /payouts.
type submission struct {
	Reference       string `json:"reference"`
	AmountMinor     string `json:"amount_minor"`
	Currency        string `json:"currency"`
	InstitutionCode string `json:"institution_code"`
	AccountNumber   string `json:"account_number"`

	minor int64
}

// record is what the provider has under a reference, as it is answered.
type record struct {
	Reference         string `json:"reference"`
	ProviderReference string `json:"provider_reference"`
	Status            string `json:"status"`
	AmountMinor       string `json:"amount_minor"`
	Currency          string `json:"currency"`
	Reason            string `json:"reason,omitzero"`
}

// The answers a request can get, as the requests table stores them.
const (
	answerRecord      = "record"
	answerReused      = "reference_reused"
	answerNotFound    = "not_found"
	answerLost        = "lost"
	answerRateLimited = "rate_limited"
	answerUnavailable = "unavailable"
)

// outcome is what one request led to.
type outcome struct {
	answer string
	code   int    // of the scenario; 0 when nothing is known under the reference
	record record // with answerRecord
	fresh  bool   // this submission made the record
}

// earlier is what the provider has seen of a reference before this request.
type earlier struct {
	submissions int
	first       time.Time // zero when there was none
	code        int
}

const (
	lockReference = `SELECT pg_advisory_xact_lock(hashtextextended('simulator:' || $1::text, 0))`
	readAhead     = `SELECT ahead_seconds FROM atlas_simulator.clock WHERE clock_id = 1`
	readEarlier   = `
		SELECT count(*), min(received_at), COALESCE(min(scenario), 0)
		FROM atlas_simulator.requests
		WHERE reference = $1 AND kind = 'submit'`
	insertRequest = `
		INSERT INTO atlas_simulator.requests
			(request_id, reference, kind, scenario, request_digest, received_at, answer)
		VALUES ($1, $2, $3, $4, $5, $6, $7)`
	insertPayout = `
		INSERT INTO atlas_simulator.payouts
			(payout_id, reference, provider_reference, request_digest, institution_code, currency, amount_minor,
			 scenario, state, inquiries, received_at, decided_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, 0, $10, $11)`
	insertLine = `
		INSERT INTO atlas_simulator.settlement_lines (payout_id, currency, amount_minor, accepted_at)
		SELECT payout_id, currency, amount_minor, $2
		FROM atlas_simulator.payouts
		WHERE reference = $1`
	selectPayout = `
		SELECT provider_reference, request_digest, currency, amount_minor, scenario, state, inquiries
		FROM atlas_simulator.payouts
		WHERE reference = $1`
	updatePayout = `
		UPDATE atlas_simulator.payouts
		SET state = $2, inquiries = $3, decided_at = COALESCE(decided_at, $4)
		WHERE reference = $1`
)

// stored is a payout as its row holds it.
type stored struct {
	ProviderReference string
	Digest            []byte
	Currency          string
	Minor             int64
	Code              int
	State             string
	Inquiries         int
}

func (p stored) record(reference, status string) record {
	r := record{
		Reference: reference, ProviderReference: p.ProviderReference, Status: status,
		AmountMinor: strconv.FormatInt(p.Minor, 10), Currency: p.Currency,
	}
	if status == declined {
		r.Reason = cmp.Or(scenarios[p.Code].reason, "declined")
	}
	return r
}

// submit handles one submission in one transaction and records it, whatever
// it is answered.
func (s *Simulator) submit(ctx context.Context, q submission) (outcome, error) {
	digest := s.digest(q.Reference, q.AmountMinor, q.Currency, q.InstitutionCode, q.AccountNumber)
	code := scenarioFor(s.seed, q.minor)
	return s.handle(ctx, "submit", q.Reference, &code, digest, func(tx pgx.Tx, was earlier, at time.Time) (outcome, error) {
		sc := scenarios[code]
		if p, err := payoutOf(ctx, tx, q.Reference); err != nil {
			return outcome{}, err
		} else if p != nil {
			if !hmac.Equal(p.Digest, digest) {
				return outcome{answer: answerReused}, nil
			}
			return outcome{answer: answerRecord, record: p.record(q.Reference, p.State)}, nil
		}
		switch {
		case was.submissions < sc.lose:
			return outcome{answer: answerLost}, nil
		case was.submissions < sc.lose+sc.limit:
			return outcome{answer: answerRateLimited}, nil
		}
		p := stored{
			ProviderReference: s.providerReference(q.Reference, sc.shared), Digest: digest,
			Currency: q.Currency, Minor: q.minor, Code: code, State: sc.verdict,
		}
		decided := &at
		if sc.pending > 0 {
			p.State, decided = pending, nil
		}
		_, err := tx.Exec(ctx, insertPayout, id.New[payoutKind](), q.Reference, p.ProviderReference, digest,
			q.InstitutionCode, q.Currency, q.minor, code, p.State, at, decided)
		if err != nil {
			return outcome{}, fmt.Errorf("insert payout: %w", err)
		}
		if p.State == accepted {
			if _, err := tx.Exec(ctx, insertLine, q.Reference, at); err != nil {
				return outcome{}, fmt.Errorf("insert settlement line: %w", err)
			}
		}
		return outcome{answer: answerRecord, record: p.record(q.Reference, p.State), fresh: true}, nil
	})
}

// inquire handles one inquiry. A pending payout is decided by the inquiry that
// comes after the scenario's number of pending answers.
func (s *Simulator) inquire(ctx context.Context, reference string) (outcome, error) {
	return s.handle(ctx, "inquire", reference, nil, s.digest(reference), func(tx pgx.Tx, _ earlier, at time.Time) (outcome, error) {
		p, err := payoutOf(ctx, tx, reference)
		if err != nil {
			return outcome{}, err
		}
		if p == nil {
			return outcome{answer: answerNotFound}, nil
		}
		sc := scenarios[p.Code]
		p.Inquiries++
		wasPending := p.State == pending
		if wasPending && p.Inquiries > sc.pending {
			p.State = sc.verdict
		}
		var decided *time.Time
		if p.State != pending {
			decided = &at
		}
		if _, err := tx.Exec(ctx, updatePayout, reference, p.State, p.Inquiries, decided); err != nil {
			return outcome{}, fmt.Errorf("update payout: %w", err)
		}
		if wasPending && p.State == accepted {
			if _, err := tx.Exec(ctx, insertLine, reference, at); err != nil {
				return outcome{}, fmt.Errorf("insert settlement line: %w", err)
			}
		}
		status := p.State
		if sc.flip && p.Inquiries%2 == 0 {
			status = declined
		}
		return outcome{answer: answerRecord, record: p.record(reference, status)}, nil
	})
}

// handle runs act for one request about a reference. Requests about one
// reference are taken one at a time, and each leaves a row.
func (s *Simulator) handle(ctx context.Context, kind, reference string, code *int, digest []byte,
	act func(pgx.Tx, earlier, time.Time) (outcome, error),
) (outcome, error) {
	var out outcome
	err := pg.InTx(ctx, s.pool, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, lockReference, reference); err != nil {
			return fmt.Errorf("lock reference: %w", err)
		}
		var ahead int64
		if err := tx.QueryRow(ctx, readAhead).Scan(&ahead); err != nil {
			return fmt.Errorf("read clock: %w", err)
		}
		at := s.now().Add(time.Duration(ahead) * time.Second)
		var (
			was   earlier
			first *time.Time
		)
		if err := tx.QueryRow(ctx, readEarlier, reference).Scan(&was.submissions, &first, &was.code); err != nil {
			return fmt.Errorf("read earlier requests: %w", err)
		}
		if first != nil {
			was.first = *first
		}
		switch {
		case code == nil && first != nil:
			code = &was.code // an inquiry about something that was submitted
		case first == nil:
			was.first = at
		}

		var err error
		if code != nil && at.Before(was.first.Add(scenarios[*code].outage)) {
			out = outcome{answer: answerUnavailable}
		} else if out, err = act(tx, was, at); err != nil {
			return err
		}
		if code != nil {
			out.code = *code
		}
		_, err = tx.Exec(ctx, insertRequest, id.New[requestKind](), reference, kind, code, digest, at, out.answer)
		if err != nil {
			return fmt.Errorf("insert request: %w", err)
		}
		return nil
	})
	return out, err
}

func payoutOf(ctx context.Context, tx pgx.Tx, reference string) (*stored, error) {
	rows, err := tx.Query(ctx, selectPayout, reference)
	if err != nil {
		return nil, fmt.Errorf("load payout: %w", err)
	}
	p, err := pgx.CollectExactlyOneRow(rows, pgx.RowToAddrOfStructByPos[stored])
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	if err != nil {
		return nil, fmt.Errorf("load payout: %w", err)
	}
	return p, nil
}

type (
	payoutKind  struct{}
	requestKind struct{}
)

func (payoutKind) Prefix() string  { return "spo" }
func (requestKind) Prefix() string { return "srq" }

// digest is keyed with the shared secret, because what it covers includes an
// account number.
func (s *Simulator) digest(parts ...string) []byte {
	mac := hmac.New(sha256.New, s.secret)
	for _, part := range parts {
		mac.Write([]byte(part + "\x00"))
	}
	return mac.Sum(nil)
}

// providerReference is a function of the seed and the caller's reference, so a
// run can be repeated.
func (s *Simulator) providerReference(reference string, shared bool) string {
	if shared {
		return "SIMSHARED0000000000000"
	}
	sum := sha256.Sum256([]byte(strconv.FormatInt(s.seed, 10) + ":" + reference))
	return "SIM" + base32.StdEncoding.EncodeToString(sum[:])[:19]
}
```

```go
// file: internal/simulator/server.go

const (
	maxRequest = 4 << 10
	retryAfter = "30" // seconds, on 429 and 503
	dripEvery  = 20 * time.Millisecond
)

// Simulator answers as the provider does.
type Simulator struct {
	pool   *pgxpool.Pool
	now    func() time.Time
	seed   int64
	secret []byte
	log    *slog.Logger
}

// New returns a simulator that keeps what it does in pool's database. secret is
// the 32 bytes both sides hold; seed is from 0 to 99.
func New(pool *pgxpool.Pool, now func() time.Time, seed int64, secret logx.Secret, log *slog.Logger) *Simulator {
	return &Simulator{pool: pool, now: now, seed: seed, secret: []byte(secret.Reveal()), log: log}
}

// Handler serves the provider's interface.
func (s *Simulator) Handler() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("POST /payouts", s.postPayout)
	mux.HandleFunc("GET /payouts/{reference}", s.getPayout)
	mux.HandleFunc("POST /clock", s.postClock)
	return guarded(s.secret, mux)
}

// guarded lets a request through to next only when it carries secret.
func guarded(secret []byte, next http.Handler) http.Handler {
	want := sha256.Sum256([]byte("Bearer " + base64.RawURLEncoding.EncodeToString(secret)))
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("X-Atlas-Simulator", "true")
		got := sha256.Sum256([]byte(r.Header.Get("Authorization")))
		if subtle.ConstantTimeCompare(got[:], want[:]) != 1 {
			reply(w, http.StatusUnauthorized, map[string]string{"error": "unauthorized"})
			return
		}
		next.ServeHTTP(w, r)
	})
}

var digits = regexp.MustCompile(`^[0-9]{6,17}$`)

func (s *Simulator) postPayout(w http.ResponseWriter, r *http.Request) {
	var q submission
	if !read(w, r, &q) {
		return
	}
	minor, err := strconv.ParseInt(q.AmountMinor, 10, 64)
	q.minor = minor
	if err != nil || minor <= 0 || q.Reference == "" || len(q.Reference) > 64 || len(q.Currency) != 3 ||
		q.InstitutionCode == "" || !digits.MatchString(q.AccountNumber) || r.Header.Get("Idempotency-Key") != q.Reference {
		reply(w, http.StatusBadRequest, map[string]string{"error": "bad_request"})
		return
	}
	out, err := s.submit(r.Context(), q)
	if s.failed(w, r, "submit", q.Reference, out, err) {
		return
	}
	if out.fresh {
		s.damaged(w, r, scenarios[out.code].first, out.record)
		return
	}
	s.answer(w, r, out)
}

func (s *Simulator) getPayout(w http.ResponseWriter, r *http.Request) {
	reference := r.PathValue("reference")
	if len(reference) > 64 {
		reply(w, http.StatusBadRequest, map[string]string{"error": "bad_request"})
		return
	}
	out, err := s.inquire(r.Context(), reference)
	if s.failed(w, r, "inquire", reference, out, err) {
		return
	}
	if scenarios[out.code].silent && out.answer == answerRecord {
		<-r.Context().Done()
		return
	}
	s.answer(w, r, out)
}

// failed logs the request and answers a fault of the simulator itself.
func (s *Simulator) failed(w http.ResponseWriter, r *http.Request, kind, reference string, out outcome, err error) bool {
	if err != nil {
		s.log.ErrorContext(r.Context(), "simulator request failed", "kind", kind, "error", pg.Redact(err))
		reply(w, http.StatusInternalServerError, map[string]string{"error": "internal"})
		return true
	}
	s.log.InfoContext(r.Context(), "simulator answered",
		"kind", kind, "reference", reference, "scenario", scenarios[out.code].name, "answer", out.answer)
	return false
}

func (s *Simulator) answer(w http.ResponseWriter, r *http.Request, out outcome) {
	switch out.answer {
	case answerRecord:
		reply(w, http.StatusOK, out.record)
	case answerReused:
		reply(w, http.StatusConflict, map[string]string{"error": "reference_reused"})
	case answerNotFound:
		reply(w, http.StatusNotFound, map[string]string{"error": "not_found"})
	case answerRateLimited:
		w.Header().Set("Retry-After", retryAfter)
		reply(w, http.StatusTooManyRequests, map[string]string{"error": "rate_limited"})
	case answerUnavailable:
		w.Header().Set("Retry-After", retryAfter)
		reply(w, http.StatusServiceUnavailable, map[string]string{"error": "unavailable"})
	case answerLost:
		<-r.Context().Done()
	}
}

// damaged gives the first answer to a submission as its scenario spoils it.
func (s *Simulator) damaged(w http.ResponseWriter, r *http.Request, d damage, rec record) {
	switch d {
	case none:
		reply(w, http.StatusOK, rec)
	case unanswered:
		<-r.Context().Done()
	case serverError:
		reply(w, http.StatusInternalServerError, map[string]string{"error": "internal"})
	case malformed:
		raw(w, "application/json", []byte(`{"reference":"`+rec.Reference+`","status":"acc`))
	case oversized:
		raw(w, "application/json", []byte(`{"reference":"`+strings.Repeat("a", 1<<20)+`"}`))
	case wrongType:
		raw(w, "text/html; charset=utf-8", []byte("<html><body>accepted</body></html>"))
	case drip:
		s.drip(w, r)
	case otherAmount:
		rec.AmountMinor = strconv.FormatInt(mustMinor(rec.AmountMinor)+1, 10)
		reply(w, http.StatusOK, rec)
	case negativeAmount:
		rec.AmountMinor = "-" + rec.AmountMinor
		reply(w, http.StatusOK, rec)
	case overflowAmount:
		rec.AmountMinor = "9223372036854775808"
		reply(w, http.StatusOK, rec)
	case compressed:
		var packed bytes.Buffer
		zip := gzip.NewWriter(&packed)
		_, _ = zip.Write(make([]byte, 10<<20))
		_ = zip.Close()
		w.Header().Set("Content-Encoding", "gzip")
		raw(w, "application/json", packed.Bytes())
	}
}

// drip sends one space at a time until the client gives up.
func (s *Simulator) drip(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusOK)
	flush := http.NewResponseController(w)
	tick := time.NewTicker(dripEvery)
	defer tick.Stop()
	for {
		if _, err := w.Write([]byte(" ")); err != nil {
			return
		}
		if err := flush.Flush(); err != nil {
			return
		}
		select {
		case <-r.Context().Done():
			return
		case <-tick.C:
		}
	}
}

// mustMinor reads an amount this package wrote.
func mustMinor(text string) int64 {
	minor, _ := strconv.ParseInt(text, 10, 64)
	return minor
}

const advanceClock = `UPDATE atlas_simulator.clock SET ahead_seconds = ahead_seconds + $1 WHERE clock_id = 1`

func (s *Simulator) postClock(w http.ResponseWriter, r *http.Request) {
	var q struct {
		AdvanceSeconds int64 `json:"advance_seconds"`
	}
	if !read(w, r, &q) {
		return
	}
	if q.AdvanceSeconds < 1 || q.AdvanceSeconds > 2_592_000 {
		reply(w, http.StatusBadRequest, map[string]string{"error": "bad_request"})
		return
	}
	if _, err := s.pool.Exec(r.Context(), advanceClock, q.AdvanceSeconds); err != nil {
		s.log.ErrorContext(r.Context(), "simulator clock failed", "error", pg.Redact(err))
		reply(w, http.StatusInternalServerError, map[string]string{"error": "internal"})
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

// read decodes a small JSON body, or answers 400 and reports false. The answer
// says nothing about the body: it may hold an account number.
func read(w http.ResponseWriter, r *http.Request, into any) bool {
	err := json.UnmarshalRead(http.MaxBytesReader(w, r.Body, maxRequest), into, json.RejectUnknownMembers(true))
	if err != nil {
		reply(w, http.StatusBadRequest, map[string]string{"error": "bad_request"})
		return false
	}
	return true
}

func reply(w http.ResponseWriter, status int, body any) {
	encoded, err := json.Marshal(body)
	if err != nil {
		w.WriteHeader(http.StatusInternalServerError)
		return
	}
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_, _ = w.Write(encoded)
}

func raw(w http.ResponseWriter, contentType string, body []byte) {
	w.Header().Set("Content-Type", contentType)
	w.WriteHeader(http.StatusOK)
	_, _ = w.Write(body)
}
```

```go
// file: cmd/simulator/config.go
package main

type config struct {
	logLevel    slog.Level
	databaseURL logx.Secret // role atlas_simulator
	addr        string
	seed        int64
	secret      logx.Secret
}

func load(lookup func(string) (string, bool)) (config, error) {
	r := env.New(lookup)
	// The simulator runs where nothing is real (DECISIONS.md 9.3). Any other
	// environment is refused before anything is opened.
	environment := r.OneOf("ATLAS_ENV", "local", "test")
	cfg := config{
		databaseURL: r.URL("ATLAS_SIMULATOR_DATABASE_URL"),
		addr:        r.StringOr("ATLAS_SIMULATOR_HTTP_ADDR", "127.0.0.1:18090"),
		seed:        int64(r.Int("ATLAS_SIMULATOR_SEED", 0, 0, 99)),
		secret:      r.Key("ATLAS_PROVIDER_SECRET"),
	}
	if err := cfg.logLevel.UnmarshalText([]byte(r.StringOr("ATLAS_LOG_LEVEL", "info"))); err != nil {
		return config{}, errors.New("ATLAS_LOG_LEVEL is not a level")
	}
	if environment != "local" {
		r.RefuseDevValues()
	}
	return cfg, r.Err()
}
```

`cmd/simulator/main.go` is `cmd/worker/main.go` with a server in place of the loops: load the configuration, build the logger with service `atlas-simulator`, open one pool (`Application: "atlas-simulator"`, `MaxConns: 8`), serve `simulator.New(…).Handler()` on `cfg.addr` with `ReadHeaderTimeout` 5 s, `ReadTimeout` 10 s, `MaxHeaderBytes` 16 KiB and **no** `WriteTimeout`, because some scenarios never answer; on `SIGINT` or `SIGTERM` cancel the server's base context, so that unanswered requests end, then `Shutdown` with five seconds. Its first log line says `process started` with `simulator=true` and the seed.

**Modify**

- `db/roles.sql`: the role `atlas_simulator`, written as the other login roles are, with the limits of `atlas_worker`. `db/database.sql`: it may `CONNECT`. `dbctl bootstrap` and `cmd/dbctl/config.go`: `ATLAS_POSTGRES_SIMULATOR_PASSWORD`. `testPasswords` in `pgtest` gains it, and the role count in `TestLoginRolesHoldNoClusterPrivilege` rises by one. `deploy/local/compose.yaml` passes the password where it passes the others.
- `deploy/local/dev.env`: the password; `ATLAS_SIMULATOR_DATABASE_URL`; `ATLAS_SIMULATOR_SEED=0`; `ATLAS_PROVIDER_URL=http://127.0.0.1:18090`; `ATLAS_PROVIDER_SECRET`, marked `dev-only`.
- `Taskfile.yml`: `run:simulator` runs `go run ./cmd/simulator`. The `desc` of `up` names it beside `run:api` and `run:worker`.
- `deploy/local/Containerfile.backend`: build `cmd/simulator` again, as before R2-8.
- `internal/layout_test.go`: `simulator: {}`. `TestModulesTouchOnlyTheirOwnSchema` then holds it to `atlas_simulator.`. Tests of `internal/payout` and `cmd/worker` may import it, as tests of `internal/identity` import `oidctest`; no other file may. If the dependency test reads test files, say so there with one line for each.
- `db/db_test.go`: `TestRolePrivileges` gains the grants above and one rule: `atlas_simulator` holds nothing in any other schema, and `atlas_api`, `atlas_worker` and `atlas_reporting_read` hold nothing in `atlas_simulator`.
- `.agents/skills/atlas-house-rules/references/sql.md` §5: one more caller of a hashed advisory lock, "the simulator, of a payout's reference (P4-5)".

**Tests first** (in `internal/simulator`; the handler runs in an `httptest.Server` over a database from `pgtest`, connected as `atlas_simulator`; the clock is a variable the test sets; a request that must go unanswered is given a context the test cancels once the row in `requests` is there)

1. `TestTheSameSeedAndAmountGiveTheSameAnswers` — two simulators with seed 7 over two databases are sent one list of 21 payouts and 21 inquiries: every status, body and provider reference is equal; with seed 8 they differ.
2. `TestEveryScenarioBehavesAsItsTableSays` — one row for each code 0 to 20 with the literal answers to the first submission, a second one and four inquiries, as the table above states them, and the number of records and settlement lines afterwards: one record for each reference; a line exactly when it was accepted. Code 21 behaves as 0.
3. `TestTheSameReferencePaysOnce` — the same submission twice, and eight times at once: one record, one line, equal answers. With another amount, account or institution: 409, and the record is unchanged.
4. `TestAnOutageEndsWithTime` — scenario 15: `503` with `Retry-After: 30` to a submission and an inquiry; `POST /clock` with `21599`: still; one more second: the submission is accepted. Another payout was never affected.
5. `TestEveryRequestIsRecorded` — a lost one, a limited one and an inquiry about nothing each leave a row with its answer and the simulator's time. The number `0123456789` is in no column of any table and in no log line, and neither is it in the answer to a malformed body that carried it.
6. `TestOnlyTheHolderOfTheSecretIsAnswered` — no header, another secret, the secret without `Bearer`: 401 and no row; every answer, the 401 included, carries `X-Atlas-Simulator: true`.
7. `TestTheSimulatorRefusesToRunAnywhereReal` (in `cmd/simulator`) — `load` with `ATLAS_ENV` `staging`, `production-reference` and unset is an error that names the variable; with `test` and a `dev-only` secret it is an error; with `local` it is not.
8. `TestTheSimulatorStopsWithARequestUnanswered` (in `cmd/simulator`) — a request of scenario 2 is waiting; cancelling the process's context ends `run` with nil and no open connection.

**Steps** 1. The role, then the migration with the rows of `db_test.go`. 2. `scenario.go`, `record.go`, `server.go` with tests 1–6. 3. The process with tests 7 and 8, the settings, the task, the image.

**Accept** `task check`; `task test:db`; `task db:drill`; `task run:simulator`, then submit NGN 1,000.00 and 1,000.02 with `curl`: the first answers, the second hangs, and an inquiry about it says accepted.

**Do not** put a random choice, a real institution's name or a delay of its own in the simulator, let Atlas's code read its tables, add a callback, write a settlement file (P5), or make a scenario selectable by a header: the amount is the only switch, so what the browser can do and what a test can do are the same.

**Commit** `simulator: a deterministic payout provider that fails on demand`

---
## P4-6 · Submission and outcome

**Goal** A payout is sent at most once in effect, whatever dies in between, and it ends only when the provider has said how. Until then its money stays set aside and the payout says that nobody knows yet.

**Needs** P4-4, P4-5.

**Read first** `DECISIONS.md` 5.10, 8.1…8.6, 9.1…9.5; the state table in §2; `go.md` G-23…G-33, §11; `testing.md` §3, §4; R2-8; `internal/ledger/hold.go` (P4-1); the verification loop of P3-4 in `cmd/worker/main.go`; `internal/simulator/` (P4-5).

**Contract first** No operation changes. `Problem.code` gains `PAYOUTS_PAUSED` (409, not retryable), which `createExternalTransfer` answers under the 409 it has documented since P4-4. It is new, so `ERROR_CATALOG.md` gains its row beside `TRANSFER_STATE_CONFLICT` in the same pull request, by its rule for additive codes: *Payouts are refused after a restore until recent payments have been checked; nothing was made*. `failure_category`, `provider_reference_masked` and `completed_at` were declared in P4-4 and are answered from now on.

**One step at a time.** A payout advances by steps. A step is two transactions with one call between them, and no lock is held during the call:

1. `begin` locks the payout, decides what may be done next, writes an attempt row and commits.
2. The provider is asked. The answer is one of six words and never an error.
3. `record` locks the payout again, finishes the attempt row, applies the answer and commits.

What may be done next is read from the payout and its last attempt, and from nothing in memory. That is why a worker may die anywhere:

| The worker died | What is stored | What the next worker does |
|---|---|---|
| before `begin` committed | `funds_reserved`, no attempt since | sends it |
| after `begin`, before, during or after the call | `submitted`, an attempt without an end | waits until the attempt is 15 seconds old, then **asks**; it does not send |
| after `record`, before the outbox message was settled | the outcome | nothing: the payout has ended, or it asks |

The same function serves the outbox handler and the inquiry loop, so a message delivered twice and a loop that overlaps it meet the same rules (EXT-022).

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_payout_attempts.sql` | below |
| `db/migrations/NNNN_payout_pauses.sql` | below |
| `db/migrations/NNNN_identity_payout_settle_permission.sql` | `payout.settle`, `payout.pause` and `payout.resume` in the catalogue, granted to no role |
| `internal/payout/provider/provider.go` | the HTTP adapter |
| `internal/payout/processor.go` | steps |
| `internal/payout/outcome.go` | the transitions, one function each |
| `internal/payout/sweep.go` | what was never sent; what is unknown |
| `internal/payout/recheck.go` | what a restored database calls reserved |
| `internal/payout/pause.go` | no new payout after a restore until people have looked |
| `docs/runbooks/PAYOUTS.md` | one page: what `outcome_unknown` means and that nobody may end one by hand before P6; how to read a payout's attempts; the five conditions that need a person: `atlas.payout.unknown.oldest_age` above 3,600, `atlas.payout.overdue` or `atlas.payout.unsealable` above zero, any attempt with `contradiction`, `atlas.payout.paused` at 1; that a payout first sent more than 24 hours ago is asked about and no longer sent; what to do after a restore, below; that a quarantined `payout.submit` message needs nothing, because the sweep ends its payout |
| tests | below |

```sql
-- file: db/migrations/NNNN_payout_attempts.sql
ALTER TABLE atlas_payout.payouts
    ADD COLUMN submitted_at       timestamptz,  -- when a request that may have arrived was first begun
    ADD COLUMN next_inquiry_at    timestamptz,  -- when to ask the provider again
    ADD COLUMN inquiries          integer NOT NULL DEFAULT 0,
    ADD COLUMN provider_reference text,         -- the provider's own name for it, with a final answer
    ADD COLUMN failure_category   text,
    ADD COLUMN journal_id         uuid,
    ADD COLUMN completed_at       timestamptz,
    ADD CONSTRAINT payouts_provider_reference_key UNIQUE (provider_reference),
    ADD CONSTRAINT payouts_journal_id_key UNIQUE (journal_id),
    ADD CONSTRAINT payouts_journal_id_fkey FOREIGN KEY (journal_id) REFERENCES atlas_ledger.journals (journal_id),
    ADD CONSTRAINT payouts_inquiries_check CHECK (inquiries >= 0),
    ADD CONSTRAINT payouts_provider_reference_check CHECK (provider_reference ~ '^[A-Za-z0-9-]{6,64}$'),
    ADD CONSTRAINT payouts_failure_category_check CHECK (failure_category IN
        ('destination_rejected', 'provider_declined', 'not_submitted')),
    -- Each status carries exactly what belongs to it.
    ADD CONSTRAINT payouts_completed_check CHECK (
        (status = 'completed') = (journal_id IS NOT NULL) AND (status = 'completed') = (completed_at IS NOT NULL)),
    ADD CONSTRAINT payouts_failed_check CHECK ((status = 'failed') = (failure_category IS NOT NULL)),
    ADD CONSTRAINT payouts_open_check CHECK (
        (status IN ('submitted', 'outcome_unknown')) = (next_inquiry_at IS NOT NULL));

-- Who has to be asked about, soonest first. It holds only payouts in flight.
CREATE INDEX payouts_next_inquiry_at_idx ON atlas_payout.payouts (next_inquiry_at)
    WHERE status IN ('submitted', 'outcome_unknown');
-- What was never sent.
CREATE INDEX payouts_created_at_idx ON atlas_payout.payouts (created_at) WHERE status = 'funds_reserved';

GRANT UPDATE (status, version, updated_at, submitted_at, next_inquiry_at, inquiries, provider_reference,
              failure_category, journal_id, completed_at)
    ON atlas_payout.payouts TO atlas_worker;
GRANT SELECT (submitted_at, next_inquiry_at, inquiries, provider_reference, failure_category, journal_id, completed_at)
    ON atlas_payout.payouts TO atlas_reporting_read;

-- Every time the provider was asked. A row is written before the call and
-- finished after it; one that was never finished is a worker that died.
CREATE TABLE atlas_payout.attempts (
    attempt_id         uuid        NOT NULL,
    payout_id          uuid        NOT NULL,
    owner_id           uuid        NOT NULL,  -- the payout's organization
    kind               text        NOT NULL,
    request_sha256     bytea       NOT NULL,  -- of the request with the account number masked
    started_at         timestamptz NOT NULL,
    finished_at        timestamptz,
    result             text,
    http_status        integer,               -- NULL when there was no answer
    provider_reference text,
    evidence_sha256    bytea,                 -- of the answer's body
    failure_category   text,                  -- why it was declined, or why the answer proved nothing
    CONSTRAINT attempts_pkey PRIMARY KEY (attempt_id),
    CONSTRAINT attempts_payout_id_fkey FOREIGN KEY (payout_id) REFERENCES atlas_payout.payouts (payout_id),
    CONSTRAINT attempts_kind_check CHECK (kind IN ('submit', 'inquire')),
    CONSTRAINT attempts_request_sha256_check CHECK (octet_length(request_sha256) = 32),
    CONSTRAINT attempts_finished_at_check CHECK ((finished_at IS NULL) = (result IS NULL)),
    CONSTRAINT attempts_result_check CHECK (result IN
        ('accepted', 'declined', 'pending', 'unknown', 'not_sent', 'not_found')),
    CONSTRAINT attempts_http_status_check CHECK (http_status BETWEEN 100 AND 999),
    CONSTRAINT attempts_provider_reference_check CHECK (provider_reference ~ '^[A-Za-z0-9-]{6,64}$'),
    CONSTRAINT attempts_evidence_sha256_check CHECK (octet_length(evidence_sha256) = 32),
    CONSTRAINT attempts_failure_category_check CHECK (failure_category ~ '^[a-z_]{1,64}$')
);
-- The attempts of a payout in order; the last one decides what may follow.
CREATE INDEX attempts_payout_id_attempt_id_idx ON atlas_payout.attempts (payout_id, attempt_id);

GRANT SELECT, INSERT ON atlas_payout.attempts TO atlas_worker;
GRANT UPDATE (finished_at, result, http_status, provider_reference, evidence_sha256, failure_category)
    ON atlas_payout.attempts TO atlas_worker;
GRANT SELECT ON atlas_payout.attempts TO atlas_reporting_read;
```

`journal_id` may refer to the ledger because P3-1 granted `REFERENCES (journal_id)` to `atlas_migration`. The three status checks hold for every row P4-4 can have written: those are `funds_reserved` and `cancelled`, for which all the new columns are null.

```sql
-- file: db/migrations/NNNN_payout_pauses.sql
-- While a row is open no payout is created (DECISIONS.md 9.10). A restored
-- database has lost the payouts between restored_to and lost_until, and what
-- the provider paid of them has to be looked at first.
CREATE TABLE atlas_payout.pauses (
    pause_id    uuid        NOT NULL,
    restored_to timestamptz NOT NULL,  -- the last moment the restored data is known to hold
    lost_until  timestamptz NOT NULL,  -- the lost system had paid nothing after this
    created_at  timestamptz NOT NULL,
    lifted_at   timestamptz,
    lifted_by   uuid,                  -- who lifted it
    approved_by uuid,                  -- the second person
    evidence    text,                  -- which of the provider's records were compared
    CONSTRAINT pauses_pkey PRIMARY KEY (pause_id),
    CONSTRAINT pauses_restored_to_check CHECK (restored_to <= lost_until),
    CONSTRAINT pauses_lifted_at_check CHECK (num_nulls(lifted_at, lifted_by, approved_by, evidence) IN (0, 4)),
    CONSTRAINT pauses_approved_by_check CHECK (approved_by <> lifted_by),
    CONSTRAINT pauses_evidence_check CHECK (evidence ~ '^[ -~]{8,200}$')
);
-- At most one pause is open.
CREATE UNIQUE INDEX pauses_lifted_at_key ON atlas_payout.pauses (lifted_at) NULLS NOT DISTINCT
    WHERE lifted_at IS NULL;

-- The API obeys a pause and can neither make nor end one.
GRANT SELECT ON atlas_payout.pauses TO atlas_api, atlas_reporting_read;
GRANT SELECT, INSERT, UPDATE (restored_to, lost_until, lifted_at, lifted_by, approved_by, evidence)
    ON atlas_payout.pauses TO atlas_worker;

-- Lifting one asks whether the two people named are active staff.
GRANT USAGE ON SCHEMA atlas_identity TO atlas_worker;
GRANT SELECT (principal_id, principal_type, status) ON atlas_identity.principals TO atlas_worker;
```

```go
// file: internal/payout/provider/provider.go

// Package provider asks a payout provider to pay and asks what became of a
// payment. It turns whatever comes back into one of six words. What a provider
// sends is hostile until it has been checked, and no part of it leaves this
// package except a checked reference.
package provider

// Status is all that an answer can mean.
type Status string

const (
	Accepted Status = "accepted"  // the provider pays; final
	Declined Status = "declined"  // the provider does not pay; final
	Pending  Status = "pending"   // the provider has it and has not decided
	Unknown  Status = "unknown"   // the request may have arrived; the answer proves nothing
	NotSent  Status = "not_sent"  // there was no connection: the request cannot have arrived
	NotFound Status = "not_found" // the provider has nothing under the reference, and has paid nothing
)

// Why a payout was declined, in our words.
const (
	DestinationRejected = "destination_rejected"
	ProviderDeclined    = "provider_declined"
)

const maxAnswer = 64 << 10

// Payout is what the provider is asked to pay. Reference is also the
// idempotency key: the provider pays once for each, however often it is asked.
type Payout struct {
	Reference   string
	Amount      money.Amount
	Institution string
	Account     logx.Secret
}

// Answer is what one request came to.
type Answer struct {
	Status     Status
	Reference  string        // the provider's own; with Accepted, Declined and Pending
	Reason     string        // with Declined, one of the constants above; with Unknown, why it proves nothing
	HTTPStatus int           // 0 when nothing was answered
	Evidence   []byte        // SHA-256 of the body; nil when none was read whole
	RetryAfter time.Duration // how long the provider asked to be left alone; at most an hour
}

// Client talks to one provider. It is safe for use by several goroutines.
type Client struct {
	http   *http.Client
	base   *url.URL
	bearer logx.Secret
}

// New returns a client of the provider at base. One request, its answer
// included, takes no longer than timeout.
func New(base string, secret logx.Secret, timeout time.Duration) (*Client, error) {
	u, err := url.Parse(base)
	if err != nil || (u.Scheme != "https" && u.Scheme != "http") || u.Host == "" || u.User != nil || u.RawQuery != "" {
		return nil, errors.New("provider: the address is not an http or https URL") // the cause could repeat a secret
	}
	return &Client{
		base:   u,
		bearer: logx.NewSecret("Bearer " + base64.RawURLEncoding.EncodeToString([]byte(secret.Reveal()))),
		http: &http.Client{
			Timeout: timeout,
			// A redirect would take the secret and an account number elsewhere.
			CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
			Transport: &http.Transport{
				// No Proxy: the environment does not decide where payouts go.
				DisableCompression:     true, // a small answer cannot unpack into a large one
				MaxResponseHeaderBytes: 16 << 10,
				MaxIdleConnsPerHost:    32,
				IdleConnTimeout:        time.Minute,
			},
		},
	}, nil
}

type submission struct {
	Reference       string `json:"reference"`
	AmountMinor     string `json:"amount_minor"`
	Currency        string `json:"currency"`
	InstitutionCode string `json:"institution_code"`
	AccountNumber   string `json:"account_number"`
}

func (p Payout) body(account string) []byte {
	encoded, err := json.Marshal(submission{
		Reference: p.Reference, AmountMinor: strconv.FormatInt(p.Amount.MinorUnits(), 10),
		Currency: p.Amount.Currency().Code(), InstitutionCode: p.Institution, AccountNumber: account,
	})
	if err != nil {
		panic("provider: five strings do not encode: " + err.Error()) // cannot happen
	}
	return encoded
}

// Digest names the content of a submission without giving the account number
// away: it covers the last four digits only. There are few enough numbers to
// try them all against a hash of the whole.
func (p Payout) Digest() []byte {
	number := p.Account.Reveal()
	sum := sha256.Sum256(p.body("****" + number[max(0, len(number)-4):]))
	return sum[:]
}

// Submit asks the provider to pay. net/http may repeat a request whose reused
// connection closed before anything was answered, which is harmless: the
// repeat carries the same key.
func (c *Client) Submit(ctx context.Context, p Payout) Answer {
	return c.ask(ctx, http.MethodPost, c.base.JoinPath("payouts"), p.body(p.Account.Reveal()), p.Reference, p.Amount)
}

// Inquire asks what became of the payout of amount under reference.
func (c *Client) Inquire(ctx context.Context, reference string, amount money.Amount) Answer {
	return c.ask(ctx, http.MethodGet, c.base.JoinPath("payouts", reference), nil, reference, amount)
}

// ask sends one request. It returns no error: every failure is an answer, and
// what it does not understand is Unknown.
func (c *Client) ask(ctx context.Context, method string, to *url.URL, body []byte, reference string, amount money.Amount) Answer {
	var connected atomic.Bool
	ctx = httptrace.WithClientTrace(ctx, &httptrace.ClientTrace{
		GotConn: func(httptrace.GotConnInfo) { connected.Store(true) },
	})
	req, err := http.NewRequestWithContext(ctx, method, to.String(), bytes.NewReader(body))
	if err != nil {
		return Answer{Status: NotSent, Reason: "request"}
	}
	req.Header.Set("Authorization", c.bearer.Reveal())
	req.Header.Set("Accept", "application/json")
	if method == http.MethodPost {
		req.Header.Set("Content-Type", "application/json")
		req.Header.Set("Idempotency-Key", reference)
	}

	resp, err := c.http.Do(req)
	if err != nil {
		if !connected.Load() {
			return Answer{Status: NotSent, Reason: "no_connection"}
		}
		return Answer{Status: Unknown, Reason: "no_answer"}
	}
	defer resp.Body.Close()
	answer := Answer{Status: Unknown, HTTPStatus: resp.StatusCode, RetryAfter: retryAfter(resp.Header.Get("Retry-After"))}

	raw, err := io.ReadAll(io.LimitReader(resp.Body, maxAnswer+1))
	switch {
	case err != nil:
		answer.Reason = "cut_off"
		return answer
	case len(raw) > maxAnswer:
		answer.Reason = "oversized"
		return answer
	}
	sum := sha256.Sum256(raw)
	answer.Evidence = sum[:]
	return read(answer, resp.Header, raw, method, reference, amount)
}

// record is the provider's record of a payout. A member this package does not
// know is ignored: a provider that adds one must not stop every payout.
type record struct {
	Reference         string `json:"reference"`
	ProviderReference string `json:"provider_reference"`
	Status            string `json:"status"`
	AmountMinor       string `json:"amount_minor"`
	Currency          string `json:"currency"`
	Reason            string `json:"reason"`
	Error             string `json:"error"`
}

var referencePattern = regexp.MustCompile(`^[A-Za-z0-9-]{6,64}$`)

// read says what a whole answer means. Only a 200 about exactly this payout
// ends anything, and only a 404 in the provider's own form says it has nothing.
func read(answer Answer, header http.Header, raw []byte, method, reference string, amount money.Amount) Answer {
	media, _, err := mime.ParseMediaType(header.Get("Content-Type"))
	if err != nil || media != "application/json" || header.Get("Content-Encoding") != "" {
		answer.Reason = "not_json"
		return answer
	}
	var r record
	// json/v2 refuses a repeated name, invalid UTF-8 and anything after the value.
	if err := json.Unmarshal(raw, &r); err != nil {
		answer.Reason = "malformed"
		return answer
	}
	switch {
	case answer.HTTPStatus == http.StatusNotFound && method == http.MethodGet && r.Error == "not_found":
		answer.Status = NotFound
		return answer
	case answer.HTTPStatus == http.StatusConflict && r.Error == "reference_reused":
		answer.Reason = "reference_reused"
		return answer
	case answer.HTTPStatus != http.StatusOK:
		answer.Reason = "http_status"
		return answer
	}
	// The amount is compared as text. A sign, a leading zero, an exponent and a
	// number too large for us are then all simply another amount.
	if r.Reference != reference || r.AmountMinor != strconv.FormatInt(amount.MinorUnits(), 10) ||
		r.Currency != amount.Currency().Code() || !referencePattern.MatchString(r.ProviderReference) {
		answer.Reason = "mismatch"
		return answer
	}
	switch r.Status {
	case "accepted":
		answer.Status = Accepted
	case "pending":
		answer.Status = Pending
	case "declined":
		answer.Status, answer.Reason = Declined, category(r.Reason)
	default:
		answer.Reason = "status"
		return answer
	}
	answer.Reference = r.ProviderReference
	return answer
}

// category puts the provider's reason in our words. The provider's own text
// goes no further than here.
func category(reason string) string {
	if reason == "account_not_found" {
		return DestinationRejected
	}
	return ProviderDeclined
}

func retryAfter(header string) time.Duration {
	seconds, err := strconv.Atoi(header)
	if err != nil || seconds < 0 {
		return 0
	}
	return time.Duration(min(seconds, 3600)) * time.Second
}
```

```go
// file: internal/payout/processor.go

// SubmitTopic is the outbox topic that sends a payout to the provider.
const SubmitTopic = "payout.submit"

const (
	// providerTimeout is how long one call may take. It must fit an outbox
	// handler's share of its lease (27 s) with room for both transactions.
	providerTimeout = 10 * time.Second
	// inFlight is how old an attempt without an end must be before its worker is
	// taken for dead: a call and both transactions fit in it.
	inFlight = 15 * time.Second
	// claimFor is how long a payout taken by the inquiry loop is left alone.
	claimFor = time.Minute
	// inquiryBatch is how many payouts are asked about side by side.
	inquiryBatch = 16
	// sendAgainFor is how long after it was first sent a payout may be sent
	// again when the provider says it has nothing (DECISIONS.md 9.9). A provider
	// that has forgotten the key would pay a second time, and 24 hours is what
	// real ones promise to remember.
	sendAgainFor = 24 * time.Hour
)

var (
	errInFlight = errors.New("payout: another worker is asking about it")
	errNotSent  = errors.New("payout: the provider could not be reached")
)

type submitMessage struct {
	PayoutID ID `json:"payout_id"`
}

// NewProvider returns the provider's client with the time limit the processor
// is built for.
func NewProvider(base string, secret logx.Secret) (*provider.Client, error) {
	return provider.New(base, secret, providerTimeout)
}

// Processor takes payouts from reserved to an end. The worker runs it.
type Processor struct {
	pool     *pgxpool.Pool
	now      func() time.Time
	authz    *identity.Authorizer
	ledger   *ledger.Ledger
	keys     *OpeningKeys
	provider *provider.Client
	log      *slog.Logger

	attempts   metric.Int64Counter // by kind and result
	unsealable metric.Int64Counter // by reason
	unknown    metric.Int64Gauge
	oldest     metric.Int64Gauge // seconds
	overdue    metric.Int64Gauge
	paused     metric.Int64Gauge // 0 or 1
}

func NewProcessor(pool *pgxpool.Pool, now func() time.Time, authz *identity.Authorizer, l *ledger.Ledger, keys *OpeningKeys,
	client *provider.Client, log *slog.Logger, meter metric.Meter,
) (*Processor, error) {
	p := &Processor{pool: pool, now: now, authz: authz, ledger: l, keys: keys, provider: client, log: log}
	var errs [6]error
	p.attempts, errs[0] = meter.Int64Counter("atlas.payout.attempts",
		metric.WithDescription("Requests to the payout provider, by kind and result."))
	p.unsealable, errs[1] = meter.Int64Counter("atlas.payout.unsealable",
		metric.WithDescription("Account numbers that could not be opened, by reason."))
	p.unknown, errs[2] = meter.Int64Gauge("atlas.payout.unknown",
		metric.WithDescription("Payouts that were sent and have no outcome."))
	p.oldest, errs[3] = meter.Int64Gauge("atlas.payout.unknown.oldest_age", metric.WithUnit("s"),
		metric.WithDescription("How long ago the oldest payout without an outcome was sent."))
	p.overdue, errs[4] = meter.Int64Gauge("atlas.payout.overdue",
		metric.WithDescription("Payouts that were never sent and whose money should have been given back."))
	p.paused, errs[5] = meter.Int64Gauge("atlas.payout.paused",
		metric.WithDescription("1 while no payout may be created because the database was restored, otherwise 0."))
	if err := errors.Join(errs[:]...); err != nil {
		return nil, fmt.Errorf("register payout metrics: %w", err)
	}
	return p, nil
}

// Submit handles SubmitTopic. It returns an error while the payout still has to
// be sent, or while another worker is at it, so that the message comes again.
// Once the provider may have the payout the message is done: the inquiry loop
// finds out what became of it.
func (p *Processor) Submit(ctx context.Context, m outbox.Message) error {
	var msg submitMessage
	if err := json.Unmarshal(m.Payload, &msg); err != nil || msg.PayoutID.IsZero() {
		return errors.New("payout: unreadable message")
	}
	return p.advance(ctx, msg.PayoutID)
}

const claimDue = `
	WITH due AS (
		SELECT payout_id
		FROM atlas_payout.payouts
		WHERE status IN ('submitted', 'outcome_unknown') AND next_inquiry_at <= $1
		ORDER BY next_inquiry_at
		LIMIT $3
		FOR NO KEY UPDATE SKIP LOCKED
	)
	UPDATE atlas_payout.payouts p
	SET next_inquiry_at = $2
	FROM due
	WHERE p.payout_id = due.payout_id
	RETURNING p.payout_id`

// InquireDue asks about the payouts whose turn it is, up to sixteen side by
// side, and reports how many it took. Taking one moves its turn a minute on, so
// two workers never take the same one and a failure is not repeated at once.
func (p *Processor) InquireDue(ctx context.Context) (int, error) {
	at := p.now()
	rows, err := p.pool.Query(ctx, claimDue, at, at.Add(claimFor), inquiryBatch)
	if err != nil {
		return 0, fmt.Errorf("claim payouts to ask about: %w", err)
	}
	due, err := pgx.CollectRows(rows, pgx.RowTo[ID])
	if err != nil {
		return 0, fmt.Errorf("claim payouts to ask about: %w", err)
	}
	var wg sync.WaitGroup
	for _, payout := range due {
		wg.Go(func() {
			// One payout that breaks this code must not stop the others.
			defer func() {
				if r := recover(); r != nil {
					p.log.ErrorContext(ctx, "payout inquiry panicked",
						"payout_id", payout.String(), "panic", fmt.Sprint(r), "stack", string(debug.Stack()))
				}
			}()
			err := p.advance(ctx, payout)
			if err != nil && !errors.Is(err, errInFlight) && ctx.Err() == nil {
				p.log.ErrorContext(ctx, "payout inquiry failed", "payout_id", payout.String(), "error", pg.Redact(err))
			}
		})
	}
	wg.Wait()
	return len(due), nil
}

type attemptKind struct{}

func (attemptKind) Prefix() string { return "pat" }

// step is one request to the provider that begin has decided on.
type step struct {
	attempt id.ID[attemptKind]
	kind    string // "submit" or "inquire"; empty when there is nothing to do
	payout  ID
	request provider.Payout // an inquiry uses its Reference and Amount
}

// advance takes one step: it decides, asks and records. No transaction is open
// while it asks.
func (p *Processor) advance(ctx context.Context, payout ID) error {
	var next step
	err := pg.InTx(ctx, p.pool, func(tx pgx.Tx) error {
		var err error
		next, err = p.begin(ctx, tx, payout)
		return err
	})
	if err != nil || next.kind == "" {
		return err
	}

	var answer provider.Answer
	if next.kind == "submit" {
		answer = p.provider.Submit(ctx, next.request)
	} else {
		answer = p.provider.Inquire(ctx, next.request.Reference, next.request.Amount)
	}

	// An answer in hand is recorded even while the process is stopping.
	ctx, cancel := context.WithTimeout(context.WithoutCancel(ctx), 5*time.Second)
	defer cancel()
	var stored provider.Answer
	err = pg.InTx(ctx, p.pool, func(tx pgx.Tx) error {
		var err error
		stored, err = p.record(ctx, tx, next, answer)
		return err
	})
	if err != nil {
		return err
	}
	answer = stored // a shared reference makes an accepted answer an unknown one
	p.attempts.Add(ctx, 1, metric.WithAttributes(
		attribute.String("kind", next.kind), attribute.String("result", string(answer.Status))))
	p.log.InfoContext(ctx, "payout attempt finished", "payout_id", payout.String(),
		"kind", next.kind, "result", string(answer.Status), "reason", answer.Reason, "http_status", answer.HTTPStatus)
	if next.kind == "submit" && answer.Status == provider.NotSent {
		return errNotSent
	}
	return nil
}

const (
	lastAttempt = `
		SELECT started_at, COALESCE(result, '')
		FROM atlas_payout.attempts
		WHERE payout_id = $1
		ORDER BY attempt_id DESC
		LIMIT 1`
	insertAttempt = `
		INSERT INTO atlas_payout.attempts (attempt_id, payout_id, owner_id, kind, request_sha256, started_at)
		VALUES ($1, $2, $3, $4, $5, $6)`
	countInquiry = `
		UPDATE atlas_payout.payouts
		SET next_inquiry_at = $2, inquiries = inquiries + 1
		WHERE payout_id = $1 AND status IN ('submitted', 'outcome_unknown')`
)

// begin decides under the payout's lock what to ask the provider and writes the
// attempt. A payout that has ended has nothing left to ask.
func (p *Processor) begin(ctx context.Context, tx pgx.Tx, payout ID) (step, error) {
	po, err := load(ctx, tx, lockPayout, payout)
	if err != nil {
		return step{}, err
	}
	allowed, err := p.authz.Require(ctx, tx, identity.System(), identity.PayoutSettle, po.resource())
	if err != nil {
		return step{}, err
	}
	at := p.now()
	kind := "inquire"
	switch po.Status {
	case FundsReserved:
		if !at.Before(po.CreatedAt.Add(submitWithin)) {
			return step{}, nil // too late to send it for the first time; the sweep ends it
		}
		kind = "submit"
	case Submitted, OutcomeUnknown:
		var (
			started time.Time
			result  string
		)
		if err := tx.QueryRow(ctx, lastAttempt, po.ID).Scan(&started, &result); err != nil {
			return step{}, fmt.Errorf("load last attempt: %w", err)
		}
		switch {
		case result == "" && at.Before(started.Add(inFlight)):
			return step{}, errInFlight
		case provider.Status(result) == provider.NotFound && at.Before(po.submittedAt.Add(sendAgainFor)):
			// The provider says it has nothing and has paid nothing. It is asked
			// again to pay, under the same key: if it was wrong, it pays once.
			kind = "submit"
		}
	default:
		return step{}, nil
	}

	next := step{
		attempt: id.New[attemptKind](), kind: kind, payout: po.ID,
		request: provider.Payout{Reference: po.ID.String(), Amount: po.Amount, Institution: po.Beneficiary.Institution.Code},
	}
	digest := sha256.Sum256([]byte(next.request.Reference))
	request := digest[:]
	if kind == "submit" {
		// Opened before anything is written: a number that does not open must not
		// leave a payout that looks sent.
		next.request.Account, err = p.openAccount(ctx, po)
		if err != nil {
			return step{}, err
		}
		request = next.request.Digest()
	}
	if po.Status == FundsReserved {
		if err := submitted(ctx, tx, p.ledger, po, at, at); err != nil {
			return step{}, err
		}
		if err := allowed.Audit(ctx, tx, at); err != nil {
			return step{}, err
		}
	} else if _, err := tx.Exec(ctx, countInquiry, po.ID, at.Add(claimFor)); err != nil {
		return step{}, fmt.Errorf("count inquiry: %w", err)
	}
	if _, err := tx.Exec(ctx, insertAttempt, next.attempt, po.ID, po.Owner, kind, request, at); err != nil {
		return step{}, fmt.Errorf("insert attempt: %w", err)
	}
	return next, nil
}

func (p *Processor) openAccount(ctx context.Context, po Payout) (logx.Secret, error) {
	b := po.Beneficiary
	number, err := p.keys.open(b.sealed, b.ID, po.Owner)
	if err != nil {
		reason := "altered"
		if errors.Is(err, ErrKeyMissing) {
			reason = "key_missing"
		}
		p.unsealable.Add(ctx, 1, metric.WithAttributes(attribute.String("reason", reason)))
	}
	return number, err
}

const (
	finishAttempt = `
		UPDATE atlas_payout.attempts
		SET finished_at = $2, result = $3, http_status = NULLIF($4, 0), provider_reference = NULLIF($5, ''),
			evidence_sha256 = $6, failure_category = NULLIF($7, '')
		WHERE attempt_id = $1 AND finished_at IS NULL`
	referenceTaken = `
		SELECT EXISTS (
			SELECT FROM atlas_payout.payouts WHERE provider_reference = $1 AND payout_id <> $2)`
	// Every other request to pay that may have arrived.
	otherSubmissions = `
		SELECT count(*)
		FROM atlas_payout.attempts
		WHERE payout_id = $1 AND attempt_id <> $2 AND kind = 'submit' AND result IS DISTINCT FROM 'not_sent'`
)

// record applies an answer under the payout's lock and finishes the attempt. It
// returns what the answer was taken for. A payout that has ended stays as it
// is, whatever is said about it later.
func (p *Processor) record(ctx context.Context, tx pgx.Tx, done step, answer provider.Answer) (provider.Answer, error) {
	po, err := load(ctx, tx, lockPayout, done.payout)
	if err != nil {
		return answer, err
	}
	allowed, err := p.authz.Require(ctx, tx, identity.System(), identity.PayoutSettle, po.resource())
	if err != nil {
		return answer, err
	}
	at := p.now()
	open := po.Status == Submitted || po.Status == OutcomeUnknown
	if open && (answer.Status == provider.Accepted || answer.Status == provider.Declined) {
		var taken bool
		if err := tx.QueryRow(ctx, referenceTaken, answer.Reference, po.ID).Scan(&taken); err != nil {
			return answer, fmt.Errorf("look up provider reference: %w", err)
		}
		if taken { // it speaks of another payout as much as of this one
			answer.Status, answer.Reason = provider.Unknown, "shared_reference"
		}
	}
	if !open && contradicts(po.Status, answer.Status) {
		answer.Reason = "contradiction"
		p.log.ErrorContext(ctx, "provider contradicts an ended payout",
			"payout_id", po.ID.String(), "status", string(po.Status), "result", string(answer.Status))
	}
	tag, err := tx.Exec(ctx, finishAttempt, done.attempt, at, string(answer.Status), answer.HTTPStatus,
		answer.Reference, answer.Evidence, answer.Reason)
	if err != nil {
		return answer, fmt.Errorf("finish attempt: %w", err)
	}
	if tag.RowsAffected() != 1 {
		return answer, fmt.Errorf("finish attempt %s: it was finished before", done.attempt)
	}
	if !open {
		return answer, nil
	}

	// An unknown outcome ends by an answer only, even when the submission it
	// began with turns out late never to have left.
	neverSent := false
	if done.kind == "submit" && answer.Status == provider.NotSent && po.Status == Submitted {
		var others int
		if err := tx.QueryRow(ctx, otherSubmissions, po.ID, done.attempt).Scan(&others); err != nil {
			return answer, fmt.Errorf("count submissions: %w", err)
		}
		neverSent = others == 0
	}
	next := at.Add(inquiryWait(po.inquiries, answer.RetryAfter))
	switch {
	case answer.Status == provider.Accepted:
		err = complete(ctx, tx, p.ledger, po, answer.Reference, at)
	case answer.Status == provider.Declined:
		err = fail(ctx, tx, p.ledger, po, FailureCategory(answer.Reason), answer.Reference, at)
	case neverSent:
		err = unsent(ctx, tx, p.ledger, po, at)
	case po.Status == OutcomeUnknown:
		return answer, askAgain(ctx, tx, po, next) // the status stays, so there is nothing to audit
	default:
		err = outcomeUnknown(ctx, tx, po, at, next)
	}
	if err != nil {
		return answer, err
	}
	return answer, allowed.Audit(ctx, tx, at)
}

// contradicts reports whether an answer says the opposite of how a payout ended.
func contradicts(ended Status, answer provider.Status) bool {
	return ended == Completed && answer == provider.Declined || ended != Completed && answer == provider.Accepted
}

// inquiryWait is how long to leave a payout alone after it was asked about so
// many times: 5 s, doubling to 10 minutes, a tenth more or less so that
// payouts of one outage do not come back together, and never less than the
// provider asked for.
func inquiryWait(asked int, retryAfter time.Duration) time.Duration {
	wait := min(5*time.Second<<min(asked, 7), 10*time.Minute)
	wait += rand.N(wait/5) - wait/10 //nolint:gosec // G404: jitter, not a secret
	return max(wait, retryAfter)
}
```

```go
// file: internal/payout/outcome.go

// FailureCategory says why a payout was not made.
type FailureCategory string

const (
	DestinationRejected FailureCategory = provider.DestinationRejected
	ProviderDeclined    FailureCategory = provider.ProviderDeclined
	NotSubmitted        FailureCategory = "not_submitted" // it could not be sent in time
)

// Every change of a payout's status by the worker is one of these statements.
// Each names the states it may leave, and the caller holds the row's lock.
const (
	toSubmitted = `
		UPDATE atlas_payout.payouts
		SET status = 'submitted', version = version + 1, updated_at = $2, submitted_at = $3, next_inquiry_at = $4
		WHERE payout_id = $1 AND status = 'funds_reserved'`
	toUnsent = `
		UPDATE atlas_payout.payouts
		SET status = 'funds_reserved', version = version + 1, updated_at = $2,
			submitted_at = NULL, next_inquiry_at = NULL
		WHERE payout_id = $1 AND status = 'submitted'`
	toUnknown = `
		UPDATE atlas_payout.payouts
		SET status = 'outcome_unknown', version = version + 1, updated_at = $2, next_inquiry_at = $3
		WHERE payout_id = $1 AND status = 'submitted'`
	toCompleted = `
		UPDATE atlas_payout.payouts
		SET status = 'completed', version = version + 1, updated_at = $2, completed_at = $2,
			next_inquiry_at = NULL, provider_reference = NULLIF($3, ''), journal_id = $4
		WHERE payout_id = $1 AND status IN ('submitted', 'outcome_unknown')`
	toFailed = `
		UPDATE atlas_payout.payouts
		SET status = 'failed', version = version + 1, updated_at = $2,
			next_inquiry_at = NULL, provider_reference = NULLIF($3, ''), failure_category = $4
		WHERE payout_id = $1 AND status IN ('submitted', 'outcome_unknown')`
	toExpired = `
		UPDATE atlas_payout.payouts
		SET status = 'failed', version = version + 1, updated_at = $2, failure_category = 'not_submitted'
		WHERE payout_id = $1 AND status = 'funds_reserved'`
	laterInquiry = `
		UPDATE atlas_payout.payouts
		SET next_inquiry_at = $2
		WHERE payout_id = $1 AND status = 'outcome_unknown'`
)

// move runs one of the statements above. The row is locked and its status was
// read under the lock, so a statement that changes nothing is a fault.
func move(ctx context.Context, tx pgx.Tx, query string, payout ID, args ...any) error {
	tag, err := tx.Exec(ctx, query, append([]any{payout}, args...)...)
	if err != nil {
		return fmt.Errorf("change payout status: %w", err)
	}
	if tag.RowsAffected() != 1 {
		return fmt.Errorf("change payout status: %s was not in a state that allows it", payout)
	}
	return nil
}

// submitted says that a request to pay may be on its way since the given
// time, and commits the hold for it. A payout that asks for more than its hold
// reserves, or for the money of another wallet, stops here and is not sent.
func submitted(ctx context.Context, tx pgx.Tx, l *ledger.Ledger, po Payout, since, at time.Time) error {
	c, err := commitment(ctx, tx, po, at)
	if err != nil {
		return err
	}
	if err := l.CommitPayout(ctx, tx, c); err != nil {
		return err
	}
	return move(ctx, tx, toSubmitted, po.ID, at, since, at.Add(claimFor))
}

// unsent takes a payout back to reserved: no request about it can have
// arrived. Its owner may cancel it again.
func unsent(ctx context.Context, tx pgx.Tx, l *ledger.Ledger, po Payout, at time.Time) error {
	c, err := commitment(ctx, tx, po, at)
	if err != nil {
		return err
	}
	if err := l.UncommitPayout(ctx, tx, c); err != nil {
		return err
	}
	return move(ctx, tx, toUnsent, po.ID, at)
}

func commitment(ctx context.Context, tx pgx.Tx, po Payout, at time.Time) (ledger.PayoutCommit, error) {
	src, err := wallet.Find(ctx, tx, po.Source)
	return ledger.PayoutCommit{Hold: po.hold, Payout: po.ID.Bytes(), Account: src.Account, Amount: po.Total, At: at}, err
}

func outcomeUnknown(ctx context.Context, tx pgx.Tx, po Payout, at, next time.Time) error {
	return move(ctx, tx, toUnknown, po.ID, at, next)
}

func askAgain(ctx context.Context, tx pgx.Tx, po Payout, next time.Time) error {
	return move(ctx, tx, laterInquiry, po.ID, next)
}

// complete takes the money of a payout the provider accepted and ends it. The
// payout must be submitted or of unknown outcome, and its row locked.
func complete(ctx context.Context, tx pgx.Tx, l *ledger.Ledger, po Payout, reference string, at time.Time) error {
	src, err := wallet.Find(ctx, tx, po.Source)
	if err != nil {
		return err
	}
	journal, err := l.CapturePayout(ctx, tx, ledger.PayoutCapture{
		Hold: po.hold, Payout: po.ID.Bytes(), Account: src.Account, Amount: po.Amount, Fee: po.Fee, At: at,
	})
	if err != nil {
		return err
	}
	return move(ctx, tx, toCompleted, po.ID, at, reference, journal)
}

// fail gives the money of a payout the provider declined back, the fee
// included, and ends it. The same conditions as for complete hold.
func fail(ctx context.Context, tx pgx.Tx, l *ledger.Ledger, po Payout, why FailureCategory, reference string, at time.Time) error {
	err := l.ReleasePayout(ctx, tx, ledger.PayoutRelease{Hold: po.hold, Payout: po.ID.Bytes(), End: ledger.Released, At: at})
	if err != nil {
		return err
	}
	return move(ctx, tx, toFailed, po.ID, at, reference, string(why))
}
```

`complete` and `fail` are what P5 uses when a settlement line is the evidence. They stay unexported: P5-4 calls them from `internal/payout/settlement.go`, where `(*Processor).CompleteFromSettlement` and `FailFromSettlement` lock the payout and authorize `payout.settle` first.

```go
// file: internal/payout/sweep.go

const (
	selectUnsent = `
		SELECT payout_id
		FROM atlas_payout.payouts
		WHERE status = 'funds_reserved' AND created_at <= $1 AND payout_id > $2
		ORDER BY payout_id
		LIMIT 100`
	// A payout stays submitted when its answers cannot be recorded, so both
	// statuses count. The second number is what the sweep could not end.
	measureOpen = `
		SELECT s.sent, s.oldest, (
			SELECT count(*) FROM atlas_payout.payouts WHERE status = 'funds_reserved' AND created_at <= $1)
		FROM (
			SELECT count(*) AS sent, min(submitted_at) AS oldest
			FROM atlas_payout.payouts
			WHERE status IN ('submitted', 'outcome_unknown')) AS s`
)

// ExpireDue ends the payouts that were not sent within fifteen minutes and
// gives their money back, each in its own transaction. It reports how many it
// ended. It passes over one it cannot end, so that no number of those keeps the
// others waiting, and it never touches a payout that was sent.
func (p *Processor) ExpireDue(ctx context.Context) (int, error) {
	due, ended := p.now().Add(-submitWithin), 0
	// The cursor goes as bytes: a zero identifier passed as itself is written
	// as NULL (R2-3), and no identifier is greater than NULL.
	for last := (ID{}); ; {
		rows, err := p.pool.Query(ctx, selectUnsent, due, last.Bytes())
		if err != nil {
			return ended, fmt.Errorf("list unsent payouts: %w", err)
		}
		batch, err := pgx.CollectRows(rows, pgx.RowTo[ID])
		if err != nil {
			return ended, fmt.Errorf("list unsent payouts: %w", err)
		}
		if len(batch) == 0 {
			return ended, nil
		}
		ended += p.expireAll(ctx, batch)
		if ctx.Err() != nil {
			return ended, nil
		}
		last = batch[len(batch)-1]
	}
}

func (p *Processor) expireAll(ctx context.Context, batch []ID) int {
	ended := 0
	for _, payout := range batch {
		var did bool
		err := pg.InTx(ctx, p.pool, func(tx pgx.Tx) error {
			var err error
			did, err = p.expire(ctx, tx, payout)
			return err
		})
		if ctx.Err() != nil {
			return ended
		}
		if err != nil { // the others do not wait for this one
			p.log.ErrorContext(ctx, "payout expiry failed", "payout_id", payout.String(), "error", pg.Redact(err))
			continue
		}
		if did {
			ended++
		}
	}
	return ended
}

// expire ends one payout if it is still reserved and too old to be sent.
func (p *Processor) expire(ctx context.Context, tx pgx.Tx, payout ID) (bool, error) {
	po, err := load(ctx, tx, lockPayout, payout)
	if err != nil {
		return false, err
	}
	at := p.now()
	if po.Status != FundsReserved || at.Before(po.CreatedAt.Add(submitWithin)) {
		return false, nil // sent or cancelled since the list was read
	}
	allowed, err := p.authz.Require(ctx, tx, identity.System(), identity.PayoutSettle, po.resource())
	if err != nil {
		return false, err
	}
	err = p.ledger.ReleasePayout(ctx, tx, ledger.PayoutRelease{Hold: po.hold, Payout: po.ID.Bytes(), End: ledger.Expired, At: at})
	if err != nil {
		return false, err
	}
	if err := move(ctx, tx, toExpired, po.ID, at); err != nil {
		return false, err
	}
	return true, allowed.Audit(ctx, tx, at)
}

// Measure records how many payouts were sent and have no outcome, how old the
// oldest is, how many the sweep should have ended a minute ago, and whether new
// ones are refused.
func (p *Processor) Measure(ctx context.Context) error {
	var (
		count, overdue int64
		oldest         *time.Time
	)
	err := p.pool.QueryRow(ctx, measureOpen, p.now().Add(-submitWithin-time.Minute)).Scan(&count, &oldest, &overdue)
	if err != nil {
		return fmt.Errorf("measure open payouts: %w", err)
	}
	stopped, err := isPaused(ctx, p.pool)
	if err != nil {
		return err
	}
	var age, paused int64
	if stopped {
		paused = 1
	}
	if oldest != nil {
		age = int64(p.now().Sub(*oldest) / time.Second)
	}
	p.unknown.Record(ctx, count)
	p.oldest.Record(ctx, age)
	p.overdue.Record(ctx, overdue)
	p.paused.Record(ctx, paused)
	return nil
}
```

```go
// file: internal/payout/recheck.go

const nextReserved = payoutRows + `
	WHERE p.status = 'funds_reserved' AND p.payout_id > $1
	ORDER BY p.payout_id
	LIMIT 1
	FOR NO KEY UPDATE OF p`

// Recheck takes the reserved payout that follows after for one that may have
// been sent, and returns its identifier: the zero one starts, and the zero one
// is returned when there is none left. It is for a restored database. The
// worker then asks the provider about the payout before it does anything else.
// Without this the sweep, or the owner's cancellation, would give back money
// that left between the backup and the loss. A payout that was not sent loses
// nothing by it: the provider says so, and it is sent. With an error the
// identifier is that of the payout which failed, so the caller can go on.
func Recheck(ctx context.Context, tx pgx.Tx, authz *identity.Authorizer, l *ledger.Ledger, after ID, at time.Time) (ID, error) {
	po, err := scanPayout(tx.QueryRow(ctx, nextReserved, after.Bytes()))
	if errors.Is(err, pgx.ErrNoRows) {
		return ID{}, nil
	}
	if err != nil {
		return ID{}, fmt.Errorf("load reserved payout: %w", err)
	}
	allowed, err := authz.Require(ctx, tx, identity.System(), identity.PayoutSettle, po.resource())
	if err != nil {
		return po.ID, err
	}
	if err := submitted(ctx, tx, l, po, po.CreatedAt, at); err != nil {
		return po.ID, err
	}
	// It stands for the request the backup does not know of, so it has no end:
	// that is what makes begin ask first.
	digest := sha256.Sum256([]byte(po.ID.String()))
	_, err = tx.Exec(ctx, insertAttempt, id.New[attemptKind](), po.ID, po.Owner, "submit", digest[:], at)
	if err != nil {
		return po.ID, fmt.Errorf("insert attempt: %w", err)
	}
	return po.ID, allowed.Audit(ctx, tx, at)
}
```

A payout that `Recheck` has taken counts as first sent when it was created. If the restore happened more than 24 hours after that, a "not found" about it is not followed by a second submission (D-42): it stays `outcome_unknown`, with its money set aside, until the settlement file or an answer ends it.

```go
// file: internal/payout/pause.go

// pauseLock is taken shared by every transaction that creates a payout and
// exclusively by one that begins or ends a pause (sql.md §5). It is held until
// the transaction ends.
const pauseLock = 7238005

var (
	// ErrPaused reports that no payout may be created, because the database was
	// restored and what the provider paid since the backup is not known yet.
	ErrPaused = errors.New("payout: payouts are paused after a restore")
	// ErrNotPaused reports that there is no pause to lift.
	ErrNotPaused = errors.New("payout: payouts are not paused")
	// ErrTwoPeople reports a pause that was not lifted by two different active
	// members of staff.
	ErrTwoPeople = errors.New("payout: lifting a pause takes two different active members of staff")
	// ErrEvidence reports a lift that does not say what was compared.
	ErrEvidence = errors.New("payout: the evidence must be 8 to 200 printable ASCII characters")
	// ErrRestorePoint reports a restore point that lies in the future.
	ErrRestorePoint = errors.New("payout: the restore point is in the future")
)

const (
	sharePause  = `SELECT pg_advisory_xact_lock_shared($1)`
	takePause   = `SELECT pg_advisory_xact_lock($1)`
	selectPause = `
		SELECT pause_id, restored_to, lost_until
		FROM atlas_payout.pauses
		WHERE lifted_at IS NULL`
	anyPause    = `SELECT EXISTS (SELECT FROM atlas_payout.pauses WHERE lifted_at IS NULL)`
	insertPause = `
		INSERT INTO atlas_payout.pauses (pause_id, restored_to, lost_until, created_at)
		VALUES ($1, $2, $3, $3)`
	widenPause = `
		UPDATE atlas_payout.pauses
		SET restored_to = LEAST(restored_to, $2), lost_until = GREATEST(lost_until, $3)
		WHERE pause_id = $1`
	liftPause = `
		UPDATE atlas_payout.pauses
		SET lifted_at = $2, lifted_by = $3, approved_by = $4, evidence = $5
		WHERE pause_id = $1 AND lifted_at IS NULL`
)

type pauseKind struct{}

func (pauseKind) Prefix() string { return "pau" }

// PauseID identifies a pause.
type PauseID = id.ID[pauseKind]

// Pause is the time after a restore in which no payout is created.
type Pause struct {
	ID         PauseID
	RestoredTo time.Time // the last moment the restored data is known to hold
	LostUntil  time.Time // the lost system had paid nothing after this
}

func (p Pause) resource() identity.Resource {
	return identity.Resource{Type: "payout_pause", ID: p.ID.Bytes()}
}

// mayCreate reports whether payouts may be created, and keeps the answer true
// until the transaction ends. The lock and the read are two statements: a
// statement that waited for the lock would still see what was there before.
func mayCreate(ctx context.Context, tx pgx.Tx) (bool, error) {
	if _, err := tx.Exec(ctx, sharePause, pauseLock); err != nil {
		return false, fmt.Errorf("lock payout pause: %w", err)
	}
	stopped, err := isPaused(ctx, tx)
	return !stopped, err
}

func isPaused(ctx context.Context, db pg.DB) (bool, error) {
	var stopped bool
	if err := db.QueryRow(ctx, anyPause).Scan(&stopped); err != nil {
		return false, fmt.Errorf("read payout pause: %w", err)
	}
	return stopped, nil
}

func lockOpenPause(ctx context.Context, tx pgx.Tx) (Pause, error) {
	if _, err := tx.Exec(ctx, takePause, pauseLock); err != nil {
		return Pause{}, fmt.Errorf("lock payout pause: %w", err)
	}
	var p Pause
	err := tx.QueryRow(ctx, selectPause).Scan(&p.ID, &p.RestoredTo, &p.LostUntil)
	if errors.Is(err, pgx.ErrNoRows) {
		return Pause{}, ErrNotPaused
	}
	if err != nil {
		return Pause{}, fmt.Errorf("load payout pause: %w", err)
	}
	return p, nil
}

// PauseAfterRestore stops the creation of payouts in a database that was
// restored to the moment restoredTo. It waits for the payouts being created at
// this moment; none is created once it has committed. When payouts are paused
// already it widens that pause, so running it twice, or restoring twice, leaves
// one pause over everything that was lost.
func PauseAfterRestore(ctx context.Context, tx pgx.Tx, authz *identity.Authorizer, restoredTo, at time.Time) error {
	if restoredTo.After(at) {
		return ErrRestorePoint
	}
	p, err := lockOpenPause(ctx, tx)
	fresh := errors.Is(err, ErrNotPaused)
	if err != nil && !fresh {
		return err
	}
	if fresh {
		p.ID = id.New[pauseKind]()
	}
	allowed, err := authz.Require(ctx, tx, identity.System(), identity.PayoutPause, p.resource())
	if err != nil {
		return err
	}
	statement := widenPause
	if fresh {
		statement = insertPause
	}
	if _, err := tx.Exec(ctx, statement, p.ID, restoredTo, at); err != nil {
		return fmt.Errorf("pause payouts: %w", err)
	}
	return allowed.Audit(ctx, tx, at)
}

// Lift is the input to Resume.
type Lift struct {
	By       identity.PrincipalID
	Approver identity.PrincipalID // the second person
	Evidence string               // which of the provider's records were compared
}

var evidence = regexp.MustCompile(`^[ -~]{8,200}$`)

// Resume ends the pause, so that payouts can be created again. It believes the
// caller about who the two people are, and checks only that they are two and
// that both are active staff.
func Resume(ctx context.Context, tx pgx.Tx, authz *identity.Authorizer, cmd Lift, at time.Time) (Pause, error) {
	if !evidence.MatchString(cmd.Evidence) {
		return Pause{}, ErrEvidence
	}
	p, err := lockOpenPause(ctx, tx)
	if err != nil {
		return Pause{}, err
	}
	allowed, err := authz.Require(ctx, tx, identity.System(), identity.PayoutResume, p.resource())
	if err != nil {
		return Pause{}, err
	}
	if cmd.By == cmd.Approver {
		return Pause{}, ErrTwoPeople
	}
	for _, person := range []identity.PrincipalID{cmd.By, cmd.Approver} {
		active, err := identity.ActiveStaff(ctx, tx, person)
		if err != nil {
			return Pause{}, err
		}
		if !active {
			return Pause{}, ErrTwoPeople
		}
	}
	if _, err := tx.Exec(ctx, liftPause, p.ID, at, cmd.By, cmd.Approver, cmd.Evidence); err != nil {
		return Pause{}, fmt.Errorf("lift payout pause: %w", err)
	}
	return p, allowed.Audit(ctx, tx, at)
}
```

**The pause is a row and a lock, and each does what the other cannot.** The row outlives every process. The lock closes the gap between reading the row and committing the payout: without it a payout that had read "not paused" could commit after the pause did. Creations share the lock, so they do not wait for each other. The API's role cannot lock the row itself, because it may not update it (P3-1 found the same of a wallet's row).

**Until P6 two names are a record, not a proof.** `dbctl` runs with the worker's database password and signs nobody in. Whoever holds that password can write any two names of active staff, as they could write the row itself. What the command adds is that one person cannot lift a pause by oversight, and that the row says who answers for it. P6 lifts a pause by an approval, with a purpose, a step-up and two people who have signed in, and takes this command away. P4 also has no settlement files, so before P5 the evidence is the provider's own list of payments, compared by hand.

**After a restore,** `docs/runbooks/PAYOUTS.md` says, in this order, with every API and worker process of the lost system stopped:

1. Restore and verify. Write down the restore point: the target time the restore was given, or, when it ran to the end of the log, `SELECT pg_last_xact_replay_timestamp()` on the restored server before it is restarted. In doubt take an earlier moment, never a later one: an interval that is too long costs work, and one that is too short hides a payment.
2. `dbctl check-payout-keys`.
3. `dbctl recheck-payouts -restored-to <the restore point, RFC 3339>`. It pauses payouts first and then takes every reserved payout for one that may have been sent.
4. Start the worker and the API. They are not started while step 3 names a payout it could not take: its hold does not match it, and a person has to look first. Everything works except creating a payout. `atlas.payout.paused` is 1.
5. Get the provider's settlement evidence for the interval the command printed, and compare it with `atlas_payout.payouts`. A payment the provider made and Atlas does not have is a payout that was lost. It is written down for a person with its reference and amount, and its customer is told not to send it again. It is not entered by hand: from P5 on the settlement file books it as an exception.
6. Two people agree that the interval is covered. `dbctl resume-payouts -by <usr_…> -approver <usr_…> -evidence "<file name and date, or its SHA-256>"`.

The runbook also says three things to expect. A payout whose cancellation was lost with the end of the log is reserved again and will be paid. A request refused during the pause keeps that answer under its key for a day, so a customer who still wants to pay sends it as a new payment. And lifting the pause does not make a repeat harmless: an app that sends a lost payout again under a new key afterwards is paid again, which is why step 5 tells the customers first.

**Modify**

- `internal/payout/create.go`: two things. First, directly after `authorizedWallet` and before the beneficiary is locked:

  ```go
  	open, err := mayCreate(ctx, tx)
  	if err != nil {
  		return Payout{}, err
  	}
  	if !open {
  		return Payout{}, allowed.Refuse(ErrPaused)
  	}
  ```

  Second, the payout and the message that sends it commit together. Between the audit entry and the last `return`:

  ```go
  	payload, err := json.Marshal(submitMessage{PayoutID: p.ID})
  	if err != nil {
  		return Payout{}, fmt.Errorf("encode payout message: %w", err)
  	}
  	// One payout has one message, so the payout's identifier is the message's.
  	if err := outbox.Add(ctx, tx, p.ID.Bytes(), SubmitTopic, payload, at); err != nil {
  		return Payout{}, err
  	}
  ```

- `internal/payout/state.go`: `Payout` gains what an outcome adds.

  ```go
  	ProviderReference string          // the provider's own name for it; empty until it has ended there
  	Failure           FailureCategory // empty unless Status is Failed
  	CompletedAt       time.Time       // zero unless Status is Completed

  	submittedAt time.Time // since when a request to pay may have arrived; zero while none can have
  	inquiries   int
  ```

- `internal/payout/read.go`: every query of a payout reads them.

  ```go
  const payoutRows = `
  	SELECT p.payout_id, p.owner_id, p.source_wallet_id, p.hold_id,
  	       p.beneficiary_id, p.beneficiary_name, i.institution_code, i.name, i.currency,
  	       p.account_sealed, p.account_last4,
  	       p.currency, p.amount_minor, p.fee_minor, p.client_reference, COALESCE(p.description, ''),
  	       p.status, p.version, p.created_at, p.updated_at,
  	       COALESCE(p.provider_reference, ''), COALESCE(p.failure_category, ''), p.completed_at,
  	       p.submitted_at, p.inquiries
  	FROM atlas_payout.payouts p
  	JOIN atlas_payout.institutions i ON i.institution_code = p.institution_code `
  ```

  `scanPayout` scans them at the end of its list: `&p.ProviderReference, &p.Failure, &completed, &submitted, &p.inquiries`, with `completed` and `submitted`, both `*time.Time`, treated as `ended` is in `scanBeneficiary`.
- `cmd/api/internal/server/payouts.go`: `externalTransferResponse` gains

  ```go
  	FailureCategory         payout.FailureCategory `json:"failure_category,omitzero"`
  	ProviderReferenceMasked string                 `json:"provider_reference_masked,omitzero"`
  	CompletedAt             time.Time              `json:"completed_at,omitzero"`
  ```

  The reference is shown as `mask` of its last four characters, and not at all while it is empty.
- `internal/platform/outbox/outbox.go`: the first handler brings the queue's metrics (`DECISIONS.md` 8.6). `Worker` gains `Meter metric.Meter`. `claim` selects `available_at` in `due`, returns `due.available_at`, and `Message` keeps it in an unexported `due time.Time`. `Run` registers, before its loop:

  ```go
  // measures is what the worker reports about its queue.
  type measures struct {
  	wait     metric.Int64Histogram
  	attempts metric.Int64Counter
  }

  func newMeasures(m metric.Meter) (measures, error) {
  	wait, err1 := m.Int64Histogram("atlas.outbox.wait", metric.WithUnit("ms"),
  		metric.WithDescription("From when a message was due until a handler began on it."),
  		metric.WithExplicitBucketBoundaries(10, 50, 100, 250, 500, 1000, 2500, 5000, 10000, 30000, 60000, 300000))
  	attempts, err2 := m.Int64Counter("atlas.outbox.attempts",
  		metric.WithDescription("Handled messages by topic and outcome."))
  	if err := errors.Join(err1, err2); err != nil {
  		return measures{}, fmt.Errorf("register outbox metrics: %w", err)
  	}
  	return measures{wait: wait, attempts: attempts}, nil
  }
  ```

  `handle` records the wait with the attribute `topic`; `settle` counts one attempt with `topic` and `outcome`, which is `processed`, `retried` or `quarantined`. A topic is a constant of this program. For a message whose topic has no handler the attribute is the word `unknown`, because that text comes from a row. `go.md` §11 is changed with the code, as its other changes were. Existing tests pass `noop.NewMeterProvider().Meter("")`.
- `cmd/worker/config.go`: `ATLAS_PROVIDER_URL` (`String`), `ATLAS_PROVIDER_SECRET` (`Key`), `ATLAS_PAYOUT_ACCOUNT_OPENING_KEYS` (`Keys`, for `payout.NewOpeningKeys`), all required. It reads neither the sealing keys nor the digest key: the worker saves no account. Outside `local` and `test` the address must begin with `https://`, or the configuration is refused.
- `cmd/worker/main.go`:
  - builds the `Processor` and gives the outbox worker its first handler, `payout.SubmitTopic: processor.Submit`, and its `Meter`;
  - `MaxConns` becomes 36: sixteen handlers, sixteen inquiries, four for everything else. **A bet:** that both batches are full at once often enough to matter. It is tested by `atlas.outbox.wait` in P7's load test: if its 99th percentile is the same with 20, go back to 20. The local server's `max_connections` must cover it beside the API's pool; `deploy/local/compose.yaml` states both numbers;
  - an inquiry loop: on each tick, once a second, it calls `InquireDue` until that returns fewer than sixteen, and logs an error once with `pg.Redact`;
  - a sweep loop: on each tick, every five seconds, `ExpireDue`, then `Measure`, also when `ExpireDue` failed.
  Both loops take their ticks from a channel, as P3-4's does, and both end before the pool closes. Any number of workers may run them: a claim skips locked rows, and the sweep looks at each payout again under its lock.
- `internal/identity/principal.go`, or whichever file reads `atlas_identity.principals` after R4: one function, with this comment:

  ```go
  // ActiveStaff reports whether principal is an active workforce principal. It
  // does not authorize and does not look at roles.
  func ActiveStaff(ctx context.Context, db pg.DB, principal PrincipalID) (bool, error)
  ```

  It selects `EXISTS` by `principal_id`, `principal_type = 'workforce'` and `status = 'active'`, the three columns the worker's role may read.
- `cmd/api/internal/server/errors.go`: `payout.ErrPaused` → 409 `PAYOUTS_PAUSED`, not retryable.
- `.agents/skills/atlas-house-rules/references/sql.md` §5: the row "`7238005` | `payout` (P4-6) | creating a payout, shared; beginning or ending a pause, exclusive". `7238004` is left free: P6-7 names it.
- `cmd/dbctl`: `resume-payouts`, as the worker role, with the flags `-by`, `-approver` and `-evidence`, all required. It calls `payout.Resume` in one `pg.InTx` and prints the interval that was lost and the two identifiers. Any error leaves the pause as it was and gives exit code 1. `Taskfile.yml`: `payout:resume`.
- `cmd/dbctl`: `recheck-payouts`, as the worker role like P4-2's two commands. The flag `-restored-to`, an RFC 3339 time, is required, so that nobody runs the recheck and forgets the pause. The command first calls `payout.PauseAfterRestore` in a transaction of its own and prints the interval; if that fails nothing else is done and the exit code is 1. Then it opens the ledger, calls `payout.Recheck` in one `pg.InTx` after another, each time with the identifier the last one returned, until that is zero, and prints how many payouts will be asked about. A payout that fails is printed with its redacted error and passed over, and the exit code is then 1; an error without an identifier ends the command. A second run prints 0. `Taskfile.yml`: `payout:recheck`.
- `internal/identity/permissions.go`: `PayoutSettle Permission = "payout.settle"`, `PayoutPause` "payout.pause" and `PayoutResume` "payout.resume", kind system only. The three matrix tests gain them.
- `internal/layout_test.go`: `payout: {identity, ledger, wallet, payout/provider}` and `payout/provider: {}`.
- `internal/platform/pgtest/template.go`: a copy of a database as a restored backup would be.

  ```go
  // Clone returns a new database that holds everything d holds at this moment, as
  // a restored backup would, and drops it when t ends. It ends every connection
  // to d, because PostgreSQL copies only a database nobody is using: open new
  // pools on d afterwards.
  func (d *DB) Clone(t testing.TB) *DB {
  	t.Helper()
  	ctx := t.Context()
  	admin := server(t)
  	conn, err := pgx.Connect(ctx, admin.String())
  	if err != nil {
  		t.Fatalf("connect to test server: %v", err)
  	}
  	defer conn.Close(ctx)
  	name := strings.TrimPrefix(d.admin.Path, "/")
  	if _, err := conn.Exec(ctx, "ALTER DATABASE "+quote(name)+" ALLOW_CONNECTIONS false"); err != nil {
  		t.Fatalf("close database to clone: %v", err)
  	}
  	if _, err := conn.Exec(ctx, `
  		SELECT pg_terminate_backend(pid, 5000)
  		FROM pg_stat_activity
  		WHERE datname = $1`, name); err != nil {
  		t.Fatalf("end connections to clone: %v", err)
  	}
  	c := &DB{admin: create(ctx, t, conn, admin, " TEMPLATE "+quote(name))}
  	if _, err := conn.Exec(ctx, "ALTER DATABASE "+quote(name)+" ALLOW_CONNECTIONS true"); err != nil {
  		t.Fatalf("open cloned database: %v", err)
  	}
  	grant(ctx, t, c.admin)
  	return c
  }
  ```

- `internal/payout/cancel_test.go`: the four statuses the admin set by hand in P4-4 test 12 are now reached through the processor.
- `db/recovery/verify-restore.sh`: after the ledger's statements (P4-1), the script says which account keys the restored rows need. It runs inside the restored server's container, where there is no `dbctl` and no key, and nothing outside can reach that server (P1-3). So this is a line for whoever starts the restored system, and not a check of keys:

  ```sh
  echo "account key versions the restored rows need: $(query "
    SELECT coalesce(string_agg(key_version::text, ', ' ORDER BY key_version), 'none')
    FROM (SELECT key_version FROM atlas_payout.beneficiaries
          UNION
          SELECT key_version FROM atlas_payout.payouts) AS used")"
  ```

  The check itself is `dbctl check-payout-keys` against a database it can reach: P4-2 test 13, and the runbook before a restored system starts.
- `db/db_test.go` `TestRolePrivileges`: the grants above. `atlas_api` gains nothing in this slice except that its `SELECT` on `payouts` covers the new columns; an `INSERT` or `UPDATE` of any of them is `42501`. It may read `pauses` and nothing more.
- `docs/engineering/DECISIONS.md` is not changed. `docs/engineering/STATUS.md` names the runbook.

**Lock order of a step** the payout, then the ledger's rows through one call (`CommitPayout`, `UncommitPayout`, `CapturePayout` or `ReleasePayout`). The system actor holds no grant, so there is no grant lock to take first. `wallet.Find` reads without a lock. **Of `Create`**, from this slice on: the grant, the pause (shared), the beneficiary, the quote, the balance row. **Of a pause and its end**: the pause lock alone.

**A bet: no circuit breaker.** While the provider is down, every payout in flight is asked about at most once in ten minutes, and a payout that was not sent is tried ten times in 13.5 minutes and then given back. If `atlas.payout.attempts` with result `not_sent` ever exceeds 50 a second for a minute, add one: a value in the `Processor` that skips `advance` for 30 seconds after 20 results in a row without a connection. It would be the worker's own memory and would decide nothing about any payout.

**A bet: fifteen minutes to be sent, five seconds to be asked again.** Both are guesses about how long a provider is away and how fast it decides. `atlas.payout.attempts` says how many inquiries a payout needs; P7 measures it with the simulator's mix. The change is one constant in each case, and for the first one the text of `not_submitted` on the screen.

**Tests first**

The provider is the simulator's handler (`internal/simulator`, P4-5) in an `httptest.Server` over the same test database under its own role, or, where a test says "a server that …", a few lines of `http.Handler` (T-3). The client's time limit is 200 ms in every test, so a scenario that never answers costs that long in real time; nothing sleeps. The clock is one variable, given to Atlas and to the simulator. A helper `settle` runs `Submit` for the payout's message, then moves the clock to the next `next_inquiry_at` and calls `InquireDue`, until the payout ends or a given number of rounds has passed. A's wallet holds `10000000` NGN. Every test ends with `ledgertest.AssertConsistent`.

`internal/payout/provider`:

1. `TestAnswersMeanOneOfSixThings` — a table over a server that returns the literal: a right record with each of the three statuses; `declined` with `account_not_found`, `limit_exceeded`, an empty reason and one of 10,000 characters; status `ACCEPTED`; 201 with a right record; 202, 204, 301 with a `Location` (the second server is never called), 400, 401, 404 as HTML, 404 with another `error`, 404 with `not_found` to a submission, 409, 429, 500, 503; each asserted as status, reason and category.
2. `TestAnAnswerAboutSomethingElseProvesNothing` — another reference; `amount_minor` `"250001"`, `"-250000"`, `"0250000"`, `"2.5e5"`, `"9223372036854775808"`, a number instead of a string; another currency; a provider reference of 5 characters, of 65, with a newline: each `unknown`. A record with one more member is accepted; one that names `status` twice is not.
3. `TestAnAnswerIsReadWithinItsBounds` — 65,537 bytes; a body that stops half way; one byte every 20 ms; `Content-Encoding: gzip`: each `unknown` within 300 ms, and the test process's heap grew by less than 1 MiB for the gzip.
4. `TestNothingWasSentOnlyWhenThereWasNoConnection` — a closed port and a host name that does not resolve (`provider.invalid`): `not_sent`. A server that accepts the connection and closes it at once, one that closes after the headers, and one that never answers: `unknown`.
5. `TestRetryAfterIsBelievedWithinReason` — `30` → 30 s; `-1`, `abc`, a date → 0; `999999999` → 1 h.
6. `TestTheRequestCarriesTheKeyAndTheSecret` — the submission's body, `Idempotency-Key` and `Authorization` are exactly as P4-5 states them; the `Digest` of two payouts that differ only in the first six digits is equal; `%v` and `%+v` of a `Payout`, a `Client` and an `Answer` contain neither the number nor the secret.
7. `FuzzRead` — arbitrary status, content type and body: never a panic, and never `accepted` unless the body names this reference, this amount and this currency.

`internal/payout`:

8. `TestAnAcceptedPayoutCompletes` — `2500000`: `completed`, version 3; posted `7497500`, held `0`; one journal of type `payout` with three lines, `2502500` from the wallet, `2500000` to `provider_payable`, `2500` to `fee_revenue`; one finished attempt with result `accepted`, status 200, the provider's reference and 32 bytes of evidence; two audit entries by the system actor; the message is processed.
9. `TestEveryScenarioEndsAsItsTableSays` — one subtest for each code 0 to 20, with the amount `1000000` plus the code and the end the table of P4-5 names: status, failure category, balance, number of records at the simulator (one) and of journals (one or none). A payout that must not end is still `outcome_unknown` after 50 rounds, with its money held. This is PHASE-07 test 13, 15 and 18.
10. `TestADeclinedPayoutGivesTheFeeBackToo` — `1000001`: `failed`, `destination_rejected`; available is `10000000` again; the hold is `released`; no journal.
11. `TestATimeoutIsNotAFailure` — `1000002`: after the submission `outcome_unknown`, held `1002502`, `failure_category` absent, the message processed; the simulator got one submission; after one inquiry `completed`. (PHASE-07 test 1, ADV-TRF-001.)
12. `TestALostSubmissionIsSentAgainUnderTheSameKey` — `1000003`: submission, inquiry (`not_found`), submission, in that order in `attempts`, both submissions with one key; one record. `TestAPayoutIsNotSentAgainAfterADay` — after the `not_found` the clock moves to one microsecond before 24 hours from `submitted_at`: the next step is a submission. The same at 24 hours exactly: it is an inquiry, and so is every later one; the payout stays `outcome_unknown` with its money held. `TestAPayoutIsSentOnlyWithItsMoneyBehindIt` — four payouts, each changed by `atlas_api` with its own rights before the message is handled: one inserted for a hundred times what its hold reserves, one over the hold of another payout, one from another wallet than its hold's, and a cancelled one set back to `funds_reserved`. `Submit` returns an error each time, the simulator got nothing, and there is no attempt.
13. `TestAWorkerThatDiesAnywhereSendsOnce` — a table of the points where it dies, each made by calling `begin`, the client and `record` separately and dropping what follows: before `begin` commits; after it; after the provider accepted; after `record`, before the message is settled. Then the clock moves 16 seconds and a new `Processor` handles the message again and runs the loop: one record at the simulator, one journal, `completed`. For the second and the third the first request after the restart is an inquiry. (PHASE-07 test 8, ADV-TRF-010.)
14. `TestAMessageDeliveredTwiceConcurrentlySendsOnce` — eight goroutines handle one message: the simulator got one submission; the seven others return `errInFlight` or nil; one journal. `TestSubmitAndInquireOverlapConcurrently` — with the submission held by the server, `InquireDue` at 14 seconds asks nothing and at 16 seconds asks once; then the held answer arrives: one journal, both attempts finished. `TestALateNotSentLeavesTheOutcomeUnknown` — `begin` of a submission; at 16 seconds an inquiry finishes without a connection; then the submission's `not_sent` is recorded: no error, both attempts finished, still `outcome_unknown`; with the provider back it is `completed`.
15. `TestAnUnreachableProviderLeavesThePayoutReserved` — a closed port: `funds_reserved`, version 3, `submitted_at` null, the attempt `not_sent`, and the handler returned an error; the same message with the provider back: `completed`. While it is reserved it can be cancelled.
16. `TestAnUnreachableProviderAfterASendIsStillUnknown` — the first submission is unanswered, an inquiry is `not_found`, the port is closed for the second submission: `outcome_unknown`, not `funds_reserved`, and it cannot be cancelled.
17. `TestCancelAndSubmitRaceConcurrentlyWithOneWinner` — 100 rounds of a cancellation against the handler, in every second round the cancellation begun first: either `cancelled`, the hold released and no record at the simulator, or `completed` and the cancellation was `ErrStateConflict`. Never both, and each end occurs at least once. (ADV-TRF-012, PHASE-07 test 2.) `TestTheAPICannotTakeBackWhatWasSent` — scenario 2 unanswered: `ReleasePayout` as `atlas_api` is SQLSTATE `42501`, and an `UPDATE` of the status to each other word fails. Set back to `funds_reserved` by the superuser, it is not given back by `ExpireDue` sixteen minutes later: held is unchanged.
18. `TestAnEndedPayoutStaysAsItEnded` — `record` is called with `declined` for a completed payout and with `accepted` for a failed one: nothing about the payout, its version, the balance or the journals changes; the attempt has `failure_category` `contradiction`; one error line. (ADV-TRF-006.)
19. `TestAReferenceBelongsToOnePayout` — two payouts of scenario 18: the first `completed`, the second `outcome_unknown` with `shared_reference` on its attempts, the count and the log line of `advance` saying `unknown`, and its money held. Both at once, twenty rounds: one completes. (PHASE-07 test 4.)
20. `TestAFrozenWalletStillPaysWhatWasSent` — frozen while the submission is unanswered; the inquiry says accepted: `completed`, and the wallet is still frozen. (PHASE-04 test 7.)
21. `TestAPayoutNobodySentIsGivenBack` — at 14:59.999999 after creation `ExpireDue` returns 0; at 15:00 it returns 1: `failed`, `not_submitted`, the hold `expired`, available as before. Payouts in `submitted` and `outcome_unknown` of the same age, and thirty days older, are never touched. The message handled after that does nothing. (PHASE-07 test 9.) `TestExpiryAndSubmitRaceConcurrentlyWithOneWinner` — 100 rounds at exactly 15:00: it is never sent. `TestOneBrokenPayoutDoesNotStopTheSweep` — the hold of the oldest was released by the admin: it is logged, the other two are ended, and a minute later `atlas.payout.overdue` is 1. The same with 101 broken ones that are older: the other two are ended by the same call. `TestMeasureCountsWhatHasNoOutcome` — one `submitted`, two `outcome_unknown`, one completed: `atlas.payout.unknown` is 3, and the age is that of the oldest of the three.
22. `TestInquiriesSlowDownAndNeverStop` — scenario 8 for 40 rounds: the waits are within a tenth of 5, 10, 20, 40, 80, 160, 320 and then 600 seconds; after 40 rounds and after 30 days it is still `outcome_unknown`; its version is 3 throughout. With `Retry-After: 30` the first wait is at least 30 seconds.
23. `TestAnAccountNumberThatDoesNotOpenIsNotSent` — without opening key 1, and with one byte of the payout's sealed value changed: the handler returns `ErrKeyMissing` and `ErrSealBroken`, the payout is still `funds_reserved` without an attempt, the simulator got nothing, `atlas.payout.unsealable` counted one with each reason. With the key back it is sent.
24. `TestTheNumberSentIsTheOneConfirmed` — the beneficiary is deactivated and the same account saved again, and the keys are re-sealed, between creation and submission: the server receives `0123456789`.
25. `TestARestoredBackupPaysOnce` — the database is cloned (`Clone`) after `begin` and before `record`; in the original the payout then completes. A new worker on the clone, with the same simulator, inquires and completes it there: one record at the simulator, one journal in the clone, `Verify` clean in both. (PHASE-03 test 23, ADV-DR-001.) `TestARestoredReservationIsAskedAboutFirst` — two payouts are created and the database is cloned; in the original the first is sent and completes. On the clone `Recheck` runs until it returns the zero identifier: both are `submitted` with one unfinished submission, their owner's cancellation is `ErrStateConflict`, `ExpireDue` an hour later ends none. The worker on the clone then asks about both first: the first completes without a second record, the second is sent and completes. A reserved payout whose hold has ended is returned with an error and unchanged, and the next call goes past it. A second run finds none. `TestAPayoutRecheckedAfterADayIsOnlyAskedAbout` — one reserved payout that was never sent, rechecked 24 hours after it was created: the provider answers `not_found`, nothing is submitted, and it stays `outcome_unknown` with its money held. `TestALostPayoutIsNotPaidAgainWhilePaused` — the database is cloned; in the original a payout is created and paid. On the clone, paused, the same request under the same idempotency key is `ErrPaused`: one record at the simulator, no payout in the clone.
26. `TestRandomFaultsNeverLoseMoneyProperty` — 200 payouts with amounts from a fixed seed over all 21 scenarios, two processors, each of which drops its work after `begin` or before `record` once in ten times; the clock moves until only scenarios 8 and 18 are open: for every payout the simulator accepted, exactly one journal; for every other, none; `provider_payable` equals the sum of what completed, `fee_revenue` the sum of their fees; held equals what is still open.
27. `TestTimeoutsLeaveNoGoroutineBehind` — 200 submissions of scenario 2, sixteen at a time; the client's idle connections are closed; `runtime.NumGoroutine` returns to within five of what it was, polled with a deadline. (PHASE-07 test 7.)
28. `TestPayoutLogsCarryNoSecret` — tests 9 and 23 run with the log captured at `debug`: no account number, no secret, no provider text (`forged` of scenario 20), and no line that is not one JSON object.

`internal/platform/outbox`: 29. `TestTheWorkerMeasuresItsQueue` — a manual reader: a message handled 1,200 ms after it was due is in the bucket up to 2,500; one failure and one success count `retried` 1 and `processed` 1; an unknown topic counts `quarantined` under `unknown`.

`internal/platform/pgtest`: 30. `TestACloneHoldsWhatTheOriginalHeld` — a row is written, the database cloned, another row written to each: neither sees the other's; the roles can connect to both.

`cmd/worker`: 31. `TestTheWorkerFinishesAPayout` — the process's `run` with ticks the test owns, the simulator, one payout of scenario 5 created through the use case: `completed`. `TestTheWorkerStopsWhileAProviderIsSilent` — cancelled during a call that is not answered: `run` returns nil within a second, and the attempt is finished as `unknown`. `TestTheWorkerRefusesAPlainAddressOutsideDevelopment`.

`cmd/api/internal/server`: 32. `TestAPayoutShowsHowItEnded` — completed: `completed_at`, and `provider_reference_masked` is `****` and four characters; failed: `failure_category`; unknown: neither; none of them contains the whole provider reference.

33. `BenchmarkSettlePayout` — one payout from message to journal against a server that accepts at once. Not gated.

The pause. 34 to 36 are in `internal/payout`, 37 in `cmd/api/internal/server`, 38 in `cmd/dbctl`:

34. `TestNoPayoutIsCreatedWhilePaused` — after `PauseAfterRestore`, `Create` is `ErrPaused`, a `*identity.RefusedError` whose target is the wallet; there is no payout and no hold, and the quote is not used. A quote is still given; a reserved payout can still be cancelled; one that was submitted completes. `Measure` records `atlas.payout.paused` 1. After `Resume` the same quote, still in its five minutes, makes a payout, and the gauge is 0.
35. `TestAPauseWaitsForPayoutsCreatedConcurrently` — a creation is held open inside its transaction; a pause begun then has not returned; the creation commits, the pause follows, and the next creation is `ErrPaused`. Then twenty rounds of eight creations against one pause: the number of payouts read when the pause has returned is the number at the end of the round.
36. `TestAPauseIsLiftedByTwoMembersOfStaff` — table, each leaving the pause open: the same person twice; an identifier nobody has; a merchant's principal; a disabled workforce principal (`ErrTwoPeople`); evidence of 7 characters, of 201, and with a newline (`ErrEvidence`). With two active ones it is lifted, the row holds both, the evidence and the clock's time, and a second `Resume` is `ErrNotPaused`. The audit trail holds one `payout.pause` and one `payout.resume` by the system actor, naming the pause. `TestPausingTwiceLeavesOnePause` — restore points 10:00 and then 09:00, run at 11:00 and 12:00: one open row, from 09:00 to 12:00; a restore point after the clock's time is `ErrRestorePoint`. `TestTheAPICannotEndAPause` — as `atlas_api`, `INSERT`, `UPDATE` of each column and `DELETE` on `pauses` are `42501`; as `atlas_worker`, `DELETE` is.
37. `TestAPauseHoldsInEveryProcess` — two handlers over one database; the pause is made by the worker's role: both answer 409 `PAYOUTS_PAUSED` with `retryable` false and no `Retry-After`, each with one `refused` audit entry that names the wallet. A third handler, built afterwards, answers the same. After `Resume` the first key still gives its stored 409, and a new key gives 202.
38. `TestRecheckPausesFirst` — without `-restored-to`, and with a time in the future: exit code not 0, no pause, and the reserved payout is as it was. With one: the pause is open and the payout `submitted`; a payout the recheck passes over leaves the pause open and the exit code 1. `TestResumePayoutsCommand` — a missing flag, one person twice: exit code not 0 and still paused; then lifted, and the output names the interval and both people.

**Steps**

1. `pgtest.Clone` with test 30. The outbox metrics with test 29.
2. `provider.go` with tests 1–7.
3. The migration, the permission. `outcome.go`, `processor.go` with tests 8, 10–12, then 13–20.
4. `sweep.go` with tests 21 and 22. `recheck.go`, `pause.go`, their two commands and tests 25 and 34–38. Then tests 9, 23, 24, 26–28.
5. The worker with test 31, the message in `Create`, the API with test 32, the runbook. Deploy order in the pull request's text: migration, worker, API, because a worker without the handler quarantines the message.
6. Run the concurrency tests twenty times.

**Accept** `task check`; `task test:db`; `task test:db:repeat PKG=./internal/payout RUN=Concurrently`; `task db:drill`; by hand with `task up`, `run:api`, `run:worker` and `run:simulator`: a payout of NGN 10,000.00 completes in about a second; one of 10,000.02 shows `outcome_unknown` for about fifteen seconds and then completes; one of 10,000.01 fails and the balance is what it was; stop the simulator, create one, start it within a minute and see it complete; run `recheck-payouts` with the time of a minute ago, see a new payout refused with `PAYOUTS_PAUSED`, lift the pause with two seeded members of staff, and see one made.

**Do not** call the provider inside a transaction, treat a timeout as a decline, fail a payout by its age once it was sent, send under a second key, retry a call inside the client, follow a redirect, store or log an answer's body, add a callback, an event, a second provider, or a way to set a status by hand. Do not send without a committed hold. Do not add a sweeper to the ledger: only the payout knows whether its hold may expire. Do not keep the pause in configuration, in Redis or in memory, let it end by itself after a time, answer it with a 503, or stop anything else with it. Do not enter a lost payout by hand.

**Commit** `payout: submit to the provider and settle every outcome by evidence`

---
## P4-7 · Payout screens

**Goal** A person saves a bank account, sees when it can be paid, sees the whole cost before they send, and is told the truth about a payment the bank has not confirmed.

**Needs** P4-6, P3-5.

**Read first** `frontend.md` in full; P3-5 in full, whose form this one follows; `apps/web/src/features/transfers/`; `apps/web/src/app/principal.ts`, `shell.tsx`; `apps/web/src/routes/signed-out/page.tsx`; the step-up panel of P3-5.

**Contract first** Nothing changes.

**Create** `apps/web/src/features/payouts/`: `queries.ts` (below), `beneficiaries.tsx`, `send-to-bank.tsx`, `payout.tsx` (one payout and its status), `payouts.tsx` (the list), their tests. `src/api/operations.ts` gains `listBeneficiaries`, `createBeneficiary`, `deactivateBeneficiary`, `createExternalTransferQuote`, `createExternalTransfer`, `getExternalTransfer`, `listExternalTransfers` and `requestExternalTransferCancellation`, written as the others are. `src/api/keys.ts` gains:

```ts
export const beneficiaryKeys = {
  all: ["beneficiaries"] as const,
};

export const payoutKeys = {
  all: ["payouts"] as const,
  list: ["payouts", "list"] as const,
  detail: (id: string) => ["payouts", id] as const,
  /** click is a new value for every question, so none is answered from a cache. */
  check: (reference: string, click: string) => ["payouts", "check", reference, click] as const,
};
```

**`standing.ts` now keeps both kinds of payment.** P3-5 wrote it for transfers and forbade anything else in it; `frontend.md` §3 says that a second form that moves money shares the module and does not copy it. This is that second form. The file stays where it is and is replaced by:

```ts
// file: apps/web/src/features/transfers/standing.ts, whole
import { useSyncExternalStore } from "react";
import { sessionToken } from "../../api/client";
import { type ApiError, isApiError } from "../../api/error";
import { createExternalTransfer, createTransfer } from "../../api/operations";
import type { components } from "../../generated/openapi";

type Schemas = components["schemas"];

/** Who a transfer goes to, as the person saw it when they confirmed it. The request names it by token only. */
export type Recipient = {
  /** The wallet identifier the person entered. */
  readonly wallet: string;
  /** The owner's masked name, as the API gave it. */
  readonly name: string;
};

/** What the person confirmed about a payout: where it goes and what it costs. */
export type ConfirmedPayout = {
  readonly beneficiary: Schemas["Beneficiary"];
  readonly quote: Schemas["TransferQuote"];
};

/** One request to move money, with what makes every repeat the same request in the same session. */
type Request<K, Body> = {
  readonly kind: K;
  /** Who sent it and in which organization: a key counts only there. */
  readonly principal: string;
  readonly organization: string;
  /** The Idempotency-Key. */
  readonly key: string;
  /** The CSRF token of the session that sent it first. */
  readonly csrfToken: string;
  readonly body: Body;
};

// The two ways this app moves money, what the person confirmed before each was
// sent, and what the API answers.
type Attempts = {
  transfer: Request<"transfer", Schemas["CreateTransferRequest"]> & { readonly recipient: Recipient };
  payout: Request<"payout", Schemas["CreateExternalTransferRequest"]> & { readonly confirmed: ConfirmedPayout };
};
type Results = { transfer: Schemas["Transfer"]; payout: Schemas["ExternalTransfer"] };

export type Kind = keyof Attempts;
export type Attempt<K extends Kind = Kind> = Attempts[K];

/**
 * Where a payment stands between Send and an end the person has seen.
 *
 *   sending  a request is on its way; doubt: an earlier one got no usable answer
 *   unknown  no usable answer yet; repeatable is false once the session that sent it is gone
 *   refused  the API did not make the payment; the form shows why until the next Send
 *   sent     the API recorded the payment, and the receipt is on the screen
 *
 * For a payout, sent says that the API has it, not that the bank has: what the
 * bank did is the payout's own status, read from the API.
 */
export type Standing<K extends Kind = Kind> =
  | { readonly status: "sending"; readonly attempt: Attempt<K>; readonly doubt: boolean }
  | { readonly status: "unknown"; readonly attempt: Attempt<K>; readonly repeatable: boolean }
  | { readonly status: "refused"; readonly attempt: Attempt<K>; readonly error: ApiError }
  | { [P in K]: { readonly status: "sent"; readonly attempt: Attempt<P>; readonly result: Results[P] } }[K];

// This page's payments that the person has not seen the end of, at most one of
// each kind for each person and organization. They are kept here and not in a
// component, because a security boundary renders the page again while a request
// may still be unanswered (frontend.md F-6 names this exception). Memory only:
// nothing is stored (F-2).
let standing: readonly Standing[] = [];
// Whose payment of unknown outcome went when a session ended. Only the
// identifier is kept: the payment itself is forgotten with the session. The
// signed-out page says that one went, and so do the forms when the same person
// is signed in again on this page.
let lost: string | undefined;
const listeners = new Set<() => void>();

// Nothing here outlives the page, so while a payment has no known outcome the
// browser asks before the page is left.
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

function find(kind: Kind, principal: string, organization: string): Standing | undefined {
  return standing.find(
    ({ attempt }) => attempt.kind === kind && attempt.principal === principal && attempt.organization === organization,
  );
}

// A new key, and the CSRF token of the session as it is now.
function fresh(principal: string, organization: string) {
  return { principal, organization, key: crypto.randomUUID(), csrfToken: sessionToken() };
}

/** A new attempt to send a transfer to another wallet. */
export function newTransfer(
  principal: string,
  organization: string,
  recipient: Recipient,
  body: Schemas["CreateTransferRequest"],
): Attempt<"transfer"> {
  return { kind: "transfer", ...fresh(principal, organization), recipient, body };
}

/** A new attempt to send a payout to a bank. */
export function newPayout(
  principal: string,
  organization: string,
  confirmed: ConfirmedPayout,
  body: Schemas["CreateExternalTransferRequest"],
): Attempt<"payout"> {
  return { kind: "payout", ...fresh(principal, organization), confirmed, body };
}

/**
 * Sends an attempt and records where the payment then stands. It sends a new
 * attempt only while no payment of the same kind, person and organization is on
 * its way, unknown or on a receipt, and sends one again only if it is the very
 * attempt whose outcome is unknown. Anything else is rejected unsent: a second
 * key while the first has no end is how one payment becomes two.
 */
export async function send(attempt: Attempt): Promise<void> {
  const earlier = find(attempt.kind, attempt.principal, attempt.organization);
  const again = earlier?.status === "unknown" && earlier.repeatable && earlier.attempt === attempt;
  if (earlier && earlier.status !== "refused" && !again) {
    throw new Error("a payment of this kind has no end yet");
  }
  publish([...standing.filter((entry) => entry !== earlier), { status: "sending", attempt, doubt: again }]);
  try {
    settle(attempt, await request(attempt));
  } catch (cause) {
    settle(attempt, afterFailure(attempt, again, cause));
    throw cause;
  }
}

async function request(attempt: Attempt): Promise<Standing> {
  const options = { idempotencyKey: attempt.key, csrfToken: attempt.csrfToken };
  return attempt.kind === "transfer"
    ? { status: "sent", attempt, result: await createTransfer(attempt.body, options) }
    : { status: "sent", attempt, result: await createExternalTransfer(attempt.body, options) };
}

/** Where a payment stands after a request for it failed; doubt says the request was a repeat. */
export function afterFailure(attempt: Attempt, doubt: boolean, cause: unknown): Standing {
  // Only a refusal in the API's own form says anything about the payment. A
  // lost answer, an answer from something in between and a server failure do not.
  if (!isApiError(cause) || cause.code === "UNKNOWN" || cause.status >= 500 || (cause.retryable && !refusal(cause))) {
    return { status: "unknown", attempt, repeatable: true };
  }
  // The refusal of a first request, or the answer the API keeps under the key.
  if (!doubt || cause.recorded) return { status: "refused", attempt, error: cause };
  // A repeat refused before it ran says nothing about the first request. One
  // such refusal is final all the same: the CSRF token names the session that
  // sent the payment, and the API no longer knows that session.
  return { status: "unknown", attempt, repeatable: cause.code !== "CSRF_VALIDATION_FAILED" };
}

// refusal reports an answer that is marked retryable and is a refusal all the
// same: the payment was not made, and the same request may succeed another day,
// under another key.
function refusal(cause: ApiError): boolean {
  return cause.code === "BENEFICIARY_COOLING_OFF";
}

// settle records where an attempt stands once its request has ended, unless the
// payment was forgotten meanwhile: an answer must not bring it back.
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
 * Forgets every payment because the session ended. If one of unknown outcome
 * goes with them, whose it was is kept, however often the end is reported.
 */
export function forgetPayments(): void {
  lost ??= standing.find(inDoubt)?.attempt.principal;
  publish([]);
}

/**
 * Forgets what belongs to anyone but the person who is signed in now: their
 * payments, and that one of theirs went unconfirmed.
 */
export function forgetPerson(present: string): void {
  if (lost !== present) lost = undefined;
  publish(standing.filter((entry) => entry.attempt.principal === present));
}

/** The person has read that a payment of theirs went unconfirmed with a session. */
export function dismissLost(): void {
  lost = undefined;
  publish(standing);
}

/** Whether this page sent a payment whose outcome it does not know. */
export function unconfirmed(): boolean {
  return standing.some(inDoubt);
}

/** Where this person's payment of one kind in this organization stands, if one does. */
export function useStanding<K extends Kind>(kind: K, principal: string, organization: string): Standing<K> | undefined {
  // find compared the kind, which the compiler does not follow.
  return useSyncExternalStore(subscribe, () => find(kind, principal, organization) as Standing<K> | undefined);
}

/** Whether this person has a payment of unknown outcome in another organization. */
export function useUnconfirmedElsewhere(principal: string, organization: string): boolean {
  return useSyncExternalStore(subscribe, () =>
    standing.some(
      (entry) => entry.attempt.principal === principal && entry.attempt.organization !== organization && inDoubt(entry),
    ),
  );
}

/** Whether a session ended while this page had a payment of unknown outcome, and nobody has yet said they read so. */
export function useLostPayment(): boolean {
  return useSyncExternalStore(subscribe, () => lost !== undefined);
}
```

What changed for transfers is names only: `newAttempt` is `newTransfer`, `forgetTransfers` is `forgetPayments`, `useLostTransfer` is `useLostPayment`, a standing's `transfer` is its `result`, `useStanding` takes the kind first, and `send` returns nothing, because no form reads a mutation's result. `BENEFICIARY_COOLING_OFF` is the one refusal the catalogue marks retryable: it is an answer, not a doubt.

```ts
// file: apps/web/src/features/payouts/queries.ts
type Schemas = components["schemas"];
type Payout = Schemas["ExternalTransfer"];

/** The organization's saved bank accounts, newest first. */
export function useBeneficiaries() {
  return useQuery({
    queryKey: beneficiaryKeys.all,
    queryFn: ({ signal }) => listBeneficiaries({ signal }),
    // Whether one can be paid is the API's word. While one is too new, the
    // list is asked for again each minute, so it changes by itself.
    refetchInterval: (query) => (query.state.data?.data.some((b) => b.status === "cooling_off") ? 60_000 : false),
  });
}

export function useSaveBeneficiary() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (input: { key: string; body: Schemas["CreateBeneficiaryRequest"] }) =>
      createBeneficiary(input.body, { idempotencyKey: input.key }),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: beneficiaryKeys.all }),
    // The variables hold an account number. They go with the form.
    gcTime: 0,
  });
}

export function useDeactivateBeneficiary() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (input: { key: string; id: string; version: number }) =>
      deactivateBeneficiary(input.id, { idempotencyKey: input.key, ifMatch: `"${input.version}"` }),
    // After an error too: a stale version means the list is old.
    onSettled: () => queryClient.invalidateQueries({ queryKey: beneficiaryKeys.all }),
  });
}

/** Asks what a payout costs. A quote moves nothing, so one that was lost is asked for again under a new key. */
export function useQuotePayout() {
  return useMutation({
    mutationFn: (input: { key: string; body: Schemas["CreateTransferQuoteRequest"] }) =>
      createExternalTransferQuote(input.body, { idempotencyKey: input.key }),
  });
}

export function useSendPayout() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: send, // as useSendTransfer: the standing keeps the answer
    onSettled: () => {
      void queryClient.invalidateQueries({ queryKey: walletKeys.all });
      void queryClient.invalidateQueries({ queryKey: payoutKeys.list });
    },
  });
}

const final: readonly Payout["status"][] = ["completed", "failed", "cancelled"];

/** Whether a payout will never change again. A status this app does not know may still change. */
export function isFinal(payout: Payout): boolean {
  return final.includes(payout.status);
}

/** One payout, asked for again after 2, 4, 8, 16 and then every 30 seconds until it is final. */
export function usePayout(id: string) {
  const queryClient = useQueryClient();
  return useQuery({
    queryKey: payoutKeys.detail(id),
    queryFn: async ({ signal }) => {
      const before = queryClient.getQueryData<Payout>(payoutKeys.detail(id));
      const now = await getExternalTransfer(id, { signal });
      // It has just ended, so money was taken or given back.
      if (before && !isFinal(before) && isFinal(now)) {
        void queryClient.invalidateQueries({ queryKey: walletKeys.all });
        void queryClient.invalidateQueries({ queryKey: payoutKeys.list });
      }
      return now;
    },
    refetchInterval: ({ state }) => {
      if (state.data && isFinal(state.data)) return false;
      return Math.min(1000 * 2 ** Math.min(Math.max(state.dataUpdateCount, 1), 5), 30_000);
    },
  });
}

export function useCancelPayout() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (input: { key: string; id: string; version: number }) =>
      requestExternalTransferCancellation(input.id, { idempotencyKey: input.key, ifMatch: `"${input.version}"` }),
    // Returned, so the button stays pending until the page shows where the payout stands.
    onSettled: () =>
      Promise.all([
        queryClient.invalidateQueries({ queryKey: payoutKeys.all }),
        queryClient.invalidateQueries({ queryKey: walletKeys.all }),
      ]),
  });
}
```

`usePayouts` is the paged list of `payoutKeys.list`, as P3-5 pages the history. `usePayoutCheck` is `useTransferCheck` of P3-5 with `listExternalTransfers` and `payoutKeys.check`: the same options, and the source wallet read with it for the same reason. The refetching stops while the page is hidden, which is the library's default.

**Modify**

- `apps/web/src/features/transfers/`: the new names. In its texts, "A transfer you sent" stays where the form speaks about its own transfer.
- `src/app/principal.ts`: `forgetPayments()` for `forgetTransfers()`.
- `.agents/skills/atlas-house-rules/references/frontend.md` F-6 and §3: `standing.ts` keeps transfers and payouts, and both forms use it.
- `src/routes/signed-out/page.tsx`, the question of **Sign out** in `shell.tsx`, and the form's two notices (another organization; before you were signed out): the word "transfer" becomes "payment", because either kind may be meant, and "look for it in your transfers" becomes "look for it in your transfers and bank payments". The tests of P3-5 that quote these sentences change with them. Both forms show the two notices.
- `cmd/dbctl` `seed`, after the development wallets: one beneficiary of the development customer that can be paid at once, because no journey can wait a day. It runs as the migration role, in one transaction, and only where `ATLAS_ENV` is `local` or `test`. `cmd/dbctl/config.go` reads `ATLAS_PAYOUT_DIGEST_KEY` as well, and `seed` gives `Seed` that and `payout.NewSealingKeys`. It needs no opening key.

  ```go
  // file: internal/payout/seed.go

  // Seed saves an account for development that has cooled off already. Saving it
  // again changes nothing. It authorizes nobody and audits nothing: only
  // `dbctl seed` calls it.
  func Seed(ctx context.Context, tx pgx.Tx, keys *SealingKeys, digest logx.Secret, owner identity.TenantID, by identity.PrincipalID, at time.Time) error {
  	const institution, number = "SIM001", "0123456789"
  	account := logx.NewSecret(number)
  	ben := id.New[beneficiaryKind]()
  	sealed, err := keys.seal(account, ben, owner)
  	if err != nil {
  		return err
  	}
  	_, err = tx.Exec(ctx, insertBeneficiary, ben, owner, "Ada Obi", institution, sealed,
  		accountDigest(digest, owner, institution, account), number[len(number)-4:], by, at.Add(-2*coolingOff))
  	if err != nil {
  		return fmt.Errorf("seed beneficiary: %w", err)
  	}
  	return nil
  }
  ```

- The end-to-end stack starts the simulator beside the API and the worker, with the settings of `deploy/local/dev.env`.
- `src/routes/customer/page.tsx`, `src/routes/merchant/page.tsx`: under the transfer form, **Bank accounts**, **Send to a bank** and **Bank payments**, for the same principals. None has a path of its own, for the reason P3-5 gives: a step-up returns the browser to exactly these pages.

**Behaviour**

- **Bank accounts.** One row for each beneficiary: name, institution name, `masked_label`, status in words. The words are "Can be paid", "Too new to be paid: ready in 23 h 10 min" and "Removed"; for a status this app does not know, "Not available". The time left is `cooling_off_ends_at` less the moment the list was last read (`dataUpdatedAt`), rounded up to the minute; it is a help to the reader and decides nothing. When it runs out the row still says what the API last said. Empty list: "No bank accounts yet."
- **Add a bank account** has three fields: institution code, account number, name. It begins with the line "Saving a bank account needs you to verify it's you. Verify first, then fill in the form within five minutes." and a **Verify** button that starts the step-up for `beneficiary.create`. The page cannot know whether the person has just verified (`Principal` does not say), so both the line and the button are always there, and the form can be sent without them.
  - The number's field has `inputMode="numeric"`, `autoComplete="off"` and `spellCheck={false}`. What was typed is stripped of spaces and must then be 6 to 17 digits. The number lives in the form's state only, and the form empties it as soon as the account was saved.
  - The key is made when the person presses **Save**. When the answer was lost (`retryable`), the button becomes **Try again** and sends the same variables. Editing a field makes a new key.
  - `STEP_UP_REQUIRED` opens a dialog like P3-5's: "Saving a bank account needs you to verify it's you. After you verify you will come back to this page: enter the account again within five minutes." `CONFLICT`: "This account is already saved." `TRANSACTION_LIMIT_EXCEEDED`: "You have as many bank accounts as you can save. Remove one first." `VALIDATION_FAILED`: beside each field named.
  - Saved, the form says "Saved. You can pay it from" and the time at which `cooling_off_ends_at` falls.
- **Remove** asks first, in a dialog that names the account by its name and mask and says that payments already made to it go on. It sends the version the row was read with. `STEP_UP_REQUIRED` offers **Verify** for `beneficiary.deactivate`. `PRECONDITION_FAILED` and `BENEFICIARY_NOT_ACTIVE`: "This account has changed. Look at the list again."
- **Send to a bank** has two steps, and nothing is sent in the first.
  1. *What.* The source wallet, the bank account (a `<select>` of those with status `active`; the others are in it, disabled, with their status), amount, reference, optional description. Above it stand the same line and **Verify** button for `payout.create`: verifying first means that the quote is not lost to it. **See the cost** checks the fields as P3-5's form does and asks for a quote under a key made in that handler.
  2. *Confirm.* "Send NGN 25,000.00 to Ada Obi, Simulated Bank One, ****6789." with three lines: amount, fee, total. All three come from the quote; the browser adds nothing up. "This price is good for five minutes." **Send NGN 25,025.00** shows the total. **Back** returns to the fields, which still hold what was typed. The page does not read `expires_at`: a price that is too old is refused when it is used.
- **Send** follows P3-5 rule for rule, with `newPayout(principal, organization, { beneficiary, quote }, body)` and `useStanding("payout", …)`: one key until there is an end the person has seen, the same five places where a key is given up, the same read-only state, **Try again**, and **Start a new payment** behind the dialog that asks the API what it has under the reference. While a payout stands, the confirmation is drawn from `attempt.confirmed`.
- A refusal of the first request, by `code`:

  | Code | The person sees |
  |---|---|
  | `QUOTE_EXPIRED`, `QUOTE_MISMATCH` | "This price is no longer good. See the cost again." The form is at its first step and holds what was typed |
  | `BENEFICIARY_COOLING_OFF` | "This bank account is too new to be paid." and the time it can be paid from; the list is read again |
  | `BENEFICIARY_NOT_ACTIVE` | "This bank account was removed." and the first step |
  | `INSUFFICIENT_AVAILABLE_BALANCE` | "This wallet does not have enough available for the amount and the fee." |
  | `TRANSACTION_LIMIT_EXCEEDED` | "This is above what this wallet may send or pay out right now." |
  | `PAYOUTS_PAUSED` | "Payments to banks are paused while we check recent ones with the bank. This payment was not made. If you had sent it before, do not send it again: it may already have been paid." |
  | `STEP_UP_REQUIRED` | the dialog, for `payout.create`: "Sending to a bank needs you to verify it's you. After you verify, you will come back to this page: enter the payment again within five minutes." |
  | `WALLET_FROZEN`, `VALIDATION_FAILED`, the two CSRF codes, anything else | as P3-5 |

  A refusal of **See the cost** uses the same table; `CURRENCY_MISMATCH` is "This bank account holds another currency than the wallet."
- **The receipt is not the end of a payout.** After the 202 the form gives way to the payout itself (`payout.tsx`), read with `usePayout`: destination, amount, fee, total, reference, time, identifier, and its status in words. **Send another** calls `dismiss`.

  | Status | The person sees |
  |---|---|
  | `funds_reserved` | "Waiting to be sent. The money is set aside." and **Cancel** |
  | `submitted` | "Being sent to the bank." |
  | `outcome_unknown` | "The bank has not confirmed this payment yet. It may already be on its way. Do not send it again. The money stays set aside until the bank answers." |
  | `completed` | "Paid", the time, and the bank's reference as the API masks it |
  | `failed` | by `failure_category`: `destination_rejected` "The bank could not find this account."; `provider_declined` "The bank did not accept this payment."; `not_submitted` "We could not reach the bank in time, so nothing was sent."; then always "The money and the fee are back in your wallet." |
  | `cancelled` | "Cancelled. The money is back in your wallet." |
  | any other | "In progress" |

  The text is in an element with `role="status"`, so a change is announced. When a payout becomes final the wallets are read again, once: `usePayout` does it in its `queryFn`, and no effect is needed.
- **Cancel** sends the version the page last read. `TRANSFER_STATE_CONFLICT` and `PRECONDITION_FAILED`: "It was too late to cancel: the payment had been sent." and the payout is read again. A lost answer is repeated with the same key.
- **Bank payments** lists them newest first: destination name and mask, total, status in words, time, reference. Choosing one shows the same `payout.tsx`. "Load more" while `has_more`.

**Tests first** (the rules of P3-5 for files that keep state apply: every file calls `forgetPerson("")` and `forgetSession()` in `afterEach`)

1. `standing.test.ts` — P3-5's tests 2 and 3 under the new names, for both kinds. New: a payout and a transfer of one person and organization stand side by side and neither sees the other; `unconfirmed()` is true while either is in doubt; a first 409 `BENEFICIARY_COOLING_OFF` with `retryable: true` gives `refused`, and a 409 `IDEMPOTENCY_REQUEST_IN_PROGRESS` with `retryable: true` gives `unknown`.
2. `an account number leaves the page with the form` — after saving, the field is empty, and the number is in no element, no query and no mutation of the `QueryClient`; the request carried it once. After a lost answer **Try again** sends the same key and body; after a field was edited the next request has another key.
3. `a bank account says when it can be paid` — a list with `cooling_off_ends_at` 90 minutes and 30 seconds after the read: "ready in 1 h 31 min", and it is disabled in the form's list; after the next read says `active` it can be chosen. A status `blocked` shows "Not available".
4. `removing asks first and sends the version` — **Go back** sends nothing; the request has `If-Match: "1"`; a 412 shows its message and the list is read again.
5. `nothing is sent before the cost was seen` — **See the cost** makes one request to `/v1/external-transfers/quotes` and none to `/v1/external-transfers`. The confirmation shows `NGN 25,000.00`, `NGN 25.00` and `NGN 25,025.00` as the quote gave them. A quote whose `total_debit` is one kobo more than the sum is shown as it was given.
6. `sends the payout once` — the body names the wallet, the beneficiary, the quote and the reference, and no amount; two clicks in one tick send one request.
7. `keeps one key until the outcome is known` — P3-5's test 6 for a payout, and its tests 7 and 8 with the list of payouts.
8. `shows each refusal where it belongs` — one case for each row of the table.
9. `follows a payout until it ends` — with a fake clock: `funds_reserved`, `submitted`, `outcome_unknown`, `completed` are answered in turn; the requests come 2, 4, 8 and 16 seconds apart and stop after the last. Each text is as the table says, and `outcome_unknown` offers no button that sends or cancels.
10. `a payout that ends refreshes the wallets once`.
11. `cancels what was not sent` — `If-Match` carries the version read last; a 409 shows the sentence about being too late.
12. `asks for verification where it is needed` — each of the three **Verify** buttons posts its own action; a `STEP_UP_REQUIRED` opens the dialog.
13. `renders a hostile name as text` — `<img src=x onerror=alert(1)>` as a beneficiary's name, in the list, the confirmation and the payout.
14. End to end, three journeys after those of P3-5; the stack runs the simulator. The seeded customer has one account that can be paid. *One:* the customer verifies, saves `0123456780` at `SIM001`, and sees it as too new. *Two:* the customer verifies, sends `1,000.00` NGN to the seeded account, sees the fee `NGN 10.00`, confirms, and sees "Paid"; the balance has fallen by `NGN 1,010.00`. *Three:* the same with `1,000.02`: the page says that the bank has not confirmed, `held` shows `NGN 1,010.02`, and then "Paid".

**Accept** `task check:web`; `task e2e`.

**Do not** keep an account number anywhere but the field it was typed in, add a fee or a total in the browser, decide from the browser's clock whether an account can be paid or a price is good, say that a payout failed because an answer was slow, offer to send again while an outcome is unknown, poll a payout that has ended, copy `standing.ts`, or show the provider's own words.

**Commit** `web: pay a bank account and follow the payment`

---
## P4-8 · Notice of a new bank account

**Goal** When a bank account is saved, the people who can stop a fraud are told while it cannot be paid yet, and a mail service that is down never keeps an account from being saved or a notice from being sent later.

**Needs** P4-2, P4-5, P4-6; the journey needs P4-7.

**Read first** `DECISIONS.md` 3.5, 3.18, 6.15, 8.1…8.6; `go.md` G-14…G-33, §11; `sql.md` §1, §3; `testing.md` §3; `CreateBeneficiary` (P4-2); `internal/payout/provider/provider.go` and the changes to `cmd/worker` (P4-6); `internal/simulator/server.go` (P4-5); R2-8; the role grants of R4-3.

**Contract first** Nothing changes. The PRD has no operation for reading notices, and D-40 asks for none. `EVENT_CATALOG.md` and `asyncapi.yaml` do not change either: `notice.deliver` is work for this program's own worker, like `payout.submit`, and not an event that something else may subscribe to.

**How a notice travels**

1. `payout.Service.CreateBeneficiary` calls `notification.BeneficiarySaved` in its own transaction. That writes one notice, one delivery for each person who is told, and one outbox message for each delivery. All of it commits with the beneficiary or not at all.
2. The worker takes a message, looks at who the recipient is *now*, writes the text, and gives it to the mail service under the delivery's identifier as the key.
3. It records `sent`. A worker that dies between 2 and 3 sends again under the same key, and the mail service keeps one message.

Each person has a delivery of their own, so one that fails does not send the others' again.

**Who is told** is decided when the account is saved: every active member whose role grants `beneficiary.notice`, and the member who saved it. It is decided from the grants and not from the name of a role (`DECISIONS.md` 3.5). At delivery it is checked again: a person who is no longer an active member of that organization, or who was told because of a permission that their role no longer grants, is skipped, and the delivery says so.

**What the mail service promises.** It is the simulator process, at paths of its own and with a secret of its own, because it stands for another company than the payout provider.

| Request | Answer |
|---|---|
| `POST /mail` with `Idempotency-Key` and the body `{"recipient", "subject", "text"}`; `recipient` is a principal's identifier | `202`. The same key again is `202` and changes nothing, whatever the body says: the first message under a key is the message |
| `GET /mail?recipient=usr_…` | `200 {"data": [{"recipient", "subject", "text", "requests", "received_at"}]}`, oldest first, at most 100; `requests` is how often its key was sent. It is there for tests and for a person at a development stack |

The service answers for a mailbox and never says which address it has: there is none to show or to mask, because Atlas does not send one and the simulator invents none. The process runs only where `ATLAS_ENV` is `local` or `test` (P4-5), so nobody can list messages anywhere else. In any other environment `ATLAS_MAIL_URL` would name a real service with the same interface. None exists, and nothing in this project sends a real email.

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_notification.sql` | below |
| `db/migrations/NNNN_simulator_mail.sql` | below |
| `db/migrations/NNNN_identity_notice_permissions.sql` | `beneficiary.notice` for `customer_self`, `merchant_admin` and `merchant_security_admin`; `notice.deliver` and `notice.resend` in the catalogue, granted to no role |
| `internal/identity/recipients.go` | who may be told, and what they are called |
| `internal/notification/notification.go` | the record |
| `internal/notification/deliver.go` | the worker's half |
| `internal/notification/mail.go` | the client of the mail service |
| `internal/simulator/mail.go` | the mail service |
| `docs/runbooks/NOTICES.md` | one page: what a notice is; that `atlas.notice.undelivered` above zero means somebody has not been told of a new bank account; to look first at whether the mail service answers, then to run `dbctl resend-notices`, and that running it twice sends nobody a second message; that a quarantined `notice.deliver` message is left as it is, because the command makes a new one |
| tests | below |

```sql
-- file: db/migrations/NNNN_notification.sql
CREATE SCHEMA atlas_notification AUTHORIZATION atlas_migration;
REVOKE ALL ON SCHEMA atlas_notification FROM PUBLIC;
GRANT USAGE ON SCHEMA atlas_notification TO atlas_api, atlas_worker, atlas_reporting_read;

-- Something an organization is told. The text is written when it is sent; this
-- is what it is written from. An account number is here as four digits only.
CREATE TABLE atlas_notification.notices (
    notice_id        uuid        NOT NULL,
    owner_id         uuid        NOT NULL,  -- the organization that is told
    kind             text        NOT NULL,
    subject_id       uuid        NOT NULL,  -- the beneficiary
    actor_id         uuid        NOT NULL,  -- the member who saved it
    institution_name text        NOT NULL,
    account_last4    text        NOT NULL,
    payable_from     timestamptz NOT NULL,
    created_at       timestamptz NOT NULL,  -- when the beneficiary was saved
    CONSTRAINT notices_pkey PRIMARY KEY (notice_id),
    CONSTRAINT notices_kind_subject_id_key UNIQUE (kind, subject_id),
    CONSTRAINT notices_kind_check CHECK (kind IN ('beneficiary_saved')),
    CONSTRAINT notices_institution_name_check CHECK (char_length(institution_name) BETWEEN 1 AND 100),
    CONSTRAINT notices_account_last4_check CHECK (account_last4 ~ '^[0-9]{4}$'),
    CONSTRAINT notices_payable_from_check CHECK (payable_from >= created_at)
);

-- One person who is to be told. It ends once, as sent or as skipped.
CREATE TABLE atlas_notification.deliveries (
    delivery_id  uuid        NOT NULL,
    notice_id    uuid        NOT NULL,
    recipient_id uuid        NOT NULL,  -- a principal; no address is stored
    created_at   timestamptz NOT NULL,
    outcome      text,                  -- NULL while it is still to be done
    ended_at     timestamptz,
    CONSTRAINT deliveries_pkey PRIMARY KEY (delivery_id),
    CONSTRAINT deliveries_notice_id_recipient_id_key UNIQUE (notice_id, recipient_id),
    CONSTRAINT deliveries_notice_id_fkey FOREIGN KEY (notice_id) REFERENCES atlas_notification.notices (notice_id),
    CONSTRAINT deliveries_outcome_check CHECK (outcome IN ('sent', 'skipped')),
    CONSTRAINT deliveries_ended_at_check CHECK ((outcome IS NULL) = (ended_at IS NULL))
);
-- Who has not been told yet, oldest first. It holds only those.
CREATE INDEX deliveries_created_at_idx ON atlas_notification.deliveries (created_at) WHERE outcome IS NULL;

-- The API writes notices and reads none.
GRANT INSERT (notice_id, owner_id, kind, subject_id, actor_id, institution_name, account_last4, payable_from, created_at)
    ON atlas_notification.notices TO atlas_api;
GRANT INSERT (delivery_id, notice_id, recipient_id, created_at) ON atlas_notification.deliveries TO atlas_api;
GRANT SELECT ON atlas_notification.notices TO atlas_worker, atlas_reporting_read;
GRANT SELECT, UPDATE (outcome, ended_at) ON atlas_notification.deliveries TO atlas_worker;
GRANT SELECT ON atlas_notification.deliveries TO atlas_reporting_read;

-- Whether a recipient is still a member, and what a member is called. The
-- worker's role has read three columns of principals since P4-6.
GRANT SELECT (display_name) ON atlas_identity.principals TO atlas_worker;
GRANT SELECT (tenant_id, principal_id, role_id, status) ON atlas_identity.memberships TO atlas_worker;
GRANT SELECT (tenant_id, status) ON atlas_identity.organizations TO atlas_worker;
GRANT SELECT (role_id, standing_status) ON atlas_identity.role_catalogue TO atlas_worker;
GRANT SELECT (role_id, permission_id) ON atlas_identity.role_permissions TO atlas_worker;
```

`subject_id` has no foreign key: the payout module imports this one, and a reference back would tie the two both ways. Nothing deletes a beneficiary, so it cannot point at nothing.

```sql
-- file: db/migrations/NNNN_simulator_mail.sql
-- What the simulated mail service received. Like the rest of this schema it
-- stands for another company's database.
CREATE TABLE atlas_simulator.mails (
    mail_id         uuid        NOT NULL,
    idempotency_key text        NOT NULL,
    recipient       text        NOT NULL,  -- as the caller named them; no address
    subject         text        NOT NULL,
    body            text        NOT NULL,
    requests        integer     NOT NULL,  -- how often the key was sent
    received_at     timestamptz NOT NULL,
    CONSTRAINT mails_pkey PRIMARY KEY (mail_id),
    CONSTRAINT mails_idempotency_key_key UNIQUE (idempotency_key),
    CONSTRAINT mails_idempotency_key_check CHECK (char_length(idempotency_key) BETWEEN 1 AND 64),
    CONSTRAINT mails_recipient_check CHECK (char_length(recipient) BETWEEN 1 AND 64),
    CONSTRAINT mails_requests_check CHECK (requests >= 1)
);
CREATE INDEX mails_recipient_mail_id_idx ON atlas_simulator.mails (recipient, mail_id);

GRANT SELECT, INSERT, UPDATE (requests) ON atlas_simulator.mails TO atlas_simulator;
```

```go
// file: internal/identity/recipients.go

const (
	membersHolding = `
		SELECT m.principal_id
		FROM atlas_identity.memberships m
		JOIN atlas_identity.principals p ON p.principal_id = m.principal_id
		JOIN atlas_identity.organizations o ON o.tenant_id = m.tenant_id
		JOIN atlas_identity.role_catalogue r ON r.role_id = m.role_id
		JOIN atlas_identity.role_permissions g ON g.role_id = m.role_id
		WHERE m.tenant_id = $1 AND g.permission_id = $2
		  AND m.status = 'active' AND p.status = 'active' AND o.status = 'active' AND r.standing_status = 'enabled'
		ORDER BY m.principal_id`
	memberNow = `
		SELECT r.standing_status = 'enabled' AND EXISTS (
			SELECT FROM atlas_identity.role_permissions g WHERE g.role_id = m.role_id AND g.permission_id = $3)
		FROM atlas_identity.memberships m
		JOIN atlas_identity.principals p ON p.principal_id = m.principal_id
		JOIN atlas_identity.organizations o ON o.tenant_id = m.tenant_id
		JOIN atlas_identity.role_catalogue r ON r.role_id = m.role_id
		WHERE m.tenant_id = $1 AND m.principal_id = $2
		  AND m.status = 'active' AND p.status = 'active' AND o.status = 'active'`
	principalName = `SELECT display_name FROM atlas_identity.principals WHERE principal_id = $1`
)

// MembersHolding returns the active members of tenant whose role grants p. It
// does not authorize: it is for a use case that tells them something.
func MembersHolding(ctx context.Context, db pg.DB, tenant TenantID, p Permission) ([]PrincipalID, error) {
	rows, err := db.Query(ctx, membersHolding, tenant, string(p))
	if err != nil {
		return nil, fmt.Errorf("find members by permission: %w", err)
	}
	members, err := pgx.CollectRows(rows, pgx.RowTo[PrincipalID])
	if err != nil {
		return nil, fmt.Errorf("find members by permission: %w", err)
	}
	return members, nil
}

// MemberNow reports whether principal is an active member of tenant, and
// whether their role grants p. It does not authorize.
func MemberNow(ctx context.Context, db pg.DB, tenant TenantID, principal PrincipalID, p Permission) (member, holds bool, err error) {
	err = db.QueryRow(ctx, memberNow, tenant, principal, string(p)).Scan(&holds)
	if errors.Is(err, pgx.ErrNoRows) {
		return false, false, nil
	}
	if err != nil {
		return false, false, fmt.Errorf("look up member: %w", err)
	}
	return true, holds, nil
}

// PrincipalName returns the name a principal shows to others. It does not
// authorize, and the text was chosen by that person: treat it as hostile.
func PrincipalName(ctx context.Context, db pg.DB, principal PrincipalID) (string, error) {
	var name string
	if err := db.QueryRow(ctx, principalName, principal).Scan(&name); err != nil {
		return "", fmt.Errorf("load principal name: %w", err)
	}
	return name, nil
}
```

```go
// file: internal/notification/notification.go

// Package notification tells the members of an organization that something
// happened. It has one kind of notice: a bank account was saved.
package notification

// DeliverTopic is the outbox topic that sends one notice to one person.
const DeliverTopic = "notice.deliver"

const beneficiarySaved = "beneficiary_saved"

type (
	noticeKind   struct{}
	deliveryKind struct{}
	messageKind  struct{}
)

func (noticeKind) Prefix() string   { return "ntc" }
func (deliveryKind) Prefix() string { return "ntd" }
func (messageKind) Prefix() string  { return "ntm" }

// DeliveryID identifies one notice to one person. It is also the key under
// which the mail service is asked, so it sends one message for it.
type DeliveryID = id.ID[deliveryKind]

type deliverMessage struct {
	DeliveryID DeliveryID `json:"delivery_id"`
}

// Saved is what is told about a bank account that was saved. It has no field
// for the account number.
type Saved struct {
	Owner       identity.TenantID
	Beneficiary [16]byte
	By          identity.PrincipalID
	Institution string // its name
	Last4       string
	PayableFrom time.Time
	At          time.Time
}

const (
	insertNotice = `
		INSERT INTO atlas_notification.notices
			(notice_id, owner_id, kind, subject_id, actor_id, institution_name, account_last4, payable_from, created_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`
	insertDelivery = `
		INSERT INTO atlas_notification.deliveries (delivery_id, notice_id, recipient_id, created_at)
		VALUES ($1, $2, $3, $4)`
)

// BeneficiarySaved records who has to be told that a bank account was saved,
// and queues one message for each of them. Call it in the transaction that
// saves the account: it authorizes nothing and is part of that change.
func BeneficiarySaved(ctx context.Context, tx pgx.Tx, s Saved) error {
	recipients, err := identity.MembersHolding(ctx, tx, s.Owner, identity.BeneficiaryNotice)
	if err != nil {
		return err
	}
	// Whoever saved it is told in any case: a thief acts in their name.
	if !slices.Contains(recipients, s.By) {
		recipients = append(recipients, s.By)
	}
	notice := id.New[noticeKind]()
	_, err = tx.Exec(ctx, insertNotice, notice, s.Owner, beneficiarySaved, pgtype.UUID{Bytes: s.Beneficiary, Valid: true},
		s.By, s.Institution, s.Last4, s.PayableFrom, s.At)
	if err != nil {
		return fmt.Errorf("insert notice: %w", err)
	}
	for _, recipient := range recipients {
		delivery := id.New[deliveryKind]()
		if _, err := tx.Exec(ctx, insertDelivery, delivery, notice, recipient, s.At); err != nil {
			return fmt.Errorf("insert notice delivery: %w", err)
		}
		if err := enqueue(ctx, tx, delivery.Bytes(), delivery, s.At); err != nil {
			return err
		}
	}
	return nil
}

func enqueue(ctx context.Context, tx pgx.Tx, message [16]byte, delivery DeliveryID, at time.Time) error {
	payload, err := json.Marshal(deliverMessage{DeliveryID: delivery})
	if err != nil {
		return fmt.Errorf("encode notice message: %w", err)
	}
	return outbox.Add(ctx, tx, message, DeliverTopic, payload, at)
}
```

```go
// file: internal/notification/deliver.go

const (
	sent    = "sent"
	skipped = "skipped"

	// undeliveredAfter is when a delivery without an end has used up the
	// outbox's ten attempts, which take 13.5 minutes.
	undeliveredAfter = 15 * time.Minute
	resendBatch      = 100
)

// Deliverer sends notices. The worker runs it.
type Deliverer struct {
	pool  *pgxpool.Pool
	now   func() time.Time
	authz *identity.Authorizer
	mail  *Mail

	deliveries  metric.Int64Counter // by outcome
	undelivered metric.Int64Gauge
}

func NewDeliverer(pool *pgxpool.Pool, now func() time.Time, authz *identity.Authorizer, mail *Mail, meter metric.Meter) (*Deliverer, error) {
	deliveries, err1 := meter.Int64Counter("atlas.notice.deliveries",
		metric.WithDescription("Notices handled for one person each, by outcome: sent, skipped or failed."))
	undelivered, err2 := meter.Int64Gauge("atlas.notice.undelivered",
		metric.WithDescription("People who should have been told of a new bank account 15 minutes ago and were not."))
	if err := errors.Join(err1, err2); err != nil {
		return nil, fmt.Errorf("register notice metrics: %w", err)
	}
	return &Deliverer{pool: pool, now: now, authz: authz, mail: mail, deliveries: deliveries, undelivered: undelivered}, nil
}

// delivery is one notice to one person, as it is stored.
type delivery struct {
	id          DeliveryID
	owner       identity.TenantID
	recipient   identity.PrincipalID
	by          identity.PrincipalID
	institution string
	last4       string
	payableFrom time.Time
	savedAt     time.Time
	ended       bool
}

func (d delivery) resource() identity.Resource {
	return identity.Resource{Type: "notice_delivery", ID: d.id.Bytes(), Tenant: d.owner}
}

const (
	selectDelivery = `
		SELECT d.delivery_id, n.owner_id, d.recipient_id, n.actor_id, n.institution_name, n.account_last4,
		       n.payable_from, n.created_at, d.outcome IS NOT NULL
		FROM atlas_notification.deliveries d
		JOIN atlas_notification.notices n ON n.notice_id = d.notice_id
		WHERE d.delivery_id = $1`
	endDelivery = `
		UPDATE atlas_notification.deliveries
		SET outcome = $2, ended_at = $3
		WHERE delivery_id = $1 AND outcome IS NULL`
)

// Deliver handles DeliverTopic. No transaction is open while the mail service
// is asked. A message that comes twice asks twice under one key.
func (n *Deliverer) Deliver(ctx context.Context, m outbox.Message) error {
	err := n.deliver(ctx, m)
	if err != nil {
		n.count(ctx, "failed")
	}
	return err
}

func (n *Deliverer) deliver(ctx context.Context, m outbox.Message) error {
	var msg deliverMessage
	if err := json.Unmarshal(m.Payload, &msg); err != nil || msg.DeliveryID.IsZero() {
		return errors.New("notification: unreadable message")
	}
	var d delivery
	err := n.pool.QueryRow(ctx, selectDelivery, msg.DeliveryID).Scan(&d.id, &d.owner, &d.recipient, &d.by,
		&d.institution, &d.last4, &d.payableFrom, &d.savedAt, &d.ended)
	if err != nil {
		return fmt.Errorf("load notice delivery: %w", err)
	}
	if d.ended {
		return nil
	}
	member, holds, err := identity.MemberNow(ctx, n.pool, d.owner, d.recipient, identity.BeneficiaryNotice)
	if err != nil {
		return err
	}
	// Whoever saved the account is told as a member, everyone else for the
	// permission.
	if !member || !holds && d.recipient != d.by {
		return n.end(ctx, d, skipped)
	}
	name := ""
	if d.recipient != d.by {
		if name, err = identity.PrincipalName(ctx, n.pool, d.by); err != nil {
			return err
		}
	}
	if err := n.mail.send(ctx, d.id.String(), d.recipient.String(), subject, text(d, name)); err != nil {
		return err
	}
	return n.end(ctx, d, sent)
}

// end records what became of a delivery. If another worker did so first,
// nothing changes and nothing is counted.
func (n *Deliverer) end(ctx context.Context, d delivery, outcome string) error {
	ended := false
	err := pg.InTx(ctx, n.pool, func(tx pgx.Tx) error {
		allowed, err := n.authz.Require(ctx, tx, identity.System(), identity.NoticeDeliver, d.resource())
		if err != nil {
			return err
		}
		at := n.now()
		tag, err := tx.Exec(ctx, endDelivery, d.id, outcome, at)
		if err != nil {
			return fmt.Errorf("end notice delivery: %w", err)
		}
		if ended = tag.RowsAffected() == 1; !ended {
			return nil
		}
		return allowed.Audit(ctx, tx, at)
	})
	if err == nil && ended {
		n.count(ctx, outcome)
	}
	return err
}

func (n *Deliverer) count(ctx context.Context, outcome string) {
	n.deliveries.Add(ctx, 1, metric.WithAttributes(attribute.String("outcome", outcome)))
}

const subject = "A new bank account was saved in Atlas"

// text is the message. by is empty when the reader is the one who saved the
// account. It holds no link, so that a message with one is not from Atlas.
func text(d delivery, by string) string {
	who := "You"
	if by != "" {
		who = plain(by)
	}
	const stamp = "2 January 2006, 15:04 UTC"
	return who + " saved a new bank account that your organization can pay.\n\n" +
		"Bank: " + d.institution + "\n" +
		"Account: ****" + d.last4 + "\n" +
		"Saved: " + d.savedAt.UTC().Format(stamp) + "\n" +
		"Can be paid from: " + d.payableFrom.UTC().Format(stamp) + "\n\n" +
		"If you expected this, you have nothing to do.\n\n" +
		"If you did not, act before the account can be paid. Sign in to Atlas, open Bank accounts and remove it. " +
		"If you cannot remove it, ask an administrator of your organization to. " +
		"Then have an administrator look at the member who saved it.\n\n" +
		"This message has no link, and Atlas never asks for a password or a code by mail.\n"
}

// plain keeps letters, digits and single spaces, with the hyphen and the
// apostrophe, of a name somebody chose for themselves, so that it can hold
// neither a line of its own nor an address that a mail program makes a link.
func plain(name string) string {
	kept := strings.Map(func(r rune) rune {
		if unicode.IsLetter(r) || unicode.IsMark(r) || unicode.IsDigit(r) || r == '-' || r == '\'' {
			return r
		}
		return ' '
	}, name)
	if kept = strings.Join(strings.Fields(kept), " "); kept != "" {
		return kept
	}
	return "A member of your organization"
}

const (
	countUndelivered = `
		SELECT count(*) FROM atlas_notification.deliveries WHERE outcome IS NULL AND created_at <= $1`
	// Those that came after the last one handled, so that a run ends.
	selectUndelivered = `
		SELECT d.delivery_id, n.owner_id
		FROM atlas_notification.deliveries d
		JOIN atlas_notification.notices n ON n.notice_id = d.notice_id
		WHERE d.outcome IS NULL AND d.created_at <= $1 AND d.delivery_id > $2
		ORDER BY d.delivery_id
		LIMIT $3`
)

// Measure records how many people should have been told and were not.
func (n *Deliverer) Measure(ctx context.Context) error {
	var count int64
	if err := n.pool.QueryRow(ctx, countUndelivered, n.now().Add(-undeliveredAfter)).Scan(&count); err != nil {
		return fmt.Errorf("count undelivered notices: %w", err)
	}
	n.undelivered.Record(ctx, count)
	return nil
}

// Resend queues a new message for up to a hundred deliveries that have used up
// their attempts and follow after. It returns how many it queued and the last
// of them; zero ends a run. The mail service still sees each delivery's own
// key, so nobody gets a second message.
func Resend(ctx context.Context, tx pgx.Tx, authz *identity.Authorizer, after DeliveryID, at time.Time) (int, DeliveryID, error) {
	rows, err := tx.Query(ctx, selectUndelivered, at.Add(-undeliveredAfter), after.Bytes(), resendBatch)
	if err != nil {
		return 0, after, fmt.Errorf("load undelivered notices: %w", err)
	}
	due, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (delivery, error) {
		var d delivery
		err := row.Scan(&d.id, &d.owner)
		return d, err
	})
	if err != nil {
		return 0, after, fmt.Errorf("load undelivered notices: %w", err)
	}
	for _, d := range due {
		allowed, err := authz.Require(ctx, tx, identity.System(), identity.NoticeResend, d.resource())
		if err != nil {
			return 0, after, err
		}
		if err := enqueue(ctx, tx, id.New[messageKind]().Bytes(), d.id, at); err != nil {
			return 0, after, err
		}
		if err := allowed.Audit(ctx, tx, at); err != nil {
			return 0, after, err
		}
		after = d.id
	}
	return len(due), after, nil
}
```

```go
// file: internal/notification/mail.go

const mailTimeout = 10 * time.Second

// Mail is the client of the mail service. It is safe for use by several
// goroutines.
type Mail struct {
	http   *http.Client
	url    string
	bearer logx.Secret
}

// NewMail returns a client of the mail service at base.
func NewMail(base string, secret logx.Secret) (*Mail, error) {
	u, err := url.Parse(base)
	if err != nil || (u.Scheme != "https" && u.Scheme != "http") || u.Host == "" || u.User != nil || u.RawQuery != "" {
		return nil, errors.New("notification: the mail address is not an http or https URL") // the cause could repeat a secret
	}
	return &Mail{
		url:    u.JoinPath("mail").String(),
		bearer: logx.NewSecret("Bearer " + base64.RawURLEncoding.EncodeToString([]byte(secret.Reveal()))),
		http: &http.Client{
			Timeout: mailTimeout,
			// A redirect would take the secret and the message elsewhere.
			CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
			Transport: &http.Transport{
				// No Proxy: the environment does not decide where notices go.
				MaxResponseHeaderBytes: 16 << 10,
				MaxIdleConnsPerHost:    16,
				IdleConnTimeout:        time.Minute,
			},
		},
	}, nil
}

type mailBody struct {
	Recipient string `json:"recipient"`
	Subject   string `json:"subject"`
	Text      string `json:"text"`
}

// send asks the service to deliver one message. Only 202 means that it will;
// after any error it may or may not have it, and is asked again under the same
// key. The error is stored with the outbox message, so it holds a status and
// nothing of the message.
func (m *Mail) send(ctx context.Context, key, recipient, subject, text string) error {
	encoded, err := json.Marshal(mailBody{Recipient: recipient, Subject: subject, Text: text})
	if err != nil {
		return errors.New("notification: the message cannot be encoded")
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, m.url, bytes.NewReader(encoded))
	if err != nil {
		return errors.New("notification: the mail request cannot be built")
	}
	req.Header.Set("Authorization", m.bearer.Reveal())
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Idempotency-Key", key)
	resp, err := m.http.Do(req)
	if err != nil {
		return errors.New("notification: the mail service gave no answer")
	}
	defer resp.Body.Close()
	_, _ = io.CopyN(io.Discard, resp.Body, 4<<10) // so that the connection can be used again
	if resp.StatusCode != http.StatusAccepted {
		return fmt.Errorf("notification: the mail service answered %d", resp.StatusCode)
	}
	return nil
}
```

```go
// file: internal/simulator/mail.go

// maxMail is above what Atlas writes: about 1 KiB.
const maxMail = 16 << 10

// Mailboxes stands for a mail service. It delivers to nobody and keeps what it
// received.
type Mailboxes struct {
	pool   *pgxpool.Pool
	now    func() time.Time
	secret []byte
	log    *slog.Logger
}

// NewMailboxes returns a mail service that keeps its messages in pool's
// database. secret is the 32 bytes both sides hold.
func NewMailboxes(pool *pgxpool.Pool, now func() time.Time, secret logx.Secret, log *slog.Logger) *Mailboxes {
	return &Mailboxes{pool: pool, now: now, secret: []byte(secret.Reveal()), log: log}
}

// Handler serves POST and GET /mail.
func (m *Mailboxes) Handler() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("POST /mail", m.post)
	mux.HandleFunc("GET /mail", m.list)
	return guarded(m.secret, mux)
}

type mailKind struct{}

func (mailKind) Prefix() string { return "sml" }

const (
	// The first message under a key is the message.
	insertMail = `
		INSERT INTO atlas_simulator.mails AS m
			(mail_id, idempotency_key, recipient, subject, body, requests, received_at)
		VALUES ($1, $2, $3, $4, $5, 1, $6)
		ON CONFLICT (idempotency_key) DO UPDATE SET requests = m.requests + 1`
	selectMails = `
		SELECT recipient, subject, body, requests, received_at
		FROM atlas_simulator.mails
		WHERE recipient = $1
		ORDER BY mail_id
		LIMIT 100`
)

func (m *Mailboxes) post(w http.ResponseWriter, r *http.Request) {
	var q struct {
		Recipient string `json:"recipient"`
		Subject   string `json:"subject"`
		Text      string `json:"text"`
	}
	key := r.Header.Get("Idempotency-Key")
	err := json.UnmarshalRead(http.MaxBytesReader(w, r.Body, maxMail), &q, json.RejectUnknownMembers(true))
	if err != nil || key == "" || len(key) > 64 || q.Recipient == "" || len(q.Recipient) > 64 || q.Subject == "" || q.Text == "" {
		reply(w, http.StatusBadRequest, map[string]string{"error": "bad_request"})
		return
	}
	if _, err := m.pool.Exec(r.Context(), insertMail, id.New[mailKind](), key, q.Recipient, q.Subject, q.Text, m.now()); err != nil {
		m.fail(w, r, err)
		return
	}
	w.WriteHeader(http.StatusAccepted)
}

// mail is one message as it is listed.
type mail struct {
	Recipient  string    `json:"recipient"`
	Subject    string    `json:"subject"`
	Text       string    `json:"text"`
	Requests   int       `json:"requests"`
	ReceivedAt time.Time `json:"received_at"`
}

func (m *Mailboxes) list(w http.ResponseWriter, r *http.Request) {
	rows, err := m.pool.Query(r.Context(), selectMails, r.URL.Query().Get("recipient"))
	if err != nil {
		m.fail(w, r, err)
		return
	}
	found, err := pgx.CollectRows(rows, pgx.RowToStructByPos[mail])
	if err != nil {
		m.fail(w, r, err)
		return
	}
	reply(w, http.StatusOK, map[string][]mail{"data": found})
}

func (m *Mailboxes) fail(w http.ResponseWriter, r *http.Request, err error) {
	m.log.ErrorContext(r.Context(), "simulated mail failed", "error", pg.Redact(err))
	reply(w, http.StatusInternalServerError, map[string]string{"error": "internal"})
}
```

**There is no Go interface for the mail service.** What can be exchanged is the service behind `ATLAS_MAIL_URL`, and its interface is the two requests in the table above. A Go interface with one implementation would describe the same thing a second time.

**Modify**

- `internal/payout/beneficiary.go`: `CreateBeneficiary`, between the check for a duplicate and the audit entry:

  ```go
  	err = notification.BeneficiarySaved(ctx, tx, notification.Saved{
  		Owner: b.Owner, Beneficiary: b.ID.Bytes(), By: actor.PrincipalID,
  		Institution: b.Institution.Name, Last4: b.Last4, PayableFrom: b.PayableFrom(), At: at,
  	})
  	if err != nil {
  		return Beneficiary{}, err
  	}
  ```

  The development seed's beneficiary (P4-7) is written without a notice: nobody has to be told of a row the seed made.
- `internal/identity/permissions.go`: `BeneficiaryNotice` "beneficiary.notice", kinds customer and merchant, no purpose and no step-up. No use case asks `Require` for it: it says who is told. `NoticeDeliver` "notice.deliver" and `NoticeResend` "notice.resend", kind system only. The three matrix tests gain them.
- `internal/layout_test.go`: `notification: {identity}`; `payout` gains `notification`.
- `cmd/worker/config.go`: `ATLAS_MAIL_URL` (`String`) and `ATLAS_MAIL_SECRET` (`Key`), both required. Outside `local` and `test` the address must begin with `https://`, as the provider's must.
- `cmd/worker/main.go`: builds the `Deliverer` and gives the outbox worker its second handler, `notification.DeliverTopic: deliverer.Deliver`. The sweep loop of P4-6 calls `deliverer.Measure` after the processor's, whether or not that failed.
- `cmd/simulator/config.go`: `ATLAS_MAIL_SECRET` (`Key`). `cmd/simulator/main.go`: one `http.ServeMux` with `/mail` for the `Mailboxes` handler and `/` for the simulator's. The mail service reads the process's clock and not the simulator's: moving the provider's time does not date a message.
- `deploy/local/dev.env`: `ATLAS_MAIL_URL=http://127.0.0.1:18090` and `ATLAS_MAIL_SECRET`, marked `dev-only` and different from the provider's.
- `cmd/dbctl`: `resend-notices`, as the worker role. It calls `notification.Resend` in one `pg.InTx` after another until one queues none, and prints how many people will be told. This is the named, audited action `DECISIONS.md` 8.5 asks for: the quarantined message is not touched. `Taskfile.yml`: `notice:resend`.
- `db/db_test.go` `TestRolePrivileges`: the grants above, column by column. `atlas_simulator` still holds nothing outside its schema.
- `docs/engineering/STATUS.md` names the runbook.

**Tests first**

The mail service is the simulator's handler in an `httptest.Server` over the same test database under its own role, or a few lines of `http.Handler` where a test says "a server that …". Organization A has a `merchant_admin`, a `merchant_security_admin`, a `merchant_operator` who saves the account, and a `merchant_viewer`; organization B has a `merchant_security_admin`. The clock is a variable. A helper hands every waiting message of the topic to `Deliver`.

`internal/notification`:

1. `TestTheRightPeopleAreTold` — the operator saves `0123456789` at `SIM001`: the admin, the security admin and the operator have one message each; the viewer and B's security admin have none. When the admin saves one, two people are told. A customer's own is told to the customer, once.
2. `TestTheMessageSaysWhatToDo` — the whole text, as a literal, for the admin and for the operator: the first begins with the operator's name, the second with "You"; both name `Simulated Bank One`, `****6789`, both times in UTC, 24 hours apart, and removal; neither contains `://`, the beneficiary's typed name or `0123456789`.
3. `TestAHostileNameStaysOneLineOfText` — table for `plain`: a newline and a forged second paragraph; `http://evil.example`; a right-to-left override; only punctuation; `Anne-Marie O'Neil` and `Ọlá` unchanged.
4. `TestAMessageDeliveredTwiceIsOneMail` — `Deliver` twice, one after the other: the second asks nothing. `TestAWorkerThatDiesAfterSendingIsOneMail` — the first `Deliver` loses its database connection after the service answered; the second succeeds: one message with `requests` 2 and one audit entry for `notice.deliver`. `TestDeliveredTwiceConcurrentlyIsOneMail` — eight goroutines with one message: one mail, one audit entry, all return nil.
5. `TestAPersonWhoLeftIsNotTold` — between the save and the delivery, a table: the admin's membership is revoked; the admin's principal is disabled; the admin becomes a `merchant_viewer`; the organization is disabled. Each delivery ends `skipped`, the service got nothing for that person, and it is audited. The operator who saved the account and became a `merchant_viewer` is still told; removed, they are not.
6. `TestAnotherOrganizationIsNeverTold` — a principal who is security admin in B and viewer in A saves nothing and is told nothing about A's account.
7. `TestAFailingMailServiceIsAskedAgain` — a server that answers 500, 429, 200, 301 with a `Location`, closes the connection, or never answers (the client's time limit is shortened by the test): `Deliver` returns an error each time, the delivery has no end, the second server of the redirect is never called, and no error's text holds the recipient, the name, the bank, the digits or the secret. With the service back the same message is delivered.
8. `TestResendQueuesOnlyWhatIsOverdue` — four deliveries: sent, skipped, 14 minutes and 59 seconds old, 15 minutes old. `Resend` queues one, with a new message identifier, and an audit entry for `notice.resend`; the next call queues none. Run twice before the worker: one mail. With 250 overdue, three calls queue 100, 100 and 50. `TestUndeliveredNoticesAreMeasured` — the gauge is 1, then 0.

`internal/payout`:

9. `TestTheNoticeCommitsWithTheBeneficiary` — after `CreateBeneficiary` commits there is one notice and one message for each delivery; when the transaction is rolled back there is no beneficiary, notice, delivery or message. A duplicate, an unknown institution and a fifty-first account leave no notice. `TestSavingDoesNotWaitForTheMailService` — with the mail server closed the account is saved, and the deliveries are open. `TestSavedConcurrentlyIsToldOnce` — eight goroutines save one account: one notice.

`internal/simulator`:

10. `TestAKeyIsOneMessage` — the same key three times, the last with another text: one message, the first text, `requests` 3; eight times at once: one message. Without a key, without a recipient, with an unknown member or over 16 KiB: 400 and no row. `TestTheMailServiceHasItsOwnSecret` — the provider's secret is 401 at `/mail`, and the mail service's is 401 at `/payouts`.

`cmd/worker`: 11. `TestTheWorkerTellsOfANewAccount` — the process's `run` with ticks the test owns: an account saved through the use case is in the mailbox. `TestTheWorkerRefusesAPlainMailAddressOutsideDevelopment`.

`cmd/api/internal/server`: 12. `TestAnAccountNumberIsInNoNotice` — the account is saved over HTTP and delivered with every log captured at `debug`: `0123456789` is in no column of `atlas_notification`, `atlas_platform.outbox` or `atlas_simulator.mails`, and in no log line; no log line holds a member's name or the text.

`cmd/dbctl`: 13. `TestResendNoticesCommand` — one overdue delivery: it prints 1; again after delivery: 0.

14. End to end: journey *One* of P4-7 goes on. The test, not the browser, reads `GET /mail` for the seeded customer with the development secret until the message is there: it names `Simulated Bank One` and `****6780`.

**Steps** 1. The three migrations with the rows of `db_test.go`. 2. `identity/recipients.go`; `notification.go` with tests 1 and 9. 3. The simulator's mail service with test 10. 4. `mail.go`, `deliver.go` with tests 2–8. 5. The worker, the command, the runbook with tests 11–13. 6. The journey. Deploy order in the pull request's text: migrations, mail service, worker, API, because a worker without the handler quarantines the message.

**Accept** `task check`; `task test:db`; `task test:db:repeat PKG=./internal/notification RUN=Concurrently`; `task db:drill`; `task e2e`; by hand with the four processes: save an account as a seeded member and read, with `curl`, one message for each person who is told; stop the simulator, save another, start it within a minute and see the messages arrive.

**Do not** add a second kind of notice, a table of preferences, a template engine, a mail library, an address, a page or an operation that lists notices, a banner, or a Go interface for the mail service. Do not make saving an account wait for a delivery or fail with it. Do not put the beneficiary's name, a link or an identifier of the account into the text. Do not name a role in the code. Do not hand a quarantined message out again by editing it.

**Commit** `notification: tell the organization that a bank account was saved`

---
## 3. Risks, named

- **Whoever takes over the API can still guess a number, slowly.** The API cannot open a sealed value and cannot read a digest. It does hold `ATLAS_PAYOUT_DIGEST_KEY` and reads `account_last4`, and the unique index tells it whether a digest exists. A number of ten digits with four known leaves a million to try. Each try is a row written, even when the transaction is rolled back: 100,000 took 37 seconds on a laptop, so one number takes some minutes and a load that shows, where a digest it could read would take a second. The keyed `request_hash` of the last day's saves is weaker: the API holds that key and reads that column, so a number saved within 24 hours can still be tried offline by whoever also guesses the rest of the command. An intruder also sees every number that is saved while it is there. A copy of the database alone gives none of this.
- **Whoever takes over the API can pay out what the wallets hold.** Its role creates payouts, so an intruder can write a beneficiary with an old `created_at` and pay to it, past the step-up, the cooling-off, the limits and a pause, which are Go. It cannot open an account number, take back what was sent, or have the provider asked for more than the ledger has reserved: `commit_hold` sees to the last two. The loss ends at the money in the wallets.
- **Whoever takes over a merchant's session waits a day, and the organization is told.** A new destination needs a step-up and 24 hours, and P4-8 tells the people who can stop it (D-40). What remains: a thief who also reads the administrators' mailboxes, or who is the only member of an organization, is told and nobody else is; so is a customer's thief, because a customer is one person. Nobody has to confirm that they read the notice, and the account becomes payable whether or not they did. A step-up is good for its five minutes for whoever holds the session then, and beneficiaries that are already saved can be paid at once within the limits.
- **The notice is simulated mail.** No real person receives anything. A real mail service would need an address that Atlas does not keep, could lose or delay a message after accepting it, and would be one more company that learns who banks where.
- **A notice can arrive late.** A message is tried ten times in about 13.5 minutes and then set aside. `atlas.notice.undelivered` rises and an operator runs `dbctl resend-notices`. If nobody looks for a day, the account can be paid before anyone was told: saving an account does not wait for the mail service.
- **A restored database does not know what was paid after the backup.** `dbctl recheck-payouts` covers the payouts it still has as reserved. A payout created after the backup is not in the restored database at all, so no new one is created until two people have compared the interval with the provider's evidence (D-43). What remains: the lost payouts themselves are gone, and what is known of them is what the provider's file says; the wallets are higher than they were by what was paid, until a person has dealt with each exception (P5); and a customer who sends a lost payout again after the pause is paid again, if nobody told them.
- **The pause depends on the command being run.** A restored system that is started without `recheck-payouts` creates payouts at once. PostgreSQL does not tell a program that it was restored. The runbook's order is what prevents it, and P7's drill runs that order.
- **"Not found" is believed for 24 hours.** A provider that forgets a payment sooner than that, and its key with it, is paid twice. The window ends when a request is begun, and a request may take ten seconds to arrive: against a provider that promises exactly 24 hours and no more, the constant is to be set an hour lower. The simulator promises thirty days, so nothing here tests such a provider.
- **A sealed value says for whom it was sealed, not by whom.** The public key is no secret, so whoever may write `account_sealed` can put a number of their own there. That is the API's role when it saves a row and the worker's role when it seals one again. The binding to beneficiary and owner stops a value from being moved, and nothing more.
- **The digest key and the hash key cannot be changed as the account keys can.** A new digest key no longer finds accounts saved under the old one, so an organization could save an account twice. A new hash key refuses repeats of the last day's commands. Neither exposes a number.
- **A provider that lies cannot be caught here.** If it says "declined" and pays, the customer has their money back and the bank account has it too. If it says "accepted" and does not pay, the customer has lost it. Both show when the settlement file is compared (P5), and only there.
- **An unknown outcome can last for ever.** Scenario 8 does, and so does a payout the provider still has nothing of after 24 hours. The money stays set aside, `atlas.payout.unknown.oldest_age` rises, and before P6 there is nothing an operator may do about it. That is the rule and not an oversight: the other choice is to guess with a customer's money.
- **Half a minute of doubt is ordinary.** A worker that is stopped hard leaves a payout `submitted` until its message is handed out again, 30 seconds later. The page says "Being sent to the bank" meanwhile.
- **A payout waits for a busy wallet, and the other way round.** Reserving and capturing lock the balance row that transfers lock. It is the same cost P3 names, twice for each payout. Sixteen requests at once from one wallet, over a connection with slow round trips, ran into the API role's 250 ms `lock_timeout` 173 times in six rounds; each was a 503 to be repeated, and the total was never passed.
- **Every completed payout in a currency updates the same two rows,** `provider_payable` and `fee_revenue`. P4-1 states the bet and what would change.
- **Losing an opening key loses account numbers.** Nothing else: names, amounts, masks and the books are readable without it, and payouts already sent are asked about by reference. `dbctl check-payout-keys` says so before a restored system is started. A payout that was reserved and cannot be opened is given back after fifteen minutes.
- **A beneficiary's name is what the sender typed.** Nobody checks it against the bank. The simulator has no such question, and the screens never say that the name was confirmed.
- **The limits are for one wallet.** An organization with two wallets has two daily totals. The PRD's limits by organization and by person wait for the rules engine (D-36).
- **`complete` and `fail` do not authorize.** They are for callers in this package that have. P5-4's `CompleteFromSettlement` and `FailFromSettlement` do it themselves, and a review of P5-4 has to see that they do.
