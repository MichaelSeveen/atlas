# Product plan

What gets built after the foundation is repaired, in what order, and to what standard.

The repository today can sign people in and manage organizations. It cannot hold or move a single unit of money, which is the whole claim of the project. This plan reaches a working, provable ledger by the shortest honest path, then adds one kind of money movement at a time, each harder than the last.

Read [README.md](README.md) first for the decisions this plan assumes. The remediation it builds on is [PLAN-REMEDIATION.md](PLAN-REMEDIATION.md).

---

## 1. Roadmap

| | Package | A person can | Proves | Detail |
|---|---|---|---|---|
| **P1** | Ledger | (nothing visible) | balanced, immutable, overdraft-proof books that re-verify themselves | [to the line](product/P1-ledger.md) |
| **P2** | Wallets | see their wallets and exact balances | tenancy and concealment on money; big integers end to end | [to the line](product/P2-wallets.md) |
| **P3** | Internal transfers | send money to another wallet, once | idempotency, concurrency, limits, step-up on a real money path | [to the line](product/P3-transfers.md) |
| **P4** | Payouts and the hostile simulator | send money to a bank account | recovery from timeouts, duplicates and unknown outcomes | to the slice, §4 |
| **P5** | Deposits, settlement, reconciliation | see money arrive; operators see every line matched | evidence closes every unknown; the books agree with the provider | to the slice, §5 |
| **P6** | Operations | operators investigate, freeze, reverse with a second person | privileged action under maker-checker, on money | to the slice, §6 |
| **P7** | Proof | read the numbers | load, failure drills, capacity and limits, stated honestly | to the slice, §7 |

**To the line** means a Sonnet-class agent can execute the package as written: files, types, SQL, test names, order of work. **To the slice** means the scope, the design decisions, the invariants and the tests that must exist are fixed, and the package needs one detailing pass before it is executed. That pass is deliberately not done now: P4 onwards rests on things P1–P3 will measure (hot rows, the ledger functions on a real server, how the worker behaves), and detail written before those results would be guesswork presented as a plan.

This order replaces the PRD's phase order (decision D-02). The PRD puts customer onboarding and KYC before the ledger; this plan puts them after P7, because a KYC flow over an empty product demonstrates nothing, and the ledger is what every later claim depends on.

## 2. Rules every product package follows

1. **The contract moves with the code.** An operation moves from `openapi.planned.yaml` to `openapi.yaml` in the pull request that implements it, and only as far as it is implemented. Nothing is invented: if the PRD and the contract disagree, or the contract has no operation for something, that is a decision for the owner (§8), not a judgement call in a pull request.
2. **Parameters and request members that would be ignored do not move.** A filter the server accepts and ignores is a lie.
3. **Response schemas move whole.** A required member that cannot vary yet is a truthful constant, computed, not stored. An optional member with nothing to say is omitted.
4. **No column without a writer.** A status, version or timestamp column arrives in the migration of the first operation that changes it.
5. **First caller.** A function, table, index, permission or metric is added by the package that first uses it.
6. **The ledger is the only judge of money.** No module checks a balance before asking the ledger; it asks, and handles the refusal.
7. **Every package names the PRD's "tests most agents will skip" it covers, and the ones it does not, with the reason.**
8. **Every package ends green on `task check`, `task test:db` and `task db:drill`,** and the restored database verifies clean.
9. **Risks are named in the package** with what would be measured and what the remedy is. Nothing is tuned before it is measured.
10. **An event arrives with its first consumer.** `EVENT_CATALOG.md` names events for journals, wallets and transfers. None is published until a package adds something that reads it. That package writes the event to the outbox in the transaction that changes the state, and from then on `AGENTS.md`'s rule holds for it: the change and its outbox record commit together. What happened before that package is not announced afterwards. P1, P2 and P3 publish nothing, and each says so in its "not in" list.
11. **A row that belongs to a tenant carries the tenant** (`DECISIONS.md` 6.9), and every query for it names the tenant. Reference data that is the same for everyone is the exception, and so is the ledger, which knows accounts and not their owners (5.6).
12. **A refusal is recorded** (`DECISIONS.md` 6.19). A refused command stores its refusal before it answers. A refused read is still refused when recording the refusal fails, and the failure is logged. `a.command` and `identity.Authorizer` do both; a package that writes its own path around them has to do the same.
13. **No card number, anywhere** (`DECISIONS.md` 9.6): not accepted, stored, logged or shown, real or test. A payment screen uses a token the simulator made, and fixtures, logs and screenshots use values nobody could take for real ones.

