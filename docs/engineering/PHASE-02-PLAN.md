# Phase 02 customer, KYC, and privacy audit and execution plan

## Status and scope

- **Current slice:** `P02-S01 — canonical audit, decision inventory, and execution planning`.
- **Audited source:** branch `codex/phase-01-plan`, commit `f28bac694d7dacd4ec3b23f69f258ee9da524a30`, tree `a5c16a2830854905600f0710a2bfb48b35a2a7b6`, inspected on 2026-08-09.
- **Remote posture at audit start:** upstream `origin/codex/phase-01-plan`; `HEAD...@{u}` was one commit ahead and zero behind; `origin/main` pointed at the audited commit; the worktree was clean.
- **Predecessor proof:** Phase 01 implementation closure `067a31607dc173f02cb628db1f380f88ab2d411f` (tree `e9f239cb9f27b1b5b291b8f3fa48b220af451130`) and evidence binding `ea901dba10821ef8ce9ff3b8f04a34f908d6261a` (tree `6f5246ae97da794985ca85674bf5c70eb7cc4a49`) are ancestors of the audited source.
- **P02-S01 result:** planning and audit evidence only. It implements no Customer, KYC, privacy, retention, restriction, event, job, object-storage, provider, wallet, balance, hold, journal, transfer, payout, beneficiary, refund, payment, or settlement behavior.
- **Requirement posture:** all 26 Phase 02 rows remain `Planned`. A plan, contract, file, route proposal, diagram, or evidence catalogue is not runtime proof.
- **Next safe slice:** `P02-S02`, limited to canonical decision and contract closure. No schema, handler, provider simulator input, worker job, browser product flow, or financial behavior may leapfrog it.

The public evidence boundary remains exactly:

> Atlas is a synthetic portfolio environment. Its controls are mapped to recognized standards and Nigerian regulatory themes for educational demonstration. It is not licensed, certified, audited, or suitable for real funds or real identity data.

Independent human review, production readiness, Nigerian legal compliance, real-provider integration, security/privacy guarantees, scale, availability, and financial readiness are not claimed.

## Canonical basis and audit method

The source hierarchy is binding in this order. Existing code is evidence of current state, not authority to invent missing semantics.

| Priority | Source | Audit use and result |
|---:|---|---|
| 1 | `docs/atlas-prd/00-master/` | Product purpose, invariant, quality-gate, and dependency authority. Phase 02 depends on Phase 01 and precedes Phase 05. |
| 2 | `docs/atlas-prd/02-phases/PHASE-02_CUSTOMER_KYC_PRIVACY.md` | Defines the 26 requirements, 12 proposed HTTP operations, two high-level state models, 15 skipped tests, and acceptance journey. It leaves the decisions below unresolved. |
| 3 | `docs/atlas-prd/01-architecture/` and accepted ADRs 0001–0016 | Customer owns profile/contact/KYC/consent/restrictions; PostgreSQL is authoritative; browser checks never authorize; real data/providers and custom cryptography are forbidden; event/job/object-state triggers are fail-closed. |
| 4 | `docs/atlas-prd/03-contracts/openapi.yaml` | Canonical HTTP contract has 56 paths and 67 operations at the audited revision. All 12 proposed Phase 02 operations across 11 paths are absent. |
| 5 | `docs/atlas-prd/03-contracts/asyncapi.yaml` and `EVENT_CATALOG.md` | AsyncAPI remains 9 channels/17 messages with no Customer/KYC/privacy channel. The event catalogue nevertheless lists future `customer.restriction.changed.v1` and `data_rights.request.status_changed.v1` facts; this mismatch is a decision gap, not authorization to publish either. |
| 6 | `docs/atlas-prd/06-governance/REQUIREMENTS_TRACEABILITY.csv` | Exactly 26 Phase 02 rows exist and every row is `Planned`. No row is changed by P02-S01. |
| 7 | threat, risk, control, testing, privacy, DoD, and evidence governance | Supplies the threat/risk/test/claims obligations mapped below. The pack validation report is structural historical evidence and is not runtime proof. |
| 8 | repository implementation | Confirms no `internal/customer` implementation, Customer migration, KYC adapter, provider input, Customer route, privacy flow, restriction command, application object, Customer telemetry, or Customer runbook exists. |

Audit procedures were read-only until this plan was drafted: Git ancestry/divergence/status checks; exact Phase 02 CSV filtering; exact-path searches in OpenAPI, API route registration, AsyncAPI, and the event catalogue; module/migration/seed/web/runbook inventory; accepted-ADR and Phase 00 trigger review; and targeted threat, risk, control, adversarial-test, privacy, data-rights, and claims review.

## Audit result

### Current implementation inventory

- The API implements the three operational routes plus Phase 01 Identity, organization, approval, and merchant-credential routes. It implements none of the 11 proposed Phase 02 paths.
- PostgreSQL owns released Phase 01 Identity, Operations, and Audit state through migration 15. There is no Customer schema or Customer-owned table.
- The customer principal/session/tenant population exists only as Phase 01 identity authority. That does not define a Customer aggregate, profile, contact point, KYC case, notice acknowledgement, preference, restriction, or data-right record.
- The Phase 01 policy reserves `customer.contact.change` and `customer.restriction.remove` fail-closed. It does not authorize or specify either action.
- The worker and simulator are process-lifecycle shells with no input, queue, job, provider request, callback, or executable scenario.
- MinIO exists only as a local/reference dependency. The object-storage runbook expressly states that no application objects or retention controls exist.
- The web has customer/merchant/workforce identity shells and generated Phase 01 OpenAPI shapes. It has no onboarding, KYC, privacy, contact, evidence, or restriction product flow.
- Existing Audit persistence is caller-transaction append-only evidence for the implemented Phase 01 scope. Exact Customer event taxonomy, sensitive before/after references, retention, tamper-evidence, and Phase 02 read/reveal policy are unresolved.
- Redis is reconstructible rate-counter state only. It is not and must not become Customer, KYC, privacy, retention, restriction, or authorization truth.

### Requirement-by-requirement implementation audit

Every row below remains `Planned`. “Foundation fragment” means a predecessor control can be reused only after Phase 02 contracts and owning evidence close the new boundary.

