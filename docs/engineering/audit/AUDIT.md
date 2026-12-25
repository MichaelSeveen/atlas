# Atlas audit — findings

| | |
|---|---|
| Date | 2026-12-24 |
| Revision audited | `ab82bcb` on `codex/phase-01-plan` (two commits ahead of `main` at `f28bac6`) |
| Method | Seven independent line-by-line sub-audits (HTTP edge, identity domain, identity persistence and SQL, operations/audit/platform, tests, scripts/CI/deploy, docs/process/PRD), then spot-verification of the highest-impact claims against the code, CI history and upstream release notes |
| Changes made by the audit | None. No tracked file was created, edited or deleted before this folder was written |

This file is the evidence, and it describes revision `ab82bcb`, not today. The decisions it forced are answered in [DECISIONS.md](../DECISIONS.md); the fixes are in [PLAN-REMEDIATION.md](PLAN-REMEDIATION.md). The findings that stages R0 and R1 closed are closed ([remediation/R1.md](remediation/R1.md) is the record): a path this file cites under `scripts/`, `evidence/`, `docs/adrs/` or `internal/architecture/` no longer exists and is in the history of `main` at revision `ab82bcb`.

## How to read a finding

**Severity** — `Critical`: contradicts the project's central claim or blocks all progress. `High`: exploitable, loses data, or makes a gate meaningless. `Medium`: wrong behaviour under realistic conditions. `Low`: cost without risk.

**Status** — how sure we are:

| Mark | Meaning |
|---|---|
| **V** | Verified by the lead auditor by reading the cited lines or running the cited command |
| **R** | Reproduced by a sub-auditor with a throwaway test against an overlay copy of the repo |
| **A** | Reported by a sub-auditor from reading the code; not independently re-checked |
| **D** | Derived by reasoning; not reproduced. **Write the failing test before touching the code** |

**Fix** — the work package in the remediation plan that closes it.

---

## 1. Verdict

Atlas today is a well-documented identity service with no money in it, wrapped in a process that costs more than the product and proves less than it says.

1. **The repository proves process, not product.** 84 commits between 2026-07-20 and 2026-08-09 produced 18,813 lines of production Go, 15,494 lines of Go tests, 6,810 lines of PowerShell, 16,476 lines of Markdown and 136 evidence files. There is no ledger, wallet, transfer or any other financial code. 36% of commits bind evidence; 13% add product behaviour. Nothing has been committed since 2026-08-09.
2. **"Phase 01 complete, all thirty IAM requirements Verified" rests on tests that do not run.** With no services available, `go test ./...` passes while `internal/identity/persistence` sits at 2.9% coverage and `internal/operations/persistence` at 0.0%. The database-backed tests call `t.Skip` unless `ATLAS_P01_*` variables are set; no workflow sets them and no workflow calls any `verify-p01*` script.
3. **The security-first claim is contradicted by the repository's own state.** The toolchain (Go 1.25.12) is past end of life. The nightly job reported 31 reachable vulnerabilities every night from 2026-08-14 until it was disabled. Dependabot alerts are off, all 18 open Dependabot PRs are red, and CodeQL results are never uploaded. The frontend runtime, Bun 1.3.0, is fourteen months and at least five security releases behind, and no scanner looks at it. The login flow has a CSRF hole and 14 of the 30 implemented operations write no access log.
4. **Some gates cannot fail and others cannot pass.** `verify-s08.ps1` prints hard-coded `PASS` lines. A "mutation canary" throws inside its own `try` and catches itself. Two Phase 02 gates fail the moment Phase 02 work exists. A policy test freezes `cmd/worker/main.go`, so the outbox worker the roadmap requires cannot be written without editing a test first.
5. **The code is over-built where building is cheap and under-built where it matters.** There are 35 fallible ID-generation call sites, 12 nil-dependency guards, an entropy-injection layer, a hand-rolled router and a hand-rolled logger. There is no transaction retry, no request deadline, no correct error-to-status mapping, no graceful shutdown ordering, and no test that sends a real HTTP request through a real database.
6. **A real engineer is visible underneath.** The session cookie design, CSRF binding, concealment-as-404, one-time secret handling, role-separated PostgreSQL access, PITR drill and digest-pinned images are correct and worth keeping. Section 2 lists what must survive the rewrite.

**The nightly job** was not flaky. It was the only gate in the repository telling the truth, and it was switched off. See finding P01.

---

## 2. What must be preserved

Rewrites lose things. Every item below is correct today and must still be true after remediation; the remediation plan turns each into a named test.

**HTTP edge**
- `__Host-` session cookie with `Secure`, `HttpOnly`, `SameSite`, `Path=/`; duplicate cookie or header rejection; refusal of requests carrying both `Authorization` and a session cookie.
- HMAC CSRF token bound to session ID and rotation version.
- Exact-match `return_to` allow-list; exact-origin CORS with `Vary`.
- Concealment of inaccessible resources as 404; `X-Authorization-Decision-Id` set before error mapping.
- One-time secret responses that replay as metadata with the secret redacted.
- Strict content-type and trailing-content rejection; body rejection on GET/DELETE and on execute endpoints.
- All `http.Server` timeouts, the 16 KiB header cap, security headers, templated routes (never raw paths) in metrics and logs.

