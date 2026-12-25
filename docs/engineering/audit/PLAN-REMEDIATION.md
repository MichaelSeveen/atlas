# Remediation plan

Thirty-nine work packages that take the repository from its audited state to a small, conforming base the product can be built on. Findings are in [AUDIT.md](AUDIT.md); decisions marked **D-nn** are in [DECISIONS.md](../DECISIONS.md); how to execute a work package is in `.agents/skills/atlas-house-rules/references/workflow.md`.

**R0 and R1 are done**, except the release fix in R1-4; [remediation/R1.md](remediation/R1.md) is the record, with commits, and lists the settings that are the owner's. **Work starts at R2-1.** Every work package ends in commands whose output is the proof.

## 1. Stages

| Stage | Purpose | Packages | Detail |
|---|---|---|---|
| R0 | Make the build honest and patched | 4, done | [remediation/R1.md](remediation/R1.md) |
| R1 | Replace the process: gates, scripts, CI, docs, contract; a current frontend runtime | 8, done but the release fix | [remediation/R1.md](remediation/R1.md) |
| R2 | Platform kernel every module stands on | 9 | [remediation/R2.md](remediation/R2.md) |
| R3 | HTTP edge | 6 | [remediation/R3.md](remediation/R3.md) |
| R4 | Identity brought into house shape | 8 | [remediation/R4.md](remediation/R4.md) |
| R5 | Frontend foundation | 4 | [remediation/R5.md](remediation/R5.md) |

## 2. Order

Rows 1 to 12 are done. Later packages still name them under **Needs**: read that as satisfied. All of it is on `codex/phase-01-plan`, which the owner pushes and merges as one pull request before R2-1 starts ([R1](remediation/R1.md), "Owner's settings").

Run top to bottom. A package starts only when everything in **Needs** is merged. "∥" marks work that can run in a separate session at the same time because it touches different files.

| # | Package | Needs | Size | Notes |
|---|---|---|---|---|
| 1–12 | R0-1 … R0-4, R1-1 … R1-8 | | | **done**, on the branch ([R1](remediation/R1.md)). Open: the release fix of R1-4, which needs the first green run on GitHub and blocks nothing but a release |
| 13 | R2-1 `pg` | R1-3, D-08 | S | adds the throwaway test stack (`compose.test.yaml`) and the first half of the test harness |
| 14 | R2-2 `pgtest` and the migration runner | R2-1, R1-5, R1-6 | L | three pull requests (A runner, B harness, C tooling); deletes the shell tooling |
| 15 | R2-3 Typed identifiers | R2-2, D-07 | S | also makes seeded identifiers canonical |
| 16 | R2-9 Money | R2-2 | S | ∥ with R2-3 |
| 17 | R2-5 Logging and telemetry | R1-3 | S | ∥ with R2-2, R2-3 and R2-9; not with R2-1, which edits `cmd/api/main.go` too |
| 18 | R2-4 Config | R2-5, R2-2, R2-3, D-18 | M | from here the processes run on the developer's machine; the application containers and the last two scripts go |
| 19 | R2-6 Audit record | R2-3, R2-5, D-06 | S | |
| 20 | R2-7 Idempotency | R2-3, R2-6, D-06 | S | after R2-6, whose audit table it writes beside |
| 21 | R2-8 Outbox and worker | R2-3, R2-4, R2-5, R2-7 | M | nothing in R3–R5 needs it; required before P3-4 and P4 |
| 22 | R3-1 Router, middleware, error mapping | R2-4, R2-5, R2-7 | M | |
| 23 | R3-5 Contract conformance tests | R3-1, R2-2, R1-7 | M | the safety net for everything after it |
| 24 | R3-2 Strict decoding and responses | R3-5 | S | |
| 25 | R3-6 Process lifecycle | R3-1, R3-5, R2-4 | S | start-up and shutdown order only; the containers went in R2-4 |
| 26 | R3-3 Authentication wrappers, CSRF, Actor, commands | R3-5, R2-3, R2-6, R2-7 | M | |
| 27 | R3-4 Rate limiting and client address | R3-3 | S | |
| 28 | R4-3 Authorization (one evaluator) | R3-3, R2-6 | M | first, because every other R4 package calls it |
| 29 | R4-2 Sessions | R4-3 | M | |
| 30 | R4-1 Login and callback security | R4-2, D-10 | M | |
| 31 | R4-4 Organizations, memberships, invitations | R4-1, R2-7 | L | |
| 32 | R4-5 Approvals | R4-4 | M | |
| 33 | R4-8 Removing and demoting administrators | R4-5 | M | the one new behaviour in R4 (`DECISIONS.md` 3.5); numbered last, run here |
| 34 | R4-6 API credentials | R4-8, D-15 | M | the last package to touch a legacy handler; deletes what is left of the old service |
| 35 | R4-7 Re-baseline migrations | R4-1…R4-6, R4-8, D-19 | M | the only time migration files are rewritten; owner tags `v0.1.0` after it |
| 36 | R5-1 Tooling | R1-3 | S | R5-1 and R5-2 are ∥ with R2–R4 |
| 37 | R5-2 API client | R5-1, R1-7, D-12 | S | |
| 38 | R5-3 Structure | R5-2, R4-8 | M | |
| 39 | R5-4 End-to-end | R5-3, R4-7, D-13 | M | |