| Requirement | Current repository fact | Missing decision/implementation | Earliest owning slice |
|---|---|---|---|
| `CUS-001` | Synthetic customer identity seeds and banners exist; no customer profile exists. | Customer creation/linkage, profile schema, synthetic-only validation, lifecycle, field encryption/masking, API and UI. | S02 decision; S03/S04 runtime |
| `CUS-002` | No contact-point resource or history exists. | Email/phone type, verification state, uniqueness/ownership, immutable history, masking and query contract. | S02; S03/S04 |
| `CUS-003` | `customer.contact.change` is reserved fail-closed; Phase 01 provides generic five-minute step-up mechanics. | Contact-change initiation, verification/completion/cancel/expiry transport, exact action binding, delay window, affected actions and commit-time re-evaluation. | S02; S04 |
| `CUS-004` | Organization-name normalization exists in Identity only; it is not customer-field policy. | Per-field normalization, display preservation, comparison tokens, migration/versioning and correction history. | S02; S03/S04 |
| `CUS-005` | Phase 01 has bounded account-enumeration controls; no contact/recovery flow exists. | Concealed response taxonomy, timing/rate limits, recovery ownership, takeover detection and session/action invalidation. | S02; S04 |
| `CUS-030` | No restriction aggregate exists; a future event name appears only in the event catalogue. | Closed vocabulary, scope/source/reason/effective/expiry/status/creator/review model and API semantics. | S02; S03/S09 |
| `CUS-031` | No composition function or restriction persistence exists. | Deterministic precedence/composition, independent removal, expiry/correction and property/model oracle. | S02; S09 |
| `CUS-032` | Phase 01 authorization can evaluate resource facts but has no Customer restriction fact. | Typed command-time evaluation contract, coherent-version read, future-consumer deny contract and race proof. | S02; S09 |
| `CUS-033` | Generic typed approvals exist for one Identity action only; no Customer action is registered. | Which changes require maker-checker, typed payload/version, execution-time reauthorization and atomic Audit semantics. | S02; S09 |
| `KYC-001` | ADR 0007 describes deterministic scenarios; the simulator is inert. | Executable KYC scenario contract, virtual time, request fingerprint, expected provider truth, access boundary and trigger revalidation. | S02; S06 |
| `KYC-002` | No KYC row or evidence metadata exists. | Provider-reference scope, field-hash algorithm/version, decision/reason/assurance vocabularies, timestamps, checksum and retention metadata. | S02; S03/S05 |
| `KYC-003` | Synthetic-only/no-real-data guards exist; no KYC ingestion surface exists. | Enforceable schema/content rejection, fixture/object scans, no document/biometric/PAN/bank-credential surface and evidence. | S02; S05–S07 |
| `KYC-004` | Phase 01 policy has no KYC tier or financial permission; financial modules are absent. | Ratified tier/capability facts and fail-closed future-consumer interface without implementing currencies, balances, transfers, beneficiaries, payouts, merchant access or holds. | S02; S09 policy only |
| `KYC-005` | Generic callback security standards exist; there is no KYC callback path, key, event, replay ledger or adapter. | Exact transport, signed bytes, timestamp/event identity, algorithm/key/version, replay, matching and ambiguity behavior. | S02; S06 |
| `KYC-006` | Risk/support personas and generic approvals exist; neither has KYC permissions or a KYC view. | Reviewer eligibility, purpose, reveal/masking, factors/evidence/reason/note model, note-redaction/XSS controls and override/approval policy. | S02; S05/S10 |
| `KYC-007` | No KYC expiry/downgrade or account/risk capability policy exists. | Explicit effects, scheduled/command-time evaluation, immutable decision history and reserved no-balance-deletion integration contract. | S02; S05/S09 |
| `KYC-008` | No duplicate-identity detector/case exists. | Comparison inputs/tokens, false-positive handling, case linkage, no-auto-merge invariant and Unicode/adversarial proof. | S02; S05 |
| `PRV-010` | No privacy-notice or terms version resource exists. | Separate document types, immutable content/version/effective/applicability model, locale/channel and historical access. | S02; S07 |
| `PRV-011` | No presentation or acknowledgement record exists. | Presentation versus required acknowledgement facts, actor/session/channel/locale/version/time, stale-tab and atomicity semantics. | S02; S07 |
| `PRV-012` | Privacy architecture prohibits generic consent for mandatory processing; no processing catalogue exists. | Closed purpose/lawful-basis-placeholder catalogue and validation proving mandatory processing is not gated by optional consent. | S02; S07 |
| `PRV-013` | No communications-preference resource or operation exists. | Granularity, defaults, channels/purposes, mutation/withdrawal transport, version/idempotency and authorization. | S02; S07 |
| `PRV-014` | No consent/preference history exists. | Append-only evidence/history, withdrawal state, current projection and retention/export rules. | S02; S07 |
| `PRV-020` | A Phase 00 log-field inventory exists; no Customer field inventory/RoPA exists. | Complete Customer/KYC/contact/notice/restriction field-to-purpose/classification/source/owner/retention/masking/export inventory and schema parity test. | S02; S03/S07 |
| `PRV-021` | No KYC review-note field or redaction policy exists. | Note allowlist/limits, detector/redactor behavior, safe rejection/review path, UI warning, stored-XSS/export encoding and telemetry exclusion. | S02; S05/S10 |
| `PRV-022` | Object storage is dependency-only with no application bucket/object/access log. | Restricted synthetic-object model, checksum/content-type/size controls, encryption/key/retention metadata, access grant/log and restore proof. | S02; S07 |
| `PRV-023` | No retention job or manifest exists; worker is inert. | Dry-run selection/snapshot semantics, deterministic manifest, approval threshold, restartability, deletion-mode boundary, pseudonymised linkage and topology decision. | S02; S08 |

### Contract operation and gap matrix

The phase document proposes 12 operations across 11 unique paths. All are absent from OpenAPI and runtime. P02-S02 must either ratify compatible contracts or document an explicit scoped rejection; P02-S01 does not invent them.

| Proposed operation | Intended actor from current sources | OpenAPI/runtime state | Blocking contract questions | Decision IDs |
|---|---|---|---|---|
| `GET /v1/customers/{customer_id}` | customer self or purpose-bound workforce | Absent / absent | Linkage, tenant/object concealment, masks, purpose, lifecycle projection, ETag/cache. | `P02-D01`, `D02`, `D20` |
| `PATCH /v1/customers/{customer_id}` | customer self; workforce correction unresolved | Absent / absent | Field allowlist, unknown-field rejection, `If-Match`, normalization, history, KYC/restriction effects, idempotency. | `P02-D04`, `D05`, `D18` |
| `GET /v1/customers/{customer_id}/contact-points` | customer self or masked workforce | Absent / absent | Masking, verification/history exposure, tenant/subject concealment, purpose and cache controls. | `P02-D01`, `D06`, `D12` |
| `POST /v1/customers/{customer_id}/contact-change-requests` | customer self | Absent / absent | Missing verification/completion/cancel operations, exact step-up, delay, response-loss replay, enumeration and session/action re-evaluation. | `P02-D06`, `D07` |
| `GET /v1/kyc/cases/{case_id}` | customer-safe projection or workforce review | Absent / absent | Role/field/purpose matrix, case discovery, factors, evidence references, notes, ETag and concealment. | `P02-D03`, `D11`, `D12` |
| `POST /v1/kyc/cases` | customer onboarding | Absent / absent | Customer binding, one/open-case rules, resubmission, scenario selection exposure, idempotency and initial transition. | `P02-D03`, `D08` |
| `POST /v1/kyc/cases/{case_id}/submissions` | customer | Absent / absent | Allowed fields/hashes, provider-call boundary, durable acceptance, callback-before-response, resubmission and response loss. | `P02-D03`, `D08`, `D10` |
| `POST /v1/kyc/cases/{case_id}/decisions` | workforce only | Absent / absent | Reviewer permission/purpose/step-up, reasons/notes, provider contradiction, maker-checker, ETag/idempotency and Audit atomicity. | `P02-D11`, `D12`, `D20` |
| `GET /v1/privacy/notices/current` | public or authenticated applicability unresolved | Absent / absent | Locale/channel/audience applicability, privacy versus terms, effective time, historical/version link, caching and stale-tab token. | `P02-D14` |
| `POST /v1/privacy/acknowledgements` | authenticated customer | Absent / absent | Presentation versus acceptance, applicable/current version, optional versus mandatory basis, replay/idempotency and stale tab. | `P02-D14`, `D15` |
| `GET /v1/customers/{customer_id}/restrictions` | customer-safe explanation or workforce detail | Absent / absent | Scope/type/reason visibility, composition, masking, purpose, future financial facts and ETag. | `P02-D13`, `D19` |
| `POST /v1/customers/{customer_id}/restriction-requests` | authorized workforce/system; self unresolved | Absent / absent | Request versus execution, typed actions, approval thresholds, removal/correction, concurrency, effective time and atomic Audit. | `P02-D19`, `D20` |

Additional missing surfaces are explicit gaps: customer bootstrap/creation; contact verification/completion/cancellation; preference read/change/withdrawal; notice historical-version access; KYC callback; KYC work queue/list; evidence access grant/read; restriction decision/removal/correction; account closure; and Phase 02 data-right foundations. P02-S02 must decide ownership and contract scope without treating this list as permission to add every endpoint.

## Conflict and gap register