**Identity**
- Secrets stored as digests only; atomic single-use OIDC transaction (`UPDATE … RETURNING`); nonce and S256 PKCE.
- Session rotation on login, step-up, tenant switch and invitation acceptance; acceptance-only bootstrap session.
- RS256-only ID tokens with issuer and `at_hash` checks.
- Default-deny authorization with concealment and field masking; authority re-checked inside the transaction; `authorizationVersion`.
- Audit rows written in the same transaction as the change, including denials.
- Atomic Lua rate counters with bounded fail-closed fallback; injected clock; existing fuzz targets.

**Database and operations**
- Separate `atlas_migration`, `atlas_api`, `atlas_worker`, `atlas_reporting_read`, `atlas_backup` roles with per-role `lock_timeout`, `statement_timeout` and `idle_in_transaction_session_timeout`.
- Insert-only grants on audit tables.
- The backup, WAL and point-in-time-restore drill; the constrained-pool test; the lock-timeout test; the migration-lane test.
- Digest-pinned container images; keyless signing and provenance on release.

**Unit tests worth keeping as they are:** `money`, `identifier`, `environment` config parsing, `oidc`.

---

## 3. Security

| ID | Sev | Status | Finding | Evidence | Fix |
|---|---|---|---|---|---|
| S01 | High | V | **Login CSRF.** `beginLogin` sets no cookie, only `Location` and 303. `completeLogin` takes `state` and `code` from the query string with nothing binding them to the browser that started the flow. An attacker completes their own login up to the callback and sends the victim the callback URL; the victim is silently signed in as the attacker. | `cmd/api/internal/server/identity_handlers.go:655-687`, `:689-717` | R4-1 |
| S02 | Medium | V | **Cross-site logout.** A malformed callback clears the session cookie, so any page can sign a user out with one top-level navigation or image tag. | `identity_handlers.go:698`, `:704`, `:714` | R4-1 |
| S03 | High | V | **14 of 30 operations write no access log.** The logger validates the method and route against an allowlist that lacks `PATCH` and four route templates; the caller swallows the rejection. A unit test asserts that `PATCH` is rejected. The unlogged set includes privileged mutations. | `internal/platform/logging/logger.go:102-116`, `cmd/api/internal/server/telemetry.go:130-133`, `logger_test.go:58` | R2-5, R3-1 |
| S04 | High | V / A | **Step-up assurance is inconsistent.** Completion of a step-up rejects only the baseline level, so level 2 passes. Enforcement points are reported to demand the phishing-resistant level, and the local Keycloak realms define only levels 1 and 2. Either step-up can never satisfy enforcement, or enforcement is weaker than documented; both are wrong. | `internal/identity/session.go:720` (V); `identity_handlers.go:1031-1034`, `internal/identity/persistence/credential.go:540` (A) | R4-1, decision D-10 |
| S05 | Medium | V / A | **`auth_time` and `max_age` are not enforced.** Absolute session expiry is computed from the callback time, not from when the user actually authenticated. `prompt=login` and `max_age=0` are sent only for step-up; workforce login requests level 1. | `internal/identity/session.go:745`, `internal/identity/oidc/client.go:126-134` | R4-1 |
| S06 | Medium | V | **Raw OIDC `state` and `nonce` stored at rest** inside `authorization_url` in `step_up_challenge_requests`. Everything else in this module stores digests. | `internal/identity/persistence/session.go:423-437` | R4-1 |
| S07 | High | V / A | **Rate limiting happens after authentication succeeds** and not at all on anonymous `/v1/auth/login` and `/v1/auth/authentication`. An attacker guessing credentials is never limited. The contract promises 429 on these routes. | `internal/identity/credential.go:410-445` (V); `docs/atlas-prd/03-contracts/openapi.yaml:194` (A) | R3-4 |
| S08 | Medium | A | **No trusted-proxy handling.** `request.RemoteAddr` feeds the network bucket, which is 60/min while the per-key limit is 120/min, and IPv6 addresses are hashed whole rather than by /64. Behind any proxy every client shares one bucket; without one, IPv6 clients have unlimited buckets. | `identity/credential.go`, `ratelimit/redis.go` | R3-4 |
| S09 | Medium | V | **API credentials ignore organization status** and take a row lock on every authentication, serialising concurrent requests that use the same key. | `internal/identity/persistence/credential.go:400-407` | R4-6 |
| S10 | High | V | **A checker cannot see what they approve.** The approval response exposes `payload_digest` and no payload. Maker-checker where the checker approves a hash is not a control. | `cmd/api/internal/server/approval_handlers.go:41-55` | R4-5 (the response), R5-3 (the screen) |
| S11 | High | V | **Approval idempotency replay is not scoped to the approval.** A stored decision can be replayed against a different approval ID. | `internal/operations/approval.go:494-498`, `internal/operations/persistence/decision.go` | R2-7, R4-5 |
| S12 | Medium | V / A | **Failures are reported as the wrong thing.** A database outage during callback returns 401 and logs the user out; unmapped errors return a retryable 503 with no log line; every token-exchange failure becomes "provider unavailable"; a failed update is reported as a conflict. | `identity/session.go:691-694`, `identity/persistence/session.go:804-806`, `identity/oidc/client.go:178-180`, `identity/persistence/credential.go:253-255` (V); `identity_handlers.go:1140-1142`, `approval_handlers.go:563-565` (A) | R3-1, R4-1 |
| S13 | Medium | V | **Replaced-session lookup has no `status = 'active'` predicate.** Impact not established. | `internal/identity/persistence/session.go:590-596` | R4-1 (test first) |
| S14 | Medium | V | **Integrity alert can be triggered by user input.** The integrity metric increments whenever a decision reason equals one of several system strings, which a user can type. The same function increments approval metrics on reads. Alerts `P01-S07-ALR-002` and `-003` are therefore noise. | `approval_handlers.go:473-505`, `:522-530` | R4-5 |
| S15 | Medium | V | **Browser requests carrying `X-Atlas-Purpose` fail CORS.** The header is sent by the web client for member lists and is absent from the allow-list. That this went unnoticed shows the real browser path is untested. | `cmd/api/internal/server/cors.go:116-124` | R3-1 |
| S16 | Low | V | Credential mutations answer 400 for a missing cookie or CSRF token instead of 401/403. | `credential_handlers.go:179-202` | R3-3, R4-6 |
| S17 | Low | A | Clients can switch tracing off: an untrusted `traceparent` is honoured under `ParentBased(AlwaysSample())`. | `cmd/api/internal/server/telemetry.go` | R2-5 |
| S18 | Medium | A | **Panics vanish.** The recovery middleware discards the panic value and stack; one `defer func(){ _ = recover() }()` hides provider-client panics. | `middleware.go:272-273`, `identity/oidc/client.go:302` | R3-1, R4-1 |
| S19 | High | V | **Time bomb.** Feature-flag declarations carry an expiry of 2027-07-21 that is checked at start-up against wall-clock time by the API, worker, simulator and `envctl`. On that date every process refuses to start. No flag gates any behaviour. | `internal/platform/environment/config.go:345-370` | R2-4 |
| S20 | Medium | V | Pool capped at 4 connections with `sslmode=disable` hard-coded. | `internal/platform/database/pool.go` | R2-1, R2-4 |
| S21 | Critical | V | **Known-vulnerable build.** govulncheck reports 31 reachable vulnerabilities in 4 modules and the standard library on `f28bac6`. Go 1.25 left support when 1.27 shipped (August 2026); current stable is 1.27.5. The version string `go1.25.12` is hard-coded in 23 tracked files. | nightly run 49807674563; `go.mod`; `git grep -l 1.25.12` | R0-1 |
| S22 | High | V | **Security signals are switched off.** Dependabot alerts are disabled for the repository. CodeQL runs with `upload: never`; results exist only as a build artifact nobody opens. | GitHub API; `.github/workflows/ci.yml:121-131` | R0-3, R0-4 |
| S23 | Medium | V | **MinIO is unmaintained.** The community edition went source-only in October 2025 and the upstream repository was archived on 2026-04-25. The stack pins an image that will never be patched, for a service no Go code uses. | `deploy/local/compose.yaml:96-97`; `go.mod` has no S3 client | R1-5 |
| S24 | Low | A | The local PostgreSQL container is handed the CSRF and transaction signing keys. | `deploy/local/compose.yaml:29-30` | R1-5 |
| S25 | Low | A | Email digests are unkeyed SHA-256, so a database dump permits offline dictionary recovery of addresses. The keyring is wired with a single version and the "key wiping" code has no effect on the Go heap. | `identity/session_crypto.go` | R4-1 (key ring), R4-4 (keyed digest) |
| S26 | Medium | V | A table grant in the first identity migration is wider than any code path needs. | `db/migrations/000003_phase_01_identity_persistence.sql:223` | R4-7 |
| S27 | Medium | V | **An administrator can never be removed.** Removal refuses every `merchant_admin` and `merchant_security_admin` target, and no approved change may touch a security administrator. The code says why: the rule that would guard it (an organization keeps an administrator) was never specified. A departed administrator keeps every permission until their account at the identity provider is disabled. | `identity/persistence/membership_revocation.go:169`, `identity/persistence/approval.go:397` | decision D-22; no package until it is taken |
| S28 | High | V | **The frontend runtime is fourteen months behind.** Bun is pinned to 1.3.0, of October 2025. `apps/web/src/server.ts` is an HTTP server on that runtime, and at least five later releases carry security fixes to its HTTP, TLS and package-manager code. Nothing reports the lag: govulncheck reads Go modules, and Dependabot reads the packages in `package.json`, not the runtime. | `apps/web/package.json`, `apps/web/Containerfile` | R1-8, decision D-23 |
| S29 | Low | V | **Invitation acceptance tells an absent invitation from someone else's.** For an invitation that exists and is not the caller's, the response carries `X-Authorization-Decision-Id`; for one that does not exist, it does not. Anyone holding an acceptance-only session can test invitation identifiers. | `identity/persistence/organization.go:844-866`, `:1036-1057`; `cmd/api/internal/server/identity_handlers.go:385` | R4-4 |
| S30 | Medium | V / D | **A sign-in can complete with nobody at the keyboard.** The authorization request asks the provider to authenticate the person only for a step-up: a sign-in sends neither `prompt=login` nor `max_age`. Signing out ends the Atlas session and leaves the provider's own session alive. So on a shared computer **Sign in** signs the last person back in without a password, and so does a link on any other site to `GET /v1/auth/login`. The lines were read; the behaviour against a running provider was not reproduced here. | `internal/identity/oidc/client.go:126-133`, `cmd/api/internal/server/identity_handlers.go:816-823` | R4-1 |
| S31 | Low | D | **A late refusal signs out the session that replaced the refused one.** Every 401 for an expired or a revoked session tells the browser to drop the session cookie, and that instruction names the cookie, not its value. A request sent just before a step-up or a switch of organization completes is refused for the old session after the browser already holds the new session's cookie, and the removal takes the new one. Two tabs are enough. The web app adds a second way: a 401 from the session list makes a tab tell every other tab that the session is invalid, and they sign out without asking the API. Each route gets the corrected behaviour when R4 converts it, and in the web app only `GET /v1/me` ends a session, for a page that knew one. | `cmd/api/internal/server/identity_handlers.go:1095-1100`, `apps/web/src/product-app.tsx:153-162`, `:379-381`, `:96-109` | R3-3, R5-3 |

