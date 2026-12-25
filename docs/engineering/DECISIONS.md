# Decisions

What is settled about Atlas. This page outranks every other document in the repository (`AGENTS.md`, "Authority"). A work package that cannot be done without breaking a line here stops and says so.

A decision changes in a pull request of its own that edits this page and gives the reason. There are no decision records beside it: the seventeen written before 2026-12-25 are in the history of `main` at revision `ab82bcb`, and what still binds from them is restated here.

Lines marked **D-nn** are the owner's answers of 2026-12-25; D-25 to D-39 are the answers given that day for P4 to P7, and D-40 to D-51 the answers to the questions those four plans raised. The others are rules carried over from the earlier records. A sentence that begins **Chosen by the plan** settles something the owner's answer and the PRD both left open. It binds like the rest, and it is the owner's to change.

## 1. What Atlas is

1. Atlas is a portfolio project that shows secure, correct, fast financial engineering. Everything in it is synthetic: no real money, cards, identity documents, personal data, production credentials or production providers.
2. Nothing in the repository claims compliance, certification, independent review or production readiness. PCI DSS and similar standards are references for what to be careful about, not claims.
3. There is one maintainer. No second account of the maintainer acts as a reviewer.
4. Independent review by a qualified person is required before any of these: a deployment that is not synthetic; real money or real personal data; a real financial or identity provider; a second maintainer; a claim of production readiness.
5. No number for throughput, latency or availability is stated before a command that measures it exists.

## 2. How the work is done

1. **D-01** Evidence is a named test that passes in CI on the commit. There are no evidence files, phase gates, attestation lines or scripts that print `PASS`.
2. **D-16** The plan (`docs/engineering/audit/`) and the house rules (`.agents/skills/atlas-house-rules/`) are part of the repository. Work lands one step per commit.
3. **D-20** One work package per session and per pull request, done by Sonnet 5.6 at high effort from the plan. The session pushes its branch, opens the pull request, and merges it when `check` and `test` are green (owner, 2026-12-25); the owner may merge instead. CI also runs on every pushed branch, so a result does not wait for the pull request.
4. `main` changes only through a pull request whose required checks, `check` and `test`, are green. No direct push, no force push.
5. **D-03, D-23** Go and Bun run at their newest stable release and move within a month of each new one. Every other dependency is raised weekly by Dependabot, one pull request per ecosystem.
6. The web app is compiled by TypeScript 7. The tool that generates API types still needs the TypeScript 5 compiler API, so it has a manifest of its own, `tools/openapi-types`, and is the only place TypeScript 5 exists. It moves when its publisher supports TypeScript 7.
7. A change to a house rule is a pull request of its own with the reason.

## 3. Order and scope