| Gap | Exact conflict or omission | Why it blocks implementation | Owner decision |
|---|---|---|---|
| `P02-G01` Customer ownership | Phase 01 owns principals/sessions/tenants; Phase 02 does not define Customer cardinality, bootstrap, tenant scope or lifecycle authority. | A repository or API cannot authorize self/workforce access without a stable subject/tenant/resource relation. | `P02-D01` |
| `P02-G02` Customer lifecycle versus restriction overlay | The customer diagram uses a single `Restricted` state while `CUS-031` requires overlapping independent restrictions. | A single state can accidentally clear unrelated restrictions or obscure lifecycle/closure state. | `P02-D02`, `D19` |
| `P02-G03` KYC transitions | The linear state list omits transition owners, invalid/late records, optimistic versions, resubmission and expiry rules. | Provider and reviewer races would otherwise silently overwrite evidence. | `P02-D03` |
| `P02-G04` Profile mutation | PATCH is named without schema, allowlist, ETag, correction history or KYC/restriction effects. | Mass assignment and lost updates are directly in scope. | `P02-D04`, `D05` |
| `P02-G05` Contact transport | Only a change-request POST is proposed; verification/completion/cancel/expiry and recovery boundaries are missing. | A request cannot safely change authority or prove possession by itself. | `P02-D06`, `D07` |
| `P02-G06` KYC callback | The requirement mandates signed callbacks, but no path/event/body/signing/key/replay contract exists. | Implementing a guessed route or signature rule would violate contract-first and create replay/parser risk. | `P02-D09`, `D10` |
| `P02-G07` Minimal evidence | Required metadata is named without vocabularies, checksum/content-type/object/access/key/retention rules. | Overcollection, unverifiable evidence and unsafe downloads remain possible. | `P02-D11`, `D21` |
| `P02-G08` Manual review | Current support/risk roles have no KYC permissions; generic approvals support only one Identity action. | Review, reveal, override and restriction authority cannot be inferred from persona names. | `P02-D12`, `D20` |
| `P02-G09` Future financial tier semantics | `KYC-004` and `KYC-007` name currencies, balances, transfers, beneficiaries, payouts, holds and merchant access before those phases exist. | Phase 02 may publish only capability-policy facts and fail-closed consumer contracts, not financial state. | `P02-D13` |
| `P02-G10` Notice and preference surface | Current-notice/acknowledgement routes do not cover applicability, historical versions, granular preferences or withdrawal. | `PRV-010..014` cannot be evidenced from a generic acknowledgement record. | `P02-D14`, `D15` |
| `P02-G11` Privacy governance artifacts | Architecture requires field inventory, RoPA, DPIA, processor, transfer, breach and retention records; none exists for Customer. | Schema and claims cannot be reviewed for purpose/minimisation or legal-placeholder honesty. | `P02-D16` |
| `P02-G12` Retention topology | `PRV-023` requires jobs; worker/simulator are inert and Phase 11 owns deletion/restartability requirements. | Activating a job triggers Phase 00 revalidation; duplicating Phase 11 would create conflicting ownership. | `P02-D17`, `D18`, `D22` |
| `P02-G13` Data rights | Privacy architecture requires access/correction/deletion/objection foundations, while Phase 11 owns the full API and Phase 02 lists none. | Foundations must preserve future rights without prematurely implementing exports, deletion or closure. | `P02-D18` |
| `P02-G14` Restriction commands | A request operation is named without execution/removal/correction or exact approval policy. | `CUS-031..033` need deterministic, concurrency-safe, audited domain commands. | `P02-D19`, `D20` |
| `P02-G15` Event mismatch | Event catalogue names `customer.restriction.changed.v1`; AsyncAPI has no Customer channel/message and Phase 01/02 handoff authorizes no event. | Publishing from the catalogue alone would bypass API-GEN-002, ADR 0013 and replay/telemetry/recovery gates. | `P02-D22` |
| `P02-G16` Encryption/search/object decisions | Architecture decision index still requires field-encryption/search and object-retention/immutability decisions before implementation. | Sensitive fields and evidence objects cannot safely reach schema first. | `P02-D21` |
| `P02-G17` Audit strength | Phase 01 proves insert-only caller-transaction Audit, but the global requirement says tamper-evident and the exact design is still listed as undecided. | New privileged Customer actions need a closed atomicity/read/retention/tamper boundary. | `P02-D20` |
| `P02-G18` UI/work queue | Phase 02 requires customer onboarding and workforce review but has no list/queue or generated contract. | UI cannot invent discovery, masking, status or authority semantics. | `P02-D24` |

## Threat applicability

Threat status remains canonical `Open`; P02-S01 changes no residual rating.

| Threat | Phase 02 applicability | Required acceptance proof |
|---|---|---|
| `THR-005` | Customer/KYC/restriction object ID and nested-resource cross-tenant access. | Complete tenant/subject/object/field negative matrix before pagination, count or reveal. |
| `THR-006` | Contact change, notice acknowledgement and review decisions depend on current session/assurance. | Rotation/revocation/stale-session and commit-time step-up tests. |
| `THR-007` | Workforce KYC review, evidence reveal and restriction commands create privileged privacy authority. | Purpose-bound permissions, masking, Audit and anomaly review; no broad search/direct edit. |
| `THR-008` | Restriction removal or materially adverse override may need typed maker-checker. | Payload/version binding, principal separation and execution-time reauthorization where ratified. |
| `THR-009` | Names, DOB, addresses, contacts, hashes, notes and evidence can leak through every sink. | Canary sink scans across logs/traces/errors/events/browser/export and source-redacted telemetry. |
| `THR-012` | Signed KYC callback authenticity/replay is explicit scope. | Raw-byte signature, key/version/downgrade, timestamp/event replay and duplicate tests. |
| `THR-017` | Synthetic evidence and exported notes can be hostile files/content. | Content-type/magic/size/parser/XSS/formula/active-content quarantine tests where formats exist. |
| `THR-018` | Evidence, migrations, contracts and sensitive policies remain tamper targets. | Manifest, evidence-catalogue, migration, hosted-gate and source-identity checks. |
| `THR-019` | Customer product/object state must survive isolated restore without stale authority or replay damage. | Product rows/object inventory/checksum plus callback/job replay reconciliation after restore. |
| `THR-020` | Field-encryption, callback-signing and object-access keys may be unavailable or restored incorrectly. | Version/rotation/unavailability/restore tests using platform crypto only. |
| `THR-021` | KYC/manual review can be opaque, unfair or bypassed. | Stored factors/policy version, review path, immutable decisions and explanation-from-stored-facts proof. |
| `THR-022` | The canonical KYC/profile threat covers duplicates, forged callbacks, overcollection and unsafe review. | Full simulator/lifecycle/duplicate/manual-review/privacy suite. |
| `THR-026` | Retention, correction, closure and rights can expose third-party data or break future financial/audit linkage. | Deterministic dry run, pseudonymised linkage, protected grants and reserved later-phase referential tests. |
| `THR-027` | Synthetic evidence object swap/partial/public/early-ready failures. | Digest, durable-ready, access-grant, expiry, object-inventory and restore checks. |
| `THR-028` | Support/risk browsing or correlation without purpose. | Purpose/reveal Audit, query scoping, differential results and anomaly exercise. |
| `THR-030` | Sensitive/high-cardinality telemetry from customer/provider/note input. | Closed metric/attribute vocabularies and mutation/canary scans. |
| `THR-037` | Contact takeover is a precursor to future beneficiary/payout fraud. | Possession verification, delay, session/action re-evaluation, notifications and takeover runbook. |
| `THR-039` | Recovery/contact flows can reveal accounts or replace trusted factors. | Identical concealed outcomes, rate controls and recovery-ownership proof. |
| `THR-041` | Profile/restriction/KYC mass assignment can set protected state. | Unknown/duplicate/read-only field rejection and property-authorization tests. |
| `THR-043` | KYC provider responses may be malformed, oversized, inconsistent or compromised. | Adapter/parser bounds, normalization, contradictory-result and outage tests. |
| `THR-045` | Real identity data or a real KYC service entering the portfolio is a direct violation. | Config/repository/object/fixture scans, unmistakable synthetic labels and endpoint allowlist. |
| `THR-049` | Callback replay ledgers, histories, notes, evidence and retention manifests can grow without bound. | Quotas, indexed expiry/retention, bounded payloads and capacity/oldest-age signals. |
| `THR-050` | Evidence/export URLs can outlive authorization. | Short-lived bound grant, logout/revocation/expiry and reuse denial; surface must first be ratified. |
| `THR-055` | A valid callback can bind to the wrong customer/case/provider reference. | Tenant/customer/case/provider/reference matching and mismatch quarantine. |
| `THR-056` | Callback algorithms/keys can be downgraded or confused. | Closed algorithm/version/key-type parser and rotation corpus. |
| `THR-057` | Masked search/list/timing/count can reveal Customer/KYC existence. | Concealment and differential query/timing tests before work-queue implementation. |
| `THR-059` | Late/contradictory results can regress terminal KYC/restriction state. | State-machine model, invalid-transition record and no-apply proof. |
| `THR-060` | Plans/contracts/claims can drift from code and evidence. | P02 verifier, contract conformance, generated-client drift, manifest and source-bound evidence. |

`THR-015` becomes directly applicable only if `P02-D22` ratifies an event/consumer/outbox. It then requires duplicate, out-of-order, replay, lag, quarantine and post-restore evidence in the same slice.

## Principal risk applicability

No residual rating is lowered by this plan.