---

## 4. Correctness and reliability

| ID | Sev | Status | Finding | Evidence | Fix |
|---|---|---|---|---|---|
| C01 | High | V | **Shutdown closes the database pools while requests are still draining.** In-flight requests fail mid-transaction on every deploy. | `cmd/api/main.go:129-142` | R3-6 |
| C02 | High | V / A | **SERIALIZABLE transactions are never retried.** Six code paths open SERIALIZABLE transactions; a serialization failure (SQLSTATE 40001), which PostgreSQL raises by design under contention, surfaces to the client as an error. | `identity/persistence/session.go:487` (retry absence V); `membership_revocation.go:50`, `membership_role.go:48`, `organization.go:432`, `:785`, `operations/persistence/postgres.go:189` (isolation V, retry absence A) | R2-1, R4-4, R4-5 |
| C03 | High | V | **Every authenticated request is a write transaction.** Session authentication costs 6 round trips and a row update; a role change costs 19. With a 4-connection pool and no request deadline, a handful of slow requests stall the API. | `identity/persistence/session.go` (`Authenticate`); `database/pool.go` | R3-1, R3-3, R4-2 |
| C04 | Medium | A | No request deadline; `io.ReadAll` buffers each body; readiness fans out to every dependency on every call. | `middleware.go:293`, `server.go` | R3-1, R3-6 |
| C05 | High | A | **Idempotency is implemented four different ways across eleven tables.** One `PATCH` endpoint applies two different key rules. Handler "replay" tests pass because the fake store replays any key. | `db/migrations/000007…000015`; `identity_handlers_test.go:899,921,941,1022`; `approval_handlers_test.go:45` | R2-7 |
| C06 | High | V | **The served contract version is wrong and no test can notice.** The server reports `2026-07-20`; the OpenAPI document says `2026-07-23`. The test compares the constant with itself. | `cmd/api/internal/server/server.go:24`, `docs/atlas-prd/03-contracts/openapi.yaml:4`, `server_test.go:102` | R3-5 |
| C07 | High | V | **A breaking contract change can be laundered in two pushes.** CI compares against `github.event.before`, the previous push, not against `main`. The step is named "Compare canonical contracts to main". The comparison itself detects removals only. | `.github/workflows/ci.yml:26-40`, `:64-66`; `internal/contractcompat/compat.go` | R1-3 |
| C08 | Medium | V | Ordinary merchant login fails when the email claim does not parse, although login does not need the email. | `internal/identity/session.go:749-754` | R4-1 |
| C09 | Medium | A | The idle-timeout policy parameter is ignored; the store hard-codes its own table. Two sources of truth, one of them dead. | `identity/persistence/session.go:1427-1438` | R3-3 (one table for new code), R4-6 (old copies deleted) |
| C10 | Medium | A | Compensation errors are swallowed during login failure handling. | `identity/session.go:586-591`, `:600-605` | R4-1 |
| C11 | Medium | V / A | Approval cancellation checks permission and state in an order that leaks state (403 vs 409); approval routes flatten expired and revoked sessions into one answer. | `operations/approval.go`, `approval_handlers.go` | R4-5 |
| C12 | Medium | V | **Readiness depends on services nothing uses.** The probe TCP-dials NATS and MinIO; the API goes unready when either is down. | `internal/platform/environment/probe.go:15-49` | R1-5 |
| C13 | Medium | A | The rate limiter hides Redis failure behind 1-second timeouts and a per-process fallback, so limits silently become per-replica. Keys have no hash tag, so the Lua script breaks on Redis Cluster. | `identity/ratelimit/redis.go` | R3-4 |
| C14 | Medium | R | **JSON decoding is lax.** `null`, `{}`, duplicate keys and case-variant keys are accepted; a required field (`include_current`) can be omitted. | `middleware.go`, `openapi.yaml:3533` | R3-2 |
| C15 | Medium | V | Verifier and remote key set are rebuilt on every login, so each login fetches the provider's keys. | `identity/oidc/client.go:185-192` | R4-1 |
| C16 | Low | A | Start-up failures print a fixed string and discard the cause. | `cmd/api/main.go:35-37`, `cmd/envctl`, `cmd/dbctl` | R2-5, R3-6 |
| C17 | — | D | Two concurrency defects in membership and approval persistence were derived by reasoning and not reproduced. Do not fix on trust. | sub-audit findings D04, D05 | R4-1, R4-4, R4-5 (test first) |

