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
| **P4** | Payouts and the hostile simulator | send money to a bank account | recovery from timeouts, duplicates and unknown outcomes | [to the line](product/P4-payouts.md) |
| **P5** | Deposits, settlement, reconciliation | see money arrive; operators see every line matched | evidence closes every unknown; the books agree with the provider | [to the line](product/P5-settlement.md) |
| **P6** | Operations | operators investigate, freeze, reverse with a second person; owners get statements | privileged action under maker-checker, on money; an audit trail that shows tampering | [to the line](product/P6-operations.md) |
| **P7** | Proof | read the numbers | load, failure drills, capacity and limits, stated honestly | [to the line](product/P7-proof.md) |

**To the line** means a Sonnet-class agent can execute the package as written: files, types, SQL, test names, order of work. P4 to P7 were written to the line before P1 to P3 were built (D-31, `DECISIONS.md` 3.10). Where a choice in them rests on a number nobody has measured, the slice marks it **A bet**, names the measurement, and gives the change to make if the number comes out the other way. The SQL of P4, P5 and P6 was run on PostgreSQL 18.7 and much of their Go was compiled and run against stand-ins for packages that do not exist yet; each document says what was run and what was not.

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

After P3 the packages run in order, P4, P5, P6, P7, because each builds on the tables of the one before. Inside a package the slices that can run side by side are named in its **Needs** line: P4-5 (the simulator) needs only R2 and can start with P3; P5-0 (object storage) and P5-1 (funding instructions) need nothing of P4; P6-0 needs only R4.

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

**Goal** Money leaves Atlas for a bank account through a provider that times out, answers twice, answers late and sometimes never answers; no outcome is ever assumed. [P4-payouts.md](product/P4-payouts.md) is the plan.

What is fixed, and where the owner fixed it:

- **A payout is not a transfer** (D-32). It has operations of its own under `/v1/external-transfers`, names a saved beneficiary and a quote, and is answered `202` with a resource that already exists.
- **The money is booked through the provider's clearing account** (D-33): a payout the provider accepted credits what Atlas owes the provider, and the fee credits fee revenue.
- **The fee is flat by band** (D-26, with the amounts of D-47), quoted first and fixed for five minutes, paid on top, and not taken when the payout fails.
- **A bank account number is sealed** (D-25) so that the API can store one and cannot read one back; only the worker opens it, to send it to the provider. It is shown as its last four digits and reaches no log, error, event or audit record.
- **A new beneficiary waits 24 hours** (D-27), and the organization is told when one is saved (D-40). Saving one, and every payout, needs a fresh step-up.
- **One daily total for everything that leaves a wallet,** with a lower one for payouts inside it (D-41).
- **After a restore, no payout is created** until two people have compared the lost interval with the provider's evidence (D-43).
- **Only evidence ends an unknown outcome** (`DECISIONS.md` 5.10, 9.4): an inquiry's final answer, or a settlement file (P5). The worker asks the provider; there is no callback (9.5). A hold cannot expire while its payout is submitted or unknown, and a late success still takes the money.
- **The simulator is a process of its own** with its own schema, and the amount chooses the scenario, so every failure is a test that can be run again.

## 5. P5 · Deposits, settlement, reconciliation

**Goal** Money that arrives is credited from evidence, every provider line is matched to a ledger entry, and every unknown outcome is closed by a file, not by hope. [P5-settlement.md](product/P5-settlement.md) is the plan.

- **Scope is the core and suspense** (D-34): import, deposits, exact matching, stored exceptions, the settlement journal, and unexplained money in a suspense account. Closing a batch, resolving an exception and finance reports are not built.
- **Object storage returns** with its first caller (D-04, D-28): the simulator writes files to an S3-compatible store and the import reads them as a stream. The store is Garage, because MinIO was archived by its publisher in April 2026; its image and the AWS SDK modules are downloads the owner approved (D-50).
- **A deposit names its wallet by a funding instruction** (D-35). An unknown reference, another currency or a frozen wallet sends the money to suspense, never to a guess.
- **Only the worker posts a deposit,** one provider line credits once however many files carry it, and registering a file needs a fresh step-up, because whoever can register a file can create credits (D-48).
- **A file is evidence.** A payout still unknown is completed or failed from its line, under the same lock as the inquiry, so the two cannot both win.
- **A run is a pure function** of the batch, a cutoff and a ruleset; its results are never edited, and a rerun is a new run.