1. **D-02** The ledger comes first. The order is the plan's: R1 to R5, then P1 ledger, P2 wallets, P3 internal transfers, P4 payouts, P5 deposits and reconciliation, P6 operations, P7 proof. Customer onboarding, KYC and privacy wait until after P7; their operations stay in `openapi.planned.yaml`. When that work is planned, `customer-kyc-privacy-policy.json` is its starting point, and sections 4 to 7 of this page win where it assumes object storage, a third assurance level or a hash chain over audit records.
2. **D-09** No feature-flag framework, table partitioning, message broker or cache is added until a measurement shows the need. The first measurement is a small load test right after P3: transfers between disjoint wallets, into one hot recipient and out of one hot sender, and a burst through the outbox. P7 repeats it at full size. **Chosen by the plan:** the first measurement is a set of Go benchmarks run by `task bench` against a PostgreSQL that flushes every commit, on the developer's machine and never in CI; P7 is where a separate process drives a running API over the network.
3. **D-04** NATS and MinIO are removed. Each returns with its first caller, by a decision on this page. **D-28** Object storage returns in P5, with its first caller: the simulator writes settlement files to an S3-compatible store in the local stack, and the import reads them from it as a stream. The contract keeps registering a file by `object_id`; no upload operation is added. NATS has no caller and stays out.
4. **D-21** Transfers get a recipient-confirmation step and a description. Both are added to the contract first and built with P3: `POST /v1/recipient-resolutions` returns masked confirmation data and a short-lived recipient token; `createTransfer` names its recipient by that token and by nothing else; the transfer resource carries the description it was created with. **Chosen by the plan:** a recipient is named by wallet identifier, because Atlas has no alias. The confirmation shows the first character of each word of the owning organization's display name, and the wallet's currency. A token is good for ten minutes, only for the organization and the source wallet it was issued for, and is not used up by a transfer. Asking is a permission of its own, `transfer.resolve_recipient`, held by the roles that may send. A token that cannot be used is answered like any destination that cannot receive, with the one new error code `TRANSFER_DESTINATION_UNAVAILABLE`. The record of who asked about which wallet is kept for seven days after its token expired.
5. **D-22** An administrator can be removed or demoted, through an approval. An organization always keeps at least one active member in each of the two administrator roles. The change is asked for by a `merchant_admin`, decided by a `merchant_security_admin` who is neither the one who asked nor the one it is about, needs the step-up the contract names for it, and is refused with 409 when it would leave either role empty. **Chosen by the plan** (R4-8): who may ask and who may decide is what the roles' permissions say, as for every other action, and no code names a role for it. Among the merchant roles only `merchant_security_admin` holds `approvals.decide`, so that role decides. A `merchant_security_admin` holds the permissions to ask as well and may ask, and then another one decides. An administrator may ask for their own removal. A removal is asked for with `POST /v1/approvals`; `DELETE` on an administrator still answers 409, with the code it has today. Nobody is made `merchant_security_admin` by any operation, as before.
6. **D-24** The app gets no screen yet for accepting an invitation or for an administrator ending someone's session. The API does both, and `STATUS.md` says so.
7. **D-15** API credentials and approvals are kept and rewritten to house shape.
8. **D-19** The migration history is rewritten once, at the end of R4 and before the tag `v0.1.0`. After that tag a migration is never edited.
9. A reserved action that no package has built is refused. Naming something in a document or a catalogue does not implement or authorize it.
10. **D-31** P4 to P7 are planned to the line before P1 to P3 are built. Where a choice in them rests on a number nobody has measured yet, the package says so, names the measurement, and gives the change to make if the number comes out the other way.
11. **D-32** A payout is not a transfer with another destination. 3.4 stands: `createTransfer` names a recipient token and nothing else. A payout to a bank account has operations of its own, at the paths the PRD names under `/v1/external-transfers`, added to the contract first, in P4. It names a saved beneficiary and a quote, both required. A beneficiary is a bank account; the contract's `atlas_wallet` beneficiary type is not built.
12. **D-34** Settlement in P5 is the core and suspense: import, deposits, deterministic matching, recorded exceptions, the settlement journal, and unexplained money parked in a suspense account. Closing and reopening a batch, resolving an exception, and finance reports are not built, stay in `openapi.planned.yaml`, and `STATUS.md` says so.
13. **D-35** A deposit names its wallet by a funding instruction: a synthetic reference a wallet's owner asks for and pays to. The PRD's two operations for it are added to the contract first, in P5. A line whose reference is unknown goes to suspense and credits no wallet.
14. **D-36** Holding a transfer for an analyst's review waits for the rules engine, because nothing yet says what sends a transfer there. `risk_review` stays a reserved status.
15. **D-37** A case has the contract's five states. The PRD's assignment operation and append-only text notes are added to the contract first, in P6. Attachments and the PRD's four waiting states are not built.
16. **D-38** A statement is produced as PDF, CSV and JSON, which agree on every total and identifier, is stored in object storage with its SHA-256, and is downloaded through an authorized, short-lived download operation added to the contract first, in P6.
17. **D-39** P6 also builds: a signed manifest of each day's audit records, with a command that detects a record changed, removed, reordered or substituted; the operations screens; a case opened by itself for a payout whose outcome has stayed unknown past a set age, with an audited action that asks the provider again; and closing a wallet, through the PRD's closure operation, added to the contract first.
18. **D-40** An organization is told when a beneficiary is saved: a notification record is written in the transaction that saves it, and delivered as an email-style message through a simulated mail sink. This brings a notification module, with that one kind of notice, into P4. Other notices come with their own decisions.
19. **D-46** `testing.md` §6 gains a fourth purpose for a test that reads project files: every public claim in the README names a test or a task that exists. It is a house-rule change, in a pull request of its own (2.7).
20. **D-49** Where the PRD and the contract differ in P5 and P6, these stand: a reconciliation run is created at the contract's path, `POST /v1/reconciliation-runs`; asking the provider again about a payout has the operation the plan added in P6-8; and a frozen wallet receives no credit, so money that arrives for it goes to suspense.