---

## 5. Go code quality (clean-go)

Measured against `.agents/skills/clean-go/SKILL.md`. Rule numbers refer to that file.

| ID | Rule | Status | Finding | Evidence | Fix |
|---|---|---|---|---|---|
| G01 | 9, 72 | A | `identity.Service` is a god object: 13 fields, 22 exported methods; the package declares 85 struct types. | `internal/identity/session.go`, `organization.go`, `credential.go` | R4-1, R4-2, R4-4, R4-5, R4-6 |
| G02 | 6, 52 | A | The authenticate-and-authorize prologue is copied 13 times and has drifted (`RevokeForSecurity` omits the acceptance-only check). The step-up freshness rule is copied 4 times with different constants. | `identity/persistence/session.go:1126-1130`, `organization.go:682-686`, `approval.go:136-140`, `credential.go:540-543` | R2-6, R3-3, R4-3, R4-6 |
| G03 | 46 | V | A hand-rolled router does what `net/http.ServeMux` has done since Go 1.22. | `cmd/api/internal/server/handlers.go:126-293` | R3-1 |
| G04 | 6 | A | Handler preamble is copy-pasted: correlation 12×, cookie 13×, CSRF 9×, idempotency 7×, decode 8×. | `identity_handlers.go`, `approval_handlers.go`, `credential_handlers.go` | R3-1…R3-3 |
| G05 | 3, 4, 57 | A | 12 nil-dependency guards that return different statuses; an "optional everything" server; `safe*` wrappers that recover and continue. A server that starts without its database is not a mode worth supporting. | `server.go`, `telemetry.go:64-66` | R3-6 |
| G06 | 11, 23 | V / A | ID generation returns an error at about 35 call sites and is injected through an `IDGenerator` plus an entropy source. `crypto/rand` does not fail. | `internal/platform/identifier/id.go`, callers | R2-3, R4-7 |
| G07 | 1 | V | `any` used for nullable JSON fields. | `approval_handlers.go:41-55` | R3-2, R4-5 |
| G08 | 3, 12 | A | Functions return a populated result together with an error; wrappers discard the cause. | `identity/application/runtime.go:30-37` | R4-6 |
| G09 | 9, 10, 72 | V / A | **Dead or speculative code:** `MembershipRepository` (113 lines, no caller), `secret.Store` (249), `platform/actor` (65), `environment/flags.go` (57), `identity/seed.go` (361 lines of test data in a production package) and `environment/seed.go` (130), `ApprovalTransaction interface{ pgx.Tx }`, identical 66-line `worker` and `simulator` mains. | file list | R2-4, R2-6, R2-8, R4-4, R4-7 |
| G10 | 39, 46 | A | A 236-line logging package and a 134-line error package re-implement `log/slog` and `errors`. | `internal/platform/logging`, `internal/platform/domainerror` | R2-5, R2-9, R4-7 |
| G11 | 9 | A | Two authorization systems. One compares permission sets for exact equality, so adding a permission in a migration denies everyone until every role is updated. | `internal/identity/authorization.go` | R4-3, R4-6 |
| G12 | 15 | R | **The architecture checker does not check.** It missed 14 of 14 seeded bypasses (type alias, pointer, generic, `strconv.ParseFloat`, unlisted names, code under `cmd/`, `time.Since`, any directory named `evidence`) and flags `FeedbackRatio` because it contains "fee". | `internal/architecture/checker.go` (`:78` for the skip) | R1-2, R1-3 |
| G13 | 21, 22 | A | Struct explosion and duplicate mappers between handler, service and store types that carry the same fields. | `identity`, `operations` | R4-4, and each R4 package for its own types |
| G14 | 67 | A | About 690 of 2,600 handler-test lines are hand-written fake stores, which is where finding C05 hides. | `cmd/api/internal/server/*_test.go` | R3-5 |

