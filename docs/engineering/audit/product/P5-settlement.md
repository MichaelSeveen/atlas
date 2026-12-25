# P5 · Deposits, settlement and reconciliation

Money comes in from outside for the first time, and Atlas's books are compared with somebody else's. Once a day the provider writes a file that says what it took in, what it paid out and what it charged. Atlas reads the file as hostile text, credits each deposit once, parks what it cannot place in a suspense account, moves the provider's balance to the bank account in one journal per file, ends payouts whose outcome was unknown, and records every line on which the two sides disagree. Nothing in a file is ever edited, and no disagreement is ever resolved by changing a balance to fit.

**Needs** [P1](P1-ledger.md), [P2-1](P2-wallets.md), P3-4 (scheduled verification) and P4 complete (payouts, the simulator, the queue metrics); D-28, D-31, D-33, D-34, D-35. P5-1 needs P2-1 only. P5-2 needs P5-0. P5-3 needs P5-1 and P5-2. P5-4 needs P5-3 and P4-6. P5-5 needs P5-4.

Six slices, one pull request each:

| Slice | Delivers | Operations |
|---|---|---|
| **P5-0** Object storage | an S3-compatible store in the local and the test stack; the client that reads and writes it | none |
| **P5-1** Funding instructions | the reference a deposit names its wallet by | `createFundingInstruction`, `getFundingInstruction` |
| **P5-2** Settlement files | register, validate and import a provider's file; the simulator writes files, good and bad | `createSettlementFileImport`, `getSettlementFile`, `listSettlementBatches` |
| **P5-3** Deposits and suspense | deposits credited once; unexplained money parked; the settlement journal | `listSuspenseItems` |
| **P5-4** Reconciliation | unknown payouts ended by evidence; deterministic runs with stored exceptions; the pause after a restore waits for the provider's files | `createReconciliationRun`, `getReconciliationRun`, `listReconciliationExceptions` |
| **P5-5** Finance screens | files, batches, runs, exceptions and suspense for a finance operator; the deposit reference for a wallet's owner | none |

Throughout, "the simulator" is `internal/simulator`, which `cmd/simulator` runs, as P4-5 leaves them, "the worker" is `cmd/worker`, and a **line** is one `L` record of a settlement file.

---

## 1. Requirements

| Requirement | Met by | Proven by |
|---|---|---|
| EXT-040 generate a synthetic reference for deposits | `createFundingInstruction` | P5-1 tests 1, 2 |
| EXT-041 the simulator emits an inbound credit | `POST /deposits` on the simulator, written into the next file | P5-2 test 33 |
| EXT-042 validate provider transaction, amount, currency and reference | the file grammar; `UNIQUE (provider, provider_line_id)`; the reference and the currency are checked before anything is credited. The simulator sends no payer data, so there is no payer policy | P5-2 tests 3 to 11; P5-3 tests 2, 5, 6 |
| EXT-043 credit the customer against the provider receivable | `ledger.PostDeposit` (P1, D-33) | P5-3 test 1 |
| EXT-044 unknown or mismatched credits go to suspense | journal `suspense_deposit` and a row in `suspense_items` | P5-3 tests 5, 6, 7 |
| EXT-045, SET-010 settlement moves the receivable to the bank and recognises the provider's charge | journal `settlement`, one per file | P5-3 tests 10, 11; P5-4 test 8 |
| EXT-052 fee revenue and provider expense are separate accounts | `fee_revenue` (P4) and `provider_expense` (here); no journal nets one against the other | P5-3 test 10 |
| REC-001 supported provider and schema only; bounded size | one provider, one version; 64 MiB, 1,000,000 lines, 512 bytes a field | P5-2 tests 8, 14, 16 |
| REC-002 stream; never hold a file in memory | object to temporary file to `encoding/csv`, 1,000 lines at a time | P5-2 test 24 |
| REC-003 raw object kept, checksum before processing | the object is never written to again by Atlas; its SHA-256 is compared before the first line is read | P5-2 test 17 |
| REC-004 duplicate file by provider, checksum and settlement identity | two partial unique indexes | P5-2 tests 15, 21 |
| REC-005 original line and safe parse error kept | parsed fields with their line number; a rejection names a reason and a line, never the text | P5-2 tests 12, 18 |
| REC-006 CSV is untrusted text | nothing interprets a field; control and text-reordering characters are refused | P5-2 tests 7, 12 |
| REC-010 exact match only | `classify`: identifier, amount and currency are all equal, or it is not a match | P5-4 tests 9 to 13 |
| REC-013 a record takes part in at most one accepted match | `lines.payout_id` is unique; a deposit's journal is keyed by its line | P5-4 tests 6, 11 |
| REC-014, REC-015 deterministic, with an explicit cutoff | the cutoff is the run's `created_at`; the result has a digest | P5-4 tests 14, 15 |
| REC-021, REC-023 results are never edited; a rerun is a new run | no role may update or delete an exception | P5-4 tests 15, 16 |
| SET-001 what a batch records | `batches`, and the file's row count | P5-2 test 13 |
| SET-002 totals derived from the lines and compared with the provider's | the parser compares with the trailer before anything is stored | P5-2 test 9 |
| SET-011, SET-012 one settlement journal per batch, ever | reference `(settlement, settlement_batch, batch id)`; the batch row is locked first | P5-3 tests 12, 13 |
| SET-013 differences route to suspense or expense | a deposit that cannot be placed goes to suspense, the charge to expense. An unexplained **debit** posts nothing (§2) | P5-3 test 5; P5-4 test 9 |
| IAM-006 step-up for what can create money | registering a file needs the step-up `settlement.files.import` (§2) | P5-2 tests 14, 28 |
| `DECISIONS.md` 5.10 a file may end an unknown payout | `CompleteFromSettlement` and `FailFromSettlement` of `payout.Processor` | P5-4 tests 1 to 5 |
| `DECISIONS.md` 9.10 (D-43) after a restore no payout is created until the provider's evidence for the lost interval is here | `settlement.Covers`, which `dbctl resume-payouts` asks before it lifts the pause | P5-4 tests 29 to 32 |

**Not in P5, and why**

| Item | Where it goes |
|---|---|
| SET-003, SET-004, SET-005, REC-024: closing and reopening a batch, its lifecycle, the signed report | not built (D-34). The operations stay in `openapi.planned.yaml`. Every batch is `open` |
| REC-020, REC-022: resolving an exception, approval of a financial adjustment | not built (D-34). An exception is recorded and shown. Clearing a suspense item is such an adjustment and is not built either |
| REC-030, REC-031, REC-032: finance reports and exports | not built (D-34). There is no export, so there is nothing to protect from formula injection but the screen (P5-5 test 4) |
| REC-011, REC-012: secondary and fuzzy matching | not built (D-34) |
| SET-014's owner and expected-resolution fields | nothing writes them until an item can be resolved (rule 4). Amount, currency, source, age and audit are there |
| Fee and date mismatch as exception classes | no rule defines them (§2). Both stay in the contract's list and nothing produces them |
| `settlement.file.imported.v1`, `reconciliation.run.completed.v1`, `reconciliation.exception.created.v1` | nothing consumes them. P6 opens cases from exceptions and adds the publication with that consumer ([PLAN-PRODUCT](../PLAN-PRODUCT.md) §2, rule 10) |
| The PRD's `GET /v1/settlement-batches/{batch_id}`, `GET …/matches`, the comparison of two runs, the exception work queue | no caller needs them for the scope of D-34. A run gives the number of matches |
| Browser upload of a file | D-28: a file reaches the store without the API |

PRD "tests most agents will skip" for Phase 09. 1: P5-2 tests 15 and 23. 2: P5-2 tests 3 to 7. 3: P5-2 test 12 and P5-5 test 4; there is no export. 4: P5-2 tests 8, 16 and P5-0 tests 3 to 5; the format is not compressed, so there is no zip bomb. 5: `ruleset_version` and `schema_version` are stored and there is one of each, so nothing can yet differ. 6: P5-4 test 14. 7: P5-4 test 11. 8: P5-4 test 15. 9: P5-4 test 12, for the period; there is no date-window rule. 10: P5-4 test 10. 11: P5-2 test 10. 12, 13, 14, 16, 17, 21, 23: need closing, resolution or fuzzy matching, which D-34 leaves out. 15: P5-3 test 12. 18: P5-3 test 11. 19: P5-3 test 10, for the expense; no class of exception (§2). 20: P5-3 test 14. 22, 24: P5-2 test 30 and P5-3 test 18. Phase 07 test 12: P5-3 test 2.

`ADVERSARIAL_TEST_CATALOG.md` section F. ADV-REC-001: P5-2 test 15. -002: P5-2 test 20 and P5-4 test 11. -003: P5-4 test 12, without the ageing workflow. -004: P5-4 test 9. -005: P5-4 test 10. -006: P5-2 test 9: an inconsistent total rejects the file whole. -007: P5-2 tests 4, 6, 7, 8. -008: P5-2 test 12, P5-5 test 4. -009: P5-2 test 22, P5-4 test 17. -010: P5-4 test 18. -011: a run stores its ruleset; there is one. -012, -013, -014: need resolution and closing. -015: P5-3 test 8, for the reason; there is no clearing.

---

## 2. Decisions this package relies on

**A provider is booked through clearing accounts (D-33).** A deposit debits what the provider owes Atlas, a payout credits what Atlas owes the provider, and one settlement journal per file moves both to the bank account and books the provider's charge. For a file with deposits `D`, payouts `P` and charges `F`:

| Account | Class | Debit | Credit |
|---|---|---|---|
| `provider_receivable` | asset | | `D` |
| `provider_payable` | liability | `P` | |
| `provider_expense` | expense | `F` | |
| `settlement_bank` | asset | `D − P − F` when positive | `P + F − D` when positive |

A line of zero is left out. `D` is the sum of the deposit lines this file was the first to bring, credited or suspended. `P` is the sum of its payout lines that are the final word on a completed payout. `F` is the sum of the charges on the lines it was the first to bring.

**`settlement_bank` may go below zero; the clearing accounts may not.** The bank's own statement, not Atlas, is the authority on that balance. A file whose payouts exceed its deposits is ordinary, and refusing it would hide it. A negative figure is a finding for a person, not a posting to refuse. `provider_receivable` and `provider_payable` stay strict: a settlement that would take one below zero would be settling money that was never booked, which is a defect here.

**An unexplained debit posts nothing.** A payout line that names no payout, or names one with another amount, is recorded as an exception and left out of `P`. No journal is made up for it (ADV-REC-004). The bank account in the ledger then differs from the bank's statement by exactly the sum of those lines, and the exceptions list is the explanation. Suspense is for money that arrived.

**A settlement file is evidence (5.10).** A line that says a payout was made, for the amount and currency Atlas sent, ends a payout that is `submitted` or `outcome_unknown`. It goes through the same guarded transition, under the same row lock, as the answer to an inquiry. A line that contradicts an outcome already recorded changes nothing and is kept as an exception.

**A line for a payout that was never sent is a conflict, and stays one.** Atlas marks a payout `submitted` and commits its hold before the first byte of its request leaves (P4-6), so a provider cannot have paid, or declined, one that is still `funds_reserved`. Such a line does not say how the payout ended. It says that something is wrong: a forged or misdirected line, a provider that mixed up two references, or a fault in Atlas that sent a payout without recording it. So the payout keeps its state, the line is recorded in `evidence_conflicts`, and a run reports it as `status_mismatch`. It is not linked later either, whatever becomes of the payout: to do that would turn the evidence into a match and close the question nobody has looked into. If the payout is sent afterwards and completes, its amount stays on `provider_payable` until a line of its own arrives, and a run for that period also lists it as `missing_provider`.

The argument has one condition. A restored database calls a payout `funds_reserved` that was sent after the backup. That is why `dbctl recheck-payouts -restored-to <the restore point>` (P4-6) runs before the worker starts: it stops the creation of payouts, and then makes each reserved one `submitted`, so that a file can end it. Without it, a true line would be kept as a conflict for ever.

**The provider's files are what ends the pause after a restore (D-43, 9.10).** A payout that was created and paid between the restore point and the end of the lost system is in no table. Its line is in the provider's file, names a payout Atlas does not have, and a run lists it as `missing_internal`. Those exceptions are what two people read before they let payouts be created again. So the pause is not lifted before the files for the whole interval are here and settled: `settlement.Covers` (P5-4) says whether they are.

**Chosen by the plan: when files cover an interval.** For each currency that has an institution, the periods of its settled batches together contain every instant of the interval, from its start up to but not including its end. They may touch or overlap, and one gap of a microsecond is a gap. The end itself needs no cover: it is the moment of the recheck, and the lost system had been stopped before it. A batch counts only if its file was registered when its period had ended. A file holds what had happened when the provider wrote it. One that was registered at ten o'clock for the whole day says nothing about eleven, and its period claims the opposite. This also keeps out what was imported before the restore: a file that the restored database already has, and that reaches into the interval, was registered before its period had ended. The nearer rule, "only what was imported after the pause began", is not used, because it could leave a pause that nobody can lift. When the restore point is set early to be safe, or a second restore widens the pause, a good file for part of the interval is in the database already, and the same content cannot be registered twice.

**Settlement rows belong to no tenant.** `DECISIONS.md` 6.9 asks for a tenant on every row that belongs to one. A provider's file is the platform's own data: one file holds lines for many organizations, and a line whose reference is unknown belongs to nobody. So `files`, `lines`, `batches`, `runs` and `exceptions` carry none. What protects them is that every operation that reads them admits workforce principals only, under a permission and a stated purpose, and that no operation for a customer or merchant returns a line, a file or a batch identifier. `funding_instructions` belongs to an organization and carries `owner_id`.

**What a handler of the worker may hold.** A handler of the outbox has no transaction, is stopped after nine tenths of a 30 second lease, and may run twice at once (`go.md` §11). The worker's role stops a statement after 5 seconds and an idle transaction after 5. Inside `pg.InTx` there is only SQL (G-30), and one transaction makes one ledger write call (G-29). A file of a million lines does not fit in one of those, so all three handlers here work the same way:

- a page of work is one short transaction that first locks the owning row and reads its **watermark**, does nothing if another delivery has passed it already, and otherwise moves it;
- after 15 seconds the handler adds a new message for the rest of the work and ends successfully, so a long file does not use up the ten attempts a message has;
- nothing is visible to a reader until a last short transaction says the whole is done.

**The database holds what was hashed.** The importer copies the object to a temporary file while hashing it, compares the hash with the registered one, and only then parses, from the temporary file. The store is not asked a second time, so an object that changes between two reads cannot matter.

**Chosen by the plan: the store is Garage** (P5-0 gives the evidence). It has no object versioning and no retention lock, so the SHA-256 the operator registers is the control on a file's content, and nothing else is claimed.

**Each process has its own key to the store.** Garage gives a key its rights bucket by bucket: `read`, `write` and `owner`. The worker reads and writes the settlement bucket; the simulator, which stands for another company, may only write to it; the API has no key. The key that owns the bucket sets the store up and is read by no process of Atlas. P6-6 adds the API's key and a second bucket.

**Chosen by the plan: the object key is the identifier.** `object_id` is `obj_` and 26 characters, and the object's key in the bucket is that string. There is no mapping table, and no caller can name a path.

**Chosen by the plan: the file format** `atlas-settlement-csv`, version `1` (P5-2). The PRD defines none.

**Chosen by the plan: the provider is called `simulator`.** It is the only value `provider` accepts.

**Chosen by the plan: a funding reference** is `ATL` and 12 Crockford characters, 60 random bits. There is one instruction per wallet and it does not end. Asking again answers with the same one and status 200.

**Chosen by the plan: the purpose** `settlement_review` for every workforce operation here, stated in `X-Atlas-Purpose`, in the pattern of `approval_review` and `security_review`.

**Chosen by the plan: permissions.** `funding.create`, `funding.read`, `settlement.files.import`, `settlement.read`, `reconciliation.runs.create`, and `settlement.process` for the system alone. The last two are beyond the design's four: starting a run writes, so it is not covered by a permission to read; and the worker's own changes are authorized and audited like any other.

**Chosen by the plan: registering a file needs a fresh step-up**, `settlement.files.import`, with the same text as the permission, as `beneficiary.create` is in P4-2. A deposit line is a credit, so whoever can write to the store and register a file can create credits. A session left open or stolen must not be enough. The step-up counts for five minutes and for this action alone. Reading, and starting a run, move no money and need none.

**Chosen by the plan: what the contract's batch and file gain.** `SettlementBatch` gains `settlement_file_id`, `payouts`, `record_count` and `settled_at`. `gross` is the deposits, and `net` is `gross − payouts − fees`; without `payouts` the three existing members could not be checked against each other. `SettlementFile` gains `rejection_category` and `rejection_line`.

**Chosen by the plan: what a run's answer gains.** `ReconciliationRun` gains `result_sha256`, a digest of the ordered result, so that a person or a test can see that two runs found the same (REC-014). The exceptions of a run that has not ended are not listed: the answer is 409 `RECONCILIATION_RUN_IN_PROGRESS`.

**Chosen by the plan: what the simulated provider charges Atlas.** NGN 5.00 or USD 0.10 for a payout it made, nothing for a deposit or a declined payout. The number lives in the simulator and in the files it writes. Atlas books what a file says.

**Chosen by the plan: a run needs a settled batch.** Before every line is applied, a run would report lines as missing that are only waiting. The answer is 409 `SETTLEMENT_BATCH_NOT_SETTLED`, retryable, a new code.

**Chosen by the plan: the class `status_mismatch`.** The PRD lists "status mismatch" among the exception types; `asyncapi.yaml` does not. The new HTTP schema has it. `asyncapi.yaml` is not touched here because no event is published; P6 adds the value there when it publishes. The run counts it under `mismatched`.

**Chosen by the plan: `fee_mismatch` and `date_mismatch` are not produced.** A fee mismatch needs a schedule of what the provider may charge Atlas, and nobody has given one; the customer's fee is a different number. The file's own fee total is checked. A date mismatch needs a date rule. There is none.

**The paths of the contract stand.** The PRD nests a run under its batch (`POST /v1/settlement-batches/{batch_id}/reconciliation-runs`); the contract has `POST /v1/reconciliation-runs` with the batch in the body. This package keeps the contract's path. The difference belongs in the conflict table of PLAN-PRODUCT §8 for the owner to see.

**What has been tried, and what has not.** On 2026-12-25 every migration in this document was applied to PostgreSQL 18.7 on top of the ledger's SQL, which is now in the migrations `NNNN_ledger.sql`, `NNNN_ledger_reversal.sql` and `NNNN_ledger_verification.sql` ([P1](P1-ledger.md)) and `NNNN_ledger_holds.sql` ([P4-1](P4-payouts.md)), and of P4's payouts, with a stand-in for the outbox table. The Go of P5-2 to P5-4 was compiled with P4's Go and run against that database, with stand-ins for the authorizer, the audit and the object store, and with short bodies for the functions this document only describes. That includes `Ledger` and `Open` of P5-3 and `fromSettlement` of P5-4, over P4's committed holds. In the main scenario every message was handled by two goroutines at once. A file with one line of each kind gave the expected number of matches and of exceptions; the bank, suspense, expense and clearing accounts held the amounts expected; a run gave the same digest with a page of 1,000 and of 1; an import paused at every chunk ended whole; `verify` found no variance. In 40 races of a file with an inquiry each payout ended once, with one capture. A payout that `payout.Recheck` had marked was completed by one file and failed by another; for that, two calls in P4 had to pass `Bytes()` of an identifier, because a zero one is written as NULL. The parser gave the reason and the line in every row of the table of invalid files. **Not tried:** the container files, `internal/platform/objects` (its modules are not downloaded), the HTTP layer, the step-up, the simulator's side and the screens. The tests below still have to be written and pass: a trial is not one of them.

*After D-43, the same day.* The statement of `Covers` and its index ran on PostgreSQL 18.7 against `files`, `batches` and `institutions` as they are declared here and in P4-2. It answered as P5-4 tests 29 and 30 say for two files that touch, two that overlap, a gap of a microsecond, a currency without a batch, no batch at all, a file registered before its period had ended, a batch that is not settled and an interval without length. The other rows of those tests were not tried. Over 10,000 batches it read `batches` by `batches_provider_currency_period_end_idx` and `files` by its primary key, in under a millisecond, as `atlas_worker`. The Go around it was compiled with stand-ins and not run, and neither was the command.

---

## P5-0 · Object storage

**Goal** `task up` starts an S3-compatible store with one bucket, and Go code can put an object, look at one and read one as a stream with a limit. Nothing uses it yet.

**Needs** R2-4 (configuration), R2-2 (the test stack).

**Read first** `go.md` G-5, G-30, G-34, G-37; `testing.md` T-3; [TESTING-AND-CI](../TESTING-AND-CI.md) §5, §7; `deploy/local/compose.yaml`.

**Which store.** Checked on 2026-12-25 against each project's own repository, release list and registry:

| | Garage | SeaweedFS | RustFS | MinIO |
|---|---|---|---|---|
| Latest stable | v2.6.0, 2026-11-24 | 4.59, 2026-12-21 | 1.1.0, 2026-12-18 | archived, last push 2026-04-24 |
| Licence | AGPL-3.0 | Apache-2.0 | Apache-2.0 | AGPL-3.0 |
| Image, compressed (amd64) | 28 MB | 301 MB | 286 MB | none maintained |
| What runs | one binary, nothing else in the image | master, volume, filer, S3, WebDAV and admin servers in one process | one binary and a console | |
| Non-root | works under any user the container is given | starts as root, then drops to uid 1000 | uid 10001 | |
| Versioning, object lock | neither | both | both | |
| Against it | no write-once | 17 advisories published 2026-11-09, among them unauthenticated internal ports, with no patched version named; usage reports sent out by default | first stable release in September 2026; nine advisories published 2026-12-21; earlier ones bypass its object lock | dead |

**Garage v2.6.0.** It is the smallest thing that does the job, it is maintained, it starts with a bucket and a key from environment variables (`--single-node --default-bucket`), and it opens one port. The one thing it lacks is write-once storage. The other two offer it, but RustFS's has been bypassed more than once this year, so it would not be a control to rely on, and this design does not need one: the hash is. The AGPL covers the store, which runs unmodified in its own container and is not linked, copied or distributed with Atlas. Version 1.x has reached its end and 3.0 is in beta: stay on 2.x.

The image is a download that is **not on the approved list. Ask the owner before the first `task up` of this slice**, naming `docker.io/dxflrs/garage:v2.6.0`, from Docker Hub, 28 MB. The registry lists the digest used below for that tag. The three Go modules are downloads as well.

**The client** is `github.com/aws/aws-sdk-go-v2` v1.51.2 with `credentials` v1.22.3 and `service/s3` v1.119.3, all released 2026-12-22. G-5's reason: signing a request and checking a streamed answer are not things to write by hand. The SDK's `config` module is **not** added. It reads `AWS_*` variables, files in the home directory and the metadata service, which is a second way into the process's configuration (G-37), and it brings four more service clients. The client is built from the values `main` read.

**Create**

| File | Content |
|---|---|
| `deploy/local/objects/Containerfile` | below |
| `deploy/local/objects/garage.toml` | below |
| `internal/platform/objects/objects.go` | below |
| `internal/platform/objects/objectstest/objectstest.go` | the harness, below |
| `internal/platform/objects/objects_test.go` | tests 1 to 8 |

```dockerfile
# file: deploy/local/objects/Containerfile
# The Garage image is one binary in an empty file system: it has no user and no
# directory a named volume could take its owner from. This adds the directory,
# owned by the user the container runs as, and nothing else.
FROM docker.io/library/postgres:18.7-alpine@sha256:8b91ad9fee480dd9c050dd82285299bd6922db2a7cf19afb00fdb936ec561ce5 AS directories
RUN install -d -o 65532 -g 65532 -m 0700 /out/garage

FROM docker.io/dxflrs/garage:v2.6.0@sha256:4b5a318fc9fe2fbec5d3af590eeafe05d83492e6411266fa0b9e215c20264013
COPY --from=directories --chown=65532:65532 /out/garage /var/lib/garage
USER 65532:65532
```

The first stage uses the PostgreSQL image because the stack already has it. If the pin in `compose.yaml` has moved, use that one.

```toml
# file: deploy/local/objects/garage.toml
metadata_dir = "/var/lib/garage/meta"
data_dir = "/var/lib/garage/data"
db_engine = "sqlite"
replication_factor = 1

# One node. Its own command-line tool is the only thing that speaks to this port.
rpc_bind_addr = "127.0.0.1:3901"
rpc_public_addr = "127.0.0.1:3901"

[s3_api]
api_bind_addr = "0.0.0.0:3900"
s3_region = "garage"

# No [admin] and no [s3_web] section: neither server is started.
```

```yaml
# file: deploy/local/compose.yaml, added under services
  objects:
    image: localhost/atlas-objects:v2.6.0
    build:
      context: ./objects
      dockerfile: Containerfile
    command: ["/garage", "server", "--single-node", "--default-bucket"]
    environment:
      GARAGE_DEFAULT_BUCKET: ${ATLAS_OBJECTS_BUCKET:?required}
      # The bucket's owner. No process of Atlas reads these two.
      GARAGE_DEFAULT_ACCESS_KEY: ${ATLAS_OBJECTS_OWNER_KEY_ID:?required}
      GARAGE_DEFAULT_SECRET_KEY: ${ATLAS_OBJECTS_OWNER_SECRET_KEY:?required}
      # Not a secret: the port it protects is bound to the container's own loopback.
      GARAGE_RPC_SECRET: "0000000000000000000000000000000000000000000000000000000000000000"
    volumes:
      - ./objects/garage.toml:/etc/garage.toml:ro
      - atlas-objects:/var/lib/garage
    healthcheck:
      test: ["CMD", "/garage", "health", "--quiet"]
      interval: 3s
      timeout: 3s
      retries: 30
    ports:
      - "127.0.0.1:13900:3900"
    read_only: true
    cap_drop: [ALL]
    security_opt: [no-new-privileges:true]
    restart: unless-stopped
    mem_limit: 256m
    pids_limit: 128
    networks: [atlas-internal]
```

and `atlas-objects:` under `volumes`. In `deploy/local/compose.test.yaml` the same service has the upstream image with its digest, `user: "65532:65532"`, the literal values `atlas-test` for the bucket and `atlas-test-key` and `atlas-test-secret-key` for its owner, port `127.0.0.1:53900:3900`, and in place of the volume `tmpfs: ["/var/lib/garage:size=512m,mode=1777"]`: it keeps nothing.

**The keys.** At each start the container makes the bucket, if there is none, and gives the owner's key all rights on it. The other keys are made by the tasks that start the stacks:

| Key in `dev.env` | Settings | Read by | Rights on the settlement bucket |
|---|---|---|---|
| `atlas-local-key` | `ATLAS_OBJECTS_OWNER_KEY_ID`, `ATLAS_OBJECTS_OWNER_SECRET_KEY` | the store's container only | owner |
| `atlas-local-worker` | `ATLAS_OBJECTS_ACCESS_KEY_ID`, `ATLAS_OBJECTS_SECRET_KEY` | the worker | read, write |
| `atlas-local-simulator` | `ATLAS_SIMULATOR_OBJECTS_ACCESS_KEY_ID`, `ATLAS_SIMULATOR_OBJECTS_SECRET_KEY` | the simulator | write |

```yaml
# file: Taskfile.yml, one new task
  objects:key:
    desc: Give one key its rights on one bucket of the store, and make the key if there is none.
    internal: true
    silent: true   # the command line holds a secret
    requires:
      vars: [GARAGE, BUCKET, NAME, ID, SECRET, RIGHTS]
    cmds:
      - '{{.GARAGE}} key info {{.ID}} > /dev/null 2>&1 || {{.GARAGE}} key import --yes -n {{.NAME}} {{.ID}} {{.SECRET}}'
      - '{{.GARAGE}} bucket allow {{.RIGHTS}} {{.BUCKET}} --key {{.ID}}'
```

