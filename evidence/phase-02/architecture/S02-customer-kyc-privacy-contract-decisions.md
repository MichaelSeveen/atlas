# P02-S02 Customer, KYC, privacy, and restriction contract-decision evidence

## Evidence identity

- **Evidence ID:** `EVD-P02-S02-CONTRACT`
- **Phase/slice:** `PHASE-02_CUSTOMER_KYC_PRIVACY` / `P02-S02`
- **Observed date:** 2026-08-09
- **Source identity:** `UNCOMMITTED_WORKTREE(base=0fc2848516a03151bb0fc96da653be5655d74a6b)`
- **Source tree before this slice:** `dcf59dae626f722e786906f4f6445d40a161504e`
- **Environment:** Windows host, PowerShell 7, Go 1.25.12, Bun 1.3.0; no live stack, Customer database, provider input, worker job, application object, or browser product flow
- **Seed/time:** no runtime seed; canonical decision and deterministic structural checks only
- **Decision:** ADR 0017

## What the P02-S01 blockers were

The blockers were unresolved design decisions, not unavailable infrastructure:

- Customer principal/tenant cardinality blocked every Customer authorization query.
- A single `Restricted` lifecycle state conflicted with independent overlapping restrictions.
- KYC transitions lacked owners, terminal/race behavior, immutable late evidence, and resubmission rules.
- Profile PATCH lacked a field allowlist, ETag, idempotency, normalization, and correction history.
- Contact change named only initiation, not possession verification, cancellation, delayed activation, or session/action invalidation.
- The required signed provider callback had no path, exact signed bytes, algorithm/key identity, replay ledger, or binding rules.
- Evidence metadata/object controls, reviewer permissions, note safety, tier/future-consumer semantics, notice applicability, preferences, privacy registers, retention topology, data-right ownership, restriction approvals, Audit tamper evidence, encryption/search, event scope, telemetry, and workforce discovery were all unspecified.

Implementing any of those surfaces first would have invented product/security/privacy semantics outside the canonical source hierarchy. P02-S02 resolves all twenty-four decisions in ADR 0017 and the machine-readable policy before state or handlers.

## Expected result

- Ratify `P02-D01..P02-D24` with ownership, state, authorization, field, purpose, assurance, idempotency, concurrency, before/after-commit, provider ambiguity, privacy, encryption, Audit, recovery, telemetry, and rollback rules.
- Add every canonical Phase 02 operation plus only the minimum support operations needed to make the flow complete.
- Keep every cookie mutation CSRF protected; every retryable mutation idempotent; every versioned mutation preconditioned.
- Use exact-raw-body Ed25519 KYC callbacks with timestamp/event/key headers, durable digest replay, binding checks, and quarantine.
- Keep profile updates mass-assignment resistant and KYC evidence synthetic/minimal.
- Keep all future financial facets reserved deny and add no financial runtime.
- Keep AsyncAPI unchanged, publish no Customer/KYC/privacy event, and leave the worker/simulator inert.
- Preserve the Phase 01 runtime step-up allowlist until an owning implementation slice adds each ratified action together with handler/tests.
- Regenerate TypeScript shapes from canonical OpenAPI without adding a product UI.
- Keep all 26 Phase 02 traceability rows `Planned`.

## Observed result

PASS at contract/decision depth.

- ADR 0017 and `customer-kyc-privacy-policy.json` close all 24 decisions with deny-by-default PostgreSQL authority and the exact synthetic-only limitation.
- OpenAPI 3.1.1 adds 20 Phase 02 path items and 22 operations: the original twelve operations plus Customer bootstrap, contact verify/activate/cancel, KYC list/work queue, provider callback, historical notice, preference read/PATCH, and retention dry-run create/status. These additions are contract shapes only.
- Profile, contact, KYC, privacy, retention, and restriction request/response objects are closed. `UpdateCustomerProfileRequest` exposes only display name, date of birth, and residential address. Contact verification is write-only. KYC submission exposes no document, biometric, card, or bank-credential field.
- Provider callbacks use Ed25519 over the timestamp, event ID, and exact raw body. The policy fixes a five-minute timestamp window, 32 KiB body limit, raw SHA-256 digest replay, exact binding fields, identical-replay `202`, altered-digest `409`, and atomic quarantine/transition-attempt/Audit behavior.
- Lifecycle and restriction state are separate. Independent restrictions compose by set union; direct actions may only tighten, while weakening/removal uses a typed approval.
- All currency, balance-ceiling, transfer-limit, beneficiary, and merchant-access facets remain empty or `reserved-deny`. No financial package, migration, route handler, role, or behavior is added.
- Retention is dry-run only and contractually rejects deletion mode. Its later PostgreSQL worker polling remains an S08 trigger and is absent here.
- AsyncAPI is unchanged. The event catalogue now says its Customer/data-right entries are future inventory, not publication authority.
- The current Phase 01 step-up action catalogue/runtime remains unchanged and continues to reserve Customer contact/restriction actions. ADR 0017 requires future owning slices to add actions and handler support atomically.
- Bun regenerated immutable TypeScript shapes from the canonical OpenAPI. No React product page or browser authority is added.
- All 26 traceability rows remain `Planned`; contract closure is not runtime verification.