| Risk | Why it applies | Planned treatment/evidence |
|---|---|---|
| `RSK-005` | Customer/KYC/evidence/restriction data creates new tenant/object/field authority. | Negative authorization matrix, purpose/masking and real PostgreSQL queries. |
| `RSK-006` | Workforce review/restriction tools could become direct-edit bypasses. | Typed commands, reasons, Audit, approval where ratified and DB-role denial. |
| `RSK-007` | KYC encourages accidental real identity or document data. | Synthetic-only schema/config/object scans and no document/biometric/PAN/bank surfaces. |
| `RSK-009` | Customer fields, notes, provider data and evidence are sensitive sinks. | Field inventory, source redaction, browser/object/export inspection and canary scans. |
| `RSK-014` | Privacy alignment can be misstated as legal compliance. | Preserve the exact disclaimer, placeholders and claims-ledger review. |
| `RSK-015` | UI can hide provider-pending, review, stale notice, restriction or ambiguous state. | Complete state/accessibility matrix and durable-server-truth browser journeys. |
| `RSK-017` | Encryption/signing/object keys may make evidence unreadable or unverifiable after rotation/restore. | Versioned platform-key boundary, rotation, unavailability and isolated restore. |
| `RSK-022` | A happy-path KYC mock would not demonstrate real judgment. | Named adversarial scenarios, virtual time, callback-before-response, duplicates, contradictions and outage. |
| `RSK-024` | Callback signing or field encryption invites custom cryptography. | Standard libraries/provider-neutral key interfaces and explicit algorithm/key decisions. |
| `RSK-025` | Retention/pseudonymisation can break future ledger/audit linkage. | Dry-run manifests, linkage tokens, reserved Phase 03/11 referential integration tests. |
| `RSK-027` | The Phase 02 API is currently absent, making handler-first drift likely. | P02-S02 contract-first gate, compatibility tests and generated-client drift. |
| `RSK-028` | State/normalization/composition tests could reuse production logic as their oracle. | Independent models, properties, mutation canaries and real-database concurrency. |
| `RSK-029` | A public onboarding demo may look like a real KYC/financial service. | Persistent synthetic banner, quotas/reset and exact portfolio disclaimer. |
| `RSK-030` | Nigerian regulatory interpretation can be wrong/outdated. | Design-reference language, dated control baseline and qualified review trigger for real use. |
| `RSK-031` | Solo review can miss privacy, auth, crypto or state-machine defects. | ADR 0012 controls; independent review remains unavailable/not claimed and is mandatory at its triggers. |
| `RSK-032` | Provider/job/object/event changes could cite stale Phase 00 evidence. | Same-change ADR 0013 trigger implementation, tests, evidence and guarded-digest updates. |

## Boundaries that every later slice must preserve

### Ownership, authorization, tenancy, and identity

- Customer owns customer aggregates, profiles, contact points, KYC cases/decisions, notice/preference evidence and restrictions. Identity owns principals, sessions, tenant membership, assurance and authorization policy. Operations owns generic approvals/work queues only where a typed application contract is ratified. Audit owns append-only/tamper-evidence facts.
- Customer cannot write Identity, Operations or Audit tables directly. Identity cannot become the Customer repository merely because a customer principal exists.
- Every Customer repository method receives explicit tenant and actor/authorization context. Self, workforce, system and provider identities are distinct. Customer identifiers are opaque and never inferred from email, phone, subject or tenant names.
- Browser permission state is presentation only. Object, action, field, purpose, assurance, version and restriction facts are evaluated server-side and rechecked at sensitive commit boundaries.
- Workforce review requires a separate workforce identity. Role names do not create permissions; `P02-D12` must add a closed permission/purpose/masking matrix first.

### Privacy, data classification, and financial scope

- Allowed data is deterministic synthetic name/DOB/address/contact and minimal KYC metadata. Real documents, biometrics, PAN/CVV/PIN/track data, bank credentials, raw unrestricted provider payloads and real-provider endpoints are forbidden.
- Sensitive personal fields require purpose, lawful-basis placeholder, classification, source, owner, retention, masking and export behavior before schema. Encrypt/mask where the ratified decision requires; keep comparison tokens separate from ciphertext.
- Events, logs, traces, metrics, errors, URLs and browser storage must not contain names, DOB, addresses, contacts, identity numbers, raw notes, document content, tokens or provider payloads.
- KYC tier/restriction output may be a versioned capability-policy fact. It must not create a wallet, balance, limit counter, hold, transfer, beneficiary, payout, refund, payment, journal or other future financial record.
- KYC downgrade/closure cannot delete or rewrite future balances/journals. End-to-end proof against those absent surfaces remains a named fail-closed future integration test.

### Idempotency, concurrency, and failure boundaries

- Non-repeatable security/privacy mutations require an explicit idempotency decision; PATCH/decision resources use ETag/version where lost updates matter. Request hashing excludes presentation variance only according to a ratified canonicalization rule.
- Model profile/contact/KYC/restriction/notice/retention races before schema: concurrent PATCH, duplicate submit, callback-before-response, contradictory late result, reviewer/provider conflict, duplicate restriction removal, expiry, stale notice, role/step-up revocation and response loss.
- Failure before durable acceptance creates no domain effect. A synchronous success is returned only after authoritative state, required Audit and idempotency replay fact commit atomically.
- Provider calls never occur inside a Customer database transaction. Durable provider acceptance/outcome ambiguity is represented explicitly; timeout is not final failure.
- A valid-but-late or contradictory callback is authenticated and recorded as invalid/stale evidence, not applied as a state regression.
- If an outbox/job is ratified, state and outbox commit atomically; delivery is at-least-once and replay/out-of-order are normal. No “exactly once” claim is permitted.

### Recovery, observability, runbooks, and evidence

- Every Customer migration and product object/key addition re-runs empty/current/previous migration lanes, realistic DB roles, long-lock abort, backup/WAL/PITR and post-restore Customer/Audit/inbox/outbox/object checks as applicable.
- Telemetry uses closed state/reason/outcome vocabularies and pseudonymous IDs. No customer/case/evidence/reference value becomes a metric label. First queue/job/retry emission must close `FND-042` in the same change.
- Required runbooks are provider callback mismatch, suspected duplicate identity, contact takeover, accidental sensitive-data upload, privacy request, KYC provider outage, restriction correction, Audit outage and object/key unavailability. Operators recover through commands, never direct DB status edits.
- Evidence is additive, source-bound, SHA-256 checked, sanitized and limitation-bearing. Historical Phase 00/01 evidence is never rebound to make a changed topology appear fresh.

## P02-S02 unresolved decision register

Every decision below is unresolved at P02-S01. S02 must record the selected option, rejected alternatives, compatibility/rollback effect and acceptance proof in canonical contracts/ADRs/policies before runtime work.