## 3. What can run at the same time

```
R0 ─ R1 ─ R2 ─┬─ R3 ─ R4 (tag v0.1.0) ─┬─ P2-1 ─┬─ P3-0 ─ P3-1 ─┬─ P3-2 ─┐
              │                        │        │               ├─ P3-3 ─┴─ P3-5
              ├─ R5 ───────────────────┼─ P2-2 ─┘               ├─ P3-4
              └─ P1-1 ─ P1-2 ─ P1-3 ───┘                        └─ P3-6
```

P3-0, P3-4 and P3-6 also need R2-8, the worker.

- **P1 needs only R1, R2-1, R2-2, R2-3, R2-4, R2-5 and R2-9.** It touches `internal/ledger`, `db/migrations`, `db/roles.sql`, `db/database.sql`, `db/db_test.go`, `internal/layout_test.go`, `db/recovery/verify-restore.sh`, `cmd/dbctl`, one task in `Taskfile.yml` and, if R2-8 is not merged yet, one line of `deploy/local/dev.env`. It can run beside R3, R4 and R5. R3 touches none of those. R4 and R5 change five of them as well: `internal/layout_test.go` (R4-3, another entry of the same list), `db/db_test.go` (R4-7, other lines), `Taskfile.yml` (R4-7 and R5-4, other lines), `deploy/local/dev.env` (R4-4 and R5-1, other lines), and `db/migrations`, where whoever merges second renumbers their file. Each of the first four is a merge by hand that keeps both sides.
- P2 waits for the tag: it is the first product code to use the router, the command path and the authorizer.
- One session per slice, one pull request per slice (D-20). Two sessions never edit the same package.

| Slice | Size | Slice | Size |
|---|---|---|---|
| P1-1 accounts and posting | L | P3-1 create and read | L |
| P1-2 reversal | S | P3-2 list | S |
| P1-3 verification | M | P3-3 history | M |
| P2-1 wallets | M | P3-4 scheduled verification | S |
| P2-2 wallet screens | S | P3-5 screens | L |
| P3-0 recipient confirmation | M | P3-6 first measurement | M |

S is one focused session, M two, L three or more with a review between.

---

## 4. P4 · Payouts and the hostile simulator

**Goal** Money leaves Atlas for a bank account through a provider that times out, answers twice, answers late and sometimes never answers; no outcome is ever assumed.

This is where the project earns the word "recoverable". A transfer now has states, and the hardest one is `outcome_unknown`.

| Slice | Delivers | Operations |
|---|---|---|
| P4-1 Holds | reserve, capture (whole or part), release, expire, in the ledger | none |
| P4-2 Beneficiaries | saved bank destinations with a cooling-off period | `listBeneficiaries`, `createBeneficiary`, `getBeneficiary`, `deactivateBeneficiary` |
| P4-3 Transfer states | status, version, `ETag`, cancellation while funds are only reserved | `requestTransferCancellation`; `createTransfer` gains `beneficiary`, `quote_id`, `202` |
| P4-4 Quotes and fees | a fee quoted before sending; the `fee_revenue` account and its leg | `createExternalTransferQuote` |
| P4-5 The simulator | a provider process whose behaviour is chosen by a seed | none (not a public API) |
| P4-6 Submission and outcome | outbox message, provider call, status inquiry with backoff | none |
| P4-7 Screens | beneficiaries, send to bank, live status | none |