**Size against a conforming design** (production lines):

| Area | Now | Target | Note |
|---|---|---|---|
| `cmd/api/main.go` | 237 | ~130 | no optional modes |
| `server/server.go` + `handlers.go` + `middleware.go` + `telemetry.go` | 1,076 | ~430 | ServeMux, one middleware chain, slog |
| `server/identity_handlers.go` | 1,299 | ~620 | preamble moves to middleware |
| `server/approval_handlers.go` + `credential_handlers.go` | 818 | ~440 | |
| `internal/identity` (all) | 8,859 | ~4,500 | split by aggregate, one prologue, no fakes-shaped seams |
| `internal/operations` (all) | 2,172 | ~900 | one approval type does not need four persistence files |
| `internal/platform` (all) | 2,880 | ~1,400 | delete `actor`, `secret`, `flags`, `logging`, `domainerror`, `seed` |
| `internal/architecture` | 403 | 0 | replaced by the compiler and a linter |

---

## 6. Database and migrations

| ID | Sev | Status | Finding | Evidence | Fix |
|---|---|---|---|---|---|
| D01 | Medium | V | The migration linter is a word blocklist over raw SQL text. It bans the phrase `security definer` outright (which the ledger legitimately needs) and cannot see real hazards such as a `NOT NULL` column added without a default or an index built without `CONCURRENTLY`. | `internal/platform/migration/manifest.go` | R2-2 |
| D02 | Medium | V | Identifiers are random 26-character strings stored as `text` primary keys with the database's default collation. They are not time-ordered (the PRD says "time-sortable"), so every insert lands on a random index page, and each key costs 30+ bytes where a `uuid` costs 16. | `internal/platform/identifier/id.go`; all migrations | R2-3, R4-7, decision D-07 |
| D03 | High | A | Eleven idempotency tables, four techniques (see C05). | migrations 7–15 | R2-7 |
| D04 | Medium | V | Every migration needs a sidecar `.metadata.json`, an entry in `MANIFEST.sha256`, and an edit to a literal migration count (`'15'`) in four shell files. Commit `2223e94` exists only to repair that count. | `db/migrations/`, `db/tests/*.sh` | R2-2 |
| D05 | Medium | A | Columns constrained by `CHECK` to a single constant; grants wider than use (S26). | migrations 3–15 | R4-5, R4-6 (the columns), R4-7 (the grants) |
| D06 | Medium | V | Isolation level is chosen per call site with no written rule: SERIALIZABLE in six places, READ COMMITTED in eleven. There is no written rule for isolation or lock ordering, which the ledger cannot be built without. | isolation census in C02 | R2-1, decision D-08 |
| D07 | Low | V | Migrations are applied by a shell script that pipes files to `psql`; the Go `dbctl` binary does not migrate. Tests therefore cannot create a schema without a shell and a container. | `db/tools/apply-migrations.sh`, `cmd/dbctl/main.go` | R2-2 |

