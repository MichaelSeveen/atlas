# ADR 0017 — Phase 02 Customer, KYC, privacy, and restriction contracts are synthetic, stateful, and fail closed

- **Status:** Accepted
- **Date:** 2026-08-09
- **Owners:** Customer, identity, risk, privacy, security, data, platform, reliability, operations, audit, API, provider-simulation, and frontend owners
- **Related requirements:** `CUS-001..005`, `CUS-030..033`, `KYC-001..008`, `PRV-010..014`, `PRV-020..023`
- **Related threats:** `THR-005`, `THR-009`, `THR-012`, `THR-022`, `THR-026..028`, `THR-037`, `THR-041`, `THR-043`, `THR-045`, `THR-050`, `THR-055..057`, `THR-060`
- **Related risks:** `RSK-005..007`, `RSK-009`, `RSK-014..015`, `RSK-017`, `RSK-022`, `RSK-024..025`, `RSK-027..032`
- **Supersedes/superseded by:** Specializes ADRs 0001, 0002, 0004, 0007, 0008, 0012, 0013, and 0014 for Phase 02. It does not select production identity, KYC, key-management, object-storage, deployment, broker, or alert providers.

## Context

Phase 02 names 26 requirements and twelve initial operations, but it did not settle Customer-to-principal cardinality, lifecycle versus restriction state, KYC transitions, strict profile mutation, contact verification/activation, callback signing and replay, evidence minimisation, reviewer permissions, privacy version evidence, retention topology, restriction approval, tamper evidence, encryption/search, event scope, or workforce discovery.

Those omissions were implementation blockers: a schema or handler could not infer the missing authority and failure semantics without inventing product behavior. They were not infrastructure outages. P02-S02 closes `P02-D01..P02-D24` as contract and decision evidence only. All 26 runtime requirements remain `Planned` until later owning slices produce executable evidence.

The machine-readable authority for the detailed closed vocabularies and parameters is `03-contracts/customer-kyc-privacy-policy.json`. OpenAPI owns HTTP shapes. If either conflicts with this ADR, implementation stops and the canonical sources are reconciled before code changes.

## Decision

### Ownership, identity, tenancy, and lifecycle (`P02-D01`, `P02-D02`)

Customer owns profiles, contact points and change history, KYC cases/submissions/decisions/evidence metadata, notice evidence, optional preferences, restrictions, capability projections, and retention dry-run records. Identity continues to own principals, customer authentication, sessions, assurance, step-up, revocation, and authorization versions. Operations owns typed approvals; Audit owns immutable facts and integrity checkpoints; Provider owns only the deterministic synthetic adapter; API composes HTTP/BFF transport.

Exactly one Customer aggregate may link to one immutable Phase 01 customer principal and one immutable tenant. Only authenticated customer self-service may bootstrap it through an idempotent `POST /v1/customers`; workforce creation and open registration are forbidden. Authorization always evaluates the principal, tenant, object, action, field, purpose, assurance, and coherent resource/authorization versions. Cross-tenant or concealed resources use the existing not-found-or-concealed policy.

Lifecycle is stored separately from restrictions: `pending_profile`, `pending_verification`, `active`, `verification_failed`, `closing`, and `closed`. “Restricted” is a derived overlay from independent active restrictions, never a mutable lifecycle flag. Closing and closed transitions remain reserved to Phase 11 because the prerequisites for financial linkage, holds, reviews, and data rights do not exist in Phase 02.

### Profile, normalization, and contact security (`P02-D04..P02-D07`)

Profile PATCH is an explicit partial JSON resource. Only display name, date of birth, and residential address are writable. Unknown fields, duplicate keys, empty patches, and attempts to set principal, tenant, lifecycle, KYC, restriction, or version fields are rejected. `If-Match` and `Idempotency-Key` are mandatory. Corrections append before/after field digests and normalization version; they never rewrite prior facts belonging to later financial domains.

Display forms are preserved separately from comparison forms. Version 1 uses field-specific Unicode NFKC, default case folding where defined, normalized whitespace, IDNA2008 domains, E.164 phone numbers, and ISO dates. Lookup and duplicate comparison use purpose/version-bound HMAC-SHA-256 tokens, never deterministic ciphertext or raw normalized values. A possible duplicate creates review evidence and never auto-merges Customers. Normalizer changes use a new version, dual reads/tokens, and controlled reindexing without history rewrite.