```yaml
# file: Taskfile.yml, the last commands of up
      - task: objects:key
        vars: { GARAGE: '{{.COMPOSE}} exec -T objects /garage', BUCKET: $ATLAS_OBJECTS_BUCKET, NAME: worker, ID: $ATLAS_OBJECTS_ACCESS_KEY_ID, SECRET: $ATLAS_OBJECTS_SECRET_KEY, RIGHTS: --read --write }
      - task: objects:key
        vars: { GARAGE: '{{.COMPOSE}} exec -T objects /garage', BUCKET: $ATLAS_OBJECTS_BUCKET, NAME: simulator, ID: $ATLAS_SIMULATOR_OBJECTS_ACCESS_KEY_ID, SECRET: $ATLAS_SIMULATOR_OBJECTS_SECRET_KEY, RIGHTS: --write }
```

```yaml
# file: Taskfile.yml, the last commands of db:up
      - task: objects:key
        vars: { GARAGE: '{{.COMPOSE_TEST}} exec -T objects /garage', BUCKET: atlas-test, NAME: worker, ID: atlas-test-worker, SECRET: atlas-test-worker-secret, RIGHTS: --read --write }
      - task: objects:key
        vars: { GARAGE: '{{.COMPOSE_TEST}} exec -T objects /garage', BUCKET: atlas-test, NAME: simulator, ID: atlas-test-simulator, SECRET: atlas-test-simulator-secret, RIGHTS: --write }
      # A bucket nobody has a right to, so that a test can show the difference between "refused" and "not there".
      - '{{.COMPOSE_TEST}} exec -T objects /garage bucket info atlas-test-other > /dev/null 2>&1 || {{.COMPOSE_TEST}} exec -T objects /garage bucket create atlas-test-other'
```

The shell of the task expands `$ATLAS_…` from `dev.env`, so no value is written twice. `up --wait` comes first: the store makes the bucket before it answers its health command. An imported key may not create buckets. `bucket allow` only adds a right: to take one away, or to change a secret, run `task down` first. A process sees all of `dev.env` on a developer's machine; what holds everywhere is that it reads no key but its own (test 11).

```go
// file: internal/platform/objects/objects.go

// Package objects reads and writes files in an S3-compatible store. A file is
// known by an identifier and nothing else: no caller can name a path.
package objects

type kind struct{}

func (kind) Prefix() string { return "obj" }

// ID identifies an object. Its text form is the object's key in the bucket.
type ID = id.ID[kind]

// NewID returns the identifier of an object that is about to be stored.
func NewID() ID { return id.New[kind]() }

var (
	// ErrNotFound reports that the bucket holds no object with the identifier.
	ErrNotFound = errors.New("objects: not found")
	// ErrTooLarge reports an object longer than the caller accepts.
	ErrTooLarge = errors.New("objects: too large")
)

// Config is where the store is and who may use it.
type Config struct {
	Endpoint    logx.Secret // the store's URL
	Bucket      string
	AccessKeyID string
	SecretKey   logx.Secret
}

// Store is one bucket. It is safe for use by several goroutines.
type Store struct {
	client *s3.Client
	bucket string
}

// region is the name the store's configuration gives itself. A signature
// covers it, so both sides must agree.
const region = "garage"

// Open returns the store cfg describes. It sends nothing: a store that is down
// is an error of the call that needs it.
func Open(cfg Config) *Store {
	transport := &http.Transport{ // no Proxy: the environment does not choose where requests go
		DialContext:           (&net.Dialer{Timeout: 3 * time.Second}).DialContext,
		TLSHandshakeTimeout:   3 * time.Second,
		ResponseHeaderTimeout: 10 * time.Second,
		MaxIdleConnsPerHost:   4,
		IdleConnTimeout:       90 * time.Second,
	}
	client := s3.New(s3.Options{
		BaseEndpoint: aws.String(cfg.Endpoint.Reveal()),
		Region:       region,
		UsePathStyle: true,
		Credentials:  credentials.NewStaticCredentialsProvider(cfg.AccessKeyID, cfg.SecretKey.Reveal(), ""),
		HTTPClient: &http.Client{
			Transport:     transport,
			CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
		},
		RetryMaxAttempts:           3,
		RequestChecksumCalculation: aws.RequestChecksumCalculationWhenRequired,
		ResponseChecksumValidation: aws.ResponseChecksumValidationWhenRequired,
	})
	return &Store{client: client, bucket: cfg.Bucket}
}

// Get opens an object for reading. Reading past limit bytes fails with
// ErrTooLarge, whatever length the store announced. The caller closes it. ctx
// covers the reading, not only the opening.
func (s *Store) Get(ctx context.Context, object ID, limit int64) (io.ReadCloser, error) {
	out, err := s.client.GetObject(ctx, &s3.GetObjectInput{Bucket: &s.bucket, Key: aws.String(object.String())})
	if err != nil {
		return nil, failure("get", err)
	}
	if aws.ToInt64(out.ContentLength) > limit {
		_ = out.Body.Close()
		return nil, ErrTooLarge
	}
	return &limited{body: out.Body, left: limit}, nil
}

// Size returns an object's length in bytes.
func (s *Store) Size(ctx context.Context, object ID) (int64, error) {
	out, err := s.client.HeadObject(ctx, &s3.HeadObjectInput{Bucket: &s.bucket, Key: aws.String(object.String())})
	if err != nil {
		return 0, failure("head", err)
	}
	return aws.ToInt64(out.ContentLength), nil
}

// Put stores body under a fresh identifier. body is read twice, once to sign
// it, so it must be able to seek.
func (s *Store) Put(ctx context.Context, object ID, body io.ReadSeeker, size int64) error {
	_, err := s.client.PutObject(ctx, &s3.PutObjectInput{
		Bucket: &s.bucket, Key: aws.String(object.String()), Body: body, ContentLength: &size,
	})
	if err != nil {
		return failure("put", err)
	}
	return nil
}

// failure keeps what a log may show of a failed request. The SDK's own text
// holds the endpoint and the key, so it is dropped; the code is enough to act on.
func failure(verb string, err error) error {
	var (
		noKey    *types.NoSuchKey
		notFound *types.NotFound
		answered interface{ ErrorCode() string }
	)
	switch {
	case errors.As(err, &noKey), errors.As(err, &notFound):
		return ErrNotFound
	case errors.Is(err, context.Canceled):
		return fmt.Errorf("objects: %s: %w", verb, context.Canceled)
	case errors.Is(err, context.DeadlineExceeded):
		return fmt.Errorf("objects: %s: %w", verb, context.DeadlineExceeded)
	case errors.As(err, &answered):
		return fmt.Errorf("objects: %s refused with %s", verb, answered.ErrorCode())
	}
	return fmt.Errorf("objects: %s got no answer", verb)
}

// limited fails when more than left bytes are read.
type limited struct {
	body io.ReadCloser
	left int64
}

func (l *limited) Read(p []byte) (int, error) {
	n, err := l.body.Read(p)
	if l.left -= int64(n); l.left < 0 {
		return 0, ErrTooLarge
	}
	return n, err
}

func (l *limited) Close() error { return l.body.Close() }
```

`objectstest` has three functions. `Worker(t testing.TB) objects.Config` and `Simulator(t testing.TB) objects.Config` describe the test bucket at `ATLAS_TEST_OBJECTS_URL`, each with the key of that process, whose values are the literals above. `New(t testing.TB) *objects.Store` is `objects.Open(Worker(t))`. They follow `redistest` exactly: without the address they skip, and under `ATLAS_TEST_REQUIRE_SERVICES` they fail. Tests share the bucket; object identifiers are random, so they do not meet.

**Modify**

- `go.mod`: the three modules, at the versions above.
- `internal/platform/env/env.go`: `func (r *Reader) Secret(name string) logx.Secret`, documented "Secret returns a required setting that is a password". P4-2 added `Keys` and no `Secret`; `Key` does not fit, because it wants 32 bytes in base64. It records a value containing `dev-only` as `Key` does.
- `cmd/worker/config.go` and `cmd/simulator/config.go`: both read `ATLAS_OBJECTS_ENDPOINT` (`URL`) and `ATLAS_OBJECTS_BUCKET` (`String`). The worker reads `ATLAS_OBJECTS_ACCESS_KEY_ID` (`String`) and `ATLAS_OBJECTS_SECRET_KEY` (`Secret`); the simulator reads `ATLAS_SIMULATOR_OBJECTS_ACCESS_KEY_ID` and `ATLAS_SIMULATOR_OBJECTS_SECRET_KEY` in their place. Neither reads the owner's two. In the worker, an endpoint that is not `https` outside `local` and `test` is an error that names the variable, as `ATLAS_PROVIDER_URL` has it; the simulator starts nowhere else (P4-5) and needs no such rule. The API reads none of them: it never opens this bucket.
- `deploy/local/dev.env`: the endpoint `http://127.0.0.1:13900`, the bucket `atlas-settlement-local`, and the three keys of the table with the secrets `dev-only-objects-owner-secret`, `dev-only-objects-worker-secret` and `dev-only-objects-simulator-secret`. Garage wants at least 8 characters of a key and 16 of a secret.
- `Taskfile.yml`: the task `objects:key` and the commands above; `up` starts `objects` beside `redis` and `keycloak`, with `--build`; `db:up` starts the whole test stack already and gains only the keys; `ATLAS_TEST_OBJECTS_URL: http://127.0.0.1:53900` in `env`, blanked in `check:go` as the other two are.
- [TESTING-AND-CI](../TESTING-AND-CI.md) §7: one row in each table. Its sentence that an image is pinned in the compose file only gains the exception: Garage's digest is also in its Containerfile.
- `docs/engineering/DEVELOPMENT.md`: the store, its port, and this: **objects are not in the database backup.** `task db:drill` restores PostgreSQL alone. A restored database knows a file's hash and every parsed line, and may name an object the store no longer has. DR-002 is not claimed.

**Tests first** (`internal/platform/objects`; 1, 2, 8 and 10 against the real store, 3 to 7 against an `httptest` server that plays a bad one)

1. `TestAnObjectComesBackByteForByte` — put 3 MiB of a fixed pattern; `Size` is `3145728`; `Get` with that limit returns the same SHA-256.
2. `TestAMissingObjectIsNotFound` — `Get` and `Size` of a `NewID()` nothing was put under: `ErrNotFound`.
3. `TestAnAnnouncedLengthOverTheLimitIsRefusedUnread` — the server announces 11 bytes, the limit is 10: `ErrTooLarge`, and the body was closed.
4. `TestAnUnannouncedLengthIsStoppedAtTheLimit` — a chunked answer that never ends, limit 1,000: the read fails with `ErrTooLarge` after at most 1,000 bytes were handed out.
5. `TestASlowObjectEndsWithTheContext` — one byte, then silence; the context is cancelled: the read returns an error for which `errors.Is(err, context.Canceled)` holds.
6. `TestARedirectIsNotFollowed` — the server answers 307 to a second server: an error, and the second server saw no request.
7. `TestAFailureNamesNeitherTheEndpointNorTheKey` — a 403 answer and a refused connection: the error text contains neither the address, the access key, the secret nor the object identifier.
8. `TestTheWrongSecretIsRefused` — another secret: an error, and it is not `ErrNotFound`.
9. `TestObjectsEndpointMustBeHTTPSOutsideDevelopment` — in `cmd/worker`: `production-reference` with an `http` endpoint is an error naming `ATLAS_OBJECTS_ENDPOINT`; `local` is not.
10. `TestEachKeyReachesOnlyWhatItMay` — with the simulator's key `Put` succeeds, and the worker's reads the same bytes back; `Get` and `Size` of that object with the simulator's key fail, and so do both for a `NewID()`. In the bucket `atlas-test-other`, `Put`, `Get` and `Size` fail with either key. No error here is `ErrNotFound`, and those of `Put` and `Get` say `AccessDenied`: a bucket that is not there would say `NoSuchBucket` and prove nothing.
11. `TestAProcessReadsNoStoreKeyButItsOwn` — in `cmd/api`, `cmd/worker` and `cmd/simulator`: `load` runs over `deploy/local/dev.env` with P4-2's recording lookup. Of the six settings of the table the worker asks for its two, the simulator for its two and the API for none. In `cmd/worker` also: the three key identifiers of `dev.env` differ, and the three secrets.

**Steps**

1. Get the owner's approval for the image and the modules.
2. The Containerfile, the configuration and both compose files. Start the store and check by hand that `/garage health --quiet` exits 0 inside the container, that the process runs as `65532`, and that the bucket and both keys survive `compose restart objects`. `/garage bucket info atlas-settlement-local` lists the three keys with the rights of the table and no others; `task up` run again changes nothing.
3. The package with its tests; then the settings.

None of the container files has been run, and no command of the store: this document was written without downloading the image. The source of v2.6.0 was read for what they rely on: the flags of `server`, `health`, `key import`, `bucket allow`, `bucket create` and `bucket info`; that the default key and bucket are made before the store answers; that `key info` finds a key by the beginning of its identifier; that `key import` refuses an identifier it knows and gives no right to create buckets; that repeating `bucket allow` is no error; and that `GET` and `HEAD` need `read`, `PUT` needs `write`, and a refusal is 403 `AccessDenied`. The task itself was run with a stand-in for `/garage`. If anything behaves differently from what is written here, fix the file, and say in the pull request what was wrong.

**Accept** `task check`; `task test:db`; `task db:drill` unchanged; `task down && task up`, then `docker compose … ps` (or its Podman equivalent) shows `objects` healthy.

**Do not** add a public bucket, a pre-signed address, multipart uploads, a second bucket for Atlas or a method that deletes (P6-6 brings both), a method that lists, a key two processes share, the SDK's `config` module, or a store interface with one implementation.

**Commit** `platform: an object store and its client`

---

## P5-1 · Funding instructions

**Goal** The owner of a wallet gets a reference. Money paid to the provider with that reference reaches that wallet.

**Needs** P2-1.

**Read first** `go.md` G-14 to G-26; `http.md` §5, H-8, H-14; `sql.md` S-1 to S-7; `internal/wallet/`; `internal/transfer/recipient.go`.

**Contract first** Two operations and two schemas are new, in `openapi.yaml`, under a new tag `Funding`:

```yaml
  /v1/funding-instructions:
    post:
      operationId: createFundingInstruction
      tags: [Funding]
      summary: Get the reference that deposits to a wallet must carry
      description: |
        A wallet has one instruction. The first request creates it (201); a later one returns it (200).
        The reference is synthetic: it is known to the provider simulator and to nobody else, and no
        real payment can be made with it.
      parameters:
        - $ref: '#/components/parameters/XAtlasCSRFToken'
        - $ref: '#/components/parameters/IdempotencyKey'
      requestBody:
        required: true
        content:
          application/json:
            schema: {$ref: '#/components/schemas/CreateFundingInstructionRequest'}
      responses:
        '200':
          description: The wallet already had an instruction
          headers:
            Idempotency-Replayed: {$ref: '#/components/headers/IdempotencyReplayed'}
            Cache-Control: {$ref: '#/components/headers/CacheControl'}
          content:
            application/json:
              schema: {$ref: '#/components/schemas/FundingInstruction'}
        '201':
          description: Instruction created
          headers:
            Location: {$ref: '#/components/headers/Location'}
            Idempotency-Replayed: {$ref: '#/components/headers/IdempotencyReplayed'}
            Cache-Control: {$ref: '#/components/headers/CacheControl'}
          content:
            application/json:
              schema: {$ref: '#/components/schemas/FundingInstruction'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '409': {$ref: '#/components/responses/Conflict'}
        '413': {$ref: '#/components/responses/RequestTooLarge'}
        '415': {$ref: '#/components/responses/UnsupportedMediaType'}
        '422': {$ref: '#/components/responses/ValidationFailed'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}

  /v1/funding-instructions/{instruction_id}:
    parameters:
      - name: instruction_id
        in: path
        required: true
        schema: {$ref: '#/components/schemas/OpaqueId'}
    get:
      operationId: getFundingInstruction
      tags: [Funding]
      summary: Read a funding instruction
      responses:
        '200':
          description: Funding instruction
          headers:
            Cache-Control: {$ref: '#/components/headers/CacheControl'}
          content:
            application/json:
              schema: {$ref: '#/components/schemas/FundingInstruction'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}

    # under components/schemas
    CreateFundingInstructionRequest:
      type: object
      additionalProperties: false
      required: [wallet_id]
      properties:
        wallet_id: {$ref: '#/components/schemas/WalletId'}
    FundingInstruction:
      type: object
      additionalProperties: false
      required: [id, wallet_id, reference, currency, created_at]
      properties:
        id: {$ref: '#/components/schemas/OpaqueId'}
        wallet_id: {$ref: '#/components/schemas/WalletId'}
        reference:
          type: string
          pattern: '^ATL[0-9A-HJKMNP-TV-Z]{12}$'
          description: What a deposit must carry, exactly, to reach the wallet.
        currency: {$ref: '#/components/schemas/Currency'}
        created_at: {type: string, format: date-time}
```

If the contract has no `WalletId` schema by then, use the one P2-1 gave the wallet's own `id`.

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_settlement_funding.sql` | below; `NNNN` is the next free number on `main` when the pull request opens, here and in every slice |
| `db/migrations/NNNN_identity_funding_permissions.sql` | `funding.create` for `customer_self`, `merchant_operator`, `merchant_admin`; `funding.read` for those and `merchant_viewer` |
| `internal/settlement/settlement.go` | package comment, `Service`, `New`, errors |
| `internal/settlement/funding.go` | below |
| `cmd/api/internal/server/funding.go` | wire types, two handlers |

```sql
-- file: db/migrations/NNNN_settlement_funding.sql
CREATE SCHEMA atlas_settlement AUTHORIZATION atlas_migration;
REVOKE ALL ON SCHEMA atlas_settlement FROM PUBLIC;
GRANT USAGE ON SCHEMA atlas_settlement TO atlas_api, atlas_worker, atlas_reporting_read;

-- The reference a deposit names its wallet by. One for each wallet, for good:
-- somebody may have written it down.
CREATE TABLE atlas_settlement.funding_instructions (
    instruction_id uuid        NOT NULL,
    owner_id       uuid        NOT NULL,  -- the organization that owns the wallet
    wallet_id      uuid        NOT NULL,
    reference      text        NOT NULL,
    created_by     uuid        NOT NULL,
    created_at     timestamptz NOT NULL,
    CONSTRAINT funding_instructions_pkey PRIMARY KEY (instruction_id),
    -- Also serves the second request for a wallet, and the foreign key.
    CONSTRAINT funding_instructions_wallet_id_key UNIQUE (wallet_id),
    -- Also serves the lookup of a deposit line's reference.
    CONSTRAINT funding_instructions_reference_key UNIQUE (reference),
    CONSTRAINT funding_instructions_wallet_id_fkey FOREIGN KEY (wallet_id) REFERENCES atlas_wallet.wallets (wallet_id),
    CONSTRAINT funding_instructions_reference_check CHECK (reference ~ '^ATL[0-9A-HJKMNP-TV-Z]{12}$')
);

-- The API creates and shows them, the worker resolves a line with them, and
-- nobody changes one.
GRANT SELECT, INSERT ON atlas_settlement.funding_instructions TO atlas_api;
GRANT SELECT ON atlas_settlement.funding_instructions TO atlas_worker, atlas_reporting_read;
```

The wallet's currency is not copied: it is read from the wallet and never changes.

```go
// file: internal/settlement/settlement.go

// Package settlement compares Atlas's books with a provider's. It reads the
// provider's settlement files, credits the deposits in them, settles what the
// provider owes and is owed, and records where the two sides disagree.
package settlement

// ErrNotFound reports that there is no such instruction, file, batch or run.
var ErrNotFound = errors.New("settlement: not found")

// Service holds what the requests of people depend on. What a file sets off
// is done by Worker.
type Service struct {
	now   func() time.Time
	authz *identity.Authorizer
}

func New(now func() time.Time, authz *identity.Authorizer) *Service {
	return &Service{now: now, authz: authz}
}
```

```go
// file: internal/settlement/funding.go

type instructionKind struct{}

func (instructionKind) Prefix() string { return "fin" }

// InstructionID identifies a funding instruction.
type InstructionID = id.ID[instructionKind]

// Instruction is the reference deposits to a wallet carry.
type Instruction struct {
	ID        InstructionID
	Owner     identity.TenantID
	Wallet    wallet.ID
	Reference string
	Currency  money.Currency // the wallet's
	CreatedBy identity.PrincipalID
	CreatedAt time.Time
}

func (i Instruction) resource() identity.Resource {
	return identity.Resource{Type: "funding_instruction", ID: i.ID.Bytes(), Tenant: i.Owner}
}

const (
	insertInstruction = `
		INSERT INTO atlas_settlement.funding_instructions
			(instruction_id, owner_id, wallet_id, reference, created_by, created_at)
		VALUES ($1, $2, $3, $4, $5, $6)
		ON CONFLICT (wallet_id) DO NOTHING`

	selectInstruction = `
		SELECT instruction_id, owner_id, wallet_id, reference, created_by, created_at
		FROM atlas_settlement.funding_instructions `
)

// CreateInstruction returns the wallet's funding instruction and whether this
// call made it. A frozen wallet gets one too: what is paid to it waits in
// suspense.
func (s *Service) CreateInstruction(ctx context.Context, tx pgx.Tx, actor identity.Actor, to wallet.ID) (Instruction, bool, error) {
	w, err := wallet.Find(ctx, tx, to)
	if errors.Is(err, wallet.ErrNotFound) {
		return Instruction{}, false, s.authz.Missing(ctx, tx, actor, identity.FundingCreate,
			identity.Resource{Type: "wallet", ID: to.Bytes()})
	}
	if err != nil {
		return Instruction{}, false, err
	}
	allowed, err := s.authz.Require(ctx, tx, actor, identity.FundingCreate, w.Resource())
	if err != nil {
		return Instruction{}, false, err
	}

	at := s.now()
	i := Instruction{
		ID: id.New[instructionKind](), Owner: w.Owner, Wallet: w.ID, Reference: newReference(),
		Currency: w.Currency, CreatedBy: actor.PrincipalID, CreatedAt: at,
	}
	tag, err := tx.Exec(ctx, insertInstruction, i.ID, i.Owner, i.Wallet, i.Reference, i.CreatedBy, i.CreatedAt)
	if err != nil {
		return Instruction{}, false, fmt.Errorf("insert funding instruction: %w", err)
	}
	created := tag.RowsAffected() == 1
	if !created {
		// The insert waited for whoever made it, so it is committed and visible.
		if i, err = scanInstruction(tx.QueryRow(ctx, selectInstruction+`WHERE wallet_id = $1`, w.ID)); err != nil {
			return Instruction{}, false, err
		}
		i.Currency = w.Currency
	}
	if err := allowed.Audit(ctx, tx, at); err != nil {
		return Instruction{}, false, err
	}
	return i, created, nil
}

// Instruction returns one funding instruction of the actor's organization.
func (s *Service) Instruction(ctx context.Context, db pg.DB, actor identity.Actor, which InstructionID) (Instruction, error) {
	i, err := scanInstruction(db.QueryRow(ctx, selectInstruction+`WHERE instruction_id = $1`, which))
	if errors.Is(err, ErrNotFound) {
		return Instruction{}, s.authz.Missing(ctx, db, actor, identity.FundingRead,
			identity.Resource{Type: "funding_instruction", ID: which.Bytes()})
	}
	if err != nil {
		return Instruction{}, err
	}
	if _, err := s.authz.Require(ctx, db, actor, identity.FundingRead, i.resource()); err != nil {
		return Instruction{}, err
	}
	w, err := wallet.Find(ctx, db, i.Wallet)
	if err != nil {
		return Instruction{}, fmt.Errorf("load the instruction's wallet: %w", err)
	}
	i.Currency = w.Currency
	return i, nil
}

// walletFor returns the wallet a reference names. A reference that names none
// is reported as not found, with no error.
func walletFor(ctx context.Context, db pg.DB, reference string) (wallet.Wallet, bool, error) {
	i, err := scanInstruction(db.QueryRow(ctx, selectInstruction+`WHERE reference = $1`, reference))
	if errors.Is(err, ErrNotFound) {
		return wallet.Wallet{}, false, nil
	}
	if err != nil {
		return wallet.Wallet{}, false, err
	}
	w, err := wallet.Find(ctx, db, i.Wallet)
	if err != nil {
		return wallet.Wallet{}, false, fmt.Errorf("load the instruction's wallet: %w", err)
	}
	return w, true, nil
}

func scanInstruction(row pgx.Row) (Instruction, error) {
	var i Instruction
	err := row.Scan(&i.ID, &i.Owner, &i.Wallet, &i.Reference, &i.CreatedBy, &i.CreatedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return Instruction{}, ErrNotFound
	}
	if err != nil {
		return Instruction{}, fmt.Errorf("read funding instruction: %w", err)
	}
	return i, nil
}

const crockford = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"

// newReference returns ATL and twelve random characters, 60 bits. It is not a
// secret: whoever knows it can pay the wallet and nothing else. It is random
// so that nobody can guess one and pay, or probe, a stranger.
func newReference() string {
	var b [12]byte
	_, _ = rand.Read(b[:]) // crypto/rand: never fails
	for i := range b {
		b[i] = crockford[b[i]&31]
	}
	return "ATL" + string(b[:])
}
```

`walletFor` has no caller until P5-3; add it there, not here (`unused` would refuse it).

The handler of the first is a command (`http.md` §5): `wallet_id` missing is `invalidField("wallet_id")`; `created` chooses 201 with `Location`, or 200 without. The second reads `pathID(r, "instruction_id", &id)`.

**Modify**

- `internal/identity/permissions.go`: `FundingCreate Permission = "funding.create"`, `FundingRead Permission = "funding.read"`. Kinds customer and merchant, no purpose, no step-up, the scope of the wallet permissions. The three matrix tests of R4-3 and `identity-access-policy.json` gain both.
- `internal/layout_test.go`: `settlement: {identity, wallet}`. P5-2 adds `ledger`, for `MaxLineMinor`, and P5-4 adds `payout`: each slice allows what it imports.
- `routes.go`: two lines, `a.session`. `server.New` builds `settlement.New`.
- `db/db_test.go` `TestRolePrivileges`: the grants above; nobody may `UPDATE` or `DELETE` an instruction.

**Tests first**

1. `TestCreateInstructionGivesAReference` — `settlement`: matches `^ATL[0-9A-HJKMNP-TV-Z]{12}$`; currency `NGN` for an NGN wallet; one `allowed` audit entry for `funding.create` on the wallet.
2. `TestAWalletHasOneInstruction` — a second call returns the same identifier and reference and `false`; eight goroutines at once on a fresh wallet: one row, one `true`, eight equal references.
3. `TestInstructionsFollowTheRole` — `merchant_viewer` may read and not create; a workforce principal may do neither.
4. `TestAnotherOrganizationsWalletAndInstructionLookMissing` — create for another organization's wallet, read another's instruction: both are concealed `*identity.DeniedError`.
5. `TestReferencesDoNotRepeat` — 100,000 calls of `newReference`: all different, all valid.
6. `TestAFrozenWalletGetsAnInstruction`.
7. `TestCreateFundingInstructionAnswers201Then200` — server: the first key 201 with `Location`; a second key 200, no `Location`, the same body; the first key again 201 with `Idempotency-Replayed: true`.
8. `TestCreateFundingInstructionRefusesMalformedRequests` — an unknown member and a malformed identifier are 400; a missing `wallet_id` is 422 naming `/wallet_id`.
9. The conformance suite gains both operations and their cases of `TestOthersResourcesLookLikeMissingOnes`.

**Steps** Contract and types; permissions; migration; module with tests 1 to 6; handlers with 7 to 9.

**Accept** `task check`; `task test:db`; `task db:drill`.

**Do not** add a way to end, replace or list instructions, an expiry, an amount, a bank name or account number, or a check digit.

**Commit** `settlement: a funding reference for each wallet`

---

## P5-2 · Settlement files

**Goal** A finance operator names a file by its object and its SHA-256. The worker reads it as hostile input and either imports all of it as one batch or rejects all of it with a reason. Importing it twice, at the same time, or across a crash gives one batch.

**Needs** P5-0, P4-5 (the simulator), P4-6 (the queue metrics).

**Read first** `go.md` §11, G-18, G-29, G-30; `http.md` H-5, H-13, H-14, §5, §8; `sql.md` S-3 to S-7; `internal/platform/outbox/`; `cmd/worker/main.go`; `internal/simulator/`; `cmd/simulator/`; the step-ups of [P4-2](P4-payouts.md).

### The format

`atlas-settlement-csv`, version `1`. One file is one provider, one currency and one period, and so one batch. In ABNF, over the content of the fields after RFC 4180 quoting is undone:

```abnf
file      = header *line trailer
header    = "H" provider currency start end file-id
line      = "L" line-id kind reference amount fee occurred
trailer   = "T" count deposits payouts fees