---

## 7. Tests

| ID | Sev | Status | Finding | Evidence | Fix |
|---|---|---|---|---|---|
| T01 | Critical | V | **The database tests do not run in CI.** Twelve skip sites; only `probe_integration_test.go` is ever enabled (through `ATLAS_S08_DATABASE_INTEGRATION`). A green build means the SQL was not executed. | `internal/identity/persistence/*_integration_test.go`, `operations/persistence/approval_integration_test.go:42`, `ratelimit/redis_test.go:20` | R0-2 |
| T02 | High | A | **59 of 221 test functions (about 3,800 lines) assert on repository text** — file names, document sentences, version strings, script contents — rather than behaviour. | `internal/architecture/*_test.go`, `tests/contract/*` | R1-2 |
| T03 | High | A | **No contract test sends an HTTP request.** "Contract tests" parse YAML. | `tests/contract/openapi_test.go`, `phase01_contract_test.go` | R3-5 |
| T04 | High | A | Tests that block the roadmap: one freezes `cmd/worker/main.go`, the migration manifest and environment config; two fail as soon as Phase 02 progresses; one forbids `pull_request:` triggers in workflows. | `phase00_gate_policy_test.go:224`, `phase02_handoff_prompt_test.go:112`, `tests/contract/phase02_contract_test.go:396`, `solo_maintainer_policy_test.go:84` | R1-2 |
| T05 | Medium | A | The privilege policy test greps migrations 3–15 by number, so migration 16 is unchecked. | `internal/architecture` | R1-2, R2-2 |
| T06 | Medium | A | Fake stores ignore time, and persistence "tests" re-state the query they test. | `internal/identity/*_test.go` | R4-6, after each R4 package has deleted its own fakes |
| T07 | Medium | A | Integration tests share one database, ignore cleanup errors, and run 300–800 lines in a single function, so one failure hides the rest. | `organization_integration_test.go` and siblings | R2-2, R4-4 |
| T08 | Medium | A | Wall-clock and timing-threshold assertions (for example a concealment-timing bound). These fail on a loaded runner and prove nothing on a quiet one. | `organization_integration_test.go:420` | R4-4 |
| T09 | Medium | A | The browser acceptance test stubs every `/v1/**` call and uses identifiers the server never issues. It tests the stub. | `apps/web/browser/phase01-acceptance.ts` | R5-4 |
| T10 | Low | A | Fuzz targets exist and are run by no workflow. | `FuzzParseAPICredentialFailsClosed` and others | R1-4 |
| T11 | Low | V | Empty directories `tests/{architecture,chaos,integration,performance,security}` exist because a layout test requires them. | `TestRepositoryLayout` | R1-2 |
| T12 | — | V | Cold `go test ./... -cover` takes 11 m 14 s on the development laptop, almost all compilation. Race detection is unavailable locally (`CGO_ENABLED=0`) and in CI covers only three package trees. | local run; `scripts/verify-s07.ps1:44` | R1-3 |

---

## 8. Scripts, CI and supply chain