## 4. Architecture

1. Atlas is one Go module and one deployable set of processes: `api` for requests, `worker` for the outbox and scheduled jobs, `dbctl` for migrations and administration. A provider simulator joins them in P4.
2. Each module owns its package, its schema, its errors and its events. Only the owning module writes its tables. The compiler, a dependency test and database grants enforce it.
3. A module becomes a service of its own only when evidence shows one of: scaling or resource needs that differ materially; a separate security boundary; a separate availability or release cadence with a clear owner; a technology constraint that cannot be met in process. That is then a decision on this page that covers data ownership, consistency, failure, compatibility, observability, deployment and recovery.
4. PostgreSQL is the only authority for money, authorization, idempotency, workflow state and the outbox. Redis counts requests for rate limits and holds nothing else. When Redis is down, a bounded limiter inside the process takes over; Redis can never authorize or re-enable anything.
5. **D-08** Transactions run at READ COMMITTED with explicit row locks taken in one global order (`go.md` G-29), and a bounded retry. A serializable transaction needs a line on this page naming the invariant that locks cannot express.
6. **D-07** Identifiers are UUIDv7: `uuid` in the database, a typed `id.ID[K]` in Go, `<prefix>_` and 26 Crockford characters on the wire.
7. **D-06** Idempotency keys and audit records are one table each in `atlas_platform`. A key is taken and completed inside the transaction of its command.
8. **D-18** A process is configured by environment variables only, read once at start. The committed development file holds values that protect nothing. No credential is shared between two environments.
9. **D-11** `openapi.yaml` describes exactly what the server implements, and a test fails when the two disagree. Everything else is in `openapi.planned.yaml`. An operation moves between them in the pull request that implements it.
10. Row-level security, materialised views and triggers outside the ledger need a line on this page first.

## 5. Money and the ledger

1. Money is an integer count of minor units with a currency code, in a bounded Go type. JSON carries the amount as a decimal string. TypeScript keeps it as a string or a `bigint` and never as a `number`.
2. A currency's exponent is reference data. No code assumes two decimals.
3. An exchange rate is a decimal or a ratio with a stated precision and rounding mode. A rounding remainder is posted to an account, never dropped.
4. Every boundary that accepts an amount checks its sign, its maximum and its currency.
5. **D-05** The ledger's rules live in the database: tables owned by a role nobody logs in as, written only through its functions, with constraints and triggers that make a posted journal and its postings immutable. No application role can insert, update or delete a ledger row. A correction is a new journal that names the one it corrects.
6. **D-14** A ledger account has no tenant, name or wallet column. The ledger knows accounts; the wallet module knows what each is for. The ledger is the one exception to 6.9.
7. **D-17** A wallet belongs to an organization, for customers and merchants alike. There is one static limit tier.
8. **D-33** A provider is booked through clearing accounts, as the PRD's ledger model has it. A payout the provider accepted credits what Atlas owes the provider; a deposit debits what the provider owes Atlas; the settlement journal moves both to the bank account. No money movement with a provider posts straight to the bank account.
9. **D-26** A payout carries a flat fee chosen by the band its amount falls in, per currency, as the providers Atlas imitates charge it: no percentage and no rounding. The fee is quoted before sending, is paid by the sender on top of the amount, and is posted to a fee revenue account in the journal that takes the money. A payout that fails takes no fee. **Chosen by the plan:** NGN 10.00 up to 5,000.00, 25.00 up to 50,000.00 and 50.00 above; USD 0.50 for any amount. The schedule is reference data with a start time, so a new schedule never changes an old quote.
10. No balance changes without a balanced journal or a hold. A provider timeout means the outcome is unknown until evidence ends it: an inquiry that returns a final answer, or a settlement file. Never a timer, never an operator's edit.
11. **D-41** A wallet has a daily total for everything that leaves it, transfers and payouts together, and inside it a lower daily total for payouts, because money sent to a bank cannot be taken back. The cap on one payout stays. All are checked in the transaction that moves or reserves the money.
12. **D-44** Once a full verification of the ledger cannot finish inside the worker's statement limit, the worker verifies the whole ledger in pieces, each inside that limit, so that a full pass completes every few days without a long transaction and without a person. `dbctl verify` remains for a full run on demand.
13. **D-45** A signed verification report is kept by a chain in the database: each report's digest is in an append-only table, in the next report, and in the day's audit manifest, so that removing or changing one shows. This is evidence of tampering and not protection from it, and the write-up says so.
14. **D-47** The payout fee bands the plan chose stand: NGN 10.00 up to 5,000.00, 25.00 up to 50,000.00, 50.00 above; USD 0.50.