**Fixed now**

- **Holds are SQL already drafted** ([ledger_draft.sql](product/ledger_draft.sql), Part B) and proven by model and concurrency tests before any flow uses them. A hold has a purpose and a business reference; a flow can capture only its own. Every capture is recorded against its hold (`hold_captures`), so a capture identifier repeated on another hold is refused. A repeated reservation answers `hold_not_active` once its hold was captured, released or expired, and a flow must read that as "nothing is reserved".
- **Create is one transaction:** place the hold, insert the transfer as `funds_reserved`, add the outbox message. Nothing external happens in it.
- **Submission never holds a transaction across the provider call.** Step 1 (transaction): mark `submitted`, record the attempt. Step 2: call the provider with the transfer identifier as its idempotency key. Step 3 (transaction): record what came back.
- **Three answers, three paths.** Accepted: capture the hold with a `payout` journal (debit wallet, credit settlement bank, fee to `fee_revenue`), mark `completed`. Declined: release the hold, mark `failed`. Anything else, including a timeout, a dropped connection and a malformed reply: mark `outcome_unknown` and schedule an inquiry. The hold stays.
- **Only evidence ends `outcome_unknown`:** an inquiry that returns a final answer, or a settlement file (P5). Never a timer, never an operator's edit.
- **A hold cannot expire while its transfer is submitted or unknown.** Expiry applies only to money reserved and never sent.
- **Capture is not refused because time has passed.** A late success must still take the money. Capture and expiry race for the same locks, and whichever takes them first wins; the other gets a defined outcome.
- **Cancellation** is allowed from `funds_reserved` only, with `If-Match`; it releases the hold in the same transaction.
- **No inbound provider endpoint.** The contract has none, and an unauthenticated callback is a liability. The simulator is hostile through its replies to submission and inquiry.
- **The queue's metrics come with its first handler** (`DECISIONS.md` 8.6), which is P4-6: how long a message waited before a handler took it, and how each attempt ended, labelled by message type and outcome and by nothing else (G-36). R2-8 builds the worker without them, because until then nothing is in the queue to measure.
- **The simulator is deterministic.** A seed and the transfer's amount choose the scenario, so every failure is a test that can be re-run: accept; decline; time out then accept; time out then decline; accept twice; answer "pending" for a long time; answer inconsistently; never answer.

**Tests that must exist** PHASE-04's 1, 3, 4, 5, 6, 9, 12 and 13 (holds); a property test of random place, capture, release and expire sequences against a model, which asserts after every step that each hold's `captured_minor` is the sum of its `hold_captures` rows, and ends in `Verify` clean; the worker killed between each pair of steps of submission, then restarted (exactly one provider effect, exactly one journal); the same outbox message delivered twice; an inquiry answer arriving after cancellation was refused; duplicate provider acceptance; restore from backup taken between step 1 and step 3, then replay (PHASE-03 test 23).

**To decide at kickoff** K-1 how a bank account number is stored (synthetic data only; masked on read; whether to encrypt the column with a standard AEAD and where the key lives). K-2 the fee schedule. K-3 the cooling-off period.

## 5. P5 · Deposits, settlement, reconciliation

**Goal** Money that arrives is credited from evidence, every provider line is matched to a ledger entry, and every unknown outcome is closed by a file, not by hope.

| Slice | Delivers | Operations |
|---|---|---|
| P5-1 Settlement files | registering and importing a provider file, exactly once | `createSettlementFileImport`, `listSettlementBatches` |
| P5-2 Deposits | crediting wallets from the file's incoming lines | none |
| P5-3 Reconciliation | matching every line; counts and variances | `createReconciliationRun`, `getReconciliationRun` |
| P5-4 Closing unknowns | payouts still unknown are completed or failed from the file | none |
| P5-5 Screens | operator view of batches, runs and mismatches | none |

**Fixed now**