provider  = "simulator"                          ; equal to the provider the file was registered for
currency  = "NGN" / "USD"                        ; what internal/platform/money supports
start     = instant                              ; the period is [start, end)
end       = instant                              ; after start
file-id   = text                                 ; the provider's own name for the file, never used twice
line-id   = text                                 ; the provider's own name for the line, never used twice
kind      = "deposit" / "payout" / "payout_failed"
reference = text                                 ; deposit: a funding reference; payout, payout_failed: a payout identifier
amount    = minor                                ; more than 0
fee       = minor                                ; what the provider charged Atlas for this line; may be 0
occurred  = instant                              ; before end
count     = minor                                ; how many L records
deposits  = minor                                ; the sum of amount over deposit
payouts   = minor                                ; the sum of amount over payout; payout_failed is in no sum
fees      = minor                                ; the sum of fee over every line

minor     = "0" / (%x31-39 *15DIGIT)             ; at most 1000000000000000; no sign, point, exponent or leading zero
instant   = RFC 3339 in UTC with "Z", at most six decimals and none that is a final zero, year 2000 to 2099
text      = 1*512 octets of UTF-8 with no control character and no character that reorders text
```

The fields of a record are separated by commas; a record ends with LF or CRLF; the last ending may be missing. Blank lines are passed over. Limits: 64 MiB, 1,000,000 lines, 512 bytes a field, 8 KiB a record; `deposits` at most 10^15, and `payouts` and `fees` together at most 10^15, which is what one ledger line can carry. A line whose `occurred` is before `start` is accepted: providers present late.

A valid file, `internal/settlement/testdata/valid.csv`:

```
H,simulator,NGN,2027-01-14T00:00:00Z,2027-01-15T00:00:00Z,SIM-20270114-NGN
L,D-0001,deposit,ATL0123456789AB,2500000,0,2027-01-14T08:15:30.25Z
L,D-0002,deposit,ATL7Z3M9QK2W0XV,150000,0,2027-01-14T09:00:00Z
L,P-0001,payout,pay_01KF0000000000000000000000,1000000,500,2027-01-14T10:20:00Z
L,P-0002,payout_failed,pay_01KF0000000000000000000001,40000,0,2027-01-14T11:05:12.000001Z
T,4,2650000,1000000,500
```

Invalid files are the valid one with one change. Each is rejected whole:

| Change | Reason stored | Line | Category shown |
|---|---|---|---|
| the bytes `EF BB BF` before `H` | `byte_order_mark` | 1 | `schema_invalid` |
| line 1 repeated as line 2 | `duplicate_header` | 2 | `schema_invalid` |
| a zero byte, or the byte `FF`, in the reference of line 3 | `encoding` | 3 | `schema_invalid` |
| `"ATL7Z3M` and `9QK2W0XV"` on two physical lines | `malformed` | 3 | `schema_invalid` |
| the amount of line 2 written `02500000`, `2.5e6`, `-2500000`, `+2500000`, `2500000.00` or `0` | `malformed` | 2 | `schema_invalid` |
| the amount of line 2 `1000000000000001` | `malformed` | 2 | `schema_invalid` |
| the kind of line 4 `refund` | `malformed` | 4 | `schema_invalid` |
| the last line missing, or the file cut in the middle of line 5 | `truncated` or `malformed` | 5 | `schema_invalid` |
| a record after `T` | `malformed` | 7 | `schema_invalid` |
| the provider in the header `other` | `provider_mismatch` | 1 | `schema_invalid` |
| a reference of 513 bytes in line 3 | `limit` | 3 | `limit_exceeded` |
| the trailer `T,4,2650001,1000000,500`, or `T,5,…` | `totals` | 6 | `totals_mismatch` |

**Contract first**

Move `createSettlementFileImport` and `listSettlementBatches` with their schemas from `openapi.planned.yaml` to `openapi.yaml`, unchanged except:

- both gain the parameter `XAtlasPurpose`; the first gains `XAtlasCSRFToken`;
- `createSettlementFileImport`: the `202` gains the headers `Location`, `Idempotency-Replayed` and `Cache-Control`; responses `400`, `401`, `403` (`StepUpRequired`, as `createBeneficiary` has it), `413`, `415`, `503` are added by `$ref`. There is no `404`: the body names an object, and whether the store has it is found out later;
- `listSettlementBatches`: the parameter `status` stays planned, because only `open` exists; responses `400`, `401`, `403`, `503` are added;
- `SettlementBatch` and `SettlementFile` move in the form below. `SettlementBatchId` moves with them. `closed_at` moves and is never sent.

`getSettlementFile` is new. The PRD names it, and an asynchronous import needs a way to see how it ended:

```yaml
  /v1/settlement-files/{file_id}:
    parameters:
      - name: file_id
        in: path
        required: true
        schema: {$ref: '#/components/schemas/OpaqueId'}
    get:
      operationId: getSettlementFile
      tags: [Settlement]
      summary: Read what became of a registered settlement file
      parameters:
        - $ref: '#/components/parameters/XAtlasPurpose'
      responses:
        '200':
          description: Settlement file
          headers:
            Cache-Control: {$ref: '#/components/headers/CacheControl'}
          content:
            application/json:
              schema: {$ref: '#/components/schemas/SettlementFile'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}

    # under components/schemas
    SettlementFile:
      type: object
      additionalProperties: false
      required: [id, provider, content_sha256, schema_version, status, created_at]
      properties:
        id: {$ref: '#/components/schemas/OpaqueId'}
        provider: {type: string}
        content_sha256: {type: string}
        schema_version: {type: string}
        status: {type: string, enum: [registered, validating, imported, rejected]}
        row_count: {type: [integer, 'null'], minimum: 0}
        rejection_category:
          description: Why the whole file was rejected; null unless it was.
          type: [string, 'null']
          enum: [object_unavailable, checksum_mismatch, limit_exceeded, schema_invalid, totals_mismatch, already_imported, null]
        rejection_line:
          description: The line of the file that decided it, when one did.
          type: [integer, 'null']
          minimum: 1
        created_at: {type: string, format: date-time}
    SettlementBatch:
      type: object
      additionalProperties: false
      required:
        - id
        - settlement_file_id
        - provider
        - currency
        - status
        - record_count
        - gross
        - payouts
        - fees
        - net
        - period_start
        - period_end
      properties:
        id: {$ref: '#/components/schemas/SettlementBatchId'}
        settlement_file_id: {$ref: '#/components/schemas/OpaqueId'}
        provider: {type: string}
        currency: {$ref: '#/components/schemas/Currency'}
        status: {type: string, enum: [open, ready_for_close, closed, reopened]}
        record_count: {type: integer, minimum: 0}
        gross:
          description: Deposits the provider says it took in.
          allOf: [{$ref: '#/components/schemas/Money'}]
        payouts:
          description: Payouts the provider says it made.
          allOf: [{$ref: '#/components/schemas/Money'}]
        fees:
          description: What the provider charged Atlas.
          allOf: [{$ref: '#/components/schemas/Money'}]
        net:
          description: gross less payouts less fees.
          allOf: [{$ref: '#/components/schemas/SignedMoney'}]
        period_start: {type: string, format: date-time}
        period_end: {type: string, format: date-time}
        settled_at:
          description: When every line had been applied and the settlement was posted.
          type: [string, 'null']
          format: date-time
        closed_at: {type: [string, 'null'], format: date-time}
```

`settled_at` is null until P5-3 writes it. `Purpose` gains `settlement_review`, in both contract files and in `identity-access-policy.json`. `StepUpChallengeRequest.action` gains `settlement.files.import`. `Problem.code` gains `SETTLEMENT_FILE_ALREADY_IMPORTED` (409, not retryable) and `SETTLEMENT_FILE_SCHEMA_INVALID` (422, not retryable), both already in `ERROR_CATALOG.md`.

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_settlement_files.sql` | below |
| `db/migrations/NNNN_identity_settlement_permissions.sql` | `settlement.files.import` and `settlement.read` for `finance_operator` |
| `internal/settlement/csv.go` | the parser |
| `internal/settlement/files.go` | `RegisterFile`, `File`, `Batches` |
| `internal/settlement/worker.go` | `Worker`, messages |
| `internal/settlement/importer.go` | the handler of `settlement.import` |
| `cmd/api/internal/server/settlement.go` | wire types, three handlers |
| `internal/simulator/settlement.go` | deposits and the file writer |
| `db/migrations/NNNN_simulator_deposits.sql` | below |

```sql
-- file: db/migrations/NNNN_settlement_files.sql

-- A provider's settlement file, from the request to import it to its end.
CREATE TABLE atlas_settlement.files (
    file_id          uuid        NOT NULL,
    provider         text        NOT NULL,
    object_id        uuid        NOT NULL,  -- where the bytes are
    content_sha256   bytea       NOT NULL,  -- what the bytes must be
    schema_version   text        NOT NULL,
    status           text        NOT NULL,
    provider_file_id text,                  -- the provider's own name; set when loading begins
    loaded_lines     integer     NOT NULL,  -- the watermark of the import
    row_count        integer,               -- set when the import is complete
    rejection_reason text,
    rejection_line   integer,
    registered_by    uuid        NOT NULL,
    created_at       timestamptz NOT NULL,
    updated_at       timestamptz NOT NULL,
    CONSTRAINT files_pkey PRIMARY KEY (file_id),
    CONSTRAINT files_content_sha256_check CHECK (octet_length(content_sha256) = 32),
    CONSTRAINT files_status_check CHECK (status IN ('registered', 'validating', 'imported', 'rejected')),
    CONSTRAINT files_provider_file_id_check CHECK (octet_length(provider_file_id) BETWEEN 1 AND 512),
    CONSTRAINT files_loaded_lines_check CHECK (loaded_lines BETWEEN 0 AND 1000000),
    CONSTRAINT files_status_row_count_check CHECK ((status = 'imported') = (row_count IS NOT NULL)),
    CONSTRAINT files_status_rejection_reason_check CHECK ((status = 'rejected') = (rejection_reason IS NOT NULL)),
    -- A file is rejected before its first line is stored or not at all, so a
    -- rejected file never holds a line identifier another file needs.
    CONSTRAINT files_status_loaded_lines_check CHECK (status <> 'rejected' OR loaded_lines = 0),
    CONSTRAINT files_rejection_line_check CHECK (rejection_line IS NULL OR (status = 'rejected' AND rejection_line >= 1))
);
-- The same content is imported once (REC-004). A rejected file does not count:
-- it may have been registered with the wrong object, or while the store was down.
CREATE UNIQUE INDEX files_provider_content_sha256_key
    ON atlas_settlement.files (provider, content_sha256) WHERE status <> 'rejected';
-- So is the same file with other content.
CREATE UNIQUE INDEX files_provider_provider_file_id_key
    ON atlas_settlement.files (provider, provider_file_id) WHERE status <> 'rejected' AND provider_file_id IS NOT NULL;

-- One line of a file, the first time the provider sent it.
CREATE TABLE atlas_settlement.lines (
    line_id          uuid        NOT NULL,
    file_id          uuid        NOT NULL,
    line_no          integer     NOT NULL,  -- where in the file, counted as an editor counts
    provider         text        NOT NULL,
    provider_line_id text        NOT NULL,
    kind             text        NOT NULL,
    reference        text        NOT NULL,
    amount_minor     bigint      NOT NULL,
    fee_minor        bigint      NOT NULL,
    currency         text        NOT NULL,
    occurred_at      timestamptz NOT NULL,
    CONSTRAINT lines_pkey PRIMARY KEY (line_id),
    -- Also serves the foreign key and every walk through a file.
    CONSTRAINT lines_file_id_line_no_key UNIQUE (file_id, line_no),
    -- One economic event, whichever files repeat it.
    CONSTRAINT lines_provider_provider_line_id_key UNIQUE (provider, provider_line_id),
    CONSTRAINT lines_file_id_fkey FOREIGN KEY (file_id) REFERENCES atlas_settlement.files (file_id),
    CONSTRAINT lines_kind_check CHECK (kind IN ('deposit', 'payout', 'payout_failed')),
    CONSTRAINT lines_provider_line_id_check CHECK (octet_length(provider_line_id) BETWEEN 1 AND 512),
    CONSTRAINT lines_reference_check CHECK (octet_length(reference) BETWEEN 1 AND 512),
    CONSTRAINT lines_amount_minor_check CHECK (amount_minor BETWEEN 1 AND 1000000000000000),
    CONSTRAINT lines_fee_minor_check CHECK (fee_minor BETWEEN 0 AND 1000000000000000),
    CONSTRAINT lines_currency_check CHECK (currency ~ '^[A-Z]{3}$')
);

-- A line whose provider_line_id was taken already. It moves no money.
CREATE TABLE atlas_settlement.duplicate_lines (
    file_id          uuid        NOT NULL,
    line_no          integer     NOT NULL,
    first_line_id    uuid        NOT NULL,  -- the line that has the identifier
    provider_line_id text        NOT NULL,
    kind             text        NOT NULL,
    reference        text        NOT NULL,
    amount_minor     bigint      NOT NULL,
    fee_minor        bigint      NOT NULL,
    currency         text        NOT NULL,
    occurred_at      timestamptz NOT NULL,
    CONSTRAINT duplicate_lines_pkey PRIMARY KEY (file_id, line_no),
    CONSTRAINT duplicate_lines_file_id_fkey FOREIGN KEY (file_id) REFERENCES atlas_settlement.files (file_id),
    CONSTRAINT duplicate_lines_first_line_id_fkey FOREIGN KEY (first_line_id) REFERENCES atlas_settlement.lines (line_id)
);
CREATE INDEX duplicate_lines_first_line_id_idx ON atlas_settlement.duplicate_lines (first_line_id);

-- An imported file, seen as money. The three totals are the provider's own,
-- which the import has compared with the lines.
CREATE TABLE atlas_settlement.batches (
    batch_id       uuid        NOT NULL,
    file_id        uuid        NOT NULL,
    provider       text        NOT NULL,
    currency       text        NOT NULL,
    deposits_minor bigint      NOT NULL,
    payouts_minor  bigint      NOT NULL,
    fees_minor     bigint      NOT NULL,
    period_start   timestamptz NOT NULL,
    period_end     timestamptz NOT NULL,
    created_at     timestamptz NOT NULL,
    CONSTRAINT batches_pkey PRIMARY KEY (batch_id),
    CONSTRAINT batches_file_id_key UNIQUE (file_id),
    CONSTRAINT batches_file_id_fkey FOREIGN KEY (file_id) REFERENCES atlas_settlement.files (file_id),
    CONSTRAINT batches_currency_check CHECK (currency ~ '^[A-Z]{3}$'),
    CONSTRAINT batches_totals_check CHECK (deposits_minor >= 0 AND payouts_minor >= 0 AND fees_minor >= 0),
    CONSTRAINT batches_period_check CHECK (period_end > period_start)
);
-- A page of one provider's batches, newest first. Without the filter the
-- primary key serves.
CREATE INDEX batches_provider_batch_id_idx ON atlas_settlement.batches (provider, batch_id);

-- A person registers a file and reads what became of it; the worker does the
-- rest. No role deletes anything, and nobody may update a line (REC-021).
GRANT SELECT, INSERT ON atlas_settlement.files TO atlas_api;
GRANT SELECT ON atlas_settlement.batches TO atlas_api;
-- What was registered, and by whom, stays as it was: only the progress changes.
GRANT SELECT, UPDATE (status, provider_file_id, loaded_lines, row_count, rejection_reason, rejection_line, updated_at)
    ON atlas_settlement.files TO atlas_worker;
GRANT SELECT, INSERT ON atlas_settlement.lines, atlas_settlement.duplicate_lines, atlas_settlement.batches TO atlas_worker;
GRANT SELECT ON atlas_settlement.files, atlas_settlement.lines, atlas_settlement.duplicate_lines, atlas_settlement.batches
    TO atlas_reporting_read;
```

There is no `status` column on a batch: it would hold one constant (S-5). The API answers `open`.

```go
// file: internal/settlement/csv.go

// Limits of version 1 of the format.
const (
	schemaVersion = "1"
	maxFileBytes  = 64 << 20
	maxFileLines  = 1_000_000
	maxFieldBytes = 512
	maxRowBytes   = 8 << 10 // seven fields of 512 quotes, each written twice, fit
)

// reason says why a file was rejected. It is stored; a person sees its category.
type reason string

const (
	objectMissing    reason = "object_missing"
	storeUnavailable reason = "store_unavailable"
	checksumMismatch reason = "checksum_mismatch"
	overLimit        reason = "limit"
	byteOrderMark    reason = "byte_order_mark"
	badEncoding      reason = "encoding"
	malformed        reason = "malformed"
	duplicateHeader  reason = "duplicate_header"
	truncated        reason = "truncated"
	providerMismatch reason = "provider_mismatch"
	totalsMismatch   reason = "totals"
	fileIDReused     reason = "file_id_reused"
)

// rejection ends an import for good: the same bytes would end the same way.
// It never holds text from the file.
type rejection struct {
	why  reason
	line int // 0 when no line decided it
}

func (r *rejection) Error() string { return "settlement: file rejected: " + string(r.why) }

// The kinds of a line.
const (
	kindDeposit      = "deposit"
	kindPayout       = "payout"
	kindPayoutFailed = "payout_failed"
)

type header struct {
	currency   money.Currency
	start, end time.Time
	file       string // the provider's own name for the file
}

type record struct {
	seq       int // 1 for the first line of the file
	row       int // the line number an editor shows
	id        string
	kind      string
	reference string
	amount    int64
	fee       int64
	at        time.Time
}

type totals struct {
	lines                   int
	deposits, payouts, fees int64
}

// parse reads one file and calls each for every line, in order. It returns
// without error only when the whole file is well formed and its trailer agrees
// with its lines, so what each did before an error must not count. It keeps
// one record in memory.
func parse(r io.Reader, provider string, each func(header, record) error) (header, totals, error) {
	g := &guard{r: r, line: 1}
	buffered := bufio.NewReaderSize(g, 64<<10)
	if start, _ := buffered.Peek(3); string(start) == "\uFEFF" {
		return header{}, totals{}, &rejection{byteOrderMark, 1}
	}
	rows := csv.NewReader(buffered)
	rows.FieldsPerRecord = -1
	rows.ReuseRecord = true // the slice is reused; the strings in it are not

	p := parser{provider: provider, each: each}
	for {
		fields, err := rows.Read()
		if g.err != nil { // the guard reads ahead of the rows; either way the file is bad
			return header{}, totals{}, g.err
		}
		if errors.Is(err, io.EOF) {
			break
		}
		if broken := (*csv.ParseError)(nil); errors.As(err, &broken) {
			return header{}, totals{}, &rejection{malformed, broken.StartLine}
		}
		if err != nil {
			return header{}, totals{}, fmt.Errorf("read settlement file: %w", err)
		}
		row, _ := rows.FieldPos(0)
		p.last = row
		if err := p.take(row, fields); err != nil {
			return header{}, totals{}, err
		}
	}
	if !p.ended {
		return header{}, totals{}, &rejection{truncated, max(p.last, 1)}
	}
	return p.header, p.sum, nil
}

// guard refuses, byte by byte, what encoding/csv would accept or would first
// collect in memory: a zero byte, a line break inside quotes, an endless record.
type guard struct {
	r      io.Reader
	line   int // the line being read
	size   int // its bytes so far
	quoted bool
	err    error
}

func (g *guard) Read(p []byte) (int, error) {
	if g.err != nil {
		return 0, g.err
	}
	n, err := g.r.Read(p)
	for _, b := range p[:n] {
		g.size++
		switch {
		case b == 0:
			g.err = &rejection{badEncoding, g.line}
		case b == '\n' && g.quoted:
			g.err = &rejection{malformed, g.line}
		case g.size > maxRowBytes:
			g.err = &rejection{overLimit, g.line}
		case b == '"':
			g.quoted = !g.quoted // a quote inside a field is written twice, so parity is enough
		case b == '\n':
			g.line, g.size = g.line+1, 0
		}
		if g.err != nil {
			return 0, g.err
		}
	}
	return n, err
}

type parser struct {
	provider string
	each     func(header, record) error
	header   header
	begun    bool
	ended    bool
	sum      totals
	last     int
}

func (p *parser) take(row int, f []string) error {
	for _, v := range f {
		switch {
		case len(v) > maxFieldBytes:
			return &rejection{overLimit, row}
		case !utf8.ValidString(v):
			return &rejection{badEncoding, row}
		case strings.ContainsFunc(v, func(r rune) bool { return unicode.IsControl(r) || unicode.Is(unicode.Bidi_Control, r) }):
			return &rejection{malformed, row}
		}
	}
	switch {
	case f[0] == "H" && p.begun:
		return &rejection{duplicateHeader, row}
	case f[0] == "H":
		return p.takeHeader(row, f)
	case f[0] == "L" && p.begun && !p.ended:
		return p.takeLine(row, f)
	case f[0] == "T" && p.begun && !p.ended:
		return p.takeTrailer(row, f)
	}
	return &rejection{malformed, row}
}

func (p *parser) takeHeader(row int, f []string) error {
	if len(f) != 6 {
		return &rejection{malformed, row}
	}
	if f[1] != p.provider {
		return &rejection{providerMismatch, row}
	}
	currency, err := money.ParseCurrency(f[2])
	start, startOK := instant(f[3])
	end, endOK := instant(f[4])
	if err != nil || !startOK || !endOK || !start.Before(end) || f[5] == "" {
		return &rejection{malformed, row}
	}
	p.begun, p.header = true, header{currency: currency, start: start, end: end, file: f[5]}
	return nil
}

func (p *parser) takeLine(row int, f []string) error {
	if len(f) != 7 {
		return &rejection{malformed, row}
	}
	if p.sum.lines == maxFileLines {
		return &rejection{overLimit, row}
	}
	amount, amountOK := p.minor(f[4])
	fee, feeOK := p.minor(f[5])
	at, atOK := instant(f[6])
	if f[1] == "" || f[3] == "" || !amountOK || amount == 0 || !feeOK || !atOK || !at.Before(p.header.end) {
		return &rejection{malformed, row}
	}
	p.sum.lines++
	switch f[2] {
	case kindDeposit:
		p.sum.deposits += amount
	case kindPayout:
		p.sum.payouts += amount
	case kindPayoutFailed:
	default:
		return &rejection{malformed, row}
	}
	p.sum.fees += fee
	// Checked at every line, so no sum can pass the end of an int64.
	if p.sum.deposits > ledger.MaxLineMinor || p.sum.payouts+p.sum.fees > ledger.MaxLineMinor {
		return &rejection{overLimit, row}
	}
	if p.each == nil {
		return nil
	}
	return p.each(p.header, record{
		seq: p.sum.lines, row: row, id: f[1], kind: f[2], reference: f[3], amount: amount, fee: fee, at: at,
	})
}

func (p *parser) takeTrailer(row int, f []string) error {
	if len(f) != 5 {
		return &rejection{malformed, row}
	}
	var said [4]int64
	for i := range said {
		n, ok := p.minor(f[i+1])
		if !ok {
			return &rejection{malformed, row}
		}
		said[i] = n
	}
	if said != [4]int64{int64(p.sum.lines), p.sum.deposits, p.sum.payouts, p.sum.fees} {
		return &rejection{totalsMismatch, row}
	}
	p.ended = true
	return nil
}

// minor reads a count of minor units, or of lines.
func (p *parser) minor(s string) (int64, bool) {
	a, err := money.Parse(s, p.header.currency.Code())
	if err != nil || a.IsNegative() || a.MinorUnits() > ledger.MaxLineMinor {
		return 0, false
	}
	return a.MinorUnits(), true
}

// instant reads a time that is written in exactly one way.
func instant(s string) (time.Time, bool) {
	t, err := time.Parse(time.RFC3339Nano, s)
	if err != nil || !strings.HasSuffix(s, "Z") || t.Format(time.RFC3339Nano) != s ||
		t.Nanosecond()%1000 != 0 || t.Year() < 2000 || t.Year() > 2099 {
		return time.Time{}, false
	}
	return t, true
}
```

`encoding/csv` returns strings that it does not reuse; only the slice is. That is why `record` may keep them.

```go
// file: internal/settlement/files.go

type (
	fileKind   struct{}
	batchKind  struct{}
	lineKind   struct{}
	jobKind    struct{}
	FileID     = id.ID[fileKind]
	BatchID    = id.ID[batchKind]
	lineID     = id.ID[lineKind]
	FileStatus string
)

func (fileKind) Prefix() string  { return "stf" }
func (batchKind) Prefix() string { return "stb" }
func (lineKind) Prefix() string  { return "stl" }
func (jobKind) Prefix() string   { return "job" }

const (
	Registered FileStatus = "registered" // waiting for the worker
	Validating FileStatus = "validating" // being read
	Imported   FileStatus = "imported"   // a batch exists
	Rejected   FileStatus = "rejected"   // nothing in it was used
)

// Provider is the only provider there is.
const Provider = "simulator"

var (
	// ErrAlreadyImported reports content that was registered before.
	ErrAlreadyImported = errors.New("settlement: file already imported")
	// ErrSchemaUnsupported reports a format version this program cannot read.
	ErrSchemaUnsupported = errors.New("settlement: schema version not supported")
)

// File is a provider's settlement file as Atlas knows it.
type File struct {
	ID            FileID
	Provider      string
	Object        objects.ID
	SHA256        [32]byte
	SchemaVersion string
	Status        FileStatus
	Rows          int // how many lines it has; counts once Status is Imported
	Rejection     reason
	RejectionLine int // 0 when no line decided it
	CreatedAt     time.Time

	claimed bool // its provider file identifier is taken: lines may be stored
	loaded  int
}

func (f File) resource() identity.Resource {
	return identity.Resource{Type: "settlement_file", ID: f.ID.Bytes()}
}

// Category is what a person is told about a rejection; empty when there is none.
func (f File) Category() string {
	switch f.Rejection {
	case "":
		return ""
	case objectMissing, storeUnavailable:
		return "object_unavailable"
	case checksumMismatch:
		return "checksum_mismatch"
	case overLimit:
		return "limit_exceeded"
	case totalsMismatch:
		return "totals_mismatch"
	case fileIDReused:
		return "already_imported"
	default:
		return "schema_invalid"
	}
}

// RegisterFile is the input to Service.RegisterFile.
type RegisterFile struct {
	Provider      string
	Object        objects.ID
	SHA256        [32]byte
	SchemaVersion string
}

const (
	insertFile = `
		INSERT INTO atlas_settlement.files
			(file_id, provider, object_id, content_sha256, schema_version, status, loaded_lines,
			 registered_by, created_at, updated_at)
		VALUES ($1, $2, $3, $4, $5, 'registered', 0, $6, $7, $7)
		ON CONFLICT (provider, content_sha256) WHERE status <> 'rejected' DO NOTHING`

	selectFile = `
		SELECT file_id, provider, object_id, content_sha256, schema_version, status, COALESCE(row_count, 0),
		       COALESCE(rejection_reason, ''), COALESCE(rejection_line, 0), created_at,
		       provider_file_id IS NOT NULL, loaded_lines
		FROM atlas_settlement.files
		WHERE file_id = $1`
)

// RegisterFile records a file to import and tells the worker. It does not look
// at the file: that takes longer than a request may.
func (s *Service) RegisterFile(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd RegisterFile) (File, error) {
	at := s.now()
	f := File{
		ID: id.New[fileKind](), Provider: cmd.Provider, Object: cmd.Object, SHA256: cmd.SHA256,
		SchemaVersion: cmd.SchemaVersion, Status: Registered, CreatedAt: at,
	}
	allowed, err := s.authz.Require(ctx, tx, actor, identity.SettlementFilesImport, f.resource())
	if err != nil {
		return File{}, err
	}
	if cmd.SchemaVersion != schemaVersion {
		return File{}, allowed.Refuse(ErrSchemaUnsupported)
	}
	tag, err := tx.Exec(ctx, insertFile, f.ID, f.Provider, f.Object, f.SHA256[:], f.SchemaVersion, actor.PrincipalID, at)
	if err != nil {
		return File{}, fmt.Errorf("insert settlement file: %w", err)
	}
	if tag.RowsAffected() == 0 {
		return File{}, allowed.Refuse(ErrAlreadyImported)
	}
	if err := allowed.Audit(ctx, tx, at); err != nil {
		return File{}, err
	}
	if err := enqueue(ctx, tx, TopicImport, f.ID.String(), at); err != nil {
		return File{}, err
	}
	return f, nil
}

// File returns one settlement file.
func (s *Service) File(ctx context.Context, db pg.DB, actor identity.Actor, which FileID) (File, error) {
	f, err := scanFile(db.QueryRow(ctx, selectFile, which))
	if errors.Is(err, ErrNotFound) {
		return File{}, s.authz.Missing(ctx, db, actor, identity.SettlementRead, File{ID: which}.resource())
	}
	if err != nil {
		return File{}, err
	}
	if _, err := s.authz.Require(ctx, db, actor, identity.SettlementRead, f.resource()); err != nil {
		return File{}, err
	}
	return f, nil
}

func scanFile(row pgx.Row) (File, error) {
	var (
		f   File
		sum []byte
	)
	err := row.Scan(&f.ID, &f.Provider, &f.Object, &sum, &f.SchemaVersion, &f.Status, &f.Rows,
		&f.Rejection, &f.RejectionLine, &f.CreatedAt, &f.claimed, &f.loaded)
	if errors.Is(err, pgx.ErrNoRows) {
		return File{}, ErrNotFound
	}
	if err != nil {
		return File{}, fmt.Errorf("read settlement file: %w", err)
	}
	copy(f.SHA256[:], sum)
	return f, nil
}

// Batch is an imported file seen as money.
type Batch struct {
	ID                      BatchID
	File                    FileID
	Provider                string
	Rows                    int
	Deposits, Payouts, Fees money.Amount
	Net                     money.Amount // may be negative
	PeriodStart, PeriodEnd  time.Time
}

// ListBatches is the input to Service.Batches.
type ListBatches struct {
	Before   BatchID // the last batch already seen; zero for the newest
	Limit    int
	Provider string // empty for any
}

// Batches returns settlement batches, newest first.
func (s *Service) Batches(ctx context.Context, db pg.DB, actor identity.Actor, q ListBatches) ([]Batch, error)
```