| ID | Sev | Status | Finding | Evidence | Fix |
|---|---|---|---|---|---|
| P01 | Critical | V | **The nightly job was right.** 140 failures and 10 successes. From 2026-08-14 it failed every night at `scripts/verify-s07.ps1:24` because govulncheck found reachable vulnerabilities on an unmaintained toolchain. It was then disabled. The failure was the product working; the defect is that nobody was told in a way that could be acted on (no issue, no owner, one red X among many). | `gh run list --workflow atlas-nightly`; run 49807674563 | R0-1, R1-4 |
| P02 | High | V | **Gates that print success without measuring it.** `verify-s08.ps1` emits literal `…=PASS` lines; its `finally` block throws a shutdown message over the real error. | `scripts/verify-s08.ps1:95-101`, `:63-71` | R1-3 |
| P03 | High | V | **A canary that kills itself.** The "mutation" throws inside its own `try`; its own `catch` records `KILLED`. It cannot report survival. The four catalogue canaries are tautologies implemented four times. | `scripts/test-p01-s09-runbook-exercises.ps1:53-64` | R1-3 |
| P04 | High | A | **Self-invalidating gates.** One Phase 02 gate throws once Phase 02 paths exist in OpenAPI, which commit `ab82bcb` added. Another throws once customer code exists. | `scripts/verify-p02-s01.ps1:131-138`, `verify-p02-s02.ps1:233-237` | R1-3 |
| P05 | Medium | A | 39 of 58 scripts (about 5,095 lines) are reachable from no workflow. One push runs `go test ./...` three times, `go vet` three times and `bun install` three times. The Go build cache is defeated by overriding `GOCACHE`. | `.github/workflows/*.yml`, `scripts/verify-s07.ps1:19-20` | R1-3 |
| P06 | High | V | **Dependency automation is self-defeating.** Every one of 18 Dependabot PRs fails because version numbers are duplicated in lock files and asserted by tests: `deploy/images.lock.json`, `.github/actions-lock.json`, `tools/*.lock.json`, exact npm versions in `checker_test.go:297-315`, and a pinned `libgcc` apk version. A bump can never be green without a human editing three other files. | PRs #35–#37 logs; `internal/architecture/checker_test.go` | R0-3, R1-3 |
| P07 | Medium | A | Version pins are duplicated: Go in three places plus 23 literals, Bun `1.3.0` in about 12, the contract version in 4. | repository-wide grep | R1-3, R2-4 |
| P08 | Medium | A | Release rebuilds images after scanning them, so the scanned artefact is not the published one. The frontend SBOM is hand-written. | `.github/workflows/release.yml` | R1-4 |
| P09 | Medium | A | A script wipes local volumes without asking. Persona "journeys" assert only denials; no merchant-developer journey exists. The Keycloak realm JSON and a 634-line configuration script describe the same realm twice and have drifted. | `scripts/p01-s04.ps1:19-22` and siblings | R1-3, R1-5, R5-4 |
| P10 | Medium | V | The repository forbids Node.js, and a browser-test script requires `node`. | `AGENTS.md`; `scripts/test-p01-s09-browser.ps1:19` | R5-4, decision D-13 |
| P11 | Low | A | The NATS "proof" only fetches two monitoring endpoints. Nothing publishes or consumes. | `scripts/s05.ps1:81-100` | R1-5 |
| P12 | Medium | V | Branch protection requires five status contexts by exact job name with strict mode on. Any CI restructuring must rename the required checks in the ruleset in the same change, or every PR blocks. | GitHub ruleset | R1-3 (owner action) |

---

## 9. Frontend

| ID | Sev | Status | Finding | Evidence | Fix |
|---|---|---|---|---|---|
| F01 | Medium | V | One 911-line component file holds every screen. | `apps/web/src/product-app.tsx` | R5-3 |
| F02 | Medium | V | Data is fetched in `useEffect` with no cancellation, so responses race and set state after unmount. | `product-app.tsx` | R5-2 |
| F03 | Medium | V | `response.json() as T` trusts the network; `APIError` is built by mutating a cast object because classes are banned, including `class extends Error`. | `apps/web/src/api.ts` | R5-2, decision D-12 |
| F04 | Medium | V | The modal is a styled `div`: no focus trap, no Escape, no inert background. | `product-app.tsx` | R5-3 |
| F05 | Medium | V | The entry point refuses every origin except `127.0.0.1`; static assets are served `no-store`. | `apps/web/src/main.tsx`, `server.ts` | R5-1 |
| F06 | Medium | V | There is no linter (`lint` is `tsc --noEmit`) and no component test. | `apps/web/package.json` | R5-1 |
| F07 | Low | V | React error boundaries require a class component; the blanket class ban makes one impossible, so a render error blanks the app. | `AGENTS.md`, `TestFrontendUsesFunctionComponentsOnly` | R5-3, decision D-12 |
| F08 | Medium | V | **Two things the API does have no screen, and one cannot be started from a page at all.** The app creates an invitation and discards its acceptance token (the screen says only that it "was returned only in this response"); there is no page that accepts one; and `beginOrganizationInvitationAuthentication` takes a JSON body and answers `303`, which a page's `fetch` cannot follow to another origin and a plain form cannot send. An administrator's session revocation has no screen either. No browser run has completed either flow: `apps/web/browser/phase01-acceptance.ts` attempts neither. | `apps/web/src/product-app.tsx:464-477`, `apps/web/src/api.ts`, `openapi.yaml:270`, `:463-486` | R5-4 (both driven through the API, and said so); decision D-24 |
| F09 | Medium | V | **Sign-out is shown as done whatever the API answered.** `logout` swallows every error, then shows the signed-out page and tells the other tabs. When the request was refused (a CSRF token that went stale after a step-up in another tab) or never arrived, the session and its cookie are still live, and whoever opens the page next is signed in. | `apps/web/src/product-app.tsx:140-151` | R5-3 |