- **Only the worker posts a deposit.** The database already refuses a deposit from the API's role (P1).
- **A file is imported once,** keyed by its SHA-256; a second registration returns the first. A file that fails its checksum, its schema version or its totals is rejected whole.
- **A deposit's business reference is the provider's line identifier,** so a line that appears in two files credits once. The same identifier with another amount or another wallet is refused by the ledger (`AL007`, P1-1): the import records it as a mismatch for reconciliation and credits nothing. It is never a second credit and never a silent success.
- **Reconciliation never changes money.** It reports: matched, missing on our side, missing on theirs, mismatched, duplicated. A mismatch opens a case (P6); it does not adjust a balance.
- **The simulator writes the files,** including the bad ones: duplicate lines, a wrong total, a line for an unknown reference, a truncated file, the same file twice.

**Tests that must exist** each bad file; a file imported concurrently by two workers; a payout completed by the file after the inquiry had already failed it (must be impossible: one terminal state wins under lock); trial balance and `Verify` clean after a random day of transfers, payouts, deposits and files.

**To decide at kickoff** K-4 how a file reaches the server. The contract registers an `object_id` but has no upload operation. Recommended: object storage returns to the local stack here, with its first caller, and the simulator writes to it; removing it earlier (D-04) was right because nothing used it.

## 6. P6 · Operations

**Goal** A workforce member can find anything, see everything that happened to it, and change money only with a stated purpose, a second person and a trail.

| Slice | Delivers | Operations |
|---|---|---|
| P6-1 Find and read | search across objects; the audit trail as an API | `searchOperationsObjects`, `listAuditEvents` |
| P6-2 Cases | investigations with assignment and transitions | `listCases`, `createCase`, `getCase`, `updateCaseMetadata`, `transitionCase` |
| P6-3 Reversal | undo a completed internal transfer under maker-checker | approvals, with a new typed target |
| P6-4 Freeze and unfreeze | stop a wallet; release one that verification froze | approvals, with a new typed target |
| P6-5 Review | hold a transfer for an analyst before it posts | `risk_review` status; holds with purpose `review` |
| P6-6 Statements | a wallet's history as a document | `createStatement`, `listStatements`, `getStatement` |

**Fixed now**

- **Privileged changes go through the approvals aggregate that already exists.** Reversal and unfreeze are new typed target actions, each with its own payload, permission and step-up. There is no generic "run this" action.
- **The API's database role gains reversal here, with its first caller.** P1 gives `reverse_journal` to the worker's role only, so that until this package a compromised API process cannot take a deposit back. P6-3's migration adds `atlas_api` to the `reversal` row of `journal_types` and grants it `EXECUTE`.
- **Reversal never forces a negative balance.** If the recipient no longer has the money, the ledger refuses, and the use case opens a case (ITR-033).
- **Cross-tenant reads by workforce are permissions with a purpose,** are audited when allowed, and are denied and audited when not (PHASE-06 test 14).
- **A wallet gains `status` and `version` columns here,** with the freeze matrix (WAL-020…023): which of debit, credit, hold and capture each status allows.
- **Text leaving the system as CSV is guarded by the writer:** a cell that begins with `=`, `+`, `-`, `@`, tab or carriage return is prefixed with an apostrophe. Stored text is never altered for a format it may never be exported to.

**Tests that must exist** PHASE-06's 8, 10, 11, 14, 16; PHASE-04's 7, 8, 11, 15; maker cannot check their own request; an approval executed twice; a reversal racing the recipient's outgoing transfer.

**To decide at kickoff** K-5 the contract has no operation to restrict a wallet (only customer restrictions, which belong to KYC). Recommended: typed approval targets, no new endpoint. K-6 the PRD's dispute and reversal-request endpoints are not in the contract. Recommended: disputes are cases; reversal requests are approvals.

## 7. P7 · Proof

**Goal** Every claim the project makes is a command someone else can run, with its number and its limit.