| Decision | Owner | Options and trade-offs | Source conflict/blocking scope | Required acceptance proof |
|---|---|---|---|---|
| `P02-D01` Customer identity, creation, cardinality and tenancy | Customer + Identity + Security | One Customer per customer principal; tenant-owned Customer with explicit memberships; or a separate subject link supporting controlled multiplicity. Simpler cardinality reduces ambiguity; multiplicity may support future products but expands authorization/linking risk. | Phase 01 principal/tenant exists, but Phase 02 has no creation operation or ownership rule. Blocks every Customer object read/write. | Closed mapping/uniqueness/creation rules; self/workforce/system matrix; two-tenant real-DB tests; concealment and deletion/linkage plan. |
| `P02-D02` Customer lifecycle and restriction overlay | Customer + Product + Risk | Lifecycle state plus independent computed restriction overlay; or a composite state projection derived from restriction rows. Storing one `Restricted` flag is rejected unless it cannot clear overlapping restrictions. | Diagram’s `Restricted` state conflicts with `CUS-031` overlapping restrictions and closure prerequisites are absent. | Complete transition table/owners/preconditions/expiry/invalid-history; composition model and property tests. |
| `P02-D03` KYC case state machine | Customer + Privacy/Risk | One case with versioned submission attempts; multiple immutable cases per customer; or active-case plus archived attempts. Trade-offs affect resubmission, expiry and duplicate review. | Linear state list lacks transition owners, terminality, late recording, resubmission and optimistic concurrency. | Model/table tests for all valid/invalid transitions, provider/reviewer races, terminal no-regression and history immutability. |
| `P02-D04` Profile PATCH contract | Customer + API + Privacy | JSON Merge Patch with strict schema; explicit partial resource; or typed field commands for high-risk fields. Explicit fields reduce mass assignment; typed commands increase surface. | Proposed PATCH lacks allowlist, unknown-field policy, ETag/version, idempotency and correction effects. | OpenAPI schema/examples/errors, duplicate-key/unknown/read-only field tests, lost-update race and current/history assertions. |
| `P02-D05` Normalization, display preservation and duplicate comparison | Customer + Privacy + Security | Per-field standards and separate display/comparison values; centralized versioned normalizer; or limited immutable lookup tokens. | `CUS-004` is general; Identity organization/email rules cannot be silently reused for names, addresses, phone or identity matching. | Versioned normalization corpus including Unicode/whitespace, migration rule, collision/false-positive review and no-raw-log proof. |
| `P02-D06` Contact verification and change transport | Customer + Identity + API | Multi-step request/verify/commit resources; provider-owned verification with Atlas durable challenge; or an explicitly deferred flow. | Only change-request POST is named. Verification/completion/cancel/expiry, enumeration and recovery ownership are absent. | Full operations/state/errors/expiry/replay contract; possession and takeover tests; identical concealed responses. |
| `P02-D07` Contact delay and high-risk action re-evaluation | Identity + Customer + Risk | Fixed protection window; risk-classified window; or per-action policy. Longer delays improve takeover defense but affect recovery/usability. | `CUS-003` says delayed high-risk policy without naming window/actions; future payout/beneficiary surfaces are absent. | Action-bound step-up, commit-time contact/restriction/session version recheck, cancellation/expiry and reserved future-action tests. |
| `P02-D08` KYC simulator request/scenario contract | Provider + Customer + Platform | Scenario selected by protected test fixture; deterministic seed derived from non-sensitive request; or explicit scenario header limited to test environment. | ADR 0007 lists scenarios but simulator is inert and no customer/provider request boundary exists. | Named scenario catalogue, virtual time, request fingerprints, environment denial, adapter differential and fixed-seed replay. |
| `P02-D09` KYC callback transport and signing | Provider + Security + API | Dedicated KYC callback path; generic provider callback envelope; or synchronous/polling-only Phase 02 with signed callback deferred. For signed transport choose approved algorithm/key/version and exact raw-body+timestamp+event-id bytes. | `KYC-005` mandates a signed callback but OpenAPI/AsyncAPI have none. | Contract, algorithm/key downgrade corpus, raw-byte whitespace test, content-type/size/time bounds and rotation proof. |
| `P02-D10` Callback replay, order, ambiguity and binding | Provider + Customer + Reliability | Durable provider-event replay ledger keyed by provider+event; checksum plus normalized event; per-case aggregate version and quarantine for contradictions. | Callback-before-response, duplicates, out-of-order and wrong customer/case/provider binding are unspecified. | Real-DB concurrency/failpoints, before-response scenario, duplicate/contradictory no-regression, mismatch quarantine and post-restore replay. |
| `P02-D11` Minimal KYC evidence and object boundary | Customer + Privacy + Security + Platform | Metadata-only for most cases with optional restricted synthetic object; always metadata-only; or object references only for named simulator scenarios. | `KYC-002`, `PRV-022` and security file rules lack exact fields, hashes, vocabularies, content types, grants and retention. | Field/object inventory, checksum and parser controls, access/revocation/expiry log, object restore and real-document rejection scan. |
| `P02-D12` Manual review authorization and note safety | Risk + Privacy + Security + Operations | Risk-only decision with support masked read; purpose-bound risk/support split; or typed approval for specified adverse/override/restriction actions. | Existing roles have no KYC permissions; phase UI requires review; generic approval cannot accept arbitrary actions. | Closed permissions/purposes/masks/reasons/factors; step-up/role-revocation tests; XSS/redaction/export tests; maker-checker proof where selected. |
| `P02-D13` KYC tier/capability vocabulary and future consumers | Customer + Risk + Financial-domain owners | Versioned capability facts with reserved consumers; policy registry of allowed capabilities/limits; or defer financial facets while proving only non-financial tier. | `KYC-004/007` reference future phases and could leak premature financial state. | Closed vocabulary/version, deny-unknown behavior, command-time coherent read contract and reserved integration tests for each future consumer. |
| `P02-D14` Notice applicability, versioning and acknowledgement | Privacy + Product + API | Immutable content-addressed versions with applicability rule; explicit notice/terms resources; current pointer plus historical version reads. | Only current GET and acknowledgement POST are proposed; locale/channel/audience/effective/stale-tab rules are absent. | Version/effective/applicability contract, presentation versus acceptance evidence, stale-tab test, cache/accessibility and immutable-history proof. |
| `P02-D15` Optional preferences and withdrawal | Privacy + Product + API | One versioned preference resource with granular channels/purposes; per-purpose commands; or defer communications preference runtime with explicit gap. | `PRV-013/014` require granular withdrawal, but no read/mutation operation is proposed. | Defaults/lawful-basis separation, ETag/idempotency, withdrawal/history and notification-provider non-authority tests. |
| `P02-D16` Privacy governance artefacts and source of truth | Privacy + Governance | Repository-owned machine-readable field/RoPA/retention/processor/transfer catalogues plus reviewed narrative DPIA/breach placeholders; or fewer combined artifacts with schema parity. | Architecture mandates these artifacts; current repository has only Phase 00 log inventory. | Schema/contract/log/event parity tests, dated owners/review, exact disclaimer and claims-ledger linkage. |
| `P02-D17` Retention dry-run, pseudonymisation and job topology | Privacy + Data + Reliability | Synchronous bounded internal dry run; durable PostgreSQL job executed by worker; or manifest-only planning until Phase 11. Deletion mode is excluded from Phase 02 unless separately ratified. | `PRV-023` says jobs; Phase 11 owns deletion/restartability; worker/job trigger is active. | Deterministic snapshot/manifest/checksum, repeated-run equality, crash/restart if job selected, approval threshold, linkage preservation and no deletion in dry run. |
| `P02-D18` Data-right foundations versus Phase 11 | Privacy + Reporting + Customer | Phase 02 stores purpose/classification/correction/linkage facts only; add a minimal request aggregate; or leave all request transport to Phase 11. | Privacy architecture requires foundations, Phase 02 lists no API, Phase 11 owns DSR operations and exports. | Explicit ownership/interface, no duplicate API/state, correction history and reserved access/export/deletion/objection integration tests. |
| `P02-D19` Restriction vocabulary, composition and actions | Customer + Risk + Operations | Independent immutable restriction rows plus derived effective policy; typed requests executed directly for low risk and by approval for high risk; closed reason/source/scope registries. | Proposed request lacks execution/removal/correction; state diagram and overlapping composition conflict. | Independent model/property tests, concurrent removal, expiry/correction, ETag/idempotency, command-time coherent read and typed approval tests. |
| `P02-D20` Customer Audit atomicity and tamper evidence | Audit + Security + Customer | Extend synchronous Phase 01 recorder with Customer classifications/actions; add tamper-evidence manifest now; or defer manifest while retaining strict insert-only atomic facts and explicit limitation. | Global audit requires tamper evidence; exact design remains undecided; Phase 02 adds privileged/sensitive actions. | Action taxonomy/required fields/classification/retention/read policy, Audit-outage rollback, DB role denial and selected tamper/integrity proof. |
| `P02-D21` Field encryption, lookup and object retention/key design | Security + Data + Privacy + Platform | Envelope encryption plus separate versioned lookup tokens; DB-level protection with application masking for selected fields; provider-neutral object encryption/immutability metadata. | Architecture decision index explicitly requires field-encryption/search and object-retention/immutability decisions before implementation. | Key purpose/version/rotation/unavailability/restore, ciphertext/token separation, search/mask tests and no custom crypto. |
| `P02-D22` Async event, outbox, worker and catalogue scope | Architecture + Customer + Reliability | No Phase 02 event/job except a ratified retention/provider job; add specific AsyncAPI events with outbox/inbox; or remove/defer future catalogue entries in a compatible governance change. | Event catalogue lists Customer/data-right events, AsyncAPI does not, and ADR 0013 triggers are active. | Contract-first AsyncAPI/event catalogue parity; producer transaction, minimal classification, duplicate/order/replay/DLQ/lag/trace/recovery evidence for every selected event/job. |
| `P02-D23` Observability, alerts and runbooks | Reliability + Privacy + Security | Extend existing HTTP/process metrics only until jobs exist; add Customer state/control metrics with closed labels; select alert tests without claiming deployed routing. | Phase metrics are listed but current telemetry catalogue forbids unimplemented job/queue sources. | Closed label/state/reason registry, canary/cardinality tests, alert procedure and exercised runbooks with no PII. |
| `P02-D24` Frontend and workforce workflow contract | Product + Frontend + Customer + Risk | Customer progressive onboarding and separate workforce queue/detail; existing shared app with strict route boundaries; no UI until list/detail/actions are contract-complete. | Phase UI requires work queues/review/history but no discovery/list contract exists. | Generated shapes only, accessibility and all lifecycle states, no authority in browser, XSS-safe notes, logout/tenant/session clearing and real-browser journey. |

## Phase 00 and Phase 01 revalidation triggers

ADR 0013 is a tripwire. A guarded hash is updated only after the newly applicable control and evidence pass.