## 6. Identity, sessions and authorization

1. The identity provider proves who signed in and with which factors, and nothing else. Membership, roles and permissions are PostgreSQL's. No claim from the provider and nothing in Redis authorizes anything. Account recovery belongs to the provider.
2. A principal is keyed by population, issuer and subject. Merchant and workforce principals also carry a synthetic, immutable person anchor that holds no personal data; several provider accounts with one anchor are one principal. Maker and checker are compared by principal identifier, never by user name, session or role. Nobody registers themselves: an invitation is the only way in.
3. The browser holds one cookie, `__Host-atlas_session`: `Secure`, `HttpOnly`, `SameSite=Lax`, `Path=/`, no `Domain`. Its value is 256 random bits, and only a SHA-256 verifier is stored. No token of the provider is kept after the sign-in callback. Nothing secret or personal is put in browser storage.
4. A request that changes state under the cookie needs `X-Atlas-CSRF-Token`. The token is bound to the session, held in the page's memory, and replaced when the session is. It is never an input to authorization.
5. The API answers a browser on another origin only when that origin is on its exact, configured list: `Vary: Origin`, credentials and the CSRF header for those origins alone, the same headers on preflight, success and error, and never a wildcard.
6. Session limits, idle and absolute: customer 30 minutes and 12 hours; merchant 20 minutes and 8 hours; workforce 10 minutes and 1 hour. Validation of the provider's token allows 60 seconds of clock skew, which never lengthens a session. An acceptance-only session ends 15 minutes after it starts.
7. A session is replaced, with no grace for the old one, at sign-in, step-up, switch of organization and acceptance of an invitation. A change of a member's role, or the end of a membership, ends that member's sessions in the organization.
8. A principal has at most ten live sessions. Starting an eleventh ends the one seen least recently, in the same transaction, and audits it.
9. Every row that belongs to a tenant carries the tenant's identifier, and every query for it names the tenant. Reference data that is the same for everyone is the exception, and so is the ledger (5.6).
10. Authorization is decided inside the use case, from PostgreSQL, on every request, with no cache. What is not allowed by a rule is refused. A resource of another tenant and a resource that does not exist are refused in the same way. Filtering happens before counts, cursors and ordering.
11. No change commits under an authority that was revoked before it. Inside a transaction, the check that allows an action takes an advisory lock on the grant, shared, and whatever changes or ends the grant takes it exclusive. It is not a share lock on the granting row: on PostgreSQL 18.4 a stream of those kept an update of the row waiting until it timed out, so a busy API key could have delayed its own revocation.
12. **D-10** Assurance has two levels. A step-up is a fresh sign-in with a second factor, recorded for one permission and good for five minutes. Workforce always signs in with a second factor.
13. When the provider is down: no new sign-in and no new step-up; no session lives longer than its limits; reads continue until those limits; an action that needs a step-up it does not already have is refused.
14. An organization's name is for display. Authorization uses its identifier. A name is normalised with NFKC and case folding, and one whose UTS #39 skeleton equals an existing name's is refused.
15. An invitation's token is 256 random bits, stored as a SHA-256 verifier, good for 72 hours and for one use. It can give only a role the inviter may delegate. Signing in to accept needs `email_verified=true` from the provider. The email is compared with its local part exactly as written and its domain in lower case; it is never stored in a form that can be read back, is never the key of an account, and never merges two principals. `GET /v1/me` for an acceptance-only session shows neither the invitation nor the email.
16. Sign-in, callback and error answers do not reveal whether an account, an invitation or an organization exists.
17. An approval binds the exact typed payload it was asked for, expires after 24 hours, and is executed by an explicit request. Who may decide is evaluated when the decision is made and again when it is executed. Execution checks maker and checker, permission, step-up, the target's version and the payload again, in the transaction that makes the change.
18. An API key is sent as `Authorization: AtlasKey <key-id>.<secret>`. The secret is 256 random bits, shown once, and stored as a SHA-256 verifier; a repeated request gets the metadata and never the secret. A key belongs to one environment and one tenant. It expires after 90 days unless asked otherwise, and after 365 at most. A rotated key's old secret works for ten more minutes. A revocation takes effect at once.
19. Every privileged change and its audit record commit in one transaction. A refused command stores its refusal before it answers. A refused read is still refused when recording it fails, and the failure is logged.
20. Audit records are confidential, are read under a permission of their own, and are never deleted. Ending a session that is already ended succeeds and is still audited.
21. **D-29** A wallet is frozen at once by one workforce member who holds the permission, gives a reason and has a fresh step-up; it is unfrozen only through an approval, decided by a second person. Freezing gets an operation of its own in the contract. Unfreezing is a typed approval target and gets none.
22. **D-30** A dispute about a transfer and a request to reverse one each get the operation the PRD names: `POST /v1/transfers/{id}/disputes` and `POST /v1/operations/transfers/{id}/reversal-requests`. Both are added to the contract first, in P6. A dispute opens a case and moves no money. A reversal request is decided by a second person and never forces a balance below zero.