| Slice | Delivers |
|---|---|
| P7-1 Load | a Go load generator driving the real API; throughput and latency for transfers with disjoint wallets, one hot recipient, and one hot sender |
| P7-2 Hot rows | the measured cost of the settlement account and of a hot wallet; sub-accounts only if the number demands them |
| P7-3 Verification at size | `verify` at one, ten and a hundred million postings (generated); incremental verification from a watermark if needed |
| P7-4 Failure drills | kill the API and the worker at each step of each flow; restore to a point in time and replay; each as a scripted, repeatable drill |
| P7-5 Signed verification report | LED-034: a checksummed, signed report of a verification run |
| P7-6 The write-up | what is proven, how to reproduce it, and what is not claimed |

Nothing in P7 is a feature. Its output is numbers, drills and a README that makes no claim without a command beside it.

---

## 8. Where the PRD and the contract disagree

Listed so that none is resolved silently. The first two are settled: the owner chose the PRD's side (D-21, `DECISIONS.md` 3.4), and P3-0 and P3-1 change the contract. Each of the others has a recommended answer and is settled at the kickoff of the package that meets it.

| # | PRD says | Contract says | Recommended |
|---|---|---|---|
| 1 | recipients are resolved and confirmed first (`POST /v1/recipient-resolutions`, `recipient_token`) | `createTransfer` takes `destination.wallet_id` | **settled, D-21:** P3-0 adds `resolveRecipient`; from P3-1 `createTransfer` takes `destination.recipient_token` and nothing else |
| 2 | transfers carry a narration | `Transfer` has no `description`; only the request and the history row do | **settled, D-21:** from P3-1 `Transfer` carries `description` |
| 3 | wallets are created and closed | no operation for either | creation is a system action; closing waits for an operation |
| 4 | wallets are frozen and restricted | only customer restrictions exist | K-5 |
| 5 | `POST /v1/operations/transfers/{id}/reversal-requests`, `POST /v1/transfers/{id}/disputes` | neither exists | K-6 |
| 6 | `GET /v1/operations/transfers/{id}` | does not exist | search and audit events (P6-1) |
| 7 | settlement files are uploaded | only registration by `object_id` | K-4 |
| 8 | providers call back | no inbound operation | polling only (P4) |
| 9 | — | `client_reference` has no uniqueness rule | a label, not a key; the owner may decide otherwise |

## 9. Requirements by package

| Family | P1 | P2 | P3 | P4 | P5 | P6 | Deferred |
|---|---|---|---|---|---|---|---|
| LED | 001–003, 010–018, 020, 021, 030–033, 050 | | | | | 004, 022 | 023, 034 (P7), 040–043, 051–053 |
| WAL | | 001–003, 010–014 | | | | 004, 005, 020–023 | |
| HLD | | | | 001–005, 010–015 | | | |
| ITR | | | 001–005, 010–015, 030, 040, 041 | | | 020–023, 031–034, 042 | |
| LIM | | | 001–006 (amount limits) | | | count limits, tiers | |
| RSK | | | 004, 010, 013 | | | 014, 030–033 | rules engine |

## 10. Not on this roadmap

Each stays in `openapi.planned.yaml` and the PRD, untouched, until the owner schedules it.

- **Customer onboarding, KYC and privacy** (the PRD's Phase 02). First thing after P7 if the project continues: it gives wallets a real opening trigger and limit tiers.
- **Payment intents, captures and refunds; merchant webhooks.** A second product line; it would reuse holds, the outbox and the simulator unchanged.
- **Exchange and multi-currency journals; accounting periods.**
- **Notifications.** No channel exists. The outbox is ready for one.
- **Screens for accepting an invitation and for an administrator revoking a session** (audit finding F08, decision D-24). The API does both. The app has a screen for neither, and the first step of accepting cannot be called from a page as the contract stands: it takes a JSON body and answers with a redirect. Building them starts with that operation, contract first: it answers with the address to go to, as `createStepUpChallenge` already does.