Contact change is a durable request → verify → cooling-off → activate flow with cancellation and expiry. Verification codes exist only in a synthetic out-of-band fixture, are write-only, store only SHA-256 verifiers, and never appear in responses, logs, traces, evidence, or events. Initiation and activation require a fresh action-bound `customer.contact.change` step-up. Verification begins a fixed 24-hour cooling-off interval. Activation atomically changes the contact version, increments Identity authorization versions, revokes every customer session including the caller, and writes Audit; the response is `204` and the customer must authenticate again. A future high-risk command must re-read the contact/restriction/session policy version at commit. Concealed conflict/ownership outcomes retain the same bounded status shape and timing.

The Phase 01 step-up runtime allowlist remains unchanged in P02-S02. The new action names are ratified but unavailable until P02-S04 adds handler, policy, and tests together. Contract closure must not silently activate an existing endpoint.

### KYC cases, provider simulation, callback, and evidence (`P02-D03`, `P02-D08..P02-D11`)

A customer may have multiple immutable KYC cases but at most one nonterminal case. Absence represents `not_started`; stored states are `collecting`, `submitted`, `provider_pending`, `review_required`, `approved`, `rejected`, and `expired`. Terminal cases do not regress. Submission attempts, provider outcomes, manual decisions, and invalid or late transition attempts are immutable records. Optimistic case versioning and a strong ETag prevent lost updates.

Provider approval may approve directly when no review signal exists. Provider rejection, duplicate, or review outcomes enter `review_required`; Atlas does not make an automatic final adverse decision. A manual outcome is a new decision, not an override update. A contradictory authenticated callback after a terminal decision is recorded as stale/invalid evidence and cannot change state.

The only KYC provider is a deterministic synthetic simulator with the seven named scenarios in the policy, injected virtual time, and a request fingerprint. Scenario selection is protected fixture state or a test-only header rejected outside an explicitly synthetic environment. No real-provider network call or real identity data is allowed.

`POST /v1/provider-callbacks/kyc` is authenticated with Ed25519. The signature is base64url without padding over the exact bytes:

```text
UTF8("atlas-kyc-v1\n" + timestamp + "\n" + event_id + "\n") || exact_raw_body
```

Timestamp is exact UTC RFC 3339 and may differ from server time by no more than five minutes. Key lookup binds provider alias and active key ID. Unknown, retired, malformed, oversized, or invalidly signed input is denied before semantic mutation. The replay ledger key is provider alias plus event ID and stores the exact raw-body SHA-256 digest. Identical replay returns the durable `202` result without another transition; the same ID with a different digest returns `409`, quarantines evidence, and applies no transition. Provider reference, customer, case, submission, and request fingerprint must all match. Ledger, transition attempt, and Audit commit atomically.

KYC evidence is metadata-first. Submitted allowed fields are hashed with SHA-256 over RFC 8785 canonical JSON. Optional application objects exist only for named review/duplicate synthetic scenarios, allow JSON or UTF-8 plain text up to 64 KiB, are content-addressed, and have checksum, content type, size, retention class, and access logs. Raw identity images, biometric templates, card data, bank credentials, public access, presigned URLs, and a Phase 02 download API are forbidden.

### Review authorization, tiers, and restrictions (`P02-D12`, `P02-D13`, `P02-D19`)

Customer self-service receives only self projections. Support may read masked profile/contact and safe KYC status for `customer_support`; it cannot see evidence metadata, unrestricted notes, provider payloads, or decide. A Risk analyst using the separate workforce identity may read masked cases/evidence metadata and decide for `kyc_review` only with fresh phishing-resistant assurance, exact reason/factor vocabularies, commit-time permission/version recheck, and atomic Audit. KYC decisions do not require maker-checker; a restriction weakening/removal does.

Review notes are bounded plain text. The server detects forbidden KYC/secret/payment content, rejects or stores a redacted form with an immutable detector fact, never emits the note into telemetry/events, escapes it in HTML, and neutralizes it in CSV. Role names alone never grant a field.

The versioned KYC tier vocabulary is `tier_0`, `tier_1`, and `tier_2`, mapped to the synthetic assurance levels in the policy. All currency, balance-ceiling, transfer-limit, beneficiary, and merchant-access facets are present only as `reserved-deny` future-consumer facts in Phase 02. Empty currencies and deny values are intentional. No wallet, balance, hold, journal, transfer, beneficiary, payout, refund, payment, or settlement behavior is created. Unknown or stale facts deny. Expiry/downgrade records a new decision and applies `kyc_refresh_required`; it never deletes or silently changes money.