## 7. HTTP and the web app

1. **D-12** There is no `class` under `apps/web/src`, without exception. An error from the API is a plain `Error` given its fields by one function and recognised by one guard. A render failure is caught at the root, which empties the cache and shows the failure page.
2. The browser enforces nothing. It never decides authorization, never computes a balance, and never repeats a command by itself except the one logout the plan names.
3. **D-13** Browser journeys run in Playwright driven by Bun. If its spike fails, they run in chromedp in a Go module of their own.
4. The web app uses Bun for everything: packages, tests, bundling and serving. Inside a script, `node` is Bun (`bunfig.toml`). There is one lockfile per manifest.
5. Generated API types are never edited by hand, and no schema is written out a second time beside them.
6. A response that carries a one-time secret is stored for replay without the secret.

## 8. Events and the outbox

1. A change and its outbox message commit in one transaction. The worker hands each message to its handler at least once; a handler's effect is keyed by the message identifier, so a repeat changes nothing. "Exactly once" is never claimed.
2. The outbox is a table in PostgreSQL, is restored with it, and has no broker behind it (3.2). A processed message is kept for seven days.
3. A message carries the request identifier, the correlation identifier and the W3C trace context of the request that caused it. The worker gives them to the handler, so its log lines and spans belong to that request.
4. An event arrives with its first consumer. Its payload is the versioned schema in `asyncapi.yaml`, exactly. No event is published for something nobody reads.
5. Handing messages to a handler again is a named, scoped, authorized and audited action, never an edit of the table.
6. The first handler brings the queue's metrics with it: how long a message waited, and how each attempt ended.

## 9. Providers and the simulator