`Batches` requires `identity.SettlementRead` on `identity.Resource{}`. A list of the platform's own rows has no single target, and an audit entry may not carry a type without an identifier (R2-6), so a refused list is audited with no target (P4-2). It is the list of P3-2 with two query constants, with and without the provider, each joining `files` on `file_id` for the row count, `WHERE b.batch_id < $1 … ORDER BY b.batch_id DESC LIMIT $n`. A zero `Before` is sent as sixteen `0xff` bytes, as in P3-2 and P4-2: a zero identifier is written as NULL, and nothing is less than NULL, so the first page would be empty. `func before(key [16]byte) [16]byte` in this file does it for both lists of the module. `Net` is computed with `Subtract`.

```go
// file: internal/settlement/worker.go

// The messages a file sets off. They are work for this module's own handlers,
// not events: nobody else reads them.
const (
	TopicImport = "settlement.import" // read a registered file
	TopicApply  = "settlement.apply"  // act on the lines of a batch (P5-3)
)

// budget is how long a handler works before it hands the rest to a new
// message. Its context ends after 27 seconds; what is left covers one more page.
const budget = 15 * time.Second

// Deps are what Worker needs.
type Deps struct {
	Pool     *pgxpool.Pool
	Objects  *objects.Store
	Authz    *identity.Authorizer
	Now      func() time.Time
	Log      *slog.Logger
	Attempts int // how often a message is tried: the outbox worker's MaxAttempts
}

// Worker does what a registered file sets off. Its methods are outbox handlers.
type Worker struct {
	Deps
	files metric.Int64Counter // atlas.settlement.files: how imports ended
}

// NewWorker registers the instruments and returns the worker.
func NewWorker(d Deps, meter metric.Meter) (*Worker, error)

// Handlers returns the handler of every topic of this module.
func (w *Worker) Handlers() map[string]outbox.Handler {
	return map[string]outbox.Handler{TopicImport: w.Import}
}

// job is the payload of each message: the identifier of what to work on.
type job struct {
	ID string `json:"id"`
}

func enqueue(ctx context.Context, tx pgx.Tx, topic, what string, now time.Time) error {
	return enqueueAs(ctx, tx, id.New[jobKind]().Bytes(), topic, what, now)
}

func enqueueAs(ctx context.Context, tx pgx.Tx, message [16]byte, topic, what string, now time.Time) error {
	payload, err := json.Marshal(job{ID: what})
	if err != nil {
		return fmt.Errorf("write %s message: %w", topic, err)
	}
	return outbox.Add(ctx, tx, message, topic, payload, now)
}

func readJob(m outbox.Message, dst encoding.TextUnmarshaler) error {
	var j job
	if err := json.Unmarshal(m.Payload, &j, json.RejectUnknownMembers(true)); err != nil {
		return errors.New("settlement: malformed message")
	}
	if err := dst.UnmarshalText([]byte(j.ID)); err != nil {
		return errors.New("settlement: malformed message")
	}
	return nil
}

// again hands the rest of the work to a new message, so that a long file does
// not use up the attempts of one. The new message's identifier follows from
// the old one's: if m is delivered twice, both deliveries name the same
// successor and only one is stored. Otherwise the messages of a file would
// multiply with every repeat.
func (w *Worker) again(ctx context.Context, m outbox.Message, what string) error {
	next := sha256.Sum256(append([]byte("again:"), m.ID[:]...))
	err := pg.InTx(ctx, w.Pool, func(tx pgx.Tx) error {
		return enqueueAs(ctx, tx, [16]byte(next[:16]), m.Topic, what, w.Now())
	})
	if pg.IsUniqueViolation(err, "outbox_pkey") {
		return nil
	}
	return err
}

// authorize decides, as the system, a change the worker is about to make.
func (w *Worker) authorize(ctx context.Context, tx pgx.Tx, res identity.Resource) (identity.Decision, error) {
	return w.Authz.Require(ctx, tx, identity.System(), identity.SettlementProcess, res)
}
```

```go
// file: internal/settlement/importer.go

// chunk is how many lines one transaction stores.
const chunk = 1_000

var (
	errPaused   = errors.New("settlement: out of time")
	errUnusable = errors.New("settlement: a file already being stored can no longer be read as registered")
)

// Import handles settlement.import. It copies the object to a temporary file
// while hashing it, reads that once without storing anything, and only when all
// of it is good reads it again and stores it, a chunk at a time.
func (w *Worker) Import(ctx context.Context, m outbox.Message) error {
	var which FileID
	if err := readJob(m, &which); err != nil {
		return err
	}
	started := w.Now()
	f, err := w.begin(ctx, which)
	if err != nil {
		return err
	}
	if f.Status != Validating {
		return nil // another delivery finished it
	}

	err = w.importFile(ctx, f, started)
	var bad *rejection
	switch {
	case errors.Is(err, errPaused):
		return w.again(ctx, m, f.ID.String())
	case errors.As(err, &bad):
		return w.reject(ctx, f.ID, bad)
	case err != nil && m.Attempts >= w.Attempts:
		// The last attempt. Without this the file would stay "validating" and
		// its content could never be registered again. The context may have
		// ended, which must not stop the note being made.
		return errors.Join(err, w.reject(context.WithoutCancel(ctx), f.ID, &rejection{why: storeUnavailable}))
	}
	return err
}

const (
	lockFile = selectFile + ` FOR UPDATE`

	setValidating = `UPDATE atlas_settlement.files SET status = 'validating', updated_at = $2 WHERE file_id = $1`
)

// begin marks the file as being read.
func (w *Worker) begin(ctx context.Context, which FileID) (File, error) {
	var f File
	err := pg.InTx(ctx, w.Pool, func(tx pgx.Tx) error {
		var err error
		if f, err = scanFile(tx.QueryRow(ctx, lockFile, which)); err != nil {
			return err
		}
		if f.Status != Registered {
			return nil
		}
		f.Status = Validating
		if _, err := tx.Exec(ctx, setValidating, f.ID, w.Now()); err != nil {
			return fmt.Errorf("mark settlement file validating: %w", err)
		}
		return nil
	})
	return f, err
}

func (w *Worker) importFile(ctx context.Context, f File, started time.Time) error {
	spool, err := w.fetch(ctx, f)
	if err != nil {
		return err
	}
	defer discard(spool)

	// A file is claimed once all of it has been read and found good. After a
	// pause the same bytes, by their hash, need not be judged again.
	if !f.claimed {
		h, _, err := parse(spool, f.Provider, nil)
		if err != nil {
			return err
		}
		if f, err = w.claim(ctx, f.ID, h.file); err != nil {
			return err
		}
		if _, err := spool.Seek(0, io.SeekStart); err != nil {
			return fmt.Errorf("rewind settlement file: %w", err)
		}
	}

	lines := make([]record, 0, chunk)
	store := func(h header) error {
		if len(lines) == 0 {
			return nil
		}
		err := w.store(ctx, f, h.currency, lines)
		lines = lines[:0]
		return err
	}
	h, sum, err := parse(spool, f.Provider, func(h header, r record) error {
		if r.seq <= f.loaded {
			return nil // stored by an earlier attempt
		}
		if lines = append(lines, r); len(lines) < chunk {
			return nil
		}
		if err := store(h); err != nil {
			return err
		}
		if w.Now().Sub(started) > budget {
			return errPaused
		}
		return nil
	})
	if err != nil {
		return err
	}
	if err := store(h); err != nil {
		return err
	}
	return w.finish(ctx, f, h, sum)
}

// fetch copies the object to a temporary file and refuses it unless its bytes
// are the registered ones. Everything after works on that copy, so what is
// stored is what was hashed. The caller discards the copy.
func (w *Worker) fetch(ctx context.Context, f File) (*os.File, error) {
	body, err := w.Objects.Get(ctx, f.Object, maxFileBytes)
	switch {
	case errors.Is(err, objects.ErrNotFound):
		return nil, &rejection{why: objectMissing}
	case errors.Is(err, objects.ErrTooLarge):
		return nil, &rejection{why: overLimit}
	case err != nil:
		return nil, err
	}
	defer func() { _ = body.Close() }()

	spool, err := os.CreateTemp("", "atlas-settlement-*") // readable by this user only
	if err != nil {
		return nil, fmt.Errorf("make a temporary file: %w", err)
	}
	hash := sha256.New()
	_, err = io.Copy(io.MultiWriter(spool, hash), body)
	switch {
	case errors.Is(err, objects.ErrTooLarge):
		err = &rejection{why: overLimit}
	case err != nil:
		err = fmt.Errorf("copy settlement file: %w", err)
	case !bytes.Equal(hash.Sum(nil), f.SHA256[:]):
		err = &rejection{why: checksumMismatch}
	default:
		_, err = spool.Seek(0, io.SeekStart)
	}
	if err != nil {
		discard(spool)
		return nil, err
	}
	return spool, nil
}

func discard(f *os.File) {
	_ = f.Close()
	_ = os.Remove(f.Name())
}

const (
	fileIDTaken = `
		SELECT EXISTS (
			SELECT FROM atlas_settlement.files
			WHERE provider = $1 AND provider_file_id = $2 AND status <> 'rejected' AND file_id <> $3)`

	setProviderFileID = `UPDATE atlas_settlement.files SET provider_file_id = $2, updated_at = $3 WHERE file_id = $1`
)

// claim takes the provider's name for the file and returns the file as it then
// is. From here on it can no longer be rejected: its lines take identifiers
// that no other file can have. Two files that claim one name at the same time
// meet at the unique index; the loser fails, is retried, and finds it taken.
func (w *Worker) claim(ctx context.Context, which FileID, name string) (File, error) {
	var f File
	err := pg.InTx(ctx, w.Pool, func(tx pgx.Tx) error {
		var err error
		if f, err = scanFile(tx.QueryRow(ctx, lockFile, which)); err != nil {
			return err
		}
		if f.claimed || f.Status != Validating {
			return nil
		}
		var taken bool
		if err := tx.QueryRow(ctx, fileIDTaken, f.Provider, name, f.ID).Scan(&taken); err != nil {
			return fmt.Errorf("look for the provider's file identifier: %w", err)
		}
		if taken {
			return &rejection{why: fileIDReused, line: 1}
		}
		if _, err := tx.Exec(ctx, setProviderFileID, f.ID, name, w.Now()); err != nil {
			return fmt.Errorf("take the provider's file identifier: %w", err)
		}
		f.claimed = true
		return nil
	})
	return f, err
}

const (
	insertLines = `
		INSERT INTO atlas_settlement.lines
			(line_id, file_id, line_no, provider, provider_line_id, kind, reference, amount_minor, fee_minor, currency, occurred_at)
		SELECT l.id, $1::uuid, l.line_no, $2::text, l.name, l.kind, l.reference, l.amount, l.fee, $3::text, l.at
		FROM unnest($4::uuid[], $5::integer[], $6::text[], $7::text[], $8::text[], $9::bigint[], $10::bigint[], $11::timestamptz[])
			WITH ORDINALITY AS l (id, line_no, name, kind, reference, amount, fee, at, n)
		ORDER BY l.n
		ON CONFLICT (provider, provider_line_id) DO NOTHING`

	// Every line of the chunk whose identifier belongs to another line. It is a
	// second statement because a statement does not see its own inserts.
	insertDuplicates = `
		INSERT INTO atlas_settlement.duplicate_lines
			(file_id, line_no, first_line_id, provider_line_id, kind, reference, amount_minor, fee_minor, currency, occurred_at)
		SELECT $1::uuid, l.line_no, first.line_id, l.name, l.kind, l.reference, l.amount, l.fee, $3::text, l.at
		FROM unnest($4::integer[], $5::text[], $6::text[], $7::text[], $8::bigint[], $9::bigint[], $10::timestamptz[])
			AS l (line_no, name, kind, reference, amount, fee, at)
		JOIN atlas_settlement.lines first ON first.provider = $2 AND first.provider_line_id = l.name
		WHERE (first.file_id, first.line_no) <> ($1::uuid, l.line_no)`

	setLoaded = `UPDATE atlas_settlement.files SET loaded_lines = $2, updated_at = $3 WHERE file_id = $1`
)

// store writes one chunk and moves the watermark, in one transaction. A chunk
// that another delivery has stored is passed over.
func (w *Worker) store(ctx context.Context, f File, currency money.Currency, lines []record) error {
	var (
		n          = len(lines)
		ids        = make([]lineID, n)
		rows       = make([]int, n)
		names      = make([]string, n)
		kinds      = make([]string, n)
		references = make([]string, n)
		amounts    = make([]int64, n)
		fees       = make([]int64, n)
		times      = make([]time.Time, n)
	)
	for i, l := range lines {
		ids[i], rows[i], names[i], kinds[i] = id.New[lineKind](), l.row, l.id, l.kind
		references[i], amounts[i], fees[i], times[i] = l.reference, l.amount, l.fee, l.at
	}
	return pg.InTx(ctx, w.Pool, func(tx pgx.Tx) error {
		now, err := scanFile(tx.QueryRow(ctx, lockFile, f.ID))
		if err != nil {
			return err
		}
		if now.loaded >= lines[n-1].seq {
			return nil
		}
		if now.loaded != lines[0].seq-1 {
			return errors.New("settlement: the import's watermark moved unexpectedly")
		}
		if _, err := tx.Exec(ctx, insertLines, f.ID, f.Provider, currency,
			ids, rows, names, kinds, references, amounts, fees, times); err != nil {
			return fmt.Errorf("insert settlement lines: %w", err)
		}
		if _, err := tx.Exec(ctx, insertDuplicates, f.ID, f.Provider, currency,
			rows, names, kinds, references, amounts, fees, times); err != nil {
			return fmt.Errorf("insert duplicate settlement lines: %w", err)
		}
		if _, err := tx.Exec(ctx, setLoaded, f.ID, lines[n-1].seq, w.Now()); err != nil {
			return fmt.Errorf("move the import's watermark: %w", err)
		}
		return nil
	})
}

const (
	insertBatch = `
		INSERT INTO atlas_settlement.batches
			(batch_id, file_id, provider, currency, deposits_minor, payouts_minor, fees_minor, period_start, period_end, created_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)`

	setImported = `UPDATE atlas_settlement.files SET status = 'imported', row_count = $2, updated_at = $3 WHERE file_id = $1`

	setRejected = `
		UPDATE atlas_settlement.files
		SET status = 'rejected', rejection_reason = $2, rejection_line = NULLIF($3, 0), updated_at = $4
		WHERE file_id = $1`
)

// finish makes the file a batch. This is the moment anybody can see it.
func (w *Worker) finish(ctx context.Context, f File, h header, sum totals) error {
	done := false
	err := pg.InTx(ctx, w.Pool, func(tx pgx.Tx) error {
		done = false
		now, err := scanFile(tx.QueryRow(ctx, lockFile, f.ID))
		if err != nil || now.Status != Validating {
			return err
		}
		if now.loaded != sum.lines {
			return errors.New("settlement: the import ended before every line was stored")
		}
		allowed, err := w.authorize(ctx, tx, f.resource())
		if err != nil {
			return err
		}
		at, batch := w.Now(), id.New[batchKind]()
		if _, err := tx.Exec(ctx, insertBatch, batch, f.ID, f.Provider, h.currency,
			sum.deposits, sum.payouts, sum.fees, h.start, h.end, at); err != nil {
			return fmt.Errorf("insert settlement batch: %w", err)
		}
		if _, err := tx.Exec(ctx, setImported, f.ID, sum.lines, at); err != nil {
			return fmt.Errorf("mark settlement file imported: %w", err)
		}
		done = true
		return allowed.Audit(ctx, tx, at)
	})
	if err == nil && done {
		w.files.Add(ctx, 1, metric.WithAttributes(attribute.String("outcome", "imported")))
	}
	return err
}

// reject ends an import with nothing stored. A file that has been claimed is
// past rejecting: its lines may exist. That happens only if the object was
// removed or replaced during the import, and it is left for a person.
func (w *Worker) reject(ctx context.Context, which FileID, bad *rejection) error {
	done := false
	err := pg.InTx(ctx, w.Pool, func(tx pgx.Tx) error {
		done = false
		f, err := scanFile(tx.QueryRow(ctx, lockFile, which))
		if err != nil || f.Status != Validating {
			return err
		}
		if f.claimed {
			return errUnusable
		}
		allowed, err := w.authorize(ctx, tx, f.resource())
		if err != nil {
			return err
		}
		at := w.Now()
		if _, err := tx.Exec(ctx, setRejected, f.ID, string(bad.why), bad.line, at); err != nil {
			return fmt.Errorf("mark settlement file rejected: %w", err)
		}
		done = true
		return allowed.AuditRefusal(ctx, tx, string(bad.why), at)
	})
	if err == nil && done {
		w.files.Add(ctx, 1, metric.WithAttributes(attribute.String("outcome", string(bad.why))))
	}
	return err
}
```

Lock order: the file row, then lines. Two files that share line identifiers can wait for each other inside `store`; the wait ends at the role's 250 ms or as a deadlock, and either way the chunk is tried again.

**A bet:** a file of a million lines is stored at 1,000 lines a transaction, and reading it again after each pause costs little. A resumed import copies and hashes the whole object and parses it up to its watermark before it stores another line. If that takes nearly the whole budget, each message stores one chunk and a large file takes hundreds of messages. The trial §2 describes stored 200,000 lines in 84 seconds, 0.42 seconds a chunk, on a virtual machine where a commit alone took 41 ms; parsing a million lines took 4.4 seconds. By that measure a million lines need about 7 minutes and 30 messages, which works and is slow. `BenchmarkImport` measures lines a second and the seconds spent before the first chunk, for 10,000, 200,000 and 1,000,000 lines; the numbers go under **Measured** in `STATUS.md`. If, on the machine P7 measures on, a million lines take more than twenty messages, or a resumed import needs more than 5 seconds before its first chunk, `settlement.import` gets an outbox worker of its own with a 5 minute lease and a budget of 4 minutes: a second `outbox.Worker` in `cmd/worker/main.go` with its own `Handlers`, which first needs `claim` to select by topic. Nothing in this package changes.

**The simulator's side.** The provider simulator gains deposits and the file writer. The rules of P4-5 stay: the bearer token, the `X-Atlas-Simulator: true` header, its own schema, no start outside `local` and `test`.

```sql
-- file: db/migrations/NNNN_simulator_deposits.sql

-- Money somebody paid to the simulated provider for a funding reference.
CREATE TABLE atlas_simulator.deposits (
    deposit_id   uuid        NOT NULL,  -- chosen by the caller: a repeat is the same deposit
    reference    text        NOT NULL,
    amount_minor bigint      NOT NULL,
    currency     text        NOT NULL,
    received_at  timestamptz NOT NULL,  -- on the simulator's clock
    CONSTRAINT deposits_pkey PRIMARY KEY (deposit_id),
    CONSTRAINT deposits_reference_check CHECK (octet_length(reference) BETWEEN 1 AND 512),  -- what the format carries
    CONSTRAINT deposits_amount_minor_check CHECK (amount_minor BETWEEN 1 AND 1000000000000000),
    CONSTRAINT deposits_currency_check CHECK (currency ~ '^[A-Z]{3}$')
);
-- A file takes one currency's deposits of one period.
CREATE INDEX deposits_currency_received_at_idx ON atlas_simulator.deposits (currency, received_at, deposit_id);

GRANT SELECT, INSERT ON atlas_simulator.deposits TO atlas_simulator;
```

| Request | Answer |
|---|---|
| `POST /deposits` `{deposit_id, reference, amount_minor, currency}` | 201; the same body again 200; the same identifier with another body 409 `{"error":"deposit_reused"}` |
| `POST /settlement-files` `{currency, period_start, period_end, fault}`, and `reference` for one fault | 201 `{object_id, content_sha256, schema_version, line_count}` after the file is in the store under an `objects.NewID()` |

Both read their body with P4-5's `read` and answer with its `reply`: a member they do not know, or a value that is not valid, is 400 `{"error":"bad_request"}`. `amount_minor` is a string, as in `POST /payouts`. `deposit_id` is an identifier with the prefix `sdp` (`depositKind`, beside `payoutKind`). `received_at` is the simulator's time: `s.now()` and the seconds of `readAhead`, as `handle` works it out.

```go
// file: internal/simulator/settlement.go

// settlementLine is one thing the provider did.
type settlementLine struct {
	id, kind, reference string
	amount, fee         int64
	at                  time.Time
}

// settlementFile is a day of the provider's books in one currency.
type settlementFile struct {
	currency   string
	start, end time.Time
	lines      []settlementLine // by time, then id
}

// charge is what the simulated provider asks Atlas for a payout it made, in
// minor units: NGN 5.00, USD 0.10. Deposits and declined payouts are free.
var charge = map[string]int64{"NGN": 500, "USD": 10}

// write renders the file, with one thing wrong when fault says so. The bytes
// depend on nothing but the file and the fault.
func (f settlementFile) write(w io.Writer, fault string) error

// selectPayoutLines reads the payouts of one currency that were decided in a
// period: what was accepted from the lines kept for this, what was declined from
// the payouts themselves.
const selectPayoutLines = `
	SELECT 'payout', p.reference, l.amount_minor, l.accepted_at
	FROM atlas_simulator.settlement_lines l
	JOIN atlas_simulator.payouts p ON p.payout_id = l.payout_id
	WHERE l.currency = $1 AND l.accepted_at >= $2 AND l.accepted_at < $3
	UNION ALL
	SELECT 'payout_failed', reference, amount_minor, decided_at
	FROM atlas_simulator.payouts
	WHERE state = 'declined' AND currency = $1 AND decided_at >= $2 AND decided_at < $3`
```

The lines of a file are the deposits received in `[period_start, period_end)`, with id `D-` and the 26 characters of the deposit's identifier, and the payouts of `selectPayoutLines`, with id `P-` when paid and `F-` when declined. After it come the characters that follow `pay_` in the reference; the simulator's own `payout_id` is random and would make two equal days differ. The line's reference is the payout's `reference`, which is the identifier exactly as Atlas sent it. The file's own identifier is `SIM-<period_start as yyyymmddhhmmss>-<currency>`. A payout still pending is in no file.

**What this changes in P4-5's simulator**

- `internal/simulator/server.go`: `Simulator` gains `store *objects.Store`. `Handler` registers `POST /deposits` to `s.postDeposit` and `POST /settlement-files` to `s.postSettlementFile` on the same mux, so both are behind the same secret. `New` becomes:

  ```go
  // New returns a simulator that keeps what it does in pool's database and puts
  // its settlement files in store. secret is the 32 bytes both sides hold; seed is
  // from 0 to 99. store may be nil for a caller that never asks for a file.
  func New(pool *pgxpool.Pool, now func() time.Time, seed int64, secret logx.Secret, store *objects.Store, log *slog.Logger) *Simulator {
  	return &Simulator{pool: pool, now: now, seed: seed, secret: []byte(secret.Reveal()), store: store, log: log}
  }
  ```

  The tests of P4-5 and P4-6 pass `nil`.
- `cmd/simulator/main.go`: passes `objects.Open` with the settings P5-0 gave `cmd/simulator/config.go`. Its key can write to the bucket and read nothing from it, so the simulator never reads a file back: it counts and hashes the bytes before it stores them.

| `fault` | What is wrong with the file | What Atlas must do |
|---|---|---|
| `none` | nothing | import it |
| `repeated_line` | the first line is there twice, same id, same amount | import; the second is a duplicate |
| `repeated_line_other_amount` | as above, the second with 1 minor unit more; the trailer counts both | import; the second is a duplicate |
| `second_payout_line` | the first payout appears again under another line id | import; `duplicate` |
| `wrong_amount` | the first payout's amount is 1 minor unit more | import; `amount_mismatch`, and `missing_provider` for the payout |
| `omitted_payout` | the first payout is missing | import; `missing_provider` |
| `unknown_reference` | the first deposit's reference is `ATL000000000000` | import; suspense |
| `unknown_payout` | a payout line whose reference names no payout | import; `missing_internal` |
| `contradiction` | the first accepted payout is reported as `payout_failed` | import; `status_mismatch`, and `missing_provider` for the payout |
| `other_currency_reference` | the first deposit names a wallet of the other currency, given as `reference` in the request | import; suspense |
| `wrong_total` | the deposit total is 1 more than the sum | reject: `totals` |
| `truncated` | the last 40 bytes are missing | reject: `truncated` or `malformed` |
| `repeated_header` | the first record is there twice | reject: `duplicate_header` |
| `byte_order_mark` | starts with `EF BB BF` | reject: `byte_order_mark` |
| `zero_byte` | a zero byte in the first line | reject: `encoding` |
| `huge_field` | a reference of 1 MiB | reject: `limit` |
| `leading_zero` | the first amount starts with `0` | reject: `malformed` |
| `formula` | the first deposit's reference is `=HYPERLINK("http://x.invalid","y")` | import; suspense; shown as text |
| `renamed` | the correct file under a new object | 409 at registration |

The classes are those of a payout that Atlas knows to be completed when the file is applied. If it is still unknown there, `contradiction` fails it, which a file may do (§2), and nothing is reported. A fault that needs a line the period does not have is answered 422. "The same file twice" is two requests with `none` for one period: equal bytes, two objects.

**Modify**