Restrictions are independent immutable rows with append-only transitions. Active effects compose by set union; the most restrictive result wins, and removing one row always recomputes from all others. Types, scopes, sources, states, and reason codes are closed in the policy. Add or strictly tighten may execute for an authorized Risk analyst with fresh step-up, expected policy version, idempotency, and Audit. Remove or weaken creates the typed `customer.restriction.change.v1` maker-checker approval and reauthorizes both policy and target at execution. The request never accepts arbitrary action JSON.

### Notices, preferences, privacy governance, and data rights (`P02-D14..P02-D18`)

Privacy notice and terms are distinct immutable document types with version, digest, locale, channel, population, effective time, and applicability. `GET /v1/privacy/notices/current` selects the exact applicable current version and historical versions remain readable by ID. Evidence distinguishes `presented` from `accepted`. Acknowledgement validates applicability at server time; a stale tab receives `409` and the current version must be presented.

Mandatory processing is never switched by optional consent. Optional communications preferences are a versioned self resource with independent product-updates, research, and partner-marketing choices per email, SMS, and push channel, all default false. PATCH requires ETag and idempotency. Withdrawal changes the projection but preserves append-only history. An external messaging provider is never preference authority.

Phase 02 will add repository-owned field inventory, RoPA, retention, processor, transfer, DPIA-review, breach-response-placeholder, and claims-ledger artifacts with schema parity. They remain technical/governance placeholders, not legal conclusions. Every public artifact must preserve this exact boundary:

> Atlas is a synthetic portfolio environment. Its controls are mapped to recognized standards and Nigerian regulatory themes for educational demonstration. It is not licensed, certified, audited, or suitable for real funds or real identity data.

Phase 02 stores correction history, classification, retention, export behavior, and typed pseudonymous linkage needed by future rights. Phase 11 exclusively owns data-right request transport, export packages, deletion execution, and account closure. No duplicate Phase 02 request/export/deletion API is allowed.

Retention uses a durable PostgreSQL job that a future worker polls with leases. The worker introduces no broker, event, or outbox. It is dry-run only: deletion mode is absent and rejected. Snapshot time, policy version, source revision, stable ordering, and RFC 8785 manifest SHA-256 make repeated runs deterministic. Crash/restart reuses durable attempts and commits one manifest. Financial and Audit facts retain a typed pseudonymous subject anchor; a dry run cannot modify them. Activating the first worker job in P02-S08 triggers ADR 0013 `FND-042` revalidation in that change.

### Audit integrity, encryption, objects, and events (`P02-D20..P02-D22`)

Every privileged or sensitive mutation uses the synchronous Audit application service in the caller’s PostgreSQL transaction. Audit outage rolls the mutation back and returns safe unavailability. Safe canonical record content includes the preceding hash, producing a SHA-256 chain partitioned by UTC day and tenant/global scope. A separate worker identity, unavailable to API/domain database roles, signs daily partition head/count/date checkpoints with Ed25519. Continuous checkpoint dates and sequence are monitored. This is bounded portfolio tamper evidence, not an independently operated external transparency log; that limitation must remain visible.

Sensitive field protection uses standard-library/vetted AES-256-GCM envelope encryption, a random data key per record, purpose/version-bound wrapping keys, and associated data binding schema/table/field/record/tenant/key version. Search uses a distinct purpose/version-bound HMAC-SHA-256 key. Ciphertext, wrapped key, and lookup token are separate. Rotation is versioned dual-read/dual-token with controlled backfill. Key outage denies read/write; plaintext fallback is forbidden. Local keys are synthetic environment secrets and are not source controlled. No production key provider is selected.

Objects use a provider-neutral application interface, local/reference MinIO only, server-side encryption, application SHA-256 verification, content-addressed no-overwrite keys, mandatory retention metadata, and application-service access only. First application object requires key-unavailability and backup/restore proof. This ADR does not claim MinIO object lock or production immutability.

Phase 02 publishes no domain event and changes no AsyncAPI channel. The event-catalogue entries `customer.restriction.changed.v1` and `data_rights.request.status_changed.v1` are future planning inventory, not published contracts. The first producer/consumer/outbox must receive a separate contract decision and satisfy at-least-once duplicate, ordering, replay, lag, quarantine, trace, and restore obligations. Retention polling is a PostgreSQL job, not an event.