| Change | Mandatory same-change obligation |
|---|---|
| P02-S01 documents/evidence only | No runtime topology trigger. Preserve Phase 01 and historical evidence; update only the new Phase 02 catalogue/policy. |
| Canonical OpenAPI/ADR/policy in S02 | Contract lint/compatibility, generated-client drift, canonical manifest, traceability and sensitive-change review. No handler first. |
| First Customer migration/state in S03 | Migration manifest/count/roles, empty/current/previous lanes, lock test, seed changes, backup/WAL/PITR with Customer/Audit rows, and deliberate Phase 00 guard review. |
| First executable KYC simulator input/provider request/callback in S06 | Exit the executable-provider/simulator-input deferral: causal context, environment isolation, scenario integrity, secrets/keys, telemetry and recovery proof. |
| First outbox/event/consumer/broker stream | Close `FND-040` and event-specific `FND-042`: trace propagation, at-least-once duplicate/order/replay, inbox/outbox, lag/DLQ, restore and AsyncAPI evidence. |
| First queue/job/retry path, including retention | Close `FND-042` runtime emission/alert/runbook obligations; durable job truth remains PostgreSQL, never Redis. |
| First application object/key state | Add object/key inventory, checksum, access, backup/restore/retention and unavailability proof; local MinIO is not a production selection. |
| First managed/non-local credential or real provider/data/deployment | Stop. ADR 0012 independent review and new deployment/provider/privacy decisions are mandatory; P02 portfolio scope forbids the change. |

Phase 01 controls remain inherited: BFF/session/CSRF/step-up, tenant and purpose evaluation, caller-transaction Audit, typed approval protocol, one-time secrets and fail-closed future actions. Reuse requires explicit Phase 02 actions/resources/permissions and tests; inheritance is not evidence by assertion.

## Ordered focused-slice plan

### P02-S01 — canonical audit, decision inventory, and execution planning

- **Requirements:** audits all 26 rows; completes none and changes no traceability status.
- **Threats/risks:** maps the full applicability tables above; no status/rating change.
- **Contexts:** Customer, Identity, Audit, Operations, Provider, API/BFF, web, privacy, security, data, reliability and platform planning only.
- **Contracts/schema/events:** none changed; all 12 proposed operations remain absent; AsyncAPI remains unchanged.
- **Authorization/financial boundary:** documents self/workforce/provider/system boundaries and forbids all financial/runtime capability.
- **Idempotency/concurrency/failure:** inventories required races and commit/provider failure modes; implements none.
- **Test mix:** Git/source audit, exact 26-row/Planned check, exact 12-operation absence, module/migration/runtime inventory, source-bound evidence and mutation canaries.
- **Phase 00 trigger:** none.
- **Telemetry/runbooks:** gap inventory only.
- **Evidence:** `EVD-P02-S01-AUDIT` plus `P02-S01-evidence-catalogue-precommit.json`.
- **Rollback/forward fix:** revert/amend planning artifacts; never rewrite historical evidence or weaken fail-closed boundaries.
- **Non-goals:** every runtime, contract, schema, provider, object, event, job, UI and financial behavior.

### P02-S02 — canonical decisions, contracts, ownership and privacy/security policy closure

- **Requirements:** specifies all 26 without marking runtime completion.
- **Threats/risks:** all mapped threats/risks, especially `THR-005`, `009`, `012`, `022`, `026..028`, `041`, `043`, `045`, `050`, `055..057`, `060`; `RSK-005..007`, `009`, `014`, `017`, `024..025`, `027..032`.
- **Contexts:** ratifies Customer ownership and typed application APIs with Identity/Audit/Operations/Provider boundaries.
- **Contracts/schema/events:** resolves `P02-D01..D24`; adds only ratified OpenAPI operations/schemas/errors/permissions/policies/ADRs. No schema/runtime. AsyncAPI changes only if `P02-D22` explicitly selects events/jobs and their later owning slice.
- **Authorization/financial boundary:** closed roles/permissions/purposes/masks/actions; future financial capability names remain reserved fail-closed facts.
- **Idempotency/concurrency/failure:** operation-specific ETags, idempotency, canonical hashes, response-loss, Audit outage, provider ambiguity and state transition rules are contractually complete.
- **Test mix:** contract lint/examples/compatibility, generated-client drift, closed-inventory canaries, missing/unknown fields, missing callback/preferences/verification decisions and no-financial-surface mutations.
- **Phase 00 trigger:** canonical-manifest/sensitive-contract review only; no runtime topology trigger.
- **Telemetry/runbooks:** contract field/metric/action catalogues and owners only; emission is not claimed.
- **Evidence:** `EVD-P02-S02-CONTRACT` with ADR/policy/OpenAPI and mutation report.
- **Rollback/forward fix:** correct before consumers; after publication use compatible additive fixes or versioned breaking change and superseding ADR.
- **Non-goals:** migrations, handlers, IdP/provider calls, worker, objects, browser product UI and financial state.

### P02-S03 — Customer/Audit persistence, classification, roles, seeds and recovery revalidation

- **Requirements:** persistence foundations for `CUS-001..002`, `CUS-004`, `CUS-030`, `KYC-002..003`, `PRV-010..014`, `PRV-020`, `PRV-022`; no product operation yet.
- **Threats/risks:** `THR-005`, `009`, `018..020`, `022`, `026..028`, `040..041`, `045`, `049`, `060`; `RSK-005..007`, `009`, `017`, `025`, `028`, `032`.
- **Contexts:** Customer owns new tables; Audit owns facts; Data/Platform own migration/recovery; Identity IDs are references, not Customer-owned rows.
- **Contracts/schema/events:** ordered forward migrations, constraints/indexes/versions/tenant predicates/DB roles, deterministic synthetic seeds, field inventory parity. OpenAPI unchanged from S02; no event/job/object unless explicitly deferred to later slice.
- **Authorization/financial boundary:** runtime roles cannot bypass Customer ownership or update Audit; no financial tables/roles.
- **Idempotency/concurrency/failure:** uniqueness for linkage/contact/comparison/provider refs; transition/history immutability; migration/seed/Audit rollback; post-restore authority/version checks.
- **Test mix:** schema/model/property, empty/current/previous/replay migrations, real roles/tenant negatives, missing-predicate and mutable-history mutations, long-lock abort, backup/WAL/PITR with Customer/Audit checksums.
- **Phase 00 trigger:** product-schema/state, seed, migration and recovery guards deliberately revalidated.
- **Telemetry/runbooks:** migration/Audit/database signals only; update migration, database, backup and Audit-outage procedures.
- **Evidence:** `EVD-P02-S03-PERSISTENCE` and isolated restore report.
- **Rollback/forward fix:** forward-only correction after release; disable dependent routes before corrective migration; preserve histories/Audit.
- **Non-goals:** HTTP behavior, provider execution, objects, worker, UI and financial capability.

### P02-S04 — customer lifecycle, profile and contact security

- **Requirements:** `CUS-001..005`, applicable `PRV-020`; foundation for later KYC/restriction effects.
- **Threats/risks:** `THR-005..007`, `009`, `026`, `028`, `037`, `039`, `041`, `045`, `057`, `060`; `RSK-005`, `007`, `009`, `015`, `027..028`.
- **Contexts:** Customer application/domain plus Identity session/step-up/version decisions and Audit facts.
- **Contracts/schema/events:** implement only S02-ratified customer/profile/contact operations; add minimal migrations if S03 intentionally deferred runtime columns. No event/job.
- **Authorization/financial boundary:** self versus purpose-bound workforce masks; exact step-up/action/delay; no recovery invention and no payout/beneficiary behavior.
- **Idempotency/concurrency/failure:** ETag PATCH, concurrent correction, contact request replay, verification/expiry/cancel, session/role/contact version race, Audit rollback and response loss.
- **Test mix:** table/property/normalization/fuzz, real PostgreSQL tenant/mass-assignment/lost-update races, enumeration differential, CSRF/CORS, step-up expiry and contact-takeover exercise.
- **Phase 00 trigger:** migration/product-recovery and telemetry guards as changed; no worker/event trigger.
- **Telemetry/runbooks:** closed contact/profile outcomes, takeover signals, no PII labels; contact takeover and correction procedures.
- **Evidence:** `EVD-P02-S04-CUSTOMER-CONTACT`.
- **Rollback/forward fix:** disable mutation routes while preserving durable requests/history; never restore stale contact authority or bypass delay.
- **Non-goals:** KYC provider, evidence object, restriction execution, preferences, retention and finance.

### P02-S05 — KYC case lifecycle, minimal evidence metadata, duplicate review and manual decisions