- `internal/identity`: `PurposeSettlementReview = "settlement_review"`, in `KnownPurpose`. `SettlementFilesImport` "settlement.files.import": `kinds: []Kind{KindWorkforce}, purposes: []string{PurposeSettlementReview}, stepUp: StepUpSettlementFilesImport, scope: scopeAny`, with `StepUpSettlementFilesImport StepUp = "settlement.files.import"`, which `Known()` accepts. `SettlementRead` "settlement.read": the same without a step-up. `SettlementProcess` "settlement.process": `kinds: []Kind{KindSystem}, scope: scopeAny`, no role, as `WalletOpen` is. Matrix tests and `identity-access-policy.json` follow.
- `cmd/worker/main.go`: builds `objects.Open` and `settlement.NewWorker`, with the authorizer P4-6 built for the `Processor`; `maps.Copy` puts its handlers into the map that holds `payout.SubmitTopic`; `Attempts` and the outbox worker's `MaxAttempts` are one constant.
- `cmd/api/internal/server/errors.go`: `settlement.ErrAlreadyImported` → 409 `SETTLEMENT_FILE_ALREADY_IMPORTED`; `settlement.ErrSchemaUnsupported` → 422 `SETTLEMENT_FILE_SCHEMA_INVALID`. Neither is retryable.
- `routes.go`: three lines, all `a.session`; the list takes `page_size`, `cursor`, `provider`.
- `internal/layout_test.go`: `settlement` gains `ledger`.
- `db/db_test.go` `TestRolePrivileges`: the grants above, among them that no role may `UPDATE` or `DELETE` a line, a duplicate or a batch, and that none may change a file's object, hash, provider or `registered_by`.

The three handlers set `actor.Purpose` from `statedPurpose(r)` (H-5) before anything else. `command()` of the registration refuses with `invalidField`: `provider` unless it is `settlement.Provider`; `object_id` when zero; `content_sha256` unless it is 64 lower-case hexadecimal characters; `schema_version` unless `label(s, 1, 40)`. The list refuses a `provider` that fails `label(s, 1, 64)`.

**Tests first**

`internal/settlement`, the parser:

1. `TestParseReadsAValidFile` — `testdata/valid.csv`: currency NGN, file `SIM-20270114-NGN`, totals 4, `2650000`, `1000000`, `500`; the third line is payout `P-0001`, row 4, seq 3, amount `1000000`, fee `500`, at `2027-01-14T10:20:00Z`.
2. `TestParseReadsAnEmptyDay` — header and `T,0,0,0,0`: no line, no error.
3. `TestParseAcceptsCRLFQuotesAndBlankLines` — the valid file with CRLF, every field quoted, a blank line before the trailer and one after: the same result. A reference `"a,""b"""` is read as `a,"b"`; `"Zoë 東京"` is read as written.
4. `TestParseRefusesASecondHeader` — `duplicate_header`, line 2.
5. `TestParseRefusesAByteOrderMark` — line 1.
6. `TestParseRefusesNULAndInvalidUTF8` — both `encoding`, line 3.
7. `TestParseRefusesLineBreaksAndControlCharacters` — a quoted line feed, a tab, a carriage return inside a field, `U+202E`: each `malformed`, line 3.
8. `TestParseRefusesWhatIsOverALimit` — a field of 512 bytes is read and one of 513 is `limit`; a record that never ends (a reader that yields `a` for ever) is `limit` after at most 72 KiB were read from it; line 1,000,001 of a generated file is `limit`; a second deposit that takes the total to `1000000000000001` is `limit`.
9. `TestParseRefusesTotalsThatDoNotAddUp` — each of the four numbers off by one: `totals`, line 6.
10. `TestParseReadsAmountsStrictly` — `1` and `1000000000000000` are read; the seven bad forms of the table, the empty field, ` 1`, `1 ` and `१` are `malformed`.
11. `TestParseRefusesAFileThatIsCutOrOutOfOrder` — no trailer (`truncated`, 5), a line before the header (`malformed`, 1), one after the trailer (`malformed`, 7), an unknown record `X`, six fields in a line, an empty input (`truncated`, 1).
12. `TestParseKeepsFormulaTextAsText` — references `=1+1`, `+1`, `-1`, `@SUM(A1)` come back exactly.

`internal/settlement`, the import (real database, real store; the operator has a fresh step-up unless the test says otherwise; the message is handed to `Import` directly unless the test says otherwise; every test asserts that no temporary file is left):

13. `TestAnImportedFileBecomesABatch` — the valid file: status `imported`, `Rows` 4; one batch with deposits `2650000`, payouts `1000000`, fees `500`, net `1649500` and the period; four lines with rows 2 to 5; an `allowed` audit entry of the operator and one of the system.
14. `TestAnUnsupportedSchemaVersionIsRefused` — version `2`: `ErrSchemaUnsupported`, no row, one `refused` audit entry. `TestRegisteringAFileNeedsItsOwnFreshStepUp` — a finance operator with no step-up, with one for `identity.approval.decide`, and with one for `settlement.files.import` that is five minutes old: each a `*identity.DeniedError` with `step_up_required`, no row in `files` and no message in the outbox. At four minutes and 59 seconds the file is registered.
15. `TestTheSameContentIsRegisteredOnce` — the same bytes under two objects: the second registration is `ErrAlreadyImported`; eight at once: one row.
16. `TestAnObjectOverTheLimitIsRejected` — 64 MiB and one byte: `limit`; nothing stored.
17. `TestContentOtherThanRegisteredIsRejected` — one byte of the object differs: `checksum_mismatch`; the parser was never reached: the same with a file that is also malformed gives the same reason.
18. `TestARejectionNamesItsReasonAndLine` — every row of the table of invalid files, through `Import`: reason, line and `Category()`; no line, no batch; one `refused` audit entry whose reason is the stored one and which holds no text of the file.
19. `TestARejectedFileCanBeRegisteredAgain` — registered with an object that is not there: `object_missing`; the object is put under a new identifier and registered with the same hash: imported.
20. `TestALineSeenBeforeIsSetAside` — file A holds `D-0001` for `2500000`; file B holds `D-0001` for `2500001`, and `D-0009` twice: B is imported with one line, and two duplicates that name A's line and B's own first.
21. `TestAProviderFileIdentifierIsUsedOnce` — another file with the same `file-id`: `file_id_reused`; two files at once with one new identifier: after retries one is imported and one rejected.
22. `TestAnImportStoppedHalfwayContinues` — 3,500 lines; the pool of the first attempt is closed after the second chunk; a second attempt ends with 3,500 lines, each once, and `loaded_lines` 3500. The same with a clock that moves 16 seconds at the first chunk: `Import` returns nil, one new message exists, and handling messages until none is left imports the file. When that first message is delivered twice there is still one new message.
23. `TestTwoWorkersImportAFileOnce` — two handlers, one file of 5,000 lines, twenty rounds: one batch, 5,000 lines, and at least one round in which each stored a chunk.
24. `TestAFileIsNeverHeldInMemory` — 200,000 lines (about 22 MiB). At every twentieth chunk the test runs the garbage collector and reads `HeapAlloc`: it is never more than 8 MiB above the value before the import.
25. `TestNothingIsVisibleBeforeTheImportEnds` — between two chunks `Batches` returns nothing and the file says `validating` with no row count.
26. `TestAStoreThatStaysDownEndsTheImport` — the store's address refuses: nine attempts return an error and leave `validating`; the tenth leaves `rejected` with `store_unavailable`, returns an error, and the content can be registered again.
27. `FuzzParse` — seeded with the valid file and every invalid one: never panics; when it accepts, the callback's sums equal the totals, every string is valid UTF-8 of 1 to 512 bytes, and writing the lines again with `encoding/csv` and parsing that gives the same lines. `task fuzz` finds it by its name.

`cmd/api/internal/server`:

28. `TestRegisteringAFileAnswers202` — `Location`, status `registered`; the same key again: the same bytes and `Idempotency-Replayed: true`; another key: 409 `SETTLEMENT_FILE_ALREADY_IMPORTED`. `TestRegisteringAFileWithoutAFreshStepUpAnswers403` — a session without the step-up, and one whose step-up has expired: 403 `STEP_UP_REQUIRED`, one `denied` audit entry each, no file. After a new step-up a new key is answered 202.
29. `TestRegisteringAFileRefusesMalformedRequests` — table: provider `other`, an upper-case hash, a hash of 63 characters, an object identifier with another prefix (400), a missing member; each names its member.
30. `TestOnlyFinanceOperatorsReachSettlement` — the three operations as a customer, a merchant administrator, `support`, `risk_analyst`, and a finance operator who states no purpose: 403 every time, or 404 for the read of one file by an actor the authorizer conceals it from. For the registration every one of them has a fresh step-up, so that it is not the missing step-up that refuses them. Each attempt is audited as denied, the list with no target. No response names a file.
31. `TestBatchesPageNewestFirst` — 30 batches, pages of 25: 25 and 5, each once; `provider=simulator` gives the same; every one has status `open`.
32. The conformance suite gains the three operations.

`internal/simulator` (real database, real store; the simulator writes with `objectstest.Simulator`, and the test reads with `objectstest.New`):

33. `TestADepositAppearsInTheFileOfItsPeriod` — received at the last microsecond of the period: in; at `period_end`: in the next file only.
34. `TestASettlementFileDependsOnNothingButItsPeriod` — written twice: equal SHA-256, two objects; `settlement.parse` is not imported here: the bytes are compared with `testdata/day.csv`.
35. `TestEveryFaultMakesItsFile` — table of the faults above: the exact difference from the file without it.

**Steps**

1. Contract, types, purpose and permissions.
2. The parser with tests 1 to 12 and the fuzz target; run it for five minutes.
3. Migrations; `files.go`; `worker.go`; the importer with 13 to 26.
4. The API with 28 to 32.
5. The simulator with 33 to 35; the worker's wiring; the benchmark.

**Accept** `task check`; `task test:db`; `task db:drill`; `task test:db:repeat PKG=./internal/settlement RUN='TwoWorkers|Halfway|UsedOnce'`; `go test ./internal/settlement -run '^$' -fuzz FuzzParse -fuzztime 5m`; then by hand on the local stack: `POST /deposits`, `POST /settlement-files`; sign in as `synthetic-finance-operator`, create a step-up challenge for `settlement.files.import` and finish it in the browser; within five minutes register the answer with `curl` in that session, and read `imported` a second later. Put the five commands into `DEVELOPMENT.md`.

**Do not** add an upload operation, a second format or version, a header row of names, a plug-in for parsers, a table of raw lines, a way to delete or edit a file, a status column on the batch, or `COPY`: 1,000-row inserts resolve duplicates in the database, and `COPY` cannot. Do not log a field of a file.

**Commit** `settlement: import a provider's file`

---

## P5-3 · Deposits and suspense

**Goal** Every deposit line of an imported file is booked exactly once: to the wallet its reference names, or to suspense with a reason. When all of a file's lines are booked, one journal settles the file.

**Needs** P5-1, P5-2, P4-1 (it opened `provider_payable`).

**Read first** [P1](P1-ledger.md) §2 and §3; `go.md` G-18, G-29, G-30; `sql.md` §5; `internal/ledger/template.go`; `internal/settlement/worker.go`.

**What one line does.** One transaction per line: lock the line, return if it was applied, find where it goes, make one ledger call, mark the line applied, write the audit entry. The design asked for 200 lines in a transaction. That cannot be: a transaction makes one ledger write call (G-29), and 200 calls would lock wallets in the order of the file, so two files, or a file and a transfer, could wait for each other in a circle. The page of 200 is kept for reading.

**A bet:** one line at a time is fast enough for a daily file: 100,000 deposits in under an hour, which is 28 lines a second. A line is about ten round trips and one commit, and every deposit of a currency takes its turn on `provider_receivable`, so a second worker does not help. In the trial §2 describes, one worker applied 48 lines a second when a commit took 2.5 ms and 11 when it took 41 ms, without the queries of the real authorizer and audit. `BenchmarkApply` measures lines a second with one worker and with two on different files of one currency; the numbers go under **Measured** in `STATUS.md`. If it is fewer than 28 on the machine P7 measures on, the remedy is a ledger function that posts many deposits in one call and locks all their balances in identifier order, which stays inside G-29. It is a change to P1's SQL and needs the owner's approval; the handler then calls it once per page.

**Until P5-4, payout lines wait.** This slice applies deposits only. A file that holds a payout line gets its deposits credited, is not settled, and says so: `settled_at` stays null. P5-4 applies the rest. Merge the two one after the other.

**Contract first** One new operation and one new schema:

```yaml
  /v1/suspense-items:
    get:
      operationId: listSuspenseItems
      tags: [Settlement]
      summary: List money that arrived and could not be placed, newest first
      parameters:
        - $ref: '#/components/parameters/XAtlasPurpose'
        - $ref: '#/components/parameters/PageSize'
        - $ref: '#/components/parameters/Cursor'
      responses:
        '200':
          description: Suspense item page
          headers:
            Cache-Control: {$ref: '#/components/headers/CacheControl'}
          content:
            application/json:
              schema:
                type: object
                additionalProperties: false
                required: [data, page]
                properties:
                  data:
                    type: array
                    items: {$ref: '#/components/schemas/SuspenseItem'}
                  page: {$ref: '#/components/schemas/PageInfo'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}

    # under components/schemas
    SuspenseItem:
      type: object
      additionalProperties: false
      required: [id, settlement_file_id, line_number, provider_line_id, reference, amount, reason, created_at]
      properties:
        id: {$ref: '#/components/schemas/OpaqueId'}
        settlement_file_id: {$ref: '#/components/schemas/OpaqueId'}
        line_number: {type: integer, minimum: 1}
        provider_line_id:
          type: string
          maxLength: 512
          description: The provider's text, exactly as it was sent. Show it as text and nothing else.
        reference:
          type: string
          maxLength: 512
          description: The provider's text, exactly as it was sent. Show it as text and nothing else.
        amount: {$ref: '#/components/schemas/Money'}
        reason: {type: string, enum: [unknown_reference, currency_mismatch, account_not_active]}
        created_at: {type: string, format: date-time}
```

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_ledger_settlement.sql` | below |
| `db/migrations/NNNN_settlement_suspense.sql` | below |
| `internal/ledger/settlement.go` | below |
| `internal/settlement/apply.go` | below |
| `internal/settlement/suspense.go` | `SuspenseItem`, `Service.Suspense` |

```sql
-- file: db/migrations/NNNN_ledger_settlement.sql
SET LOCAL ROLE atlas_ledger_owner;

INSERT INTO atlas_ledger.account_templates (code, account_class, normal_side, allow_negative, owned) VALUES
    -- What Atlas's bank account holds. The bank's statement is the authority on
    -- it, not this ledger: a negative figure is a finding, not a posting to refuse.
    ('settlement_bank',  'asset',     'debit',  true,  false),
    ('provider_expense', 'expense',   'debit',  false, false),  -- what the provider charged
    ('suspense',         'liability', 'credit', false, false);  -- money taken in whose owner is not known

INSERT INTO atlas_ledger.journal_types (journal_type, posts_to_frozen, posted_by) VALUES
    ('suspense_deposit', false, '{atlas_worker}'),  -- the provider took money in and nobody can say for whom
    ('settlement',       false, '{atlas_worker}');  -- the provider and the bank settled one file

INSERT INTO atlas_ledger.journal_legs (journal_type, side, account_code) VALUES
    ('suspense_deposit', 'debit',  'provider_receivable'),
    ('suspense_deposit', 'credit', 'suspense'),
    ('settlement',       'credit', 'provider_receivable'),
    ('settlement',       'debit',  'provider_payable'),
    ('settlement',       'debit',  'provider_expense'),
    ('settlement',       'debit',  'settlement_bank'),
    ('settlement',       'credit', 'settlement_bank');

SELECT atlas_ledger.open_account('018f6b1c-0000-7000-8000-00000000a011', 'settlement_bank',  'NGN', NULL, '2026-01-01T00:00:00Z');
SELECT atlas_ledger.open_account('018f6b1c-0000-7000-8000-00000000a012', 'settlement_bank',  'USD', NULL, '2026-01-01T00:00:00Z');
SELECT atlas_ledger.open_account('018f6b1c-0000-7000-8000-00000000a013', 'provider_expense', 'NGN', NULL, '2026-01-01T00:00:00Z');
SELECT atlas_ledger.open_account('018f6b1c-0000-7000-8000-00000000a014', 'provider_expense', 'USD', NULL, '2026-01-01T00:00:00Z');
SELECT atlas_ledger.open_account('018f6b1c-0000-7000-8000-00000000a015', 'suspense',         'NGN', NULL, '2026-01-01T00:00:00Z');
SELECT atlas_ledger.open_account('018f6b1c-0000-7000-8000-00000000a016', 'suspense',         'USD', NULL, '2026-01-01T00:00:00Z');

RESET ROLE;
```

`…a001` and `…a002` are P1's receivables and `…a003` to `…a006` are P4-1's payables and fee revenue. Only the migrations name them.

```sql
-- file: db/migrations/NNNN_settlement_suspense.sql

-- P3-1 lets atlas_migration reference a journal; nothing more is needed here.
ALTER TABLE atlas_settlement.lines ADD COLUMN applied_at timestamptz;  -- when it was booked or found to need no booking
-- The next lines to apply. Without it, each continuation of a long file would
-- read again every line already applied.
CREATE INDEX lines_file_id_line_no_idx ON atlas_settlement.lines (file_id, line_no) WHERE applied_at IS NULL;

ALTER TABLE atlas_settlement.batches
    ADD COLUMN settled_at timestamptz,
    ADD COLUMN journal_id uuid,  -- NULL on a settled batch that moved nothing
    ADD CONSTRAINT batches_journal_id_key UNIQUE (journal_id),
    ADD CONSTRAINT batches_journal_id_fkey FOREIGN KEY (journal_id) REFERENCES atlas_ledger.journals (journal_id),
    ADD CONSTRAINT batches_journal_id_settled_at_check CHECK (journal_id IS NULL OR settled_at IS NOT NULL);

-- Money the provider took in that no wallet could be credited with.
CREATE TABLE atlas_settlement.suspense_items (
    item_id      uuid        NOT NULL,
    line_id      uuid        NOT NULL,
    journal_id   uuid        NOT NULL,
    amount_minor bigint      NOT NULL,
    currency     text        NOT NULL,
    reason       text        NOT NULL,
    created_at   timestamptz NOT NULL,
    CONSTRAINT suspense_items_pkey PRIMARY KEY (item_id),
    CONSTRAINT suspense_items_line_id_key UNIQUE (line_id),
    CONSTRAINT suspense_items_journal_id_key UNIQUE (journal_id),
    CONSTRAINT suspense_items_line_id_fkey FOREIGN KEY (line_id) REFERENCES atlas_settlement.lines (line_id),
    CONSTRAINT suspense_items_journal_id_fkey FOREIGN KEY (journal_id) REFERENCES atlas_ledger.journals (journal_id),
    CONSTRAINT suspense_items_amount_minor_check CHECK (amount_minor > 0),
    CONSTRAINT suspense_items_currency_check CHECK (currency ~ '^[A-Z]{3}$'),
    CONSTRAINT suspense_items_reason_check CHECK (reason IN ('unknown_reference', 'currency_mismatch', 'account_not_active'))
);

-- What the provider said stays as it said it: of a line, only the mark that it
-- was applied may change; of a batch, only its settlement.
GRANT UPDATE (applied_at) ON atlas_settlement.lines TO atlas_worker;
GRANT UPDATE (settled_at, journal_id) ON atlas_settlement.batches TO atlas_worker;
GRANT SELECT, INSERT ON atlas_settlement.suspense_items TO atlas_worker;
-- The API lists suspense items with the line each came from.
GRANT SELECT ON atlas_settlement.suspense_items, atlas_settlement.lines TO atlas_api;
GRANT SELECT ON atlas_settlement.suspense_items TO atlas_reporting_read;
```

`FOR NO KEY UPDATE` needs the `UPDATE` privilege on at least one column, which both grants give.

```go
// file: internal/ledger/settlement.go

// SuspenseDeposit is money the provider took in that belongs to no known account.
type SuspenseDeposit struct {
	Reference [16]byte // the deposit this journal records
	Amount    money.Amount
	Effective time.Time // the provider's value date; never after At
	Actor     [16]byte
	At        time.Time
}

// PostSuspenseDeposit credits suspense and debits the provider receivable.
// Only the worker's database role may.
func (l *Ledger) PostSuspenseDeposit(ctx context.Context, tx pgx.Tx, d SuspenseDeposit) (JournalID, error) {
	if err := checkAmount(d.Amount); err != nil {
		return JournalID{}, err
	}
	currency := d.Amount.Currency()
	return l.post(ctx, tx, journal{
		kind: "suspense_deposit", refType: "deposit", refID: d.Reference,
		currency: currency, effective: d.Effective, at: d.At, actor: d.Actor,
		lines: []line{
			{l.platform[platformAccount{"provider_receivable", currency}], debit, d.Amount.MinorUnits()},
			{l.platform[platformAccount{"suspense", currency}], credit, d.Amount.MinorUnits()},
		},
	})
}

// Settlement is what one settlement file moved between the provider and the
// bank. The three amounts have one currency and are not negative.
type Settlement struct {
	Batch    [16]byte
	Deposits money.Amount // the provider owed it to Atlas
	Payouts  money.Amount // Atlas owed it to the provider
	Charges  money.Amount // the provider kept it
	Actor    [16]byte
	At       time.Time
}

// PostSettlement clears what the provider owed and was owed against the bank
// account and books its charges as an expense. Posting the same Batch again
// changes nothing and returns the first journal. A settlement of nothing is
// ErrInvalidAmount: there is no empty journal.
func (l *Ledger) PostSettlement(ctx context.Context, tx pgx.Tx, s Settlement) (JournalID, error) {
	currency := s.Deposits.Currency()
	if s.Payouts.Currency() != currency || s.Charges.Currency() != currency {
		return JournalID{}, ErrInvalidAmount
	}
	in, out, kept := s.Deposits.MinorUnits(), s.Payouts.MinorUnits(), s.Charges.MinorUnits()
	for _, minor := range []int64{in, out, kept} {
		if minor < 0 || minor > MaxLineMinor {
			return JournalID{}, ErrInvalidAmount
		}
	}
	if in+out+kept == 0 || out+kept > MaxLineMinor { // three such numbers cannot overflow
		return JournalID{}, ErrInvalidAmount
	}

	lines := make([]line, 0, 4)
	add := func(code string, on side, minor int64) {
		if minor != 0 {
			lines = append(lines, line{l.platform[platformAccount{code, currency}], on, minor})
		}
	}
	add("provider_receivable", credit, in)
	add("provider_payable", debit, out)
	add("provider_expense", debit, kept)
	if net := in - out - kept; net >= 0 {
		add("settlement_bank", debit, net)
	} else {
		add("settlement_bank", credit, -net)
	}
	return l.post(ctx, tx, journal{
		kind: "settlement", refType: "settlement_batch", refID: s.Batch,
		currency: currency, effective: s.At, at: s.At, actor: s.Actor, lines: lines,
	})
}
```

The settlement's effective time is the time it is posted, not the end of the period: a late file must not change a day that has been reported.

```go
// file: internal/settlement/apply.go

const applyPage = 200 // how many lines are read at once; each is applied by itself

// entry is a stored line that may still have to be applied.
type entry struct {
	id        lineID
	no        int
	kind      string
	reference string
	amount    money.Amount
	at        time.Time
	applied   bool
}

func (e entry) resource() identity.Resource {
	return identity.Resource{Type: "settlement_line", ID: e.id.Bytes()}
}

// Apply handles settlement.apply. It books the lines of a batch one by one and
// then settles the batch. A line somebody else has locked is passed over and
// makes the message come back, so one busy wallet does not hold up a file.
func (w *Worker) Apply(ctx context.Context, m outbox.Message) error {
	var which BatchID
	if err := readJob(m, &which); err != nil {
		return err
	}
	started := w.Now()
	file, settled, err := w.batchFile(ctx, which)
	if err != nil || settled {
		return err
	}

	var busy error // the last line that was locked
	for after, applied := 0, 0; ; {
		lines, err := w.unapplied(ctx, file, after)
		if err != nil {
			return err
		}
		for _, e := range lines {
			// Hand over only if this pass got somewhere. Otherwise the message
			// must fail, or a line that is locked for ever would go unnoticed.
			if applied > 0 && w.Now().Sub(started) > budget {
				return w.again(ctx, m, which.String())
			}
			after = e.no
			switch err := w.applyLine(ctx, e); {
			case pg.IsLockTimeout(err):
				busy = err
			case err != nil:
				return err
			default:
				applied++
			}
		}
		if len(lines) < applyPage {
			break
		}
	}
	if busy != nil {
		return fmt.Errorf("settlement: some lines are still to be applied: %w", busy)
	}
	return w.settle(ctx, which)
}

const (
	selectBatchFile = `SELECT file_id, settled_at IS NOT NULL FROM atlas_settlement.batches WHERE batch_id = $1`

	selectUnapplied = `
		SELECT line_id, line_no, kind, reference, amount_minor, currency, occurred_at, applied_at IS NOT NULL
		FROM atlas_settlement.lines
		WHERE file_id = $1 AND line_no > $2 AND applied_at IS NULL AND kind = 'deposit'
		ORDER BY line_no
		LIMIT $3`

	lockLine = `
		SELECT line_id, line_no, kind, reference, amount_minor, currency, occurred_at, applied_at IS NOT NULL
		FROM atlas_settlement.lines
		WHERE line_id = $1
		FOR NO KEY UPDATE`

	setApplied = `UPDATE atlas_settlement.lines SET applied_at = $2 WHERE line_id = $1`
)

func (w *Worker) batchFile(ctx context.Context, which BatchID) (FileID, bool, error) {
	var (
		file    FileID
		settled bool
	)
	err := w.Pool.QueryRow(ctx, selectBatchFile, which).Scan(&file, &settled)
	if errors.Is(err, pgx.ErrNoRows) {
		return FileID{}, false, ErrNotFound
	}
	if err != nil {
		return FileID{}, false, fmt.Errorf("read settlement batch: %w", err)
	}
	return file, settled, nil
}

func (w *Worker) unapplied(ctx context.Context, file FileID, after int) ([]entry, error) {
	rows, err := w.Pool.Query(ctx, selectUnapplied, file, after, applyPage)
	if err != nil {
		return nil, fmt.Errorf("read settlement lines: %w", err)
	}
	lines, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (entry, error) { return scanEntry(row) })
	if err != nil {
		return nil, fmt.Errorf("read settlement lines: %w", err)
	}
	return lines, nil
}

func scanEntry(row pgx.Row) (entry, error) {
	var (
		e        entry
		minor    int64
		currency money.Currency
	)
	if err := row.Scan(&e.id, &e.no, &e.kind, &e.reference, &minor, &currency, &e.at, &e.applied); err != nil {
		return entry{}, fmt.Errorf("read settlement line: %w", err)
	}
	var err error
	if e.amount, err = money.NewPositive(minor, currency); err != nil {
		return entry{}, fmt.Errorf("read settlement line: %w", err)
	}
	return e, nil
}

// applyLine books one deposit. The ledger, not a look at the wallet beforehand,
// says whether the account takes money: it decides under the account's lock.
// If it does not, the first transaction is undone and a second one books the
// money to suspense.
func (w *Worker) applyLine(ctx context.Context, e entry) error {
	err := pg.InTx(ctx, w.Pool, func(tx pgx.Tx) error { return w.deposit(ctx, tx, e.id, false) })
	if errors.Is(err, ledger.ErrAccountNotActive) {
		err = pg.InTx(ctx, w.Pool, func(tx pgx.Tx) error { return w.deposit(ctx, tx, e.id, true) })
	}
	return err
}

// Why money waits in suspense.
const (
	unknownReference = "unknown_reference"
	currencyMismatch = "currency_mismatch"
	accountNotActive = "account_not_active"
)

const insertSuspense = `
	INSERT INTO atlas_settlement.suspense_items (item_id, line_id, journal_id, amount_minor, currency, reason, created_at)
	VALUES ($1, $2, $3, $4, $5, $6, $7)`