---

## 10. Documentation, plan and process

| ID | Sev | Status | Finding | Evidence | Fix |
|---|---|---|---|---|---|
| M01 | High | A | Documentation and evidence outweigh production Go 1.42 to 1. 48 of 84 commits touch `evidence/`; 46 touch the PRD manifest. | `git log --stat` | R1-1, R1-6 |
| M02 | High | A | 399 requirement rows: 64 Verified, 3 deviations, 332 Planned. The OpenAPI document describes 90 operations; 30 have a route. The contract is a wish list, so "does the server match the contract" cannot be asked mechanically. | `docs/atlas-prd/05-traceability/`, `openapi.yaml`, `handlers.go` | R1-7 |
| M03 | Medium | A | 14 contradictions between documents. | sub-audit G | R1-6 |
| M04 | High | V | The roadmap puts customer KYC (Phase 02) before the ledger (Phase 03), although the PRD's own dependency table has the ledger depending only on Phase 00. Three weeks of work went to the part of the system an employer weighs least; the part they weigh most has not started. | `docs/atlas-prd/00-master/04_ROADMAP_AND_DEPENDENCIES.md` | R1-1, R1-6, decision D-02 |
| M05 | High | V | Evidence is bound by hash to files, so any edit to a covered file is a process event. The catalogues, attestations and document-asserting tests exist to keep the hashes consistent with each other, not to show the system works. | `evidence/`, `internal/architecture` | R1-1, decision D-01 |
| M06 | Medium | V | `AGENTS.md` is 130 lines, of which about a third are a changelog of verification scripts. It states rules (no Node, no classes) that the repository itself breaks. | `AGENTS.md` | R1-1, R1-6 |
| M07 | Medium | A | ADRs that the next phases need do not exist: posting isolation and lock order, idempotency lifecycle, feature-flag policy, partitioning threshold, production broker choice. | `docs/atlas-prd/06-governance/adrs/` | R1-1 for the process ADRs; decisions D-05…D-09 |

---

## 11. Specification conflicts to settle before money code

The PRD and the contract disagree in places. Recommended picks are in the decision register; the plan assumes them.

| Topic | Conflict | Recommended pick |
|---|---|---|
| Error codes | PRD examples are `lower_snake` (`insufficient_available_funds`); existing responses use `UPPER_SNAKE` | OpenAPI enum values are the wire truth; fix the PRD prose |
| Error code names | `ERROR_CATALOG.md` ratifies about a hundred codes. The API answers ten that are not in it: `VALIDATION_FAILED` (the catalogue has `REQUEST_VALIDATION_FAILED`), `SERVICE_UNAVAILABLE`, `NOT_FOUND_OR_CONCEALED`, `RATE_LIMITED`, `CONFLICT`, three for memberships, one for approvals and one for credentials | What the API answers stays, because clients and the conformance tests rely on it. R3-1 writes the ten into the catalogue. From then on a new code comes from the catalogue or enters it in the same pull request (`http.md` H-13) |
| Idempotency scope | PRD §4: principal + tenant + method + canonical route + key; code: varies per table | PRD §4 as written, one table (R2-7) |
| Idempotency lifecycle | PRD lists four states including `processing`; a single-transaction design never exposes `processing` | Keep the PRD's observable behaviour, drop the stored state (ADR, decision D-06) |
| Event envelope | `EVENT_CATALOG.md` and `asyncapi.yaml` differ | The catalogue; regenerate AsyncAPI when the first event is published |
| Unknown provider outcome | several names | `outcome_unknown` |
| Merchant API authentication | OAuth in places, `AtlasKey` in others | `AtlasKey` (already ratified in ADR 0014) |

---

## 12. Numbers

| Measure | Value |
|---|---|
| Tracked files | 576 |
| Go | 125 files, 34,307 lines (18,813 production, 15,494 test) |
| PowerShell | 58 files, 6,810 lines |
| Markdown | 155 files, 16,476 lines |
| Evidence files | 136 |
| Migrations | 15 |
| Commits | 84, from 2026-07-20 to 2026-08-09 |
| Implemented operations | 30 of 90 in the contract |
| Requirements Verified | 64 of 399 |
| Nightly runs | 140 failed, 10 passed |
| Open Dependabot PRs | 18, all failing |
| Reachable vulnerabilities (govulncheck) | 31 |
| CI wall time per push | static 132 s, integration 120 s, CodeQL 299 s + 240 s, supply chain 232 s |
| Local cold `go test ./... -cover` | 11 m 14 s |
| Development machine | 4-core i5-8250U, 12 GB RAM — the full ten-container stack does not fit comfortably; see R1-5 |