## 6. P6 · Operations

**Goal** A workforce member can find anything, see everything that happened to it, and change money only with a stated purpose, a second person and a trail. [P6-operations.md](product/P6-operations.md) is the plan.

- **Approvals reach the workforce.** The aggregate R4 rewrote gains approvals that belong to the platform, and two typed actions: reversing a transfer and unfreezing a wallet. There is still no generic action.
- **Freeze at once, unfreeze with a second person** (D-29). The matrix of what a frozen wallet allows is a table in P6-4, each cell enforced by the ledger.
- **A dispute opens a case and moves no money; a reversal is asked for and decided by two people** (D-30), and is refused when the recipient no longer has the money.
- **Cases** have the contract's five states, assignment and append-only notes (D-37).
- **A wallet can be closed** when it is empty and nothing is pending, for good (D-39).
- **Statements** are PDF, CSV and JSON that agree with each other and with the ledger, or are not issued (D-38).
- **Each day's audit records are sealed in a signed manifest,** and a command shows a record changed, removed, added or reordered (D-39).
- **The worker looks for what should not exist:** a payout unknown too long, a reversal nobody approved, a hold without its payout. Each opens a case and changes nothing.
- **Holding a transfer for review is not built** (D-36).

## 7. P7 · Proof

**Goal** Every claim the project makes is a command someone else can run, with its number and its limit. [P7-proof.md](product/P7-proof.md) is the plan.

Nothing in P7 is a feature. It builds a load generator that drives the real API at a constant arrival rate, ten failure drills that are each one command, a signed report of a verification run (LED-034), and a README whose every claim names a test or a task, checked by a test. Two decisions are written before their measurement, each with both branches to the line: whether the platform accounts every payout touches are split into shards, and whether verification is done in pieces. No number appears in the plan; `docs/engineering/PERFORMANCE.md` receives them from the commands.

Once a full verification no longer fits the worker's time limit, the worker verifies the ledger in pieces (D-44), and each signed report is linked to the one before it in the database (D-45).

---

## 8. Where the PRD and the contract disagree

Listed so that none is resolved silently. A row marked **settled** carries the owner's decision. The others are the plan's choice, stated where the package makes it, and the owner's to change.

| # | PRD says | Contract says | Recommended |
|---|---|---|---|
| 1 | recipients are resolved and confirmed first (`POST /v1/recipient-resolutions`, `recipient_token`) | `createTransfer` takes `destination.wallet_id` | **settled, D-21:** P3-0 adds `resolveRecipient`; from P3-1 `createTransfer` takes `destination.recipient_token` and nothing else |
| 2 | transfers carry a narration | `Transfer` has no `description`; only the request and the history row do | **settled, D-21:** from P3-1 `Transfer` carries `description` |
| 3 | wallets are created and closed | no operation for either | creation is a system action; **settled, D-39:** P6-5 adds `createWalletClosureRequest` at the PRD's path |
| 4 | wallets are frozen and restricted | only customer restrictions exist | **settled, D-29:** P6-4 adds `freezeWallet`; unfreezing is an approval. The PRD's `restriction-requests` path is not built |
| 5 | `POST /v1/operations/transfers/{id}/reversal-requests`, `POST /v1/transfers/{id}/disputes` | neither exists | **settled, D-30:** P6-3 adds both |
| 6 | `GET /v1/operations/transfers/{id}` | does not exist | not built: search, the audit trail and the case (P6-1, P6-2) |
| 7 | settlement files are uploaded | only registration by `object_id` | **settled, D-28:** the simulator writes to object storage; no upload operation |
| 8 | providers call back | no inbound operation | polling only (`DECISIONS.md` 9.5) |
| 9 | (nothing) | `client_reference` has no uniqueness rule | a label, not a key; the owner may decide otherwise |
| 10 | payouts are `/v1/external-transfers`, quotes `/v1/external-transfers/quotes` | payouts are `createTransfer` with a beneficiary; quotes `/v1/external-transfer-quotes` | **settled, D-32:** the PRD's paths |
| 11 | a deposit credits against a provider receivable, a payout against a provider payable | the outline posted to the bank account | **settled, D-33:** the PRD's ledger model |
| 12 | `POST /v1/funding-instructions` and its `GET` | neither exists | **settled, D-35:** P5-1 adds both |
| 13 | a reconciliation run is created under its batch, `POST /v1/settlement-batches/{id}/reconciliation-runs` | `POST /v1/reconciliation-runs` | **settled, D-49:** the contract's path (P5-4) |
| 14 | a duplicate settlement file | the outline said "returns the first" | `409 SETTLEMENT_FILE_ALREADY_IMPORTED`, as `ERROR_CATALOG.md` has it |
| 15 | batch states `received … reopened`; case states `open, triaged, assigned … closed` | batch `open, ready_for_close, closed, reopened`; case `open, investigating, pending_approval, resolved, closed` | the contract's (D-34, D-37); only `open` is produced for a batch |
| 16 | operations can "query provider now" | no operation | **settled, D-49:** `createProviderQuery`, at the path P6-8 gives it |
| 17 | credits may be allowed into a frozen wallet (WAL-021) | (nothing) | **settled, D-49:** not taken. A frozen wallet is under investigation, and money arriving for it goes to suspense (P6-4) |
| 18 | (nothing) | no operation shows a pause of payouts | `getPayoutPause`, `GET /v1/operations/payout-pause`, chosen by the plan (P6-10); the owner may decide otherwise |
| 19 | (nothing) | no error says payouts are paused | `PAYOUTS_PAUSED` and `PAYOUT_EVIDENCE_INCOMPLETE` are added to the catalogue (D-43; P4-6, P6-10) |