## Reproduction and observed commands

```text
go run ./cmd/contractctl lint docs/atlas-prd/03-contracts/openapi.yaml docs/atlas-prd/03-contracts/asyncapi.yaml
PASS: canonical contracts parse, use exact versions, and resolve internal references

go test ./tests/contract -count=1
PASS: Phase 02 surface, closed schemas, security headers, callback, all 24 decisions, no event/action activation, error catalogue, and Planned traceability

pwsh -NoProfile -File ./scripts/test-p02-s02-contract-canary.ps1
PASS: missing callback, mass assignment, allow-by-default, retention deletion, and premature financial capability rejected

bun run check:api
PASS: generated immutable TypeScript shapes match canonical OpenAPI

pwsh -NoProfile -File ./scripts/verify-p01.ps1
PASS: cumulative Phase 01 Go/Bun/contracts/migrations/evidence/closure regression remains green

go build ./cmd/api ./cmd/worker ./cmd/simulator
PASS

.tmp/s07-tools/bin/gitleaks.exe dir . --no-banner --redact --exit-code 1
PASS: no leaks found
```

The cumulative focused command is:

```text
pwsh -NoProfile -File ./scripts/verify-p02-s02.ps1
```

It also runs canonical-manifest, architecture, compatibility, inherited P02-S01 evidence, source-bound P02-S02 catalogue, runtime-absence, AsyncAPI-absence, and generated-client checks.

## Requirements, threats, risks, and ownership

- **Requirements specified, not satisfied:** `CUS-001..005`, `CUS-030..033`, `KYC-001..008`, `PRV-010..014`, `PRV-020..023`.
- **Principal threats routed:** `THR-005`, `THR-009`, `THR-012`, `THR-022`, `THR-026..028`, `THR-037`, `THR-041`, `THR-043`, `THR-045`, `THR-050`, `THR-055..057`, `THR-060`.
- **Principal risks routed:** `RSK-005..007`, `RSK-009`, `RSK-014..015`, `RSK-017`, `RSK-022`, `RSK-024..025`, `RSK-027..032`.
- **Owners:** Customer owns product aggregates; Identity owns principal/session/step-up truth; Operations owns typed approvals; Audit owns atomic facts/checkpoints; Provider owns only the future deterministic simulator boundary; Privacy/Data/Security own registers, retention, fields, keys, and object rules; API/frontend compose transports and presentation only.

## Sanitization

This report contains only public repository paths, stable IDs, contract route names, closed synthetic scenario/state/reason vocabularies, source/tree hashes, structural counts, and public cryptographic protocol descriptions. It contains no credential, cookie, CSRF token, session, personal data, identity document, biometric, PAN, bank credential, contact value, review note, private endpoint, database row, provider payload, signature/key material, or object URL.

## Limitations and revalidation

- No Customer/KYC/privacy table, migration, seed, database role, repository, domain aggregate, handler, IdP action, provider input/callback execution, replay ledger, worker job, object, key, metric, alert, runbook exercise, or product UI exists.
- OpenAPI examples, generated shapes, policies, ADRs, and contract tests are not runtime evidence.
- The signed Audit checkpoint is a bounded portfolio design, not independent external witnessing.
- No real provider/data, production key/object/alert provider, legal conclusion, Nigerian compliance, license, certification, security/privacy guarantee, availability, scale, or production readiness is claimed.
- Independent human review remains unavailable under ADR 0012 and is not claimed.
- Revalidate on every ADR/policy/OpenAPI/AsyncAPI/action/traceability change, before P02-S03, and no later than 2026-11-09 if the slice remains uncommitted.

The public evidence boundary remains exactly:

> Atlas is a synthetic portfolio environment. Its controls are mapped to recognized standards and Nigerian regulatory themes for educational demonstration. It is not licensed, certified, audited, or suitable for real funds or real identity data.