1. Every external provider is a simulator. It is deterministic: a seed chooses the scenario, so every failure can be run again.
2. Besides the scenarios the plan lists for P4, the simulator can answer with a malformed or oversized body, a reused or mismatched reference, a rate limit and a long outage. A scenario records what it was sent, its virtual time, the provider state it expects and the settlement lines it produces.
3. The simulator runs only outside production and is labelled as a simulator wherever it shows.
4. A provider's outcome is never produced by editing the database.
5. In P4 the worker asks the provider for outcomes; there is no inbound callback. If one is ever built, it is signed, checked for replay, and treated as a claim to verify, not as an outcome.
6. No card number is accepted, stored, logged or shown, real or test. A payment screen uses a token the simulator made. Fixtures, logs and screenshots use values nobody could take for real ones.
7. **D-25** A beneficiary's bank account number is encrypted before it is stored, with AES-256-GCM from Go's standard library, and is shown only as a mask of its last four digits. The keys come from the process's configuration as a numbered set; each stored value names the key that sealed it, so an old value stays readable after a new key takes over, and re-sealing under the newest key is a tested command. The number never reaches a log, an error, an event or an audit record. Only the worker's submission to the provider reads it back.
8. **D-27** A new beneficiary can be paid 24 hours after it was saved, and not before.
9. **D-42** When a provider says it does not know a payout, Atlas sends it again under the same key only within 24 hours of the first send, the time a real provider promises to remember a key. After that it only asks, the payout stays unknown until an answer or a settlement file ends it, and a case opens.
10. **D-43** After a database is restored, creating a payout is refused until the provider's settlement evidence for the lost interval has been imported and an operator, with a second person, lifts the pause. A line with no payout is an exception for a person. The write-up still states what was lost.
11. **D-48** Registering a settlement file needs a fresh step-up. Each process has its own object-store key with only the rights it needs. A provider answer that contradicts a payout already ended opens a case of priority critical.
12. **D-50** The object store of the local and test stacks is Garage, run unmodified as a service of its own. The owner approved these downloads for when their slices start: the image `docker.io/dxflrs/garage` v2.6.0, the AWS SDK for Go v2 modules the S3 client needs, `codeberg.org/go-pdf/fpdf` v0.12.0, and one openly licensed font.

## 10. Operations and release

1. The local stack is PostgreSQL, Redis, the OpenTelemetry collector and Keycloak, in containers that run as non-root and publish ports on the loopback address only. The API, the worker and the web server run as plain processes. The three realms (customer, merchant, workforce) are separate and synthetic. Nothing chosen for the local stack chooses anything for production.
2. Nothing of Keycloak's own vocabulary reaches a module's API or the contract.
3. The API and the worker hold no migration credentials and never change the schema. Migrations are ordered SQL files, applied by `dbctl` under the migration role, each recorded with its SHA-256.
4. Recovery is proven by restoring: a base backup and the write-ahead log, restored to a point in time into a second server, then verified. A logical dump alone is not proof. A restore never targets the database in use. Local volumes and backups are not encrypted; encryption at rest is a production concern this project does not claim.
5. CI runs on GitHub Actions and the release registry is GHCR. Moving either is a decision on this page.
6. Every action in a workflow is pinned to a full commit SHA. Every base image is pinned by tag and digest. A workflow asks for the fewest permissions it can work with. A pull request from a fork gets no write token, no OIDC token and no attestation.
7. A release image is tagged with the full source revision and pushed once. It is scanned, then signed and attested, by digest, with GitHub's OIDC identity and no long-lived key. Verification checks the repository, the workflow and the issuer. An image that is not signed and attested is not a release, and a released digest is never rewritten.
8. Nothing secret or personal reaches a log, an error, an event or browser storage. A PostgreSQL message never reaches a log or a client.
9. An alert that pages someone has a receiver that is tested and a runbook. None exists yet, and none is claimed.
10. **D-51** Atlas stays on PostgreSQL 18 until P7 is done. A move to 19 is a deliberate step afterwards, with the full run. Dependabot does not propose a new major version of PostgreSQL. The tag `archive/process-v1` was deleted; the earlier process documents are gone.

## 11. Not decided

Each of these is the owner's, and nothing waits on it today. The plan names where it comes up.

- Whether signing out also ends the session at the identity provider.
- How an organization gains a `merchant_security_admin` after it was created. No operation gives that role, and an approval cannot (3.5). An organization cannot lose its last one, because the rule of 3.5 keeps the last holder, but one that wants a second has no way to get one yet.