## 9. Requirements by package

Each package's own §1 lists every requirement with the test that proves it. This table says only where a family lands.

| Family | P1 | P2 | P3 | P4 | P5 | P6 | P7 | Not built |
|---|---|---|---|---|---|---|---|---|
| LED | 001–003, 010–018, 020, 021, 030–033, 050 | | | | | 003, 004, 022 | 034 | 023, 040–043, 051–053 |
| WAL | | 001–003, 010–014 | | | | 004, 005, 020, 022, 023 | | 021 |
| HLD | | | | 001–005, 010–015 | | | | |
| ITR | | | 001–005, 010–015, 030, 040, 041 | | | 031–034, 042 | | 020–023 (D-36) |
| LIM | | | 001–006 (amount limits) | amount limits on payouts | | | | count limits, tiers |
| RSK | | | 004, 010, 013 | | | | | 014, 030–033, rules engine |
| EXT | | | | 001–005, 010–014, 020–023, 050, 051, 053 | 040–045, 052 | 024 | | 025, 030–035 (9.5) |
| REC, SET | | | | | REC-001–005, 010, 013–015, 021, 023; SET-001, 002, 010–012, 014 in part | | | close, reopen, resolution, reports, fuzzy matching (D-34) |
| OPS, CAS | | | | | | OPS-001, 002, 005, 010–014, 020–023; CAS-001, 002, 006, 007 | | PII reveal, queues, break-glass, attachments |
| RPT, AUD | | | | | | RPT-001–008; AUD-010–015 | | merchant and finance reports, data rights |
| REL, DR, PERF, SEV, POR | | | | | | | as P7 §1 lists | a hosted demo, encrypted backups, an external security test |

## 10. Not on this roadmap

Each stays in `openapi.planned.yaml` and the PRD, untouched, until the owner schedules it.

- **Customer onboarding, KYC and privacy** (the PRD's Phase 02). First thing after P7 if the project continues: it gives wallets a real opening trigger and limit tiers.
- **Holding a transfer for an analyst's review, and the risk rules engine** (D-36).
- **Closing and reopening a settlement batch, resolving a reconciliation exception, finance reports** (D-34).
- **Manual resolution of a payout.** An outcome comes from the provider or from a settlement file, never from a person (`DECISIONS.md` 5.10, 9.4).
- **Payment intents, captures and refunds; merchant webhooks.** A second product line; it would reuse holds, the outbox and the simulator unchanged.
- **Exchange and multi-currency journals; accounting periods.**
- **Notifications beyond one.** P4-8 tells an organization that a beneficiary was saved, through a simulated mail sink (D-40). No other notice is built, and no real mail is sent.
- **Screens for accepting an invitation and for an administrator revoking a session** (audit finding F08, decision D-24). The API does both. The app has a screen for neither, and the first step of accepting cannot be called from a page as the contract stands: it takes a JSON body and answers with a redirect. Building them starts with that operation, contract first: it answers with the address to go to, as `createStepUpChallenge` already does.