### HTTP, telemetry, and frontend (`P02-D23`, `P02-D24`)

OpenAPI ratifies the initial Phase 02 operations plus the minimum support operations needed for Customer bootstrap, contact completion/cancel, KYC discovery, provider callback, historical notice reads, preferences, and retention dry-run status. All cookie mutations declare CSRF; retryable mutations declare idempotency; version-sensitive mutations declare `If-Match` or an exact expected policy version; sensitive reads declare closed purpose and no-store behavior. Provider callback security is separate from browser sessions.

P02-S02 may regenerate OpenAPI TypeScript shapes, but it adds no handler, database table, provider input, worker job, application object, product page, or runtime telemetry. The shared React/Bun app later uses separate customer onboarding/privacy/security routes and workforce KYC/restriction routes. Browser checks remain presentation only, review notes render as text, and impersonation is forbidden.

Telemetry uses only the closed, low-cardinality state/scenario/outcome/reason/role/operation dimensions. Customer, case, evidence, provider reference, contact, name, address, and note values are prohibited labels. P02-S02 records planned metric/runbook catalogues but claims neither emitted signals nor deployed alert routing.

## Alternatives rejected

- A stored `restricted` boolean or one restriction row.
- More than one Customer for a principal without a future superseding product decision.
- JSON Merge Patch, arbitrary JSON approval payloads, or writable KYC/restriction fields.
- Updating historical KYC/provider/manual decisions in place.
- Automatic customer merging or automatic final provider rejection.
- HMAC callback signing with a shared API secret when asymmetric verification is available.
- Parsed/re-serialized callback signing, unsigned scenario headers, and in-memory replay truth.
- Real documents, biometrics, presigned evidence URLs, or unrestricted review notes.
- Optional consent as the basis switch for mandatory processing.
- Retention deletion in Phase 02, duplicate data-right transport, or direct database status edits.
- Kafka, a new broker stream, event sourcing, an outbox without a consumer, or events for architecture decoration.
- Deterministic encryption for searchable fields, plaintext fallback, or source-controlled keys.
- Activating new step-up actions merely by changing OpenAPI before the runtime allowlist exists.

## Consequences and residual risk

- Later slices have explicit authority, version, idempotency, race, before/after-commit, provider-ambiguity, privacy, and failure contracts.
- Contact activation deliberately ends the current session; usability is traded for takeover resistance.
- The 24-hour cooling-off interval is a portfolio policy choice and must be reconsidered with product/risk evidence before real use.
- Ed25519 callback and Audit checkpoint keys need rotation, restore, and compromise procedures before activation.
- Lookup tokens expose equality under key compromise; access, separation, and rotation tests remain mandatory.
- Signed hash chains detect bounded classes of tampering but are not independent external witnessing.
- Legal/privacy artifacts and synthetic KYC behavior do not establish Nigerian compliance, provider adequacy, or production fitness.
- Contract shapes are not runtime proof. All Phase 02 traceability rows remain `Planned` after P02-S02.

## Failure, migration, rollback, and reconsideration

This decision adds no product state. Before any consumer ships, defects are corrected in the canonical policy/OpenAPI/ADR and the generated client is regenerated. After a consumer ships, additive compatible correction is preferred; incompatible semantics require a versioned surface and a superseding ADR.

Once runtime state exists, migrations are forward-only and histories, Audit chains, provider ledgers, and restriction transitions are preserved. Rollback must never re-enable a stale session, delete another restriction, accept an unsigned/replayed callback, expose plaintext, or switch retention to deletion. Key or Audit failure denies affected operations.

Reconsider cardinality only with a concrete multi-product use case; callback format only with a provider protocol and security review; retention topology only with measured job/runtime need; and events only with a named consumer. Real providers, data, managed credentials, or deployment require ADR 0012 independent review and a new decision.

## Verification

- `go run ./cmd/contractctl lint docs/atlas-prd/03-contracts/openapi.yaml docs/atlas-prd/03-contracts/asyncapi.yaml`
- `go test ./tests/contract -count=1`
- `go test ./internal/architecture -count=1`
- `pwsh -NoProfile -File ./scripts/test-p02-s02-contract-canary.ps1`
- `pwsh -NoProfile -File ./scripts/verify-p02-s02.ps1`

The evidence report must bind source and artifact digests, preserve the exact synthetic-only disclaimer, prove AsyncAPI and runtime remain unchanged, show mutation canaries, and explicitly state that no Phase 02 runtime requirement is completed.