// deposit books one deposit line: to the wallet its reference names, or to
// suspense. refused says that the ledger has already turned the wallet down.
// Locks: the line, then the balances the ledger call takes.
func (w *Worker) deposit(ctx context.Context, tx pgx.Tx, which lineID, refused bool) error {
	e, err := scanEntry(tx.QueryRow(ctx, lockLine, which))
	if err != nil || e.applied {
		return err
	}
	to, known, err := walletFor(ctx, tx, e.reference)
	if err != nil {
		return err
	}
	reason := ""
	switch {
	case !known:
		reason = unknownReference
	case to.Currency != e.amount.Currency():
		reason = currencyMismatch
	case refused:
		reason = accountNotActive
	}

	allowed, err := w.authorize(ctx, tx, e.resource())
	if err != nil {
		return err
	}
	at := w.Now()
	effective := e.at
	if effective.After(at) {
		effective = at // the provider's clock is ahead of ours
	}
	if reason == "" {
		_, err = w.Ledger.PostDeposit(ctx, tx, ledger.Deposit{
			Reference: e.id.Bytes(), Account: to.Account, Amount: e.amount, Effective: effective, At: at,
		})
	} else {
		var journal ledger.JournalID
		journal, err = w.Ledger.PostSuspenseDeposit(ctx, tx, ledger.SuspenseDeposit{
			Reference: e.id.Bytes(), Amount: e.amount, Effective: effective, At: at,
		})
		if err == nil {
			_, err = tx.Exec(ctx, insertSuspense, id.New[suspenseKind](), e.id, journal,
				e.amount.MinorUnits(), e.amount.Currency(), reason, at)
		}
	}
	if err != nil {
		return fmt.Errorf("apply deposit line: %w", err)
	}
	if _, err := tx.Exec(ctx, setApplied, e.id, at); err != nil {
		return fmt.Errorf("mark settlement line applied: %w", err)
	}
	return allowed.Audit(ctx, tx, at)
}

const (
	lockBatch = `
		SELECT file_id, currency, settled_at IS NOT NULL
		FROM atlas_settlement.batches
		WHERE batch_id = $1
		FOR NO KEY UPDATE`

	// P5-4 gives the payouts their sum.
	sumLines = `
		SELECT count(*) FILTER (WHERE applied_at IS NULL),
		       COALESCE(sum(amount_minor) FILTER (WHERE kind = 'deposit'), 0)::bigint,
		       0::bigint,
		       COALESCE(sum(fee_minor), 0)::bigint
		FROM atlas_settlement.lines
		WHERE file_id = $1`

	setSettled = `UPDATE atlas_settlement.batches SET settled_at = $2, journal_id = $3 WHERE batch_id = $1`
)

// settle posts the batch's settlement once every line is applied. The batch's
// row is locked first, so two workers settle it once, and the ledger's own
// reference rule would stop a second journal even without that.
func (w *Worker) settle(ctx context.Context, which BatchID) error {
	return pg.InTx(ctx, w.Pool, func(tx pgx.Tx) error {
		var (
			file                FileID
			currency            money.Currency
			settled             bool
			open, in, out, kept int64
		)
		if err := tx.QueryRow(ctx, lockBatch, which).Scan(&file, &currency, &settled); err != nil {
			return fmt.Errorf("lock settlement batch: %w", err)
		}
		if settled {
			return nil
		}
		if err := tx.QueryRow(ctx, sumLines, file).Scan(&open, &in, &out, &kept); err != nil {
			return fmt.Errorf("add up settlement lines: %w", err)
		}
		if open > 0 {
			return nil // payout lines, until P5-4
		}
		allowed, err := w.authorize(ctx, tx, identity.Resource{Type: "settlement_batch", ID: which.Bytes()})
		if err != nil {
			return err
		}
		at := w.Now()
		var journal *ledger.JournalID
		if in+out+kept > 0 {
			posted, err := w.post(ctx, tx, which, currency, in, out, kept, at)
			if err != nil {
				return err
			}
			journal = &posted
		}
		if _, err := tx.Exec(ctx, setSettled, which, at, journal); err != nil {
			return fmt.Errorf("mark settlement batch settled: %w", err)
		}
		return allowed.Audit(ctx, tx, at)
	})
}

func (w *Worker) post(ctx context.Context, tx pgx.Tx, which BatchID, currency money.Currency, in, out, kept int64, at time.Time) (ledger.JournalID, error) {
	var (
		s   = ledger.Settlement{Batch: which.Bytes(), At: at}
		err error
	)
	for _, sum := range []struct {
		to    *money.Amount
		minor int64
	}{{&s.Deposits, in}, {&s.Payouts, out}, {&s.Charges, kept}} {
		if *sum.to, err = money.NewNonNegative(sum.minor, currency); err != nil {
			return ledger.JournalID{}, fmt.Errorf("add up settlement lines: %w", err)
		}
	}
	journal, err := w.Ledger.PostSettlement(ctx, tx, s)
	if err != nil {
		return ledger.JournalID{}, fmt.Errorf("settle batch: %w", err)
	}
	return journal, nil
}
```

The sums are of the lines this file was the first to bring. A line set aside as a duplicate was settled with the file that brought it first.

A platform account that verification has frozen refuses both the deposit and its suspense. The handler then fails, and after ten attempts the message is quarantined with nothing booked for the lines that remain. That is right: the books are in doubt, and a person has to look (`LEDGER_VARIANCE.md`).

```go
// file: internal/settlement/suspense.go

type suspenseKind struct{}

func (suspenseKind) Prefix() string { return "sus" }

// SuspenseID identifies a suspense item.
type SuspenseID = id.ID[suspenseKind]

// SuspenseItem is money that arrived and could not be placed. ProviderLine and
// Reference are the provider's text: never interpret them.
type SuspenseItem struct {
	ID           SuspenseID
	File         FileID
	Line         int
	ProviderLine string
	Reference    string
	Amount       money.Amount
	Reason       string
	CreatedAt    time.Time
}

// ListSuspense is the input to Service.Suspense.
type ListSuspense struct {
	Before SuspenseID // the last item already seen; zero for the newest
	Limit  int
}

const selectSuspense = `
	SELECT s.item_id, l.file_id, l.line_no, l.provider_line_id, l.reference, s.amount_minor, s.currency, s.reason, s.created_at
	FROM atlas_settlement.suspense_items s
	JOIN atlas_settlement.lines l ON l.line_id = s.line_id
	WHERE s.item_id < $1
	ORDER BY s.item_id DESC
	LIMIT $2`

// Suspense returns the money waiting in suspense, newest first. Nothing takes
// an item out yet (D-34).
func (s *Service) Suspense(ctx context.Context, db pg.DB, actor identity.Actor, q ListSuspense) ([]SuspenseItem, error)
```

It requires `identity.SettlementRead` on `identity.Resource{}` and passes `before(q.Before.Bytes())`, both as `Batches` does (P5-2). Otherwise it is the list of P3-2.

**Modify**

- `internal/ledger/ledger.go`: P4-1 holds three maps, one for each code. With six codes they become one map. These replace P4-1's `Ledger` and `Open`; its `selectPlatformAccounts` stays as it is, and the imports `maps` and `slices` go. `ReservePayout`, `CommitPayout`, `UncommitPayout` and `ReleasePayout` name no platform account and do not change:

  ```go
  // platformAccount names an account that has no owner.
  type platformAccount struct {
  	code     string
  	currency money.Currency
  }

  // platformCodes are the accounts Open expects in every supported currency.
  var platformCodes = []string{
  	"provider_receivable", "provider_payable", "fee_revenue", "settlement_bank", "provider_expense", "suspense",
  }

  // Ledger posts journals. It holds the platform accounts, which a migration
  // creates and nothing changes.
  type Ledger struct {
  	platform map[platformAccount]AccountID
  	journals metric.Int64Counter
  }

  // Open reads the platform accounts. It fails when a supported currency lacks one.
  func Open(ctx context.Context, db pg.DB, meter metric.Meter) (*Ledger, error) {
  	journals, err := meter.Int64Counter("atlas.ledger.journals",
  		metric.WithDescription("Posting attempts by journal type and outcome."))
  	if err != nil {
  		return nil, fmt.Errorf("open ledger: %w", err)
  	}
  	rows, err := db.Query(ctx, selectPlatformAccounts, platformCodes)
  	if err != nil {
  		return nil, fmt.Errorf("open ledger: %w", err)
  	}
  	l := &Ledger{platform: make(map[platformAccount]AccountID), journals: journals}
  	var (
  		of      platformAccount
  		account AccountID
  	)
  	if _, err := pgx.ForEachRow(rows, []any{&of.code, &of.currency, &account}, func() error {
  		l.platform[of] = account
  		return nil
  	}); err != nil {
  		return nil, fmt.Errorf("open ledger: %w", err)
  	}
  	for _, code := range platformCodes {
  		for _, c := range money.SupportedCurrencies() {
  			if _, ok := l.platform[platformAccount{code, c}]; !ok {
  				return nil, fmt.Errorf("open ledger: no %s account for %s", code, c.Code())
  			}
  		}
  	}
  	return l, nil
  }
  ```

- `internal/ledger/template.go`, `PostDeposit` (P1): `l.receivable[d.Amount.Currency()]` becomes `l.platform[platformAccount{"provider_receivable", d.Amount.Currency()}]`.
- `internal/ledger/hold.go`, `CapturePayout` (P4-1): `l.payable[currency]` becomes `l.platform[platformAccount{"provider_payable", currency}]`, and `l.fees[currency]` becomes `l.platform[platformAccount{"fee_revenue", currency}]`.
- `internal/ledger` tests: `TestPlatformAccountsExistForEverySupportedCurrency` (P4-1) checks the six codes.
- `internal/settlement/worker.go`: `Deps` gains `Ledger *ledger.Ledger`, the one `cmd/worker/main.go` already opens for the `Processor` (P4-6); `Handlers` gains `TopicApply: w.Apply`.
- `internal/settlement/importer.go`: `finish` ends with `enqueue(ctx, tx, TopicApply, batch.String(), at)` after the audit entry.
- `internal/settlement/funding.go`: `walletFor`, as P5-1 gives it.
- `internal/settlement/files.go`: `Batch.SettledAt time.Time`, read by `Batches`; the wire type sends null while it is zero.
- `routes.go`: one line. `db/db_test.go` `TestRolePrivileges`: the column grants above, and that `atlas_api` can write none of the three tables.

**Tests first**

`internal/ledger`:

- `TestSettlementPostsWhatTheFileMoved` — table, NGN, after a deposit of `2650000` and a payout captured for `1000000`: `(2650000, 1000000, 500)` debits the bank `1649500`; `(1000500, 1000000, 500)` has three lines and none on the bank; `(0, 1000000, 500)` credits the bank `1000500` and leaves it at `-1000500`; `(0, 0, 500)` has two lines; `(0, 0, 0)`, a negative amount, two currencies and `(0, 10^15, 1)` are `ErrInvalidAmount`.
- `TestSettlementCannotTakeAClearingAccountBelowZero` — deposits of `100` booked, a settlement of `101`: `ErrInsufficientFunds`, nothing changed.
- `TestOnlyTheWorkerSettlesAndSuspends` — as `atlas_api` both methods fail with SQLSTATE `42501`.

`internal/settlement` (real database; files are written to the real store by a helper `file(t, header, lines…)` that computes the trailer; each ends with `ledgertest.AssertConsistent`):

1. `TestADepositLineCreditsItsWallet` — `2500000` for the reference of an NGN wallet: the wallet's available is `2500000`, `provider_receivable` was debited `2500000` before the settlement and is `0` after it, the journal's reference is the line, and there is one audit entry of the system.
2. `TestADepositIsCreditedOnceHoweverOftenItArrives` — the line `D-0001` in one file twice, in a second file, and in a third with another amount; the files imported in the order 3, 1, 2; every message delivered twice: one credit, of the amount in the file imported first.
3. `TestADepositKeepsTheProvidersValueDate` — `occurred_at` two days ago: `effective_at` is that instant, `posted_at` is now.
4. `TestAValueDateInTheFutureIsBookedNow` — `occurred_at` ten seconds after the service's clock: `effective_at` equals `posted_at`.
5. `TestAnUnknownReferenceGoesToSuspense` — `ATL000000000000`, the same reference in lower case, and `=1+1`: no wallet changed; suspense holds the sum; three items with `unknown_reference`; the settlement journal still credits the receivable with all of it.
6. `TestADepositInAnotherCurrencyGoesToSuspense` — an NGN file names a USD wallet: `currency_mismatch`, booked to the NGN suspense account, and the USD wallet is untouched.
7. `TestADepositToAFrozenWalletGoesToSuspense` — `account_not_active`; the same when the account is frozen while the line's first transaction waits for its balance.
8. `TestEverySuspenseItemSaysWhereItCameFrom` — after tests 5 to 7 in one file: every credit on `suspense` has exactly one item, whose journal it is, with line, amount and reason, and the items' sum is the account's balance.
9. `TestTwoWorkersApplyABatchOnce` — 300 deposits to 7 wallets, two goroutines, twenty rounds: 300 credits, one settlement, and no error other than a lock timeout, after which a last delivery ends clean.
10. `TestSettlementMovesTheReceivableToTheBank` — deposits `2650000`, charges `500` on the lines: bank `2649500`, expense `500`, receivable `0`; `fee_revenue` unchanged; the batch has `settled_at` and the journal.
11. `TestEachFileSettlesOnlyWhatItBroughtFirst` — file A: `D-1` `100`, `D-2` `200`. File B: `D-2` again and `D-3` `300`. After A the receivable is `0` and the bank `300`; after B the bank is `600`. With B applied and not yet settled, the receivable is `300`.
12. `TestASettledBatchIsNeverSettledAgain` — the message delivered again, and `settle` called again after `settled_at` was set back to null by the test: one settlement journal, the same identifier.
13. `TestTwoWorkersSettleABatchOnce` — every line applied, sixteen calls of `settle` at once: one journal.
14. `TestReplayAfterARestoreBooksTheSameMoney` — import a file, copy the database with `pgtest`'s `Clone` (P4-6), which ends every connection to the original, so the test opens new pools on both; apply on the original, then apply on the copy: both have the same number of journals and equal balances on every account; applying again on either changes nothing.
15. `TestApplyContinuesAfterAStop` — 500 deposits; the pool is closed after line 250; a second delivery finishes, each credited once. With a clock that moves 16 seconds at line 100: nil, one new message, and handling messages until none is left finishes.
16. `TestALockedLineDoesNotStopTheOthers` — the test holds one wallet's balance row: the other lines are applied, `Apply` returns an error for which `pg.IsLockTimeout` holds, and the batch is not settled; after the release the next delivery settles it.
17. `TestDepositsAndSuspenseAddUpToTheFileProperty` — 200 random files of 1 to 40 lines from a fixed seed, with references known, unknown, in the other currency and to frozen wallets, and with repeated line identifiers: for each currency, the credits to wallets and to suspense add up to the settled deposits.
18. `TestSuspenseIsForFinanceOnly` — server: `GET /v1/suspense-items` as a customer, a merchant administrator, `support` and `risk_analyst`: 403, one `denied` audit entry each, with no target, and the body names no wallet, reference or amount.
19. `TestSuspensePagesNewestFirst` — 30 items in pages of 25; a formula comes back character for character.
20. `TestAFileWithPayoutLinesIsNotSettledYet` — its deposits are credited and `settled_at` is null. P5-4 deletes this test.
21. `TestAFrozenPlatformAccountStopsTheFile` — `provider_receivable` frozen: `Apply` fails with `ErrAccountNotActive`, no item, no line applied.

**Steps**

1. The ledger's migration and Go with its three tests; P1's and P4's tests still pass with the one map.
2. The module's migration, `apply.go` with 1 to 17, 20 and 21.
3. The operation with 18 and 19; the benchmark.

**Accept** `task check`; `task test:db`; `task db:drill`; `task test:db:repeat PKG=./internal/settlement RUN='TwoWorkers|Continues|Locked'`; by hand, a deposit made on the simulator is in the wallet's history after its file is imported.

**Do not** add a way to take money out of suspense, a match on part of a reference or without regard to case, a credit from anything but a file, a schedule for settlement, or a loop that looks for unapplied lines: the message does that.

**Commit** `settlement: credit deposits once and park the rest`

---

## P5-4 · Reconciliation

**Goal** A payout line ends a payout whose outcome was unknown. A finance operator starts a run over a settled batch and gets a stored list of every point on which the provider's file and Atlas's records disagree. The same records give the same list. After a restore, payouts stay paused until the provider's files for the lost interval have been settled.

**Needs** P5-3, P4-6 (outcomes, inquiries, and the pause after a restore).

**Read first** `DECISIONS.md` 5.8 to 5.10; `internal/payout/` as P4-6 leaves it, above all `outcome.go` and `record` in `processor.go`; `internal/settlement/apply.go`; `sql.md` S-15.

### A payout line as evidence

P5 adds one file to `internal/payout`. It does not add a second way to end a payout: `complete` and `fail` below are the two functions of `outcome.go` with which P4-6 applies the answer to an inquiry. Each captures or releases the hold and changes the row with a guarded `UPDATE`. The hold of a payout that is `submitted` or `outcome_unknown` is committed (P4-1): the API can no longer release it, and `resolve_hold` lets only a member of `atlas_worker` do so. These two methods run in the worker, as that role, so they need no grant and no function of the ledger that P4-6 does not already use, and they never uncommit a hold. Neither authorizes nor audits, so `fromSettlement` does both, as P4-6's `record` does: the system actor needs `payout.settle`, and the payout gets an audit entry of its own beside the line's. `lockPayout` is P4-4's query of the row `FOR NO KEY UPDATE`, which `load` runs.

The two methods belong to `Processor`, not to `Service`: the worker builds the first, and has neither the sealing keys nor the digest key with which to build the second (P4-2). Neither method opens an account number.

```go
// file: internal/payout/settlement.go

// SettlementEvidence is what a line of a provider's settlement file says about a payout.
type SettlementEvidence struct {
	Amount money.Amount // what the provider says it paid out, or declined to
	At     time.Time    // when Atlas acts on it
}

// SettlementVerdict is what a line meant for the payout it names.
type SettlementVerdict string

const (
	SettlementEnded     SettlementVerdict = "ended"            // the line ended a payout whose outcome was open
	SettlementAgrees    SettlementVerdict = "agrees"           // the payout had already ended this way
	SettlementConflicts SettlementVerdict = "conflicts"        // the payout ended the other way, or was never sent
	AmountDiffers       SettlementVerdict = "amount_differs"   // the payout is for another amount
	CurrencyDiffers     SettlementVerdict = "currency_differs" // the payout is in another currency
)

// CompleteFromSettlement applies a line that says the provider made the
// payout. It changes the payout only when the verdict is SettlementEnded:
// then the hold is captured and the payout is completed. The payout stays
// locked until tx ends, whatever the verdict. It returns ErrNotFound when
// there is no such payout.
func (p *Processor) CompleteFromSettlement(ctx context.Context, tx pgx.Tx, which ID, e SettlementEvidence) (SettlementVerdict, error) {
	return p.fromSettlement(ctx, tx, which, e, Completed)
}

// FailFromSettlement applies a line that says the provider finally declined
// the payout. It is CompleteFromSettlement for the other end: the hold is
// released and the payout has failed.
func (p *Processor) FailFromSettlement(ctx context.Context, tx pgx.Tx, which ID, e SettlementEvidence) (SettlementVerdict, error) {
	return p.fromSettlement(ctx, tx, which, e, Failed)
}

func (p *Processor) fromSettlement(ctx context.Context, tx pgx.Tx, which ID, e SettlementEvidence, end Status) (SettlementVerdict, error) {
	po, err := load(ctx, tx, lockPayout, which)
	if err != nil {
		return "", err
	}
	allowed, err := p.authz.Require(ctx, tx, identity.System(), identity.PayoutSettle, po.resource())
	if err != nil {
		return "", err
	}
	switch {
	case po.Amount.Currency() != e.Amount.Currency():
		return CurrencyDiffers, nil
	case po.Amount.MinorUnits() != e.Amount.MinorUnits():
		return AmountDiffers, nil
	case po.Status == end:
		return SettlementAgrees, nil
	case po.Status != Submitted && po.Status != OutcomeUnknown:
		return SettlementConflicts, nil
	}
	// A file does not carry the provider's own reference for a payout, so none
	// is stored.
	if end == Completed {
		err = complete(ctx, tx, p.ledger, po, "", e.At)
	} else {
		err = fail(ctx, tx, p.ledger, po, ProviderDeclined, "", e.At)
	}
	if err != nil {
		return "", err
	}
	return SettlementEnded, allowed.Audit(ctx, tx, e.At)
}

// Position is where a payout stands, for comparison with a provider's file.
type Position struct {
	ID          ID
	Status      Status
	Amount      money.Amount // without the fee
	CompletedAt time.Time    // zero unless Status is Completed
}

// Positions returns the payouts with these identifiers, in identifier order.
// One that does not exist is absent. It does not authorize: like wallet.Find,
// it is for another module's use case, which must.
func Positions(ctx context.Context, db pg.DB, payouts ...ID) ([]Position, error)

// CompletedPayouts asks for the payouts completed in [From, To), in the order
// of completion, that come after the position AfterTime, AfterID.
type CompletedPayouts struct {
	Currency  money.Currency
	From, To  time.Time
	AfterTime time.Time // zero to start
	AfterID   ID
	Limit     int
}

const selectCompleted = `
	SELECT payout_id, status, amount_minor, currency, completed_at
	FROM atlas_payout.payouts
	WHERE status = 'completed' AND currency = $1 AND completed_at >= $2 AND completed_at < $3
	  AND (completed_at, payout_id) > ($4, $5)
	ORDER BY completed_at, payout_id
	LIMIT $6`

// ListCompleted returns what q asks for. It does not authorize either.
func ListCompleted(ctx context.Context, db pg.DB, q CompletedPayouts) ([]Position, error)
```

`ProviderDeclined` is the category P4-6 stores for a decline without a stated reason, and a `payout_failed` line states none. The evidence is the line: `lines.payout_id` leads to the line, its file and the file's hash. Nothing is added to P4's `attempts`; an inquiry that was under way when the file ended the payout finishes its own row, as it does for any payout that has ended.

P4's own files do not change. `payout.ErrNotFound`, which `load` returns and the code below recognises, is exported by P4-4.

Three functions change in `internal/settlement/apply.go`. `selectUnapplied` loses `AND kind = 'deposit'`. `sumLines` takes the payouts as `COALESCE(sum(amount_minor) FILTER (WHERE kind = 'payout' AND payout_id IS NOT NULL), 0)::bigint`, and `settle` returns an error when `open > 0`, because `Apply` calls it only after every line. `applyLine` begins:

```go
	if e.kind != kindDeposit {
		return pg.InTx(ctx, w.Pool, func(tx pgx.Tx) error { return w.payoutLine(ctx, tx, e.id) })
	}
```

```go
// file: internal/settlement/payouts.go

const (
	// The payout is locked, so no other line can be linked to it meanwhile.
	linkPayout = `
		UPDATE atlas_settlement.lines SET payout_id = $2
		WHERE line_id = $1 AND NOT EXISTS (SELECT FROM atlas_settlement.lines WHERE payout_id = $2)`

	insertConflict = `
		INSERT INTO atlas_settlement.evidence_conflicts (line_id, payout_id, created_at) VALUES ($1, $2, $3)`
)