- **Requirements:** `KYC-002..003`, `KYC-006`, `KYC-008`, foundation for `KYC-007`, `PRV-021`.
- **Threats/risks:** `THR-005`, `007..009`, `017`, `021..022`, `026`, `028`, `041`, `043`, `045`, `049`, `057`, `059`; `RSK-005..007`, `009`, `015`, `022`, `028`.
- **Contexts:** Customer owns cases/submissions/decisions/duplicate links; Risk supplies reviewer authority; Operations only through ratified typed interfaces; Audit owns facts.
- **Contracts/schema/events:** implement S02 case/read/submission/manual-decision contracts and state machine; no provider execution yet unless strictly separated for S06. No generic operation-case table writes.
- **Authorization/financial boundary:** customer-safe versus workforce views; evidence references not documents; notes bounded/redacted; no auto-merge and no financial tier enforcement.
- **Idempotency/concurrency/failure:** concurrent submit/review, stale ETag, provider/manual contradiction placeholder, role/step-up revocation, immutable invalid-transition record, Audit outage and response loss.
- **Test mix:** independent state model, mutation/property/fuzz, real DB uniqueness/terminality/concurrency, role/purpose/mask matrix, note detector and stored-XSS/export-safe fixtures.
- **Phase 00 trigger:** migration/recovery/telemetry updates; still no executable simulator input/event/job.
- **Telemetry/runbooks:** case state/age/manual duration/duplicate signals with bounded vocabularies; duplicate identity and sensitive-note procedures.
- **Evidence:** `EVD-P02-S05-KYC-CORE`.
- **Rollback/forward fix:** disable submissions/decisions; preserve all decision/invalid-transition/Audit history; forward-fix state machine.
- **Non-goals:** real documents/biometrics/providers, callback transport, financial state, deletion/export.

### P02-S06 — deterministic KYC simulator, provider ambiguity and signed callback

- **Requirements:** `KYC-001`, `KYC-005`, provider portions of `KYC-002`, `KYC-006..008`.
- **Threats/risks:** `THR-009`, `012`, `017`, `019..022`, `030`, `043`, `045`, `049`, `055..056`, `059..060`; `RSK-007`, `009`, `017`, `022`, `024`, `028`, `032`.
- **Contexts:** Provider adapter/simulator and Customer case application; API callback boundary; worker only if `P02-D22` ratifies it.
- **Contracts/schema/events:** executable scenario/request/callback schemas, replay ledger and key metadata. Add AsyncAPI/outbox only if explicitly selected; otherwise keep provider handling synchronous/durable without pretending an event exists.
- **Authorization/financial boundary:** callback authentication is not authorization to mutate arbitrary cases; exact provider/customer/case/reference binding; synthetic/reference environment only.
- **Idempotency/concurrency/failure:** request/provider idempotency, accepted-then-timeout, callback-before-response, duplicate raw bytes, out-of-order/contradictory/mismatch, key rotation and outage; no external call inside DB transaction.
- **Test mix:** scenario model/differential, virtual clock, signature/parser fuzz, real DB replay/concurrency/failpoints, callback-before-response and post-restore replay; hostile size/content-type/algorithm corpus.
- **Phase 00 trigger:** executable simulator/provider input mandatory; event/worker/queue triggers if selected; recovery and telemetry guards updated same change.
- **Telemetry/runbooks:** provider outcomes/latency/callback signature/replay/mismatch/age; callback mismatch, provider outage and key-unavailable procedures.
- **Evidence:** `EVD-P02-S06-KYC-SIMULATOR` plus scenario and callback-security report.
- **Rollback/forward fix:** stop new submissions/callback application, preserve attempts/replay/invalid evidence, query durable provider truth; never mark timeout failed or blindly resubmit.
- **Non-goals:** real KYC service/data, OCR/biometrics, financial rails, exactly-once claim.

### P02-S07 — notices, acknowledgements, optional preferences, privacy governance and synthetic evidence objects

- **Requirements:** `PRV-010..014`, `PRV-020..022`.
- **Threats/risks:** `THR-005`, `007`, `009`, `017`, `020`, `026..028`, `030`, `045`, `049..050`, `057`, `060`; `RSK-005`, `007`, `009`, `014..015`, `017`, `025`, `027`, `029..032`.
- **Contexts:** Customer/Privacy owns notice, acknowledgement and preference facts; Platform owns object adapter; Audit owns access/reveal facts; Governance owns RoPA/DPIA/processor/transfer/breach placeholders.
- **Contracts/schema/events:** implement only ratified notice/preference/object access surfaces; immutable versions/history and object metadata/grants. Events remain absent unless S02 selected and full S06-style obligations pass.
- **Authorization/financial boundary:** mandatory processing does not depend on optional consent; purpose-bound object access; no real evidence or broad download.
- **Idempotency/concurrency/failure:** stale notice tab, concurrent preference withdrawal, immutable prior evidence, object-ready-after-durable checksum, grant expiry/revocation and Audit/object outage.
- **Test mix:** applicability/version model, ETag/idempotency, stale-tab, accessibility/cache, field-inventory parity, object checksum/content/parser/access tests, canary sink scan and governance/claims mutations.
- **Phase 00 trigger:** first application object/key state and any migration/recovery/telemetry changes.
- **Telemetry/runbooks:** acknowledgement/preference/object-access outcomes without PII; accidental upload, privacy request, object/key outage and breach-assessment exercises.
- **Evidence:** `EVD-P02-S07-PRIVACY-CONTROLS`, field/RoPA/DPIA/processor/transfer registers and object report.
- **Rollback/forward fix:** preserve immutable notice/ack/history; disable object access or preference mutation narrowly; never reinterpret an old version silently.
- **Non-goals:** legal conclusion, production object/KMS selection, export package, deletion mode and financial state.

### P02-S08 — retention dry-run and data-right foundation boundary

- **Requirements:** `PRV-023`, retention/correction/linkage portions of `PRV-020`, and only the S02-ratified Phase 02 foundations for later data rights.
- **Threats/risks:** `THR-009`, `015` if job/event exists, `019..020`, `026..027`, `030`, `045`, `049..050`, `060`; `RSK-009`, `016..017`, `019`, `025`, `028`, `032`.
- **Contexts:** Customer/Privacy owns retention policy and selection; Reporting/Phase 11 remains owner of full rights/export/closure; worker only if ratified; Audit records dry run/access.
- **Contracts/schema/events:** deterministic policy/version/snapshot/manifest and status. No deletion mode, export package or account-closure API. Job/outbox/AsyncAPI only through `P02-D17/D22` closure.
- **Authorization/financial boundary:** dry run cannot mutate source/object/linkage state; future financial/audit references are represented only by reserved stable linkage contracts.
- **Idempotency/concurrency/failure:** repeated identical snapshot yields identical manifest, changed snapshot gets new identity, crash/restart if durable job, object/database outage and no partial deletion.
- **Test mix:** independent selection oracle, metamorphic/determinism, real DB snapshot/tenant/auth, restart/replay/order if async, pseudonymised-linkage fixtures and reserved future journal/export tests.
- **Phase 00 trigger:** first job/queue/retry/event if selected, product object/key recovery, telemetry and guarded inventories.
- **Telemetry/runbooks:** dry-run counts/age/failure with bounded categories; retention/privacy-request/object/database procedures.
- **Evidence:** `EVD-P02-S08-RETENTION-DRY-RUN` with deterministic manifest and explicit future limitations.
- **Rollback/forward fix:** stop scheduling and preserve manifests/Audit; recompute with a new policy version; never convert a failed dry run into deletion.
- **Non-goals:** deletion, full DSR workflow, statements/exports/download grants, ledger mutation, closure.

### P02-S09 — restriction composition, audited changes and KYC capability-policy integration

- **Requirements:** `CUS-030..033`, `KYC-004`, `KYC-007` at the Phase 02 policy boundary.
- **Threats/risks:** `THR-005`, `007..009`, `018`, `021..022`, `026`, `028`, `037`, `041`, `049`, `057`, `059..060`; `RSK-005..006`, `009`, `015`, `025`, `027..028`, `032`.
- **Contexts:** Customer owns restrictions/capability projection; Risk supplies sources/review; Operations coordinates only typed approvals; Identity reauthorizes; future financial domains consume later.
- **Contracts/schema/events:** implement ratified restriction request/read/decision/removal/correction and typed approval actions; versioned KYC tier/capability facts. No financial consumer or event unless separately selected.
- **Authorization/financial boundary:** deterministic command-time policy; removing one restriction cannot clear another; unknown/stale capability denies; no wallet/balance/transfer/beneficiary/payout/hold/merchant financial mutation.
- **Idempotency/concurrency/failure:** overlapping add/remove/expiry/correction, simultaneous removals, approval target/payload/version, KYC downgrade versus policy read, Audit outage and response loss.
- **Test mix:** independent composition model/property/mutation, real DB serializable races and role/approval tests, command-time coherent version, expiry virtual clock and reserved future-consumer tests.
- **Phase 00 trigger:** migration/recovery/telemetry changes; event/job only if ratified.
- **Telemetry/runbooks:** restriction type/source/status/change outcomes and stuck review age; restriction correction and approval-integrity exercises.
- **Evidence:** `EVD-P02-S09-RESTRICTIONS`.
- **Rollback/forward fix:** disable new changes, preserve independent rows/history, narrow policy fail-closed and forward-fix; never bulk-clear or direct-edit status.
- **Non-goals:** implementing any future financial consumer or claiming end-to-end financial enforcement.