R4 runs in the order of its rows: each package converts handlers the next one builds on, so nothing in it runs in parallel.

**The ledger does not wait for all of this.** Product package P1 (see [PLAN-PRODUCT.md](PLAN-PRODUCT.md)) needs only R1, R2-1, R2-2, R2-3, R2-4, R2-5 and R2-9. It can start in its own session as soon as those are merged, in parallel with R3, R4 and R5. R3 changes none of its files. R4 and R5 change five of them: `internal/layout_test.go` (R4-3, another entry of the module allow-list), `db/db_test.go` (R4-7, other lines than P1's), `Taskfile.yml` (R4-7 and R5-4, other lines), `deploy/local/dev.env` (R4-4 and R5-1, other lines), and `db/migrations`, where whoever merges second renumbers their file.

Size: S is under about 300 changed lines, M under about 1,000, L more. A package that grows past its size is reported, not silently continued.

## 3. Rules for every remediation package

1. **Behaviour is preserved unless the package says otherwise.** The preserve list is AUDIT §2. From R3-5 onward every item on it is a named test; a package that would turn one red stops.
2. **Old tests are deleted only when the package names what replaces them.** Policy tests (R1-2) are replaced by nothing, by design. Behavioural tests are replaced by a test at a better seam, listed in the package.
3. **The lint ratchet.** `.golangci.yml` starts with the legacy directories excluded (R1-3). A package that rewrites a directory removes its exclusion in the same pull request. R4-7 ends with no exclusion left.
4. **The legacy route adapter.** R3-1 moves every route onto `http.ServeMux`; untouched handlers are registered through `legacy(...)`. Each R4 package converts its routes to house-shape handlers and removes their `legacy` lines. R4-6 converts the last of them and deletes the adapter.
5. **Schema changes before R4-7 are new numbered migration files.** R4-7 replaces the whole set once (decision D-19). After tag `v0.1.0` migrations are append-only.
6. **Findings marked D in the audit are tested before they are fixed.** If the failing test cannot be written, the finding is closed as not reproduced, in the pull request.

## 4. Format of a work package

| Field | Meaning |
|---|---|
| **Goal** | the one outcome, as an observable fact |
| **Closes** | audit findings |
| **Needs** | packages and decisions that must be done first |
| **Read first** | files to read in full before writing |
| **Create / Modify / Delete** | the complete file list; anything else is out of scope |
| **Tests first** | test names, in the order to write them; each fails before its code exists |
| **Steps** | what to do, in order |
| **Accept** | commands that must pass; their output goes in the pull request |
| **Do not** | tempting things that are out of scope |
| **Commit** | subject line; trailers follow the workflow reference |

## 5. Starting a session for a work package

Use Sonnet 5.6 at high effort, one fresh session per work package. The whole brief is:

```
Read .agents/skills/atlas-house-rules/SKILL.md and references/workflow.md.
Execute work package <ID> from docs/engineering/audit/remediation/<stage>.md exactly.
Read every file it lists under "Read first" before writing anything.
Write each test in "Tests first" and show it failing before you write the code that passes it.
Stop and report instead of improvising if the package and the repository disagree.
When "Accept" passes, show the output and stop. Do not commit or push.
```

The owner commits and pushes. Where a package's **Accept** names a result only CI can give, it is read once the pull request is open: `ci.yml` runs for a pull request and for `main`, not for a branch that has neither. The session's own work ends when the local commands pass.

Review the diff against `workflow.md` §5 before merging. A second session with the `/code-review` skill is a cheap independent read.

## 6. Done

Remediation is finished when all of these are true on `main`:

| Measure | At the audit | On 2026-12-25 | Target |
|---|---|---|---|
| Reachable vulnerabilities (govulncheck) | 31 | 0 | 0 |
| Database tests skipped in CI | all | 0 as written; no run on GitHub yet | 0 |
| Tests that assert on repository text | 59 | the policy tests are deleted (`c4b0c86`); not recounted | 0 |
| PowerShell scripts | 58 | 0 | 0 |
| Evidence files in the working tree | 136 | 0 | 0 (archived under tag `archive/process-v1`) |
| Production Go lines | 18,813 | 18,088 | about 9,500, with more behaviour covered |
| Operations with a contract-conformance test | 0 of 30 | 0 of 30 | all |
| Operations that write an access-log line | 16 of 30 | 16 of 30 | all |
| Idempotency tables | 11 | 11 | 1 |
| `legacy` routes, lint exclusions | — | — | 0 |
| Open audit findings of severity High or Critical | 30 | not recounted | 0 |
| `task check` warm | n/a | 94 s, with other work running on the machine | under 60 s |