// payoutLine applies one payout or payout_failed line. It moves money only
// through the payout it ends. A line that names no payout, another amount or
// another outcome moves nothing and is left for a run to report.
// Locks: the line, the payout, then what the ledger call takes.
func (w *Worker) payoutLine(ctx context.Context, tx pgx.Tx, which lineID) error {
	e, err := scanEntry(tx.QueryRow(ctx, lockLine, which))
	if err != nil || e.applied {
		return err
	}
	allowed, err := w.authorize(ctx, tx, e.resource())
	if err != nil {
		return err
	}
	at := w.Now()

	var named payout.ID
	if named.UnmarshalText([]byte(e.reference)) == nil {
		apply := w.Payouts.CompleteFromSettlement
		if e.kind == kindPayoutFailed {
			apply = w.Payouts.FailFromSettlement
		}
		verdict, err := apply(ctx, tx, named, payout.SettlementEvidence{Amount: e.amount, At: at})
		switch {
		case errors.Is(err, payout.ErrNotFound):
		case err != nil:
			return fmt.Errorf("apply payout line: %w", err)
		case verdict == payout.SettlementEnded, verdict == payout.SettlementAgrees:
			_, err = tx.Exec(ctx, linkPayout, e.id, named)
		case verdict == payout.SettlementConflicts:
			_, err = tx.Exec(ctx, insertConflict, e.id, named, at)
		}
		if err != nil && !errors.Is(err, payout.ErrNotFound) {
			return fmt.Errorf("record payout line: %w", err)
		}
	}
	if _, err := tx.Exec(ctx, setApplied, e.id, at); err != nil {
		return fmt.Errorf("mark settlement line applied: %w", err)
	}
	return allowed.Audit(ctx, tx, at)
}
```

`UnmarshalText` accepts exactly one spelling of an identifier, so a payout is never found through a near miss.

### A run

The ruleset is `exact-1`. A run reads the lines of the batch's file, the duplicates set aside from it, and Atlas's records as they were at the run's `created_at`, which is its cutoff. Records only gain an end and never lose one, so "as they were" is a comparison of times. In this order, and stopping at the first that holds:

| The line | Result |
|---|---|
| was set aside: its identifier belongs to another line | `duplicate` |
| is a deposit in suspense because the reference names a wallet of another currency | `currency_mismatch` |
| is a deposit in suspense for another reason, or has no journal | `missing_internal` |
| is a deposit whose journal has another amount | `amount_mismatch` |
| is a deposit credited to a wallet | matched |
| names no payout | `missing_internal` |
| names a payout in another currency | `currency_mismatch` |
| names a payout of another amount | `amount_mismatch` |
| contradicted the payout when it was applied, or named one that had not been sent | `status_mismatch` |
| is the line linked to the payout | matched |
| anything else: another line was there first | `duplicate` |

Then the other direction: every payout of the file's currency that was completed inside `[period_start, period_end)`, no later than the cutoff, and that no line applied by the cutoff is linked to, is `missing_provider`. A payout that is still `submitted` or `outcome_unknown` is not missing. It is pending, and P4's gauge `atlas.payout.unknown` counts both statuses.

The two directions are separate questions, so one payout can be in both answers. A completed payout whose only line has another amount or says the opposite gives the line's class and, if it was completed inside the period, `missing_provider` as well: no line confirms it, and its amount is still on `provider_payable`. The amounts of the `missing_provider` rows are what that account holds from the period.

A suspended deposit has a journal, and is called `missing_internal` all the same: what is missing is the thing the provider's reference should have led to.

**Contract first**

Move `createReconciliationRun` and `getReconciliationRun` with `ReconciliationRun` and `ReconciliationRunId`, unchanged except:

- both gain `XAtlasPurpose`, the first also `XAtlasCSRFToken`;
- the `202` gains `Location`, `Idempotency-Replayed` and `Cache-Control`; the `200` gains `Cache-Control`;
- the first gains the responses `400`, `401`, `403`, `404`, `413`, `415`, `422`, `503`; the second `400`, `401`, `403`, `503`;
- `ReconciliationRun` gains the member below; `created_at` gains the description "Also the cutoff: records are compared as they were at this instant."

```yaml
        # added to ReconciliationRun.properties
        result_sha256:
          description: Digest of the ordered result. Two runs with the same digest found the same.
          type: [string, 'null']
          pattern: '^[a-f0-9]{64}$'

  /v1/reconciliation-runs/{run_id}/exceptions:
    parameters:
      - name: run_id
        in: path
        required: true
        schema: {$ref: '#/components/schemas/ReconciliationRunId'}
    get:
      operationId: listReconciliationExceptions
      tags: [Settlement]
      summary: List what a finished run found, in the order of the file
      parameters:
        - $ref: '#/components/parameters/XAtlasPurpose'
        - $ref: '#/components/parameters/PageSize'
        - $ref: '#/components/parameters/Cursor'
      responses:
        '200':
          description: Exception page
          headers:
            Cache-Control: {$ref: '#/components/headers/CacheControl'}
          content:
            application/json:
              schema:
                type: object
                additionalProperties: false
                required: [data, page]
                properties:
                  data:
                    type: array
                    items: {$ref: '#/components/schemas/ReconciliationException'}
                  page: {$ref: '#/components/schemas/PageInfo'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '409': {$ref: '#/components/responses/Conflict'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}

    # under components/schemas
    ReconciliationException:
      type: object
      additionalProperties: false
      required:
        - id
        - class
        - line_number
        - provider_line_id
        - reference
        - external_transfer_id
        - external_amount
        - internal_amount
      properties:
        id: {$ref: '#/components/schemas/OpaqueId'}
        class:
          type: string
          enum:
            - missing_internal
            - missing_provider
            - amount_mismatch
            - currency_mismatch
            - status_mismatch
            - duplicate
            - fee_mismatch
            - date_mismatch
        line_number: {type: [integer, 'null'], minimum: 1}
        provider_line_id:
          type: [string, 'null']
          maxLength: 512
          description: The provider's text, exactly as it was sent. Show it as text and nothing else.
        reference:
          type: [string, 'null']
          maxLength: 512
          description: The provider's text, exactly as it was sent. Show it as text and nothing else.
        external_transfer_id:
          description: The payout concerned, when there is one.
          oneOf: [{$ref: '#/components/schemas/OpaqueId'}, {type: 'null'}]
        external_amount:
          description: What the provider's file says.
          oneOf: [{$ref: '#/components/schemas/Money'}, {type: 'null'}]
        internal_amount:
          description: What Atlas's record says.
          oneOf: [{$ref: '#/components/schemas/Money'}, {type: 'null'}]
```

`Problem.code` gains `RECONCILIATION_RUN_IN_PROGRESS` (409, retryable, in the catalogue) and `SETTLEMENT_BATCH_NOT_SETTLED` (409, retryable, new). `ERROR_CATALOG.md` gains the second: "The batch still has lines to apply; its settlement has not been posted." A stored refusal is replayed under its key (`http.md` §5), so a client that tries again later sends a new key.

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_settlement_runs.sql` | below |
| `db/migrations/NNNN_payout_completed_index.sql` | below |
| `db/migrations/NNNN_identity_reconciliation_permissions.sql` | `reconciliation.runs.create` for `finance_operator` |
| `internal/payout/settlement.go`, `internal/settlement/payouts.go` | above |
| `internal/ledger/receipt.go` | below |
| `internal/settlement/reconcile.go` | the ruleset and the handler, below |
| `internal/settlement/runs.go` | `CreateRun`, `Run`, `Exceptions` |
| `internal/settlement/cover.go` | whether the provider's files cover an interval, below |

```sql
-- file: db/migrations/NNNN_settlement_runs.sql

ALTER TABLE atlas_settlement.lines
    ADD COLUMN payout_id uuid,  -- the payout this line is the provider's last word on
    ADD CONSTRAINT lines_payout_id_key UNIQUE (payout_id),
    ADD CONSTRAINT lines_payout_id_fkey FOREIGN KEY (payout_id) REFERENCES atlas_payout.payouts (payout_id),
    ADD CONSTRAINT lines_kind_payout_id_check CHECK (payout_id IS NULL OR kind <> 'deposit');
GRANT UPDATE (payout_id) ON atlas_settlement.lines TO atlas_worker;

-- A line that said the opposite of what Atlas had recorded when it was applied.
CREATE TABLE atlas_settlement.evidence_conflicts (
    line_id    uuid        NOT NULL,
    payout_id  uuid        NOT NULL,
    created_at timestamptz NOT NULL,
    CONSTRAINT evidence_conflicts_pkey PRIMARY KEY (line_id),
    CONSTRAINT evidence_conflicts_line_id_fkey FOREIGN KEY (line_id) REFERENCES atlas_settlement.lines (line_id),
    CONSTRAINT evidence_conflicts_payout_id_fkey FOREIGN KEY (payout_id) REFERENCES atlas_payout.payouts (payout_id)
);
CREATE INDEX evidence_conflicts_payout_id_idx ON atlas_settlement.evidence_conflicts (payout_id);

-- One comparison of a batch with Atlas's records as of created_at.
CREATE TABLE atlas_settlement.runs (
    run_id           uuid        NOT NULL,
    batch_id         uuid        NOT NULL,
    ruleset_version  text        NOT NULL,
    status           text        NOT NULL,
    through_line     integer     NOT NULL,  -- the last line compared
    through_at       timestamptz,           -- the last payout compared: when it was completed,
    through_payout   uuid,                  -- and which it was
    matched          integer     NOT NULL,
    missing_internal integer     NOT NULL,
    missing_provider integer     NOT NULL,
    mismatched       integer     NOT NULL,
    duplicated       integer     NOT NULL,
    digest           bytea       NOT NULL,  -- of the result so far
    created_by       uuid        NOT NULL,
    created_at       timestamptz NOT NULL,
    completed_at     timestamptz,
    CONSTRAINT runs_pkey PRIMARY KEY (run_id),
    CONSTRAINT runs_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES atlas_settlement.batches (batch_id),
    CONSTRAINT runs_status_check CHECK (status IN ('queued', 'running', 'completed', 'failed')),
    CONSTRAINT runs_status_completed_at_check CHECK ((status = 'completed') = (completed_at IS NOT NULL)),
    CONSTRAINT runs_through_at_through_payout_check CHECK ((through_at IS NULL) = (through_payout IS NULL)),
    CONSTRAINT runs_digest_check CHECK (octet_length(digest) = 32),
    CONSTRAINT runs_counts_check CHECK (LEAST(matched, missing_internal, missing_provider, mismatched, duplicated) >= 0)
);
CREATE INDEX runs_batch_id_idx ON atlas_settlement.runs (batch_id);
-- One run of a batch at a time.
CREATE UNIQUE INDEX runs_batch_id_key ON atlas_settlement.runs (batch_id) WHERE status IN ('queued', 'running');

-- One disagreement. Written once, never changed (REC-021).
CREATE TABLE atlas_settlement.exceptions (
    exception_id      uuid    NOT NULL,
    run_id            uuid    NOT NULL,
    ordinal           integer NOT NULL,  -- its place in the result, from 1
    class             text    NOT NULL,
    line_no           integer,           -- in the batch's file; NULL when the provider has no line
    payout_id         uuid,
    external_minor    bigint,
    external_currency text,
    internal_minor    bigint,
    internal_currency text,
    CONSTRAINT exceptions_pkey PRIMARY KEY (exception_id),
    -- Also serves the foreign key and the list.
    CONSTRAINT exceptions_run_id_ordinal_key UNIQUE (run_id, ordinal),
    CONSTRAINT exceptions_run_id_fkey FOREIGN KEY (run_id) REFERENCES atlas_settlement.runs (run_id),
    CONSTRAINT exceptions_payout_id_fkey FOREIGN KEY (payout_id) REFERENCES atlas_payout.payouts (payout_id),
    CONSTRAINT exceptions_class_check CHECK (class IN (
        'missing_internal', 'missing_provider', 'amount_mismatch', 'currency_mismatch', 'status_mismatch', 'duplicate')),
    CONSTRAINT exceptions_class_line_no_check CHECK ((class = 'missing_provider') = (line_no IS NULL)),
    CONSTRAINT exceptions_external_check CHECK ((external_minor IS NULL) = (external_currency IS NULL)),
    CONSTRAINT exceptions_internal_check CHECK ((internal_minor IS NULL) = (internal_currency IS NULL))
);
CREATE INDEX exceptions_payout_id_idx ON atlas_settlement.exceptions (payout_id) WHERE payout_id IS NOT NULL;

-- The settled files that reach into an interval, for one currency. There is
-- one batch for each file, so the index is built in an instant.
CREATE INDEX batches_provider_currency_period_end_idx
    ON atlas_settlement.batches (provider, currency, period_end) WHERE settled_at IS NOT NULL;

-- A person starts a run and reads it; the worker carries it out. Nobody may
-- update or delete an exception, or delete a run.
GRANT SELECT, INSERT ON atlas_settlement.runs TO atlas_api;
GRANT SELECT ON atlas_settlement.exceptions, atlas_settlement.duplicate_lines TO atlas_api;
-- A run's batch, ruleset and cutoff are fixed when it is asked for.
GRANT SELECT, UPDATE (status, through_line, through_at, through_payout, matched, missing_internal, missing_provider,
    mismatched, duplicated, digest, completed_at) ON atlas_settlement.runs TO atlas_worker;
GRANT SELECT, INSERT ON atlas_settlement.exceptions, atlas_settlement.evidence_conflicts TO atlas_worker;
GRANT SELECT ON atlas_settlement.runs, atlas_settlement.exceptions, atlas_settlement.evidence_conflicts TO atlas_reporting_read;
```

```sql
-- file: db/migrations/NNNN_payout_completed_index.sql

-- A reconciliation run walks one currency's completed payouts of a period.
CREATE INDEX payouts_currency_completed_at_payout_id_idx
    ON atlas_payout.payouts (currency, completed_at, payout_id) WHERE status = 'completed';
```

```go
// file: internal/ledger/receipt.go

// Receipt is the journal that booked money a provider took in.
type Receipt struct {
	Reference [16]byte // the deposit
	Suspended bool     // it was credited to suspense and not to a wallet
	Amount    money.Amount
}

// The unique constraint on (journal_type, reference_type, reference_id) serves this.
const selectReceipts = `
	SELECT j.reference_id, j.journal_type = 'suspense_deposit', l.amount_minor, j.currency
	FROM atlas_ledger.journals j
	JOIN atlas_ledger.postings l ON l.journal_id = j.journal_id AND l.side = 'credit'
	WHERE j.journal_type IN ('deposit', 'suspense_deposit') AND j.reference_type = 'deposit' AND j.reference_id = ANY($1)`

// Receipts returns what was booked for each deposit. One that was never booked is absent.
func Receipts(ctx context.Context, db pg.DB, deposits ...[16]byte) (map[[16]byte]Receipt, error)
```

```go
// file: internal/settlement/reconcile.go

// Ruleset is the only set of matching rules there is. A change to classify or
// to what a run reads is a new version.
const Ruleset = "exact-1"

// comparePage is how many lines, or payouts, one transaction compares.
// NewWorker puts it into Worker.page; only a test uses another.
const comparePage = 1_000

// The classes of exception a run produces.
const (
	missingInternal   = "missing_internal"
	missingProvider   = "missing_provider"
	amountMismatch    = "amount_mismatch"
	differentCurrency = "currency_mismatch"
	statusMismatch    = "status_mismatch"
	duplicateLine     = "duplicate"
)

// compared is a line with what applying it left behind.
type compared struct {
	entry
	duplicate bool   // set aside: its identifier belongs to another line
	linked    bool   // it is the last word on its payout
	conflict  bool   // it contradicted its payout
	suspense  string // why its deposit is in suspense; empty when it is not
}

// finding is the result for one line, or for one payout without a line.
type finding struct {
	class              string // empty for a match
	line               int    // 0 when the provider has no line
	payout             payout.ID
	external, internal money.Amount // the zero Amount when there is none
}

// classify is the ruleset for one line. It reads nothing and knows no time.
func classify(c compared, booked *ledger.Receipt, p *payout.Position) finding {
	f := finding{line: c.no, external: c.amount}
	if p != nil {
		f.payout, f.internal = p.ID, p.Amount
	}
	if booked != nil && !booked.Suspended {
		f.internal = booked.Amount
	}
	switch {
	case c.duplicate:
		f.class = duplicateLine
	case c.kind == kindDeposit:
		switch {
		case c.suspense == currencyMismatch:
			f.class = differentCurrency
		case booked == nil, booked.Suspended:
			f.class = missingInternal
		case booked.Amount != c.amount:
			f.class = amountMismatch
		}
	case p == nil:
		f.class = missingInternal
	case p.Amount.Currency() != c.amount.Currency():
		f.class = differentCurrency
	case p.Amount.MinorUnits() != c.amount.MinorUnits():
		f.class = amountMismatch
	case c.conflict:
		f.class = statusMismatch
	case !c.linked:
		f.class = duplicateLine
	}
	return f
}

// run is a reconciliation run while it is carried out.
type run struct {
	id         RunID
	file       FileID
	currency   money.Currency
	start, end time.Time // of the payouts it looks for: the period, cut at the cutoff
	cutoff     time.Time
	open       bool

	line       int       // the last line compared
	at         time.Time // the last payout compared: when it was completed,
	payout     payout.ID // and which it was
	matched    int
	internal   int
	provider   int
	mismatched int
	duplicated int
	digest     []byte
}

// found is how many exceptions the run has written: the last ordinal.
func (r *run) found() int { return r.internal + r.provider + r.mismatched + r.duplicated }

// add counts a finding and folds an exception into the digest.
func (r *run) add(f finding) {
	switch f.class {
	case "":
		r.matched++
		return
	case missingInternal:
		r.internal++
	case missingProvider:
		r.provider++
	case duplicateLine:
		r.duplicated++
	default:
		r.mismatched++
	}
	r.fold(fmt.Sprintf("%s|%d|%s|%s|%s", f.class, f.line, text(f.payout), sum(f.external), sum(f.internal)))
}

func (r *run) fold(s string) {
	next := sha256.Sum256(append(slices.Clone(r.digest), s...))
	r.digest = next[:]
}

func text(p payout.ID) string {
	if p.IsZero() {
		return "-"
	}
	return p.String()
}

func sum(a money.Amount) string {
	if a.Currency().IsZero() {
		return "-"
	}
	return a.MinorUnitsString() + " " + a.Currency().Code()
}

// Reconcile handles settlement.reconcile. It compares a page at a time; each
// page, its exceptions and the place reached commit together.
func (w *Worker) Reconcile(ctx context.Context, m outbox.Message) error {
	var which RunID
	if err := readJob(m, &which); err != nil {
		return err
	}
	started := w.Now()
	for {
		more, err := w.compare(ctx, which)
		if err != nil {
			if m.Attempts >= w.Attempts {
				// Without this the batch could never be run again.
				err = errors.Join(err, w.abandon(context.WithoutCancel(ctx), which))
			}
			return err
		}
		if !more {
			return nil
		}
		if w.Now().Sub(started) > budget {
			return w.again(ctx, m, which.String())
		}
	}
}

// compare does one page: lines while there are any, then payouts, and when
// neither is left it completes the run. Locks: the run.
func (w *Worker) compare(ctx context.Context, which RunID) (more bool, err error) {
	err = pg.InTx(ctx, w.Pool, func(tx pgx.Tx) error {
		more = false
		r, err := lockRun(ctx, tx, which)
		if err != nil || !r.open {
			return err
		}
		findings, err := nextLines(ctx, tx, &r, w.page)
		if err == nil && findings == nil {
			findings, err = nextPayouts(ctx, tx, &r, w.page)
		}
		if err != nil {
			return err
		}
		if findings == nil {
			return w.complete(ctx, tx, &r)
		}
		more = true
		if err := writeFindings(ctx, tx, &r, findings); err != nil {
			return err
		}
		return saveRun(ctx, tx, &r)
	})
	return more, err
}

const (
	selectRunForUpdate = `
		SELECT r.run_id, b.file_id, b.currency, b.period_start, b.period_end, r.created_at, r.status IN ('queued', 'running'),
		       r.through_line, COALESCE(r.through_at, '0001-01-01T00:00:00Z'),
		       r.through_payout, r.matched, r.missing_internal, r.missing_provider, r.mismatched, r.duplicated, r.digest
		FROM atlas_settlement.runs r
		JOIN atlas_settlement.batches b ON b.batch_id = r.batch_id
		WHERE r.run_id = $1
		FOR NO KEY UPDATE OF r`

	// Each half walks its own index and stops at the limit.
	selectCompared = `
		SELECT u.line_id, u.line_no, u.kind, u.reference, u.amount_minor, u.currency, u.occurred_at,
		       u.duplicate, u.payout_id IS NOT NULL, c.line_id IS NOT NULL, COALESCE(s.reason, '')
		FROM (
			(SELECT line_id, line_no, kind, reference, amount_minor, currency, occurred_at, payout_id, false AS duplicate
			 FROM atlas_settlement.lines
			 WHERE file_id = $1 AND line_no > $2 ORDER BY line_no LIMIT $3)
			UNION ALL
			(SELECT first_line_id, line_no, kind, reference, amount_minor, currency, occurred_at, NULL, true
			 FROM atlas_settlement.duplicate_lines
			 WHERE file_id = $1 AND line_no > $2 ORDER BY line_no LIMIT $3)
		) u
		LEFT JOIN atlas_settlement.evidence_conflicts c ON c.line_id = u.line_id AND NOT u.duplicate
		LEFT JOIN atlas_settlement.suspense_items s ON s.line_id = u.line_id AND NOT u.duplicate
		ORDER BY u.line_no
		LIMIT $3`
)

// nextLines classifies the next page of lines, or returns nil after the last.
func nextLines(ctx context.Context, tx pgx.Tx, r *run, limit int) ([]finding, error) {
	lines, err := scanCompared(tx.Query(ctx, selectCompared, r.file, r.line, limit))
	if err != nil || len(lines) == 0 {
		return nil, err
	}
	var (
		deposits [][16]byte
		named    []payout.ID
		names    = make([]payout.ID, len(lines)) // zero where the reference is no payout identifier
	)
	for i, c := range lines {
		switch {
		case c.duplicate:
		case c.kind == kindDeposit:
			deposits = append(deposits, c.id.Bytes())
		case names[i].UnmarshalText([]byte(c.reference)) == nil:
			named = append(named, names[i])
		}
	}
	booked, err := ledger.Receipts(ctx, tx, deposits...)
	if err != nil {
		return nil, err
	}
	found, err := payout.Positions(ctx, tx, named...)
	if err != nil {
		return nil, err
	}
	positions := make(map[payout.ID]*payout.Position, len(found))
	for i := range found {
		positions[found[i].ID] = &found[i]
	}

	findings := make([]finding, len(lines))
	for i, c := range lines {
		var receipt *ledger.Receipt
		if got, ok := booked[c.id.Bytes()]; ok && c.kind == kindDeposit && !c.duplicate {
			receipt = &got
		}
		findings[i] = classify(c, receipt, positions[names[i]])
	}
	r.line = lines[len(lines)-1].no
	return findings, nil
}

const selectLinked = `
	SELECT payout_id FROM atlas_settlement.lines WHERE payout_id = ANY($1) AND applied_at <= $2`

// nextPayouts looks for completed payouts the provider's files do not have. It
// returns an empty slice for a page with none missing and nil after the last.
func nextPayouts(ctx context.Context, tx pgx.Tx, r *run, limit int) ([]finding, error) {
	page, err := payout.ListCompleted(ctx, tx, payout.CompletedPayouts{
		Currency: r.currency, From: r.start, To: r.end, AfterTime: r.at, AfterID: r.payout, Limit: limit,
	})
	if err != nil || len(page) == 0 {
		return nil, err
	}
	ids := make([]payout.ID, len(page))
	for i, p := range page {
		ids[i] = p.ID
	}
	rows, err := tx.Query(ctx, selectLinked, ids, r.cutoff)
	if err != nil {
		return nil, fmt.Errorf("look for the payouts' lines: %w", err)
	}
	have, err := pgx.CollectRows(rows, pgx.RowTo[payout.ID])
	if err != nil {
		return nil, fmt.Errorf("look for the payouts' lines: %w", err)
	}
	findings := make([]finding, 0, len(page))
	for _, p := range page {
		if !slices.Contains(have, p.ID) {
			findings = append(findings, finding{class: missingProvider, payout: p.ID, internal: p.Amount})
		}
	}
	last := page[len(page)-1]
	r.at, r.payout = last.CompletedAt, last.ID
	return findings, nil
}

const insertException = `
	INSERT INTO atlas_settlement.exceptions
		(exception_id, run_id, ordinal, class, line_no, payout_id,
		 external_minor, external_currency, internal_minor, internal_currency)
	VALUES ($1, $2, $3, $4, NULLIF($5, 0), $6, $7, $8, $9, $10)`

func writeFindings(ctx context.Context, tx pgx.Tx, r *run, findings []finding) error {
	var batch pgx.Batch
	for _, f := range findings {
		r.add(f)
		if f.class == "" {
			continue
		}
		external, externalCurrency := columns(f.external)
		internal, internalCurrency := columns(f.internal)
		batch.Queue(insertException, id.New[exceptionKind](), r.id, r.found(), f.class, f.line, f.payout,
			external, externalCurrency, internal, internalCurrency)
	}
	if batch.Len() == 0 {
		return nil
	}
	if err := tx.SendBatch(ctx, &batch).Close(); err != nil {
		return fmt.Errorf("insert reconciliation exceptions: %w", err)
	}
	return nil
}

// columns turns an absent amount into two NULLs.
func columns(a money.Amount) (*int64, *string) {
	if a.Currency().IsZero() {
		return nil, nil
	}
	minor, code := a.MinorUnits(), a.Currency().Code()
	return &minor, &code
}

// complete ends the run. The number of matches is part of the result, so it is
// part of the digest.
func (w *Worker) complete(ctx context.Context, tx pgx.Tx, r *run) error {
	allowed, err := w.authorize(ctx, tx, identity.Resource{Type: "reconciliation_run", ID: r.id.Bytes()})
	if err != nil {
		return err
	}
	r.fold(fmt.Sprintf("matched|%d", r.matched))
	at := w.Now()
	if _, err := tx.Exec(ctx, setCompleted, r.id, r.digest, at); err != nil {
		return fmt.Errorf("complete reconciliation run: %w", err)
	}
	return allowed.Audit(ctx, tx, at)
}
```

The rest is mapping, written like its neighbours:

- `lockRun` runs `selectRunForUpdate`. A NULL identifier is read as the zero one, and a zero one is written as NULL (R2-3). `start` is the period's; `end` is the period's end or one microsecond after the cutoff, whichever is earlier.
- `scanCompared(rows pgx.Rows, err error) ([]compared, error)` collects the rows. It reads the same columns as `scanEntry` for the entry.
- `saveRun` updates `status = 'running'`, the two places reached, the five counts and the digest. `through_at` and `through_payout` stay NULL while `r.payout` is zero.
- `setCompleted` is `UPDATE atlas_settlement.runs SET status = 'completed', digest = $2, completed_at = $3 WHERE run_id = $1`.
- `abandon` sets `failed` where the run is still open, in its own transaction, with `AuditRefusal` and the reason `attempts_exhausted`.

```go
// file: internal/settlement/runs.go

type (
	runKind       struct{}
	exceptionKind struct{}
	RunID         = id.ID[runKind]
	ExceptionID   = id.ID[exceptionKind]
	RunStatus     string
)

func (runKind) Prefix() string       { return "rcr" }
func (exceptionKind) Prefix() string { return "rcx" }

var (
	// ErrRunInProgress reports a batch, or a run, that is still being compared.
	ErrRunInProgress = errors.New("settlement: reconciliation in progress")
	// ErrBatchNotSettled reports a batch that still has lines to apply.
	ErrBatchNotSettled = errors.New("settlement: batch not settled")
)

// Counts says how many lines and payouts a run put where.
type Counts struct {
	Matched, MissingInternal, MissingProvider, Mismatched, Duplicated int
}

// Run is one comparison of a batch with Atlas's records as of CreatedAt.
type Run struct {
	ID          RunID
	Batch       BatchID
	Ruleset     string
	Status      RunStatus
	Counts      Counts // so far, until Status is completed
	Digest      []byte // nil until Status is completed
	CreatedAt   time.Time
	CompletedAt time.Time
}

const (
	batchSettled = `SELECT settled_at IS NOT NULL FROM atlas_settlement.batches WHERE batch_id = $1`

	insertRun = `
		INSERT INTO atlas_settlement.runs
			(run_id, batch_id, ruleset_version, status, through_line, matched, missing_internal, missing_provider,
			 mismatched, duplicated, digest, created_by, created_at)
		VALUES ($1, $2, $3, 'queued', 0, 0, 0, 0, 0, 0, $4, $5, $6)
		ON CONFLICT (batch_id) WHERE status IN ('queued', 'running') DO NOTHING`
)

// CreateRun asks for a batch to be compared with Atlas's records as they are
// now. An earlier run of the batch stays as it is.
func (s *Service) CreateRun(ctx context.Context, tx pgx.Tx, actor identity.Actor, which BatchID) (Run, error) {
	batch := identity.Resource{Type: "settlement_batch", ID: which.Bytes()}
	var settled bool
	err := tx.QueryRow(ctx, batchSettled, which).Scan(&settled)
	if errors.Is(err, pgx.ErrNoRows) {
		return Run{}, s.authz.Missing(ctx, tx, actor, identity.ReconciliationRunsCreate, batch)
	}
	if err != nil {
		return Run{}, fmt.Errorf("read settlement batch: %w", err)
	}
	allowed, err := s.authz.Require(ctx, tx, actor, identity.ReconciliationRunsCreate, batch)
	if err != nil {
		return Run{}, err
	}
	if !settled {
		return Run{}, allowed.Refuse(ErrBatchNotSettled)
	}
	at := s.now()
	r := Run{ID: id.New[runKind](), Batch: which, Ruleset: Ruleset, Status: "queued", CreatedAt: at}
	tag, err := tx.Exec(ctx, insertRun, r.ID, r.Batch, r.Ruleset, make([]byte, sha256.Size), actor.PrincipalID, at)
	if err != nil {
		return Run{}, fmt.Errorf("insert reconciliation run: %w", err)
	}
	if tag.RowsAffected() == 0 {
		return Run{}, allowed.Refuse(ErrRunInProgress)
	}
	if err := allowed.Audit(ctx, tx, at); err != nil {
		return Run{}, err
	}
	if err := enqueue(ctx, tx, TopicReconcile, r.ID.String(), at); err != nil {
		return Run{}, err
	}
	return r, nil
}

// Run returns one reconciliation run.
func (s *Service) Run(ctx context.Context, db pg.DB, actor identity.Actor, which RunID) (Run, error)

// Exception is one disagreement a run found. ProviderLine and Reference are
// the provider's text: never interpret them.
type Exception struct {
	ID                      ExceptionID
	Ordinal                 int
	Class                   string
	Line                    int // 0 when the provider has no line
	ProviderLine, Reference string
	Payout                  payout.ID    // zero when there is none
	External, Internal      money.Amount // the zero Amount when there is none
}

// ListExceptions is the input to Service.Exceptions.
type ListExceptions struct {
	Run   RunID
	After int // the last ordinal already seen; 0 for the first
	Limit int
}

const selectExceptions = `
	SELECT e.exception_id, e.ordinal, e.class, COALESCE(e.line_no, 0),
	       COALESCE(l.provider_line_id, d.provider_line_id, ''), COALESCE(l.reference, d.reference, ''),
	       e.payout_id, e.external_minor, e.external_currency, e.internal_minor, e.internal_currency
	FROM atlas_settlement.exceptions e
	JOIN atlas_settlement.runs r ON r.run_id = e.run_id
	JOIN atlas_settlement.batches b ON b.batch_id = r.batch_id
	LEFT JOIN atlas_settlement.lines l ON l.file_id = b.file_id AND l.line_no = e.line_no
	LEFT JOIN atlas_settlement.duplicate_lines d ON d.file_id = b.file_id AND d.line_no = e.line_no
	WHERE e.run_id = $1 AND e.ordinal > $2
	ORDER BY e.ordinal
	LIMIT $3`

// Exceptions returns what a run found, in order. A run that has not ended is
// ErrRunInProgress: half a list looks like a whole one. A failed run returns
// what it had found when it stopped.
func (s *Service) Exceptions(ctx context.Context, db pg.DB, actor identity.Actor, q ListExceptions) ([]Exception, error)
```

`Run` and `Exceptions` require `identity.SettlementRead` on the run, and answer `Missing` when it does not exist. The cursor is the ordinal as twenty digits, as in the wallet's history. An empty provider line is null on the wire.

### The files that cover a lost interval

```go
// file: internal/settlement/cover.go

// ErrNotCovered reports an interval for which the provider's files are not all
// here and settled.
var ErrNotCovered = errors.New("settlement: the provider's files do not cover the interval")

// A file that was registered before its period had ended holds only a part of
// it, whatever its period says. An interval without length needs no file.
const coversInterval = `
	SELECT NOT EXISTS (
	    SELECT FROM unnest($2::text[]) AS wanted (currency)
	    WHERE NOT COALESCE((
	        SELECT range_agg(tstzrange(b.period_start, b.period_end))
	        FROM atlas_settlement.batches b
	        JOIN atlas_settlement.files f ON f.file_id = b.file_id
	        WHERE b.provider = $1 AND b.currency = wanted.currency AND b.settled_at IS NOT NULL
	          AND b.period_end > $3 AND b.period_start < $4
	          AND f.created_at >= b.period_end), '{}') @> tstzrange($3, $4))`

// Covers reports whether the provider's settled files together hold everything
// that happened from from until just before until, in every currency a payout
// can have. It does not authorize.
func Covers(ctx context.Context, db pg.DB, from, until time.Time) (bool, error) {
	currencies, err := payout.Currencies(ctx, db)
	if err != nil {
		return false, err
	}
	if len(currencies) == 0 {
		return false, nil // no currency is not every currency
	}
	var covered bool
	if err := db.QueryRow(ctx, coversInterval, Provider, currencies, from, until).Scan(&covered); err != nil {
		return false, fmt.Errorf("compare settled periods with the interval: %w", err)
	}
	return covered, nil
}
```

`tstzrange` includes its start and leaves out its end, as a file's period does. The institutions are the payout module's table, so that module answers for them:

```go
// file: internal/payout/settlement.go, additions

const selectCurrencies = `SELECT DISTINCT currency FROM atlas_payout.institutions ORDER BY currency`

// Currencies returns the currencies a payout can have: those an institution holds.
func Currencies(ctx context.Context, db pg.DB) ([]string, error) {
	rows, err := db.Query(ctx, selectCurrencies)
	if err != nil {
		return nil, fmt.Errorf("select payout currencies: %w", err)
	}
	currencies, err := pgx.CollectRows(rows, pgx.RowTo[string])
	if err != nil {
		return nil, fmt.Errorf("select payout currencies: %w", err)
	}
	return currencies, nil
}
```

Both `atlas_api` and `atlas_worker` may read the three tables already (P4-2, P5-2).

**Modify**

- `internal/settlement/worker.go`: `TopicReconcile = "settlement.reconcile"` ("compare a batch with Atlas's records"), its handler, `Deps.Payouts *payout.Processor`, which is the one `cmd/worker/main.go` built in P4-6, and the field `page int`.
- `internal/identity`: `ReconciliationRunsCreate` "reconciliation.runs.create", with the rule of `SettlementRead`: a run moves nothing, so it needs no step-up.
- `errors.go`: `ErrRunInProgress` and `ErrBatchNotSettled` as above, both retryable. The handler answers `invalidField("ruleset_version")` for anything but `settlement.Ruleset`.
- `cmd/dbctl`, the command `resume-payouts` of P4-6. It calls `payout.Resume` in one `pg.InTx`. From here on the same transaction asks whether the files are there, and an answer of no undoes the lift. `payout` itself does not change: it may not import `settlement`.

  ```go
  	var p payout.Pause
  	err = pg.InTx(ctx, pool, func(tx pgx.Tx) error {
  		var err error
  		if p, err = payout.Resume(ctx, tx, authz, lift, at); err != nil {
  			return err
  		}
  		covered, err := settlement.Covers(ctx, tx, p.RestoredTo, p.LostUntil)
  		if err != nil {
  			return err
  		}
  		if !covered {
  			return settlement.ErrNotCovered
  		}
  		return nil
  	})
  ```

  Keep the names the command has for the pool, the authorizer, the input and the time. On `ErrNotCovered` the command prints the interval and "the provider's settlement files do not cover this interval; register the missing ones and wait until each batch is settled", and the exit code is 1. The pause is as it was, and so is the audit trail. `TestResumePayoutsCommand` (P4-6) then stores one settled batch for each currency over its interval before it expects success, and `task payout:resume` stays.
- `docs/runbooks/PAYOUTS.md` (P4-6), what to do after a restore. Steps 5 and 6 become:

  5. Get the provider's files for the interval that step 3 printed, in every currency, and register them (`SETTLEMENT.md`, *After a restore*). When each batch is settled, start a run on each. An exception `missing_internal` whose reference begins with `pay_` is a payout that the lost system made and Atlas no longer has, or a reference nobody can explain. Write each down with its reference and amount, and tell its customer not to send it again.
  6. Two people read those exceptions and agree. `dbctl resume-payouts -by <usr_…> -approver <usr_…> -evidence "<the settlement files' identifiers, or the first and the last of them>"`. It refuses while a file for any part of the interval is missing.
- `internal/layout_test.go`: `settlement` gains `payout`.
- `routes.go`: three lines. `db/db_test.go`: the grants, among them that no role may change a run's batch, ruleset, `created_by` or `created_at`.
- [PLAN-PRODUCT](../PLAN-PRODUCT.md) §8: one row. PRD: a run is created under its batch. Contract: `POST /v1/reconciliation-runs`. The contract's path is built.
- `docs/runbooks/SETTLEMENT.md`, new: what each class means and where to look; that nothing resolves an exception yet; what a rejected file, a `validating` file older than an hour, and a batch without `settled_at` mean; that a quarantined message is delivered again by the action of `DECISIONS.md` 8.5. And the one case with a trap: a file that stays `validating` with lines already stored, because its object was lost or replaced during the import. Its lines hold their identifiers, so another file with the same lines would set them aside and never credit them. The way out is to put the same bytes back under the same object identifier, which the registered hash proves, and to deliver the message again. Never register the content anew. It also has a part *After a restore*:

  1. `PAYOUTS.md` comes first. `dbctl recheck-payouts -restored-to <the restore point>` has paused payouts and printed the interval that was lost. Without it a payout that was sent is taken for one that was not, and its line for a conflict.
  2. Register again every file whose registration was lost. Its content and its lines are new to the restored database, so each is applied once.
  3. The interval has to be covered in every currency, by files without a gap between them, for a day without payouts too: an empty file says that there were none. Ask the provider for a file only when its period has ended. One that is registered earlier does not count, and the complete file that follows it has the same start, so it may have the same `file-id` and be refused.
  4. When no file ends at a useful time, ask for one that begins where the last imported one ended and ends now, and let the next begin where this one ends. Files that overlap do no harm to the books: a repeated line is set aside. But a run then lists each as `duplicate`.
  5. Start a run on each batch when it is settled. `missing_internal` with a `pay_` reference is a payout that was lost. Its amount is not settled and nothing is made up for it. The two people who end the pause read this list (`PAYOUTS.md`, step 6).
- `TestAFileWithPayoutLinesIsNotSettledYet` goes. A file imported between P5-3 and this slice exists only on a developer's machine: `task down` with the volumes removed.

**A bet:** a page of 1,000 lines is compared in well under the worker's 5 second limit for a statement, and a run over a million lines takes a few minutes. The one statement that reads a whole file, the sum before it is settled, took 0.45 seconds for a million lines in the trial. `BenchmarkReconcile` measures lines a second for 10,000 and 200,000 lines with 1 percent exceptions; the numbers go under **Measured** in `STATUS.md`. If a page takes more than 500 ms, `comparePage` becomes 200. The result and its digest do not depend on the page.

**Tests first**

`internal/settlement`, evidence. Each test ends with `ledgertest.AssertConsistent`. P4's test helpers belong to its own packages, and these tests may not import the simulator (P4-5), so `payouts_test.go` has one helper that makes a payout in a given status through P4's exported functions: `CreateBeneficiary`, the clock 24 hours on, `Quote` and `Create`, each with the step-up it needs, then `Processor.Submit` and `InquireDue`. No test writes the status by hand: a payout that is `submitted` without a committed hold cannot exist (P4-6). The helper makes one X25519 pair and gives its public half to `payout.New` as `SealingKeys` and its private half to `payout.NewProcessor` as `OpeningKeys` (P4-2). The provider, reached through `payout.NewProvider`, is an `httptest.Server` of a few lines that speaks P4-5's interface and accepts, declines, or holds the request until the test lets it go. While it holds one the payout is `submitted`; once the client has given up it is `outcome_unknown`.

1. `TestAFileCompletesAnUnknownPayout` — payout of `1000000` with fee `2500`, `outcome_unknown`: after its line, `completed`; the hold of `1002500` is captured; `provider_payable` rose by `1000000` and the settlement took it back to `0`; `fee_revenue` rose by `2500`; the line has the payout; `provider_reference` is null; there is one `allowed` audit entry for `payout.settle` on the payout by the system actor, dated when the line was applied.
2. `TestAFileFailsASubmittedPayout` — `payout_failed` for a `submitted` payout: `failed` with `provider_declined`, the hold released, the wallet's available as before the payout, and nothing in the settlement for it. The hold was committed, and the same release as `atlas_api` is SQLSTATE `42501`. `TestAFileEndsAPayoutTheRestoreForgot` — a payout is reserved and `payout.Recheck` is called until it returns the zero identifier: a `payout` line then completes it, with one capture, and for a second one a `payout_failed` line gives its money back.
3. `TestAFileAndAnInquiryEndAPayoutOnce` — 100 rounds, the file's line and an inquiry's answer at once: both accepted: one capture journal and the line linked. The file says paid, the inquiry declined: one end; when the inquiry won, one conflict; when the file won, the inquiry's attempt has `failure_category` `contradiction`.
4. `TestAFileNeverChangesAnEndedPayout` — `payout` for a `failed` and for a `cancelled` payout, `payout_failed` for a `completed` one: status, hold, balances and version are unchanged; one row each in `evidence_conflicts`.
5. `TestALineForAnotherAmountEndsNothing` — `1000001` for the payout of `1000000`, and `1000000` in USD for an NGN payout: still `outcome_unknown`, no conflict row, and `P` leaves them out.
6. `TestAPayoutHasOneFinalLine` — two lines with different identifiers for one payout, in one file and in two files applied at once, twenty rounds: one link; `P` counts the amount once.
7. `TestALineForAPayoutThatWasNeverSentIsAConflict` — `funds_reserved`: unchanged, no link, one conflict. The payout is then sent and completed, and the line's message delivered again: still no link, `provider_payable` holds its amount, and a run gives `status_mismatch` for the line and `missing_provider` for the payout.
8. `TestSettlementClearsThePayable` — `testdata/valid.csv` with real identifiers in place of its references: receivable `0`, payable `0`, expense `500`, bank `1649500`.
9. `TestAnUnknownDebitPostsNothing` — `pay_` with an identifier that does not exist, `PAY_…` in upper case, and `=1+1`: no journal names them, `P` leaves them out, `missing_internal` three times.

`internal/settlement`, runs:

10. `TestTheSameNumberInAnotherCurrencyIsNoMatch` — deposit and payout, equal minor units: `currency_mismatch` twice, matched `0`.
11. `TestTwoLinesForOnePayoutAreAMatchAndADuplicate` — matched 1, duplicated 1; the duplicate is the later line; a repeated line identifier with another amount is a `duplicate` with the amount of its own line.
12. `TestAPayoutTheFileDoesNotHaveIsMissingAtTheProvider` — payouts completed at `period_start`, one microsecond before `period_end`, at `period_end` and one microsecond before `period_start`, none with a line: the first two are `missing_provider`; a fifth, with a line in yesterday's file, is not; a `submitted` one is not. The same with the session time zone set to `Pacific/Kiritimati`.
13. `TestAContradictionIsAStatusMismatch` — a `payout_failed` line for a completed payout and a `payout` line for a failed one: both counted in `mismatched`; the completed one is `missing_provider` too, the failed one is not.
14. `TestTheSameRecordsGiveTheSameResult` — the same batch run three times on one database, with `page` 1,000, 7 and 1: equal digests and equal lists but for the exceptions' own identifiers.
15. `TestARerunLeavesTheFirstRunAlone` — the first run finds `missing_provider`; a second file brings the line; a second run finds a match less one exception; the first run's row and exceptions are byte for byte what they were.
16. `TestNobodyCanChangeAnException` — `UPDATE` and `DELETE` as `atlas_api` and `atlas_worker`: SQLSTATE `42501`.
17. `TestARunContinuesAfterAStop` — 3,500 lines with 35 exceptions; the pool is closed after the second page; a second delivery ends with 35, ordinals 1 to 35, and the digest of an undisturbed run. Two deliveries at once: the same.
18. `TestABatchHasOneRunAtATime` — sixteen `CreateRun` at once: one run, fifteen `ErrRunInProgress`; after it has completed, another is accepted.
19. `TestClassify` — one case for each row of the table of rules, in memory.
20. `TestARunNeedsASettledBatch` — before `Apply` has finished: `ErrBatchNotSettled`, a `refused` audit entry, no run. A batch that does not exist: a concealed `*identity.DeniedError`.
21. `TestARunThatCannotEndFails` — the tenth attempt with the exceptions' table locked by the test: `failed`, and a new run is accepted.

`cmd/worker`, with the simulator's handler in an `httptest.Server`, as P4-6's tests run it, and the real store, which each reaches with its own key:

22. `TestEveryFaultOfTheSimulatorIsFound` — for each row of the table in P5-2 that is imported, with every payout completed before the file is made: the classes written there and no other exception, the counts, and what `provider_payable` and `suspense` then hold.
23. `TestARandomDayBalancesProperty` — from a fixed seed, 50 days: 4 wallets, and at random transfers, payouts of every scenario, deposits with good and bad references, and at the end of the day a file for each currency with a random fault. When every message is handled: `Verify` and `VerifyHolds` are clean; `provider_receivable` equals the deposits of files not yet settled; `provider_payable` equals the completed payouts without a line; the bank's balance equals deposits less payouts less charges over all settled files; every line is matched or has one exception; and the amounts of the `missing_provider` exceptions of a run over each day's file add up to that day's completed payouts without a line.

`cmd/api/internal/server`:

24. `TestStartingARunAnswers202` — `Location`; `status` `queued`; ruleset `exact-2`: 422 naming `/ruleset_version`; the exceptions of a queued run: 409 `RECONCILIATION_RUN_IN_PROGRESS`; an unsettled batch: 409 `SETTLEMENT_BATCH_NOT_SETTLED`.
25. `TestOnlyFinanceOperatorsReconcile` — the three operations for the five actors of P5-2's `TestOnlyFinanceOperatorsReachSettlement`.
26. `TestExceptionsPageInTheOrderOfTheFile` — 60 exceptions in pages of 25; line numbers ascend, `missing_provider` comes last with null line members; a formula comes back character for character.
27. The conformance suite gains the three operations.

`internal/settlement`:

28. `TestSettlementQueriesUseTheirIndexes` — 10,000 lines in ten files, 10,000 completed payouts, 10,000 batches, suspense items and exceptions, then `ANALYZE`: `EXPLAIN` of `selectUnapplied`, `selectCompared`, `selectLinked`, `payout.ListCompleted`'s query, `selectExceptions`, `selectSuspense`, both lists of batches and `coversInterval` for two hours of the last day shows no sequential scan of `lines` or `batches`, of `payouts` in `ListCompleted`'s query, of `exceptions` in `selectExceptions`, or of `suspense_items` in `selectSuspense`. `selectCompared` may read `suspense_items`, `evidence_conflicts` and `duplicate_lines` whole and hash them: at this size PostgreSQL 18 did, and a page took 6 ms. The output goes into the pull request (S-6).

`internal/settlement`, the lost interval. In 29 and 30 it is from `2027-01-14T10:05:00Z` until `2027-01-14T12:00:00Z`. The rows are written by the test; each file is registered at the end of its period unless the row says otherwise, and there is a settled USD batch from `10:05` to `13:00` unless it says that there is none:

29. `TestFilesCoverAnIntervalWithoutAGap` — table of the NGN batches. True: `10:05` to `12:00`, exactly; `10:05` to `11:00` and `11:00` to `12:00`; `00:00` to `11:30` and `11:00` to `13:00`, which overlap. False: none at all; `10:05` to `11:00` and `11:00:00.000001` to `12:00`; `10:05:00.000001` to `12:00`; `10:05` to `11:59:59.999999`. With NGN exact and no USD batch: false. An interval that ends where it begins: true without a batch.
30. `TestAFileThatCannotHoldTheIntervalDoesNotCount` — NGN from `00:00` to `24:00`, registered at `10:00`, before the restore: false. The same registered at `12:30`, before its period has ended: false; at `24:00`: true. `00:00` to `13:00`, imported and not yet settled: false, and true once `settled_at` is set. `08:00` to `11:00`, registered at `11:01`, beside `11:00` to `13:00`, registered at `13:00`: true for the interval, and still true when a second restore has moved its end to `12:45`. Another provider's batch, written as the migration role: false. With no institution at all: false.
31. `TestALostPayoutIsFoundInTheProvidersFile` — a payout is created and completed after the database was cloned (`Clone`, P4-6); on the clone `PauseAfterRestore` is called and the provider's file for the interval is applied. A run gives one `missing_internal` with the payout's reference and amount. `provider_payable` is `0`, and no payout was made up.

`cmd/dbctl`:

32. `TestResumePayoutsNeedsTheFiles` — a pause, and settled NGN and USD batches with a gap of one minute in the USD ones: exit code 1, the interval is printed, the pause is still open, and there is no `allowed` audit entry for `payout.resume`. With a batch for that minute the same command succeeds, and the pause is lifted.

**Steps**

1. `internal/payout/settlement.go`; P4's tests stay green and unchanged, but for `TestResumePayoutsCommand`, in step 5.
2. The migrations; `payouts.go` and the changes to `apply.go` with 1 to 9.
3. `classify` with 19; the handler with 10 to 21.
4. The API with 24 to 27; the simulator tests; 28; the benchmark; the runbook.
5. `cover.go` with 29 to 31; `dbctl` with 32; the restore in both runbooks.

**Accept** `task check`; `task test:db`; `task db:drill`; `task test:db:repeat PKG=./internal/settlement RUN='AndAnInquiry|OneFinalLine|OneRunAtATime|Continues'`; by hand, a file with `second_payout_line` gives one `duplicate`, and `task payout:resume` after `task payout:recheck` is refused until both currencies have a file.

**Do not** add a tolerance, a score, a suggestion, a second ruleset, an operation that changes an exception, a comparison of runs, an event, or a run that starts by itself. Do not end a payout for its age, or because a file does not mention it. Do not lift a pause because the files are there: they are what two people read, and not their decision. Do not create a payout for a line that has none.

**Commit** `settlement: end unknown payouts and record exceptions`

---

## P5-5 · Finance screens

**Goal** A finance operator sees what was imported, what it came to, what did not match and what is in suspense, and can register a file and start a run. The owner of a wallet can get the reference that deposits to it must carry.

**Needs** P5-4, R5-3, P2-2.

**Read first** `frontend.md` in full; `apps/web/src/routes/workforce/page.tsx`; `apps/web/src/features/wallets/`; [R5](../remediation/R5.md) R5-4 for the journeys.

**Create** `apps/web/src/features/settlement/`: `queries.ts`, `files.tsx`, `batches.tsx`, `run.tsx`, `suspense.tsx`, `provider-text.tsx` and their tests; `apps/web/src/features/funding/`: `queries.ts`, `deposit-reference.tsx` and its test. `src/api/operations.ts` gains the nine operations of this package, written as the others are; the workforce ones send `purpose: "settlement_review"`. `src/api/keys.ts` gains:

```ts
export const settlementKeys = {
  all: ["settlement"] as const,
  file: (id: string) => ["settlement", "files", id] as const,
  batches: ["settlement", "batches"] as const,
  run: (id: string) => ["settlement", "runs", id] as const,
  exceptions: (id: string) => ["settlement", "runs", id, "exceptions"] as const,
  suspense: ["settlement", "suspense"] as const,
};
```

```tsx
// src/features/settlement/provider-text.tsx

/**
 * Text from a provider's file. It is shown as it came, in a bidirectional
 * isolate so that it cannot reorder what stands beside it, and it is never a
 * link, a title or an attribute.
 */
export function ProviderText({ value }: { value: string | null }) {
  if (value === null) return <span>none</span>;
  return (
    <bdi>
      <code>{value}</code>
    </bdi>
  );
}
```

**Modify** `routes/workforce/page.tsx` shows the settlement section when the principal's role is `finance_operator`. The API refuses anyone else whatever the page shows. The wallet card of P2-2 gains `DepositReference`.

**Behaviour**

- A banner above the settlement section, always visible: "Simulated provider. No real money, bank or settlement." The deposit reference carries the same words in short: "Works only with the simulated provider."
- *Files.* There is no list of files in the contract, so the screen has a form and the file it leads to. The form takes the object identifier and the SHA-256 the simulator printed; provider and schema version are shown as fixed text. It begins with the line "Registering a file needs you to verify it's you. Verify first, then fill in the form within five minutes." and a **Verify** button that starts the step-up for `settlement.files.import`; both are always there, for the reason P4-7 gives. `STEP_UP_REQUIRED` opens a dialog like P4-7's: "Registering a file needs you to verify it's you. After you verify you will come back to this page: enter the file again within five minutes." The browser comes back to `/workforce`. After 202 the file's status is read again after 1, 2, 4 and then every 5 seconds while it is `registered` or `validating` and the page is visible, and it stops at `imported` or `rejected`. A rejection shows its category in words and its line number. `SETTLEMENT_FILE_ALREADY_IMPORTED` says that this content was imported before. The form follows F-5: one key for one submission, reused on a repeat.
- *Batches.* Newest first, "Show more" for the next page: period in UTC, currency, records, deposits, payouts, charges, net, and "Settled" with the time or "Being applied". Net is shown as the API sent it and is not computed.
- *A run.* "Compare with Atlas's records" on a settled batch. The button is absent on one that is not. Status is polled as above. When it is complete: the five counts, the cutoff ("Records as of …"), and the exceptions with class in words, line, provider line, reference, payout, the provider's amount and Atlas's amount. An unknown class is shown as sent (F-8). A failed run says so above whatever it found. No control changes an exception, and the text says that resolving is not part of this system yet.
- *Suspense.* Amount, reason in words, reference, file and line, and how long it has been there. No control.
- *Deposit reference.* A button "Get deposit reference" on the wallet card; the reference then appears as text that can be selected, with "Deposits must carry this reference exactly." A 403 for `merchant_viewer` says that an operator or administrator can get it.
- The four states of F-9 on every list. Money through `parseMinor` and `formatMoney` only.

**Tests first**

1. `shows a rejected file with its reason and line` — `totals_mismatch`, line 6; polling has stopped.
2. `keeps asking while a file is being read and stops when it is done` — `registered`, `validating`, `imported`: three reads with fake timers, and no fourth in a minute; none while the page is hidden.
3. `sends one registration under one key` — a lost answer, then a repeat: two requests, one key. `asks for verification before a file is registered` — **Verify** posts a challenge for `settlement.files.import`; a 403 `STEP_UP_REQUIRED` opens the dialog, and the registration was sent once.
4. `shows a formula as text` — references `=HYPERLINK("http://x.invalid","y")`, `+1`, `@SUM(A1)`, `<img src=x onerror=alert(1)>`: each is the text content of its cell, the document has no new link or image, and no attribute holds any of them.
5. `offers a run only for a settled batch`.
6. `shows every class in words and an unknown class as sent` — the eight of the contract, and `new_class`.
7. `shows amounts exactly` — `9007199254740993` NGN and a net of `-100050`.
8. `gives every workforce request its purpose` — each of the seven carries `X-Atlas-Purpose: settlement_review`; the two for funding carry none.
9. `shows nobody but a finance operator the settlement section` — support and risk analyst see none, and no request is made.
10. `shows a wallet's deposit reference after asking for it` — and the 403 text for a viewer.
11. End to end, a new journey: a customer gets a reference; the test makes a deposit and a file on the simulator with a payout missing from it; the finance operator verifies, registers it, sees it imported and settled, starts a run, and sees one `missing_provider`; the customer's balance has risen by the deposit. The journey runs after the payouts' journey, on the simulator the end-to-end stack already runs (P4-7). The stack gains the object store of P5-0 and its settings from `deploy/local/dev.env`.

**Steps** Keys, operations and `ProviderText`; the settlement screens with 1 to 9; the wallet card with 10; the journey.

**Accept** `task check:web`; `task e2e`.

**Do not** add a file picker or an upload, an export or a copy-all button, a chart, a filter, client-side totals, or a button that will one day resolve something.

**Commit** `web: settlement, exceptions and suspense`

---

## 3. Risks, named

- **Whoever can write to the store and register a file can create money.** A deposit line is a credit. The simulator's key can write to the bucket and read nothing, the worker's can do both, and one finance operator registers a file with a hash they were given. A key that can write can also overwrite: Garage has no right that only adds. The hash catches that. The checks show that the file is the one registered, that it adds up, and that no line is used twice. They cannot show that the provider wrote it. Three things limit this: the API has no key to the bucket; registering a file needs a step-up less than five minutes old, so an open session is not enough; and the registration is audited with the person who made it, while the import, every credit and the settlement that follow are audited as the system's, with the correlation identifier of that registration. A real provider would sign its files, and the signature would be checked where the hash is. Before any use with real money, that and a second person for an import are needed.
- **The store cannot promise that an object never changes.** Garage has neither versions nor retention. Atlas detects a change before an import, by the hash, and does not need the object afterwards, because every line is in the database. What is lost with the object is the original bytes.
- **Objects are not in the backup.** A restored database can name an object that is gone. A file still `registered` then ends as `object_unavailable` and can be registered again from another object.
- **An object lost in the middle of an import stops that file for good.** The file stays `validating`, nobody is credited, and no other file can bring its stored lines. Only the same bytes under the same identifier finish it. Nothing raises an alarm but the quarantined message (8.5) and the runbook's rule about a `validating` file older than an hour.
- **After a restore, some files have to be registered again.** The rows of a file imported since the backup are gone, so its content can be registered anew and its lines are applied to the restored books once. `dbctl recheck-payouts -restored-to <the restore point>` comes first (§2), and payouts stay paused until the files cover the lost interval. A payout that was created and paid after the backup is not in the restored database at all: its line is `missing_internal`, its amount is not settled, and two people read it before they end the pause. `SETTLEMENT.md` says this in this order.
- **Files can cover an interval and still not name every lost payout.** A file holds what the provider had decided. A payment that the lost system had asked for, and that the provider had not decided when the interval ended, is in a later file or in none. It is `missing_internal` in the run over that later file, which may be after the pause. The interval is measured by Atlas's clock and a file's period by the provider's: with two clocks a second apart, a payment in the first or last second can lie just outside. The runbook's advice to take an earlier restore point covers the first end. And a file that the provider wrote before its period had ended, but that was registered afterwards, looks complete: nothing in version 1 of the format says when it was written.
- **`provider_receivable` is one row for each currency.** Every deposit and every settlement of a currency takes turns on it. The bet in P5-3 names the measurement and the remedy.
- **One bad line stops a whole file.** That is chosen: a file that does not add up is not trusted in part. The operator sees the reason and the line, and the provider must send a corrected file. A corrected file needs a new `file-id` only if the first was accepted.
- **A line identifier is unique for ever, for a provider.** A provider that reuses one for a new event has that event set aside as a duplicate and not credited. The run shows it with its amount. Crediting it instead would credit every repeated line twice.
- **Suspense only grows.** Nothing takes money out of it until resolution is built (D-34). The balance is a true liability, and the list explains all of it.
- **The bank account in the ledger is not the bank's statement.** It leaves out every payout line that matched nothing. The difference is the sum of those lines, and the exceptions list them. There is no bank statement import.
- **A file is believed about a payout as much as an inquiry is.** If a provider's file says "paid" and is wrong, the payout is completed and stays so, because an end is final (`DECISIONS.md` 5.10). A later contradiction becomes an exception for a person.
- **A payout completed just before midnight can be reported as missing for a day.** A run knows the files imported by its cutoff. The provider's line may be in the next file, and a run after that import no longer lists it.
- **The temporary file holds the provider's lines in clear.** It has mode 0600, lies in the worker's temporary directory, and is removed when the handler returns. A worker that is killed leaves it behind; in a container it goes with the container. It holds references, payout identifiers and amounts, and no name or account number.