### P02-S10 — generated-client frontend, workforce operations, adversarial acceptance and phase closure

- **Requirements:** integrates all 26; status changes only with exact runtime tests/evidence and honest future-integration limitations.
- **Threats/risks:** dispositions the complete tables above without lowering residual risk beyond evidence.
- **Contexts:** web plus Customer, Identity, Risk, Operations, Audit, Provider, Privacy, Security, Data, Reliability and Platform.
- **Contracts/schema/events:** final conformance to sole canonical OpenAPI and any explicitly ratified AsyncAPI. No hand-written duplicate models or closure-only speculative schema.
- **Authorization/financial boundary:** separate customer/workforce routes, no impersonation, server masks/purpose, reserved financial consumers fail closed and visibly non-production.
- **Idempotency/concurrency/failure:** double submit, stale tab, callback-before-response, contradictory result, role/step-up revocation, overlapping restriction removal, stale notice, response loss, logout/cache and object-grant expiry.
- **Test mix:** all 15 skipped tests at the applicable boundary, relevant `ADV-PRV-*`/IAM/API/file tests, real PostgreSQL, simulator, object store if used, browser/accessibility, mutation/fuzz/failpoint, restore and bounded-resource checks.
- **Phase 00 trigger:** all prior triggers closed; full affected static/live/recovery/history/supply-chain regressions selected by actual changes.
- **Telemetry/runbooks:** dashboards/alert procedures and all Phase 02 runbooks exercised with synthetic data and closed labels.
- **Evidence:** `EVD-P02-S10-CLOSURE`, reproducible acceptance script, known limitations and sanitized content candidates.
- **Rollback/forward fix:** narrow route/action disable, preserve immutable state/Audit/replay/decision/restriction facts, forward-fix schema; no DB edits or fail-open fallback.
- **Non-goals:** real data/provider/deployment, legal/compliance certification, production/scale/availability claims, deletion/full DSR and all financial behavior.

## All 15 “tests most agents will skip”

“Executable in Phase 02” means the required owning contract and runtime can be built without inventing a later financial/data-right surface. P02-S01 executes none of these runtime tests.

| # | Required test | Disposition and minimum proof |
|---:|---|---|
| 1 | Unknown JSON sets `kyc_tier` or `restriction_status` | **Executable in Phase 02 (S04/S05/S09):** strict unknown/read-only rejection in OpenAPI, handler and domain; mutation canary proves the test fails if either field is accepted. |
| 2 | Callback before submission response | **Executable (S06):** accepted durable submission plus deterministic callback barrier; final case/attempt history remains valid under response loss. |
| 3 | Repeated callback with whitespace/raw-byte rules | **Executable (S06):** exact ratified signed bytes, event replay identity and altered-normalized-content conflict behavior. |
| 4 | Provider approves after manual rejection | **Executable (S05/S06):** authenticate and record invalid late transition without changing terminal outcome. |
| 5 | Email changes while payout step-up is active | **Reserved fail-closed future integration (Phase 07):** Phase 02 proves contact/session/action-version invalidation; no payout action exists to complete. Later payout commit must re-evaluate. |
| 6 | Concurrent restriction removals do not clear unrelated restriction | **Executable (S09):** independent model plus real PostgreSQL barrier/serialization proof. |
| 7 | Unicode/whitespace cannot bypass duplicate identity | **Executable (S04/S05):** versioned normalization corpus and review-not-auto-merge result. |
| 8 | Evidence URL expiry/revoked authorization | **Conditional on S02 object-access contract (S07); otherwise reserved to Phase 11:** no URL/grant may be invented. If ratified, test bound short-lived grants, logout/revocation/expiry and reuse denial. |
| 9 | Retention dry run deterministic; deletion preserves journal refs | **Split:** deterministic dry run is executable in S08. Deletion/journal linkage is reserved for Phase 03 + Phase 11 because neither journal nor deletion mode exists. |
| 10 | Export excludes other people’s shared transaction data | **Reserved for Phase 11 with transaction phases:** Phase 02 supplies field/export classifications only; no export or shared transaction surface exists. |
| 11 | Stored XSS review note inert in every view/export | **Executable for Phase 02 views (S05/S10):** server limits/redaction plus contextual output encoding. Full export assertion is reserved to Phase 11. |
| 12 | KYC downgrade races transfer initiation | **Reserved for Phase 06:** Phase 02 proves coherent versioned capability facts and fail-closed consumer interface; no transfer initiation exists. |
| 13 | Closure blocked by active hold/open review | **Split:** open-review prerequisite model may be tested in Phase 02; hold and account-closure end-to-end are reserved for Phase 04 + Phase 11. |
| 14 | Notice changes while onboarding tab is stale | **Executable (S07/S10):** server rejects or requires current applicable acknowledgement independent of browser state. |
| 15 | Explanation uses stored policy/factors, not current recomputation | **Executable (S05/S10):** mutate current policy after decision and prove explanation remains bound to stored version/factors. |

Reserved tests are named fail-closed integration obligations, not waived requirements or simulated financial implementations.

## Exact acceptance journey and closure boundary

The Phase 02 acceptance journey remains the canonical one:

> A reviewer can complete synthetic onboarding, trigger deterministic provider outcomes, review a case, apply overlapping restrictions, attempt a mass-assignment attack, change a contact point under step-up, inspect consent/version evidence, and run a retention dry run without damaging financial references.

S10 must make each clause reproducible and inspect durable evidence:

1. a synthetic customer principal becomes linked to exactly the ratified Customer aggregate and completes a resumable profile flow;
2. named simulator scenarios demonstrate submitted, provider-pending, needs-action/review, approved/rejected and late-contradictory behavior;
3. an authorized workforce reviewer sees only purpose-bound masked fields/evidence references and records a reasoned immutable decision;
4. two independent restrictions compose, a concurrent removal cannot clear the other, and browser state cannot authorize the command;
5. an unknown-field attempt to set tier/restriction status is rejected and audited without mutation;
6. contact change requires exact fresh step-up, delay and server-side action/session re-evaluation;
7. applicable notice presentation/acknowledgement and optional preference history show immutable versions and stale-tab handling;
8. retention dry run produces the same manifest for the same policy/snapshot and performs no deletion;
9. Customer/Audit/object/job state introduced by the phase survives the applicable isolated restore/replay checks;
10. every absent later-phase financial/data-right consumer remains fail closed and is reported as a limitation, not demo theater.

Phase closure also requires exact traceability evidence, contract/generated-client conformance, authorization matrix, migrations/recovery, adversarial/concurrency/failpoint/browser/accessibility tests, telemetry/alert procedures, exercised runbooks, sanitized evidence, and claims review. A screenshot, document, schema, passing unit test alone, or simulator happy path cannot close a requirement.

Public content may describe only evidence that actually ran and must retain the exact disclaimer above. It may not claim real KYC, Nigerian compliance, production readiness, independent audit/review, secure-by-default guarantees, real-fund suitability, transaction scale, availability, or financial enforcement by absent consumers.

## Evidence, status, and next checkpoint

Phase 02 evidence is additive under `evidence/phase-02/`. Every artefact records evidence/requirement/threat/test IDs, exact source/tree/environment identity, deterministic seed/time where applicable, reproduce command, expected/observed result, sanitization, SHA-256 integrity, limitation and revalidation date.

P02-S01 uses `UNCOMMITTED_WORKTREE(base=f28bac694d7dacd4ec3b23f69f258ee9da524a30)` in its pre-commit catalogue. Later post-commit evidence must be added, never overwrite or relabel this historical pre-commit fact. Phase 00 and Phase 01 catalogues remain historical read-only inputs.

The exact next checkpoint is P02-S02. It must close `P02-D01..P02-D24`, reconcile OpenAPI/AsyncAPI/event-catalogue scope, publish typed ownership/authorization/privacy/state/idempotency/failure rules, run contract/manifest/generated-client/evidence canaries, and still leave all runtime requirements `Planned`. No P02-S03 migration or product implementation begins in the same slice.
