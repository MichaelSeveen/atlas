# P6 · Operations

What happens after something went wrong, and what is left to show afterwards. A member of the workforce finds the wallet or the transfer, opens a case, stops a wallet at once, and asks for money to be put back; a second person decides. A customer disputes a transfer, closes a wallet, and downloads a statement in three formats that agree. Each day's audit records are signed. A payout without an outcome, and a ledger that disagrees with its owners, open a case by themselves. Nothing here edits a status or a balance: every change is a named command with its own permission, its own reason and its own audit entry.

**Needs** [P3-1](P3-transfers.md), P3-3, P3-4; [P4-4](P4-payouts.md) and P4-6 (payouts, their outcomes, the inquiry loop); [P5-0](P5-settlement.md) (the object store), P5-3 and P5-4 (suspense, reconciliation exceptions, which files cover an interval); [R4-5](../remediation/R4.md) and R4-8 (approvals). Inside P6: P6-2 needs P6-0 for its purposes. P6-1 needs P6-2 for the type `case` of its search and for two helpers. P6-3 and P6-4 need P6-0, P6-1 and P6-2. P6-5 needs P6-0 and P6-4. P6-6 needs P6-2 for `subjects.go`, and P6-5 for one test. P6-7 needs P6-1. P6-10 needs P6-0, P6-2 and P6-4. P6-8 needs P6-1, P6-2, P6-3, P6-6 and P6-10. P6-9 needs all of them.

Eleven slices, one pull request each. Build them in this order: P6-0, P6-2, P6-1, P6-4, P6-10, P6-3, P6-5, P6-6, P6-7, P6-8, P6-9. The numbers follow the subject, not the order of work. Where two slices use one helper, the text says which of them adds it, and that is always the earlier one in this order.

| Slice | Delivers | Operations |
|---|---|---|
| **P6-0** Approvals for workforce and typed targets | an approval that belongs to the platform and not to an organization; two new actions; `execution_failed` | none new; `createApproval`, `listApprovals`, `getApproval`, `decideApproval`, `executeApproval`, `cancelApproval` gain a second response shape |
| **P6-1** Find and read | exact search across modules; the audit trail | `searchOperationsObjects`, `listAuditEvents` |
| **P6-2** Cases | the module, its state machine, notes, assignment; reconciliation exceptions open cases | `listCases`, `createCase`, `getCase`, `updateCaseMetadata`, `transitionCase`, `assignCase`, `addCaseNote`, `listCaseNotes` |
| **P6-3** Disputes and reversal | a dispute that opens a case; a reversal two people agree on | `createTransferDispute`, `createTransferReversalRequest` |
| **P6-4** Freeze and unfreeze | one person stops a wallet; two let it go again | `freezeWallet`; `createApproval` gains the action `wallet.unfreeze` |
| **P6-5** Wallet closing | an owner closes an empty wallet for good | `createWalletClosureRequest` |
| **P6-6** Statements | PDF, CSV and JSON from the postings | `createStatement`, `listStatements`, `getStatement`, `createStatementDownload` |
| **P6-7** Audit manifests | a signed manifest of each day's audit records | `listAuditManifests`, `createAuditManifestVerification` |
| **P6-8** Aged unknown payouts and integrity checks | a case that opens by itself for a payout without an outcome, a provider's answer that contradicts how a payout ended, a reversal nobody approved, a hold without its payout; ask the provider again | `createProviderQuery` |
| **P6-9** Operations screens | the workforce views of all of it | none |
| **P6-10** Lift a payout pause | after a restore, payouts start again when two people who have signed in agree and the provider's files are there | `getPayoutPause`; `createApproval` gains the action `payouts.resume` |

---

## 1. Requirements

| Requirement | Met by | Proven by |
|---|---|---|
| OPS-001 exact, high-confidence identifiers | the search takes an identifier or an exact reference; the fuzzy name search is not built (below) | P6-1 tests 1, 2, 3 |
| OPS-002 results filtered before counts | permission is decided before anything is looked up; there is no count and no hint that more exists | P6-1 tests 4, 5 |
| OPS-003 customer context is audited with a purpose | every workforce read of P6-1 and P6-2 needs a stated purpose and writes one entry for each object it shows | P6-1 tests 1, 6, 12; P6-2 test 15 |
| OPS-005 workforce mode is visible; no impersonation | no operation takes the identity of another principal; a workforce actor has no organization; a banner on every workforce page | P6-0 test 3; P6-1 test 4; P6-9 test 1 |
| OPS-006 search is monitored | a limit for each principal, a counter, and the audit entries themselves | P6-1 tests 7, 8 |
| OPS-010, 011, ITR-042 one timeline of durable facts | the case, its notes, the approval and the audit trail share the identifiers of the transfer, the journals and the correlation; nothing is derived from logs | P6-1 test 10; P6-3 test 13 |
| OPS-012 every action says whether it can be done, and why not | a code for each reason; the table of actions in P6-9 | P6-3 tests 4, 7; P6-4 test 8; P6-5 test 3; P6-9 tests 6 to 9 |
| OPS-013, 014, 020 explicit, narrow commands and no status editor | freeze, ask to unfreeze, ask to reverse, ask the provider now; no operation takes a status except a case's transition | P6-3, P6-4; P6-8 tests 6 to 9 |
| OPS-021 state, authorization, step-up, approval and idempotency rechecked | `Execute` checks all five in the transaction that makes the change | P6-0 tests 6, 7, 8, 9 |
| OPS-022 actor, reason and case on every command | a reversal, an unfreeze, the end of a pause and a provider query name an open case; a freeze names one or opens one | P6-3 test 4; P6-4 tests 2, 3; P6-8 test 8; P6-10 test 8 |
| OPS-023 maker and checker | `maker_checker_same_principal`; a `CHECK` constraint | P6-0 test 5; P6-10 test 3 |
| `DECISIONS.md` 9.10 (D-43) an operator and a second person end the pause after a restore, once the provider's evidence is imported | the approval `payouts.resume`; `settlement.Covers`; `lift_pause` | P6-10 tests 1, 3, 4, 5 |
| CAS-001 one case for one source | `UNIQUE (case_type, source_key)` | P6-2 tests 9, 13; P6-3 test 2; P6-8 tests 3, 10, 11, 14 |
| CAS-002 notes are append-only | no role may update or delete a note | P6-2 test 10 |
| CAS-006 assignment and transitions are guarded | `If-Match` on every change of a case | P6-2 tests 5, 6 |
| CAS-007 a resolution has a code | the transition to `resolved` needs `resolution_code`; a `CHECK` | P6-2 tests 3, 4 |
| ITR-031, 032 reversal is a privileged, reasoned, approved compensation | P6-3; a reversal without an approval opens a case | P6-3 tests 3 to 9; P6-8 test 10 |
| ITR-033 recipient cannot cover it | the approval ends `execution_failed`, the case stays open, nothing is forced | P6-3 tests 7, 10 |
| LIM-003 a reversal gives the daily room back, once | `atlas_wallet.outgoing` leaves a reversed transfer out; nothing is counted up or down | P6-3 tests 12, 18 |
| ITR-034 a dispute opens a case and moves nothing | `transfer.Dispute` calls no ledger function | P6-3 test 1 |
| WAL-004 closing needs an empty wallet with nothing pending | `close_account` under the balance row's lock; open approvals | P6-5 tests 2, 3, 4 |
| WAL-005 closed is final | no operation or function leads out of `closed` | P6-5 test 5 |
| WAL-020, 021, 022, 023 freeze by an explicit matrix | the matrix of P6-4 | P6-4 tests 4, 5, 6 |
| LED-003 frozen accounts take only correction journals | `posts_to_frozen` | P6-4 test 4 |
| LED-004 closing needs zero and leaves the account readable | `close_account`; reads do not look at the status | P6-5 tests 2, 6 |
| LED-022 reversal checks permission, approval and lifecycle | P6-3; `checkIntegrity` finds one that went past them; accounting periods are not built | P6-3 tests 5, 9; P6-8 test 10 |
| RPT-001 explicit boundaries and time zone | `statement.NewPeriod`: whole days in a named zone, `[from, to)` as instants, both stored | P6-6 tests 1, 2 |
| RPT-002 opening, movements and closing agree, from the ledger | `ledger.ExtractOf`; `build` compares its own sum with two independent figures and issues nothing when they differ | P6-6 tests 3, 7, 10 |
| RPT-003 holds are kept apart | `held_at_cutoff`, beside the balances and in none of them | P6-6 test 11 |
| RPT-004 reversals are their own entries, linked | `reverses` on the line | P6-6 test 8 |
| RPT-005 versioned rendering, historical snapshots | `content_version`; a payout's name, bank and mask come from the payout's own row | P6-6 test 9 |
| RPT-006 asynchronous, idempotent, resumable | an outbox message; a cutoff fixed once; pure renderers; object names fixed before the first write | P6-6 tests 5, 12, 13 |
| RPT-007 the formats agree | one `document`, three renderers | P6-6 test 4 |
| RPT-008 download under current authorization, no durable address | the API authorizes and streams; no address of the store ever leaves the server | P6-6 tests 16, 17, 18 |
| `DECISIONS.md` 5.1 no floating point | `decimal` works on digits | P6-6 test 4 |
| PLAN-PRODUCT §6 no formula in a CSV | `guard` on every cell | P6-6 test 6 |
| AUD-010 append-only | R2-6; the manifests and their hashes have no `UPDATE` or `DELETE` either | R2-6 test 5; P6-7 test 8 |
| AUD-011, 012 complete, permissioned and paged | R2-6 for the first; `listAuditEvents` | P6-1 tests 9 to 13 |
| AUD-013 a signed manifest of each day | `audit.Sealer`, a Merkle root and Ed25519 | P6-7 tests 1 to 5 |
| AUD-014 modified, missing, reordered and substituted entries are found | `audit.VerifyDay`, `dbctl audit verify`, `createAuditManifestVerification` | P6-7 tests 6, 7, 9 |
| AUD-015 what happens when the audit cannot be written | R2-6: the entry and the change commit together or not at all. Sealing that fails is a metric, and stops no command | P6-7 test 11 |
| EXT-024 a watchdog for aged ambiguity | `watchPayouts` opens a case; a gauge of ages | P6-8 tests 1 to 4 |
| PRD phase 04 test 13, second half: a hold for a payout that does not exist is an incident | `checkIntegrity` opens a case | P6-8 test 11 |
| `DECISIONS.md` 7.2 the browser enforces nothing | every hidden action refused when called directly | P6-9 test 14 |
| ADV-LED-014 reversal asked for twice at once | one open request for a transfer: a partial unique index | P6-3 test 6 |
| ADV-LED-015 payload changed after approval | the digest and the binding are checked at execution | P6-0 test 8 |
| ADV-WAL-006 freeze between validation and posting | the ledger reads the status after it holds the balance row | P6-4 test 5 |
| ADV-WAL-010 closing races a new hold | the same lock | P6-5 test 4 |

**Not in P6, and why**

| Item | Where it goes |
|---|---|
| OPS-001's fuzzy name search | a trigram index has a cost nobody has measured, and no person's name is stored before KYC. Exact search only |
| OPS-003's customer context view, OPS-004 reveal of personal data | there is no personal data to mask or reveal before KYC exists |
| OPS-005 impersonation | never |
| OPS-013 replay of webhooks | there are no webhooks. Asking the provider again is P6-8 |
| OPS-020 release of an eligible hold, suspense adjustment | a payout's hold ends with its outcome (5.10); suspense resolution is not built (D-34) |
| OPS-024 bulk actions | disabled by the requirement itself until one is built for a purpose |
| OPS-030…033 queues and SLA, CAS-003 visibility of notes, CAS-005 attachments, the PRD's four waiting states | D-37: a case has the contract's five states, one owner and text notes |
| OPS-040…043 break-glass | the role stays disabled and holds nothing |
| ITR-020…023, RSK-030…033 review of a transfer | D-36: waits for the rules engine; `risk_review` stays reserved |
| EXT-025 manual resolution of a payout, `POST …/resolution-requests` | not built. An unknown payout ends by the provider's answer or by a settlement file (`DECISIONS.md` 5.10, 9.4). A person's word is not evidence |
| A resolution of the case when the outcome arrives | a note is written; a person resolves |
| LED-023 accounting periods | nothing closes a period yet |
| LIM count limits and tiers | need a customer tier, which KYC brings |
| AUD-011's network metadata, before and after values | R2-6 decided what an entry holds. It is not changed here |
| AUD-012's export of the audit trail | no operation exports it |
| RPT-010 to RPT-019 finance reports; data rights, retention, account closure (DAT) | D-34; after P7, with KYC |
| A pre-signed download address | never: see §2 |
| A statement for the workforce, a schedule of statements, e-mail delivery | nobody has asked for them |
| A notice about a freeze, a dispute, a reversal, a statement or a pause | Atlas sends one kind of notice, that a beneficiary was saved (P4-8, D-40). Another kind needs its own decision |
| `GET /v1/operations/customers/{customer_id}/context`, `POST /v1/operations/pii-reveal-grants` | as OPS-003 and OPS-004 |
| `GET /v1/operations/transfers/{transfer_id}` | search, the case and the audit trail answer it ([PLAN-PRODUCT](../PLAN-PRODUCT.md) §8, row 6) |
| `POST /v1/wallets/{wallet_id}/restriction-requests`, the wallet states `restricted` and `closing` | D-29: a wallet is frozen or it is not; closing happens in one step |
| `operations.case.*`, `wallet.status_changed`, `transfer.reversed`, `reports.*`, `audit.*` and `external_transfer.*` events | nothing consumes them (PLAN-PRODUCT §2, rule 10) |

PRD "tests most agents will skip":

| Phase | Covered here | Elsewhere, or not covered and why |
|---|---|---|
| 04 | 7: P6-4 test 6. 8: P6-5 test 3. 11: P6-4 test 7. 13, second half: P6-8 test 11. 15: P6-4 test 4 | 1 to 6, 9, 12, 14 and the first half of 13: P4-1. 10: P2-1 test 13 |
| 05 | 2 (a reversal gives the limit's room back exactly once): P6-3 tests 12, 18 | the rest: P3-1 and P4-4, or not built (D-36) |
| 06 | 10: P6-3 test 10. 11: P6-3 test 8. 14: P6-1 test 4. 15: P6-3 test 11. 16: P6-3 test 2 | 1 to 7, 12, 13: P3. 8: no review. 9: no notice is sent about a transfer; the one kind there is, about a saved beneficiary, is delivered once (P4-8 test 4) |
| 07 | 7, second half (a contradictory late answer opens an incident): P6-8 test 14 | the first half of 7: P4-6 test 18. The rest: P4, P5 |
| 10 | 1: P6-1 tests 3, 4. 2: P6-1 test 5. 5: P6-2 test 6. 6: P6-2 test 11 (storage and API) and P6-9 test 5 (screen). 8: P6-0 test 7. 9: P6-0 tests 8, 9. 10: P6-8 test 5, the note a late outcome leaves on a resolved case. 11: P6-1 test 4, P6-4 test 1 and P6-9 test 14. 14: P6-4 test 9. 15: P6-2 test 12, without a queue metric, which belongs to OPS-033 | 3, 4: no reveal and no personal data. 7, 17: no attachments. 12: no export. 13: no break-glass. 16: no customer record. 18: no raw provider payload is stored (P4-6) |
| 11 | 1, 2: P6-6 tests 1, 2. 3: P6-6 test 7. 4: P6-6 test 8. 5, 16: P6-6 test 9. 6, 8: P6-6 test 4. 7: P6-6 test 5. 9: P6-6 test 11. 10: P6-6 test 14. 11, 12: P6-6 test 6. 13: P6-6 tests 16, 17. 14: P6-6 test 15 (there is no filter to inject into: the columns are fixed and every value is a bound parameter). 15: P6-6 test 10, by a cap on lines. 17: P6-7 tests 5, 6, 7, 9. 18: P6-7 test 3. 19: P6-7 test 7. 20: R2-6. 21: P6-1 tests 4, 5 | 22 to 28: data rights and retention come after P7 |

---

## 2. Decisions this package relies on

**A freeze needs one person, an unfreeze needs two (D-29, `DECISIONS.md` 6.21).** A fraud in progress cannot wait for a second person; ending the protection can.

**A dispute moves no money, and a reversal never makes a balance negative (D-30, 6.22).** The database holds the second half: `balances_available_check` refuses it whatever a function does.

**An approval binds the exact payload (6.17).** It is good for 24 hours, is executed by a request of its own, and is checked again at the decision and at the execution. Maker and checker are compared by principal identifier (6.2).

**No line of code names a role (3.5).** What a role may do is a row of `role_permissions`. The tables of roles below are what each migration inserts, and `TestRoleGrantsAreAsRatified` holds them.

**An unknown payout ends by evidence only (5.10).** Nothing in P6 completes, fails or reverses a payout. P6-8 opens a case and brings an inquiry forward.

**There is one path to the provider (9.5).** The API never calls it. An operator's request moves a payout to the front of the worker's inquiry loop.

**Statements are PDF, CSV and JSON, stored with their SHA-256, downloaded through an operation (D-38).** The PRD's "short-lived access" (RPT-008) has two readings. One is a pre-signed address of the store that works for some minutes. The other is an authorized request. The second is simpler and safer: a pre-signed address is a bearer secret, it survives a change of role until it ends, it lands in browser history and proxy logs, and it needs the store to be reachable from the browser. Here access lasts exactly as long as one authorized response.

**The manifest over audit records (D-39).** `DECISIONS.md` 3.1 says that the KYC policy document must not assume a hash chain over audit records. That sentence is about what that document may take for granted. D-39 is later and explicit, and it governs here. Nothing is chained inside a day: an entry is written without waiting for the one before it.

**A workforce actor has no organization, and an organization never sees a platform approval or a case.** The two sets of approvals have different permissions, different queries and different response shapes. An approval of the other set is refused exactly as one that does not exist.

**Purposes.** A workforce operation reads `X-Atlas-Purpose` with `statedPurpose` before anything else. The tables below say which purposes each permission accepts. A customer's or merchant's operation has none.

**Chosen by the plan: a reversal is asked for through its own operation, an unfreeze and the end of a pause through `createApproval`.** The PRD names a path for the first (D-30). D-29 gives the second none, and calls it a typed approval target, which is what `createApproval` is for. D-43 asks for the third and names no path either.

**Chosen by the plan: a platform approval has a response schema of its own, `OperationsApproval`.** `Approval` cannot carry it. Its `organization_id` is required and not nullable, and its `payload` is the membership payload. Each way of widening it was tried with the pinned tool (oasdiff 1.46.0, with `tools/oasdiff/levels.txt`, on 2026-12-25). A new member such as `scope` passes. Making `organization_id` nullable or optional and turning `payload` into a `oneOf` are errors that stop the build, and without them the shape cannot hold a platform approval. Wrapping the whole response body in a `oneOf` that keeps `Approval` as one alternative is a warning, which is what it should say, but only while `Approval` is the same down to its last enumeration. P6-0 therefore cuts `Approval.purpose` loose from the shared `Purpose` in the same change. So `Approval` does not change, a merchant's client sees what it always saw, and a workforce client reads the other shape. A list needs the same treatment for the whole page, and the platform page carries `scope: platform`, so that an empty page matches one alternative and not both.

**Chosen by the plan: `OperationsApproval` gets its final shape at once.** A later alternative in a response `oneOf` is again an error, and a payload that is one object cannot become a `oneOf`. The payload is therefore one flat object for both actions, with the members that only a reversal has marked as such, and `action_type` lists both actions from P6-0 on. A new action later is a new value of an enumeration and perhaps a new member, and the check allows both, inside an alternative too (tried). P6-10 adds the third action in that way.

**Chosen by the plan: the four permissions of a platform approval are separate from the four of an organization's.** A permission has one rule, and the rules differ in kind, purpose and scope. `platform_administrator` holds `approvals.decide` today, which no operation lets it use. It does not get `approvals.decide_financial`: the PRD forbids an administrator to change a customer's money.

**Chosen by the plan: `Statement` is changed before it is published.** In `openapi.planned.yaml` it has one `content_sha256`. Three files have three digests, so it becomes `artifacts`. The check would let `artifacts` be added later and does not even report that `content_sha256` is gone, but a client that reads that member would break. So the schema gets its final shape in P6-6, in the change that first moves it into `openapi.yaml`.

**Chosen by the plan: who holds what.**

| Permission | Roles | Rule: kind workforce, any organization, and |
|---|---|---|
| `approvals.read_financial` | `operations`, `risk_analyst`, `finance_operator`, `security_auditor` | any purpose |
| `approvals.decide_financial` | `risk_analyst`, `finance_operator` | purpose `approval_review`; step-up `identity.approval.decide` |
| `approvals.execute_financial` | `operations` | step-up `identity.approval.execute` |
| `approvals.cancel_financial` | `operations`, `risk_analyst` | any purpose |
| `transfer.reversal.request` | `operations` | purpose `financial_correction`; step-up `transfer.reversal.request` |
| `wallet.unfreeze.request` | `operations`, `risk_analyst` | purpose `operations_investigation`; step-up `wallet.unfreeze.request` |
| `wallet.freeze` | `operations`, `risk_analyst` | purpose `operations_investigation`; step-up `wallet.freeze` |
| `payouts.pause.read` | `operations`, `risk_analyst`, `finance_operator`, `security_auditor` (as `approvals.read_financial`) | any purpose |
| `payouts.resume.request` | `operations`, `finance_operator` | purpose `operations_investigation`; step-up `payouts.resume.request` |
| `operations.search` | `support`, `operations`, `risk_analyst`, `finance_operator` | purpose `operations_investigation` or `financial_correction` |
| `audit.events.read` (exists) | no change: `security_auditor`, `platform_administrator` | purpose `security_review` or `operations_investigation` |
| `cases.read`, `cases.create`, `cases.note` | `support`, `operations`, `risk_analyst`, `finance_operator`; `cases.read` also `security_auditor` | purpose `operations_investigation` or `financial_correction`; `cases.read` also `security_review` |
| `cases.update`, `cases.assign`, `cases.transition` | `operations`, `risk_analyst`, `finance_operator` | purpose `operations_investigation` or `financial_correction` |
| `audit.manifests.read`, `audit.manifests.verify` | `security_auditor`, `platform_administrator` (as `audit.events.read`) | purpose `security_review` |
| `payout.provider.query` | `operations` | purpose `operations_investigation` |

These permissions are not the workforce's: `transfer.dispute` (`customer_self`, `merchant_viewer`, `merchant_operator`, `merchant_admin`: the roles that hold `transfer.read`) and `wallet.close` (`customer_self`, `merchant_admin`; step-up `wallet.close`). The system's, which no role holds, as with `wallet.open`: `cases.open`, `statement.generate`, `statement.expire` (kind system).

| Permission | Roles | Rule |
|---|---|---|
| `statement.read` | `customer_self`, `merchant_viewer`, `merchant_operator`, `merchant_admin` (as `transfer.read`) | kinds customer and merchant; the statement's organization |
| `statement.create` | `customer_self`, `merchant_operator`, `merchant_admin` (as `transfer.create`) | the same; the wallet's organization |

`merchant_security_admin` holds `audit.events.read` too. The rule's kind keeps it out, because the audit trail read here crosses organizations.

**Chosen by the plan: an action that was approved and can no longer be done ends its approval.** The status is `execution_failed` and `failure_category` says why. It is final: to try again somebody asks again, and somebody decides again with the new facts. This is `APPROVAL_EXECUTION_FAILED`'s neighbour and not the same thing: that code (503) says the system failed, nothing was stored, and the same key may be repeated.

**Chosen by the plan: every freeze has a case.** The request may name one, and the reason becomes a note on it. When it names none, the freeze opens one of type `account_restriction_review`. The audit entry has no place for a free text, and a reason nobody can read later is not a reason (OPS-022).

**Chosen by the plan: the freezer may ask for the unfreeze and may not decide it.** What D-29 asks for is two people for the unfreeze. The maker is never the checker, whoever froze the wallet. A person who froze a wallet may decide a request another person made.

**Chosen by the plan: a wallet frozen by verification stays frozen until a run is clean for it.** `unfreeze_account` looks at the newest verification run. If that run found a variance on the account, or on a journal with a line on it, the answer is `variance_open`, whatever two people decided.

**Chosen by the plan: a wallet's `version` counts changes of the wallet, not of its balance.** `Wallet.version` is the token the PRD's Phase 04 test 11 is about. `balances.version` moves with every posting: a busy wallet could never be unfrozen under it. `status` stays the ledger account's and is not stored twice (P2).

**A reversed transfer no longer counts towards the wallet's daily total.** The PRD asks for it: the room comes back, exactly once, whatever is repeated (`PHASE-05`, second test of "tests most agents will skip"). The total of D-41 is read from the view `atlas_wallet.outgoing` each time, and from P6-3 on the view leaves a reversed transfer out. Nothing is counted up or down, so there is nothing that a repeated reversal could give back twice. The money is back in the wallet, and two people have agreed to that.

**Chosen by the plan: who may ask for the end of a pause (P6-10).** `operations`, because the PRD's role table lets it "initiate safe resolution requests" and it runs the restore. `finance_operator`, because settlement and reconciliation are its work, and it is who has read the exceptions. `risk_analyst` does not ask: the table gives it no part in settlement, and it is the second person. The decision needs `approvals.decide_financial`, so another finance operator or a risk analyst makes it.

**Chosen by the plan: the pause is shown by an operation of its own,** `GET /v1/operations/payout-pause`. The PRD's Phase 10 and `openapi.planned.yaml` have no operation that shows the state of payouts or of the platform. Whoever asks for the end of a pause needs its identifier and its version, and whoever decides needs to know whether the files are complete. It names no customer and no payment, so it writes no audit entry when it is answered, as the reads of P5 do not.

**Chosen by the plan: a dispute has no time limit in P6.** The PRD names none. One dispute for each transfer and organization, for ever.

**Chosen by the plan: an entry belongs to a statement by its `effective_at`.** A deposit booked on Monday for Friday belongs to Friday's statement. The order of lines is (`effective_at`, `account_seq`), with one exception: money that left never stands before the money the ledger had by then. Each process takes `effective_at` from its own clock before it waits for the account, so money that comes and goes at once can carry its times the wrong way round, and a running balance below zero would be printed that never was. The ledger's stored running balance follows the order of posting and not of effect, so a statement does not copy it: it adds up its own, and uses the stored one as a check.

**Chosen by the plan: a ready statement never changes.** A posting that arrives later with an `effective_at` inside the period is in the next statement asked for that period, and not in the one already issued. The two then have different cutoffs, and each prints its own.

**Chosen by the plan: the period.** Whole days, both included, at most 366 of them, ending no later than today in the stated zone. `Africa/Lagos` when none is stated, as the contract has it. The instants are computed once, when the statement is asked for, and stored.

**Chosen by the plan: what a line says.** A transfer has its identifier and its description and no name of the other side: the transfer does not store one, and the history of P3-3 shows none. A payout has the beneficiary's name, bank and last four digits from its own snapshot. A statement prints no name of its owner: Atlas stores none for a customer before KYC.

**Chosen by the plan: a download takes no `Idempotency-Key`.** It changes nothing but the audit trail. A stored answer would be given to a repeat without asking again whether the person may still read it, which is what RPT-008 forbids. It takes the CSRF token, because it is a `POST` that writes an audit entry.

**Chosen by the plan: the path of the provider query,** `POST /v1/operations/external-transfers/{transfer_id}/provider-queries`. The PRD asks for the action (OPS-013, phase 07) and names no path. This follows its other operations on a transfer.

**Chosen by the plan: the age of an aged payout is 30 minutes** (`ATLAS_PAYOUT_UNKNOWN_CASE_AFTER`, at least 5 minutes). It is counted from submission. In that time the inquiry loop has asked about ten times. It is also early enough: Atlas may send a payout again for 24 hours after it was first sent, and only when the provider says it has nothing of it (D-42). A person who finds the case after half an hour has 23½ hours in which that can still help. After those only an answer or a settlement file ends the payout, and P6-8 counts such payouts apart.

**Chosen by the plan: an answer 429 is kept under its key for a minute and not for a day.** `attempt` stores every refusal for 24 hours. The two refusals that say "wait" and are found inside a command would then be repeated all day to a client that did wait. P6-6 changes this once, for both.

**Decided by the lead: three integrity checks (P6-8).** A reversal that no approval names, and a hold whose payout does not exist, each open one case of type `ledger_integrity_incident`. A provider's answer that contradicts how a payout had ended opens one of type `ambiguous_provider_outcome`, with the attempt as its source. They change nothing.

**Decided by the lead: each process has a key of its own to the object store (P6-6).** The API may read the statements. The worker may read and write both buckets. The simulator may write settlement files.

**Chosen by the plan: numbers.** A search answers at most 20 objects from each list it looks in, and one person may search 60 times a minute. A dispute's description has at most 1,000 characters, a note 4,000, a reason 2,000. Disputes in the category `unauthorised`, cases opened by a freeze and aged payouts have priority `high`; integrity incidents and contradicting answers `critical`, because money may be gone that the books still have, or the reverse; other disputes and reconciliation exceptions `medium`. At most 10 unfinished statements for an organization, 20,000 lines in one, files kept for 30 days, an hour before an unfinished one is failed.

**What has been tried, and what has not.** On 2026-12-25, with PostgreSQL 18.7 in a container of its own. The tests of each slice are the proof, and this paragraph is not.

- *P6-0 to P6-5, the SQL.* The ledger's draft, which the migrations of P1 and P4-1 have since taken over (`commit_hold` came later and was not in it), the wallet and transfer tables of P2 and P3, and a stand-in for the identity and approval tables with the constraint names R4-7's conventions give them. Every migration of P6-0, P6-2, P6-3, P6-4 and P6-5 applied as `atlas_migration`; the functions answered as described as `atlas_api` and `atlas_worker`; and 7,200 closings, transfers, holds, freezes and unfreezes from 24 connections on 600 accounts ended without an error, a posting after a closing, a closed account with money or a hold, or a variance. The indexes and the grants of P6-1 were not run: their tables are not in that schema. The Go and TypeScript of these slices were not compiled.
- *P6-6 to P6-8,* on one laptop (i5-8250U, Windows, Go 1.27), on top of the same ledger and stand-ins for the wallet, transfer and payout tables. The three migrations applied. The Go of `internal/statement`, `ledger.ExtractOf`, `internal/platform/audit`, `internal/payout/unresolved.go`, `watchPayouts` and `sendFile` below is the code that was compiled and run, as `atlas_api` and `atlas_worker`. The authorizer, the outbox, the cases and the object store were stand-ins; the store was a map in memory.
  - The Merkle root equals the eight published RFC 6962 test vectors and the empty tree. Every kind of tampering in P6-7 test 6 gave the finding listed there.
  - One PDF rendered 21 times gave the same bytes. Its text was extracted and compared. **Its look was not seen by anybody**: open one before merging P6-6.
  - Measured, one run each: a statement of 2,000 lines, 0.3 s; one on an account with 1,000,000 postings, 2.9 to 5.1 s, no query over 5 s. A PDF of 20,000 lines, 1.3 s and 2.5 MB. Sealing 50,000 entries, 2.5 s, and 200,000, 8.4 s; verifying them, 1.9 s and 6.9 s.
- *The first two integrity checks of P6-8,* on the same ledger with P6-3's change and stand-ins for the approvals, the payouts and the cases. Their migrations applied, their Go was compiled and run as `atlas_worker`, and it found one planted reversal and one planted hold among correct ones, once each in five passes. Over 100,000 transfers with 100 reversals and 100,000 holds with 100 active, each query used the index named there and took less than 2 ms. Nothing ran beside them at the same time.
- *On review, the same day.* The migration of P6-6 as it stands applied, and its Go ran against it: money that came and left with its times inverted made a correct statement; a second run in another time zone made the same JSON; the files of a statement that failed half-way were removed an hour later. The query of contradicting answers and `transfer.ByJournal` returned what they should and nothing else, the first by its index over 200,000 attempts. The public key and the leaf's digest in P6-7 were computed again. The contract changes named above were put to oasdiff one by one.
- *After P4's holds and grants changed, the same day.* `atlas_payout.request_inquiry` of P6-8 ran on PostgreSQL 18.7 against a stand-in for `payouts` with P4-6's `payouts_open_check` and the API's three columns. The migration's statements ran as `atlas_migration`, a role without the right to create roles, and the function belonged to `atlas_payout_owner`, which could not write `status` and could create nothing in the schema afterwards. It brought the inquiry of a `submitted` and of an `outcome_unknown` payout forward and left an earlier one where it was. For `funds_reserved`, `completed`, a payout that does not exist and a time that is `NULL` it answered false and changed nothing. As `atlas_api`, an `UPDATE` of `next_inquiry_at` or of `last_query_at` failed with `42501`; as `atlas_worker` the function did. With `UPDATE` on those two columns, which this slice gave the API before, one statement as `atlas_api` made a `submitted` payout `cancelled`. `AskAgain`, `PayoutHoldRef` and `orphanHolds` were changed after the runs above.
- *After D-41 to D-43, the same day,* on PostgreSQL 18.7 with stand-ins for `transfers`, `payouts` and `approvals`, and with P4-6's `pauses` as it is declared there.
  - P6-3: the replaced view keeps `security_invoker`. A wallet's sum over 10,000 transfers and 10,000 payouts was two index-only scans without a visit to either table. With `1500000000` sent, a reversal of `500000000` called twice and fourteen transfers of `100000000`, from fifteen connections that queued on one stand-in balance row, ten transfers passed, four were refused and the total was `2000000000`.
  - P6-10: both migrations applied as `atlas_migration` over rows that P4-6 could have written, one of them lifted by the command. As `atlas_api` every direct write to `pauses` was `42501`. `lift_pause` answered false for another version, an unknown pause and a `NULL`; one person twice was `23514` and an unknown approval `23503`; of eight calls at once one lifted the pause. `atlas_payout_owner` held the seven column rights the migration names and could create nothing. The worker could widen a pause and neither end it nor call the function. The Go of P6-10 was compiled, with stand-ins for the authorizer, the approvals and the cases, and was not run. Its contract was not put to oasdiff.
- *Not tried:* the freeze that ends an agreed unfreeze (P6-4), the keys of the object store (P6-6), `writeFindings` as P6-2 changes it, the finders of P6-1 and the check that P6-7 adds to `verify-restore.sh`, all written when this document was joined; the handlers of the edge, `payout.Notes` against P4's tables (its column names were compared with P4-2 and P4-4 by reading), `dbctl audit verify`, the real object store and its second bucket, the web code, the journeys, and the restore drill.

In the Go of P6-6 to P6-8, import blocks are left out. Two are not obvious: `period.go` has `_ "time/tzdata"`, and `pdf.go` has `_ "embed"` and `codeberg.org/go-pdf/fpdf`.

---

## P6-0 · Approvals for workforce and typed targets

**Goal** One member of the workforce asks for a reversal or an unfreeze, another decides, and the change happens once, in the transaction that marks the approval executed. Nothing about an organization's approvals changes.

**Needs** R4-5, R4-7, R4-8.

**Read first** `go.md` G-14…G-30; `http.md` H-5, H-13…H-15, §5; `sql.md` §1, §3; [R4](../remediation/R4.md) R4-3 (`Require`, `Missing`, `Holds`), R4-5 and R4-8 in full; `internal/approval/` as R4-8 left it; the six approval operations in `openapi.yaml`.

**Contract first** No operation is added. In `openapi.yaml`:

- `Purpose` gains `operations_investigation` and `financial_correction`. `Approval.purpose` must not gain them with it: it refers to `Purpose` today, and from here on to a new schema, `OrganizationApprovalPurpose`, which lists the values `Purpose` had before this change. That is true (an organization's approval never states the new ones), and it is what lets the check see that `Approval` is unchanged. Without it each wrapped response below is an error. `StepUpChallengeRequest.action` does not change here; P6-3, P6-4 and P6-10 add theirs.
- `listApprovals` and `getApproval` gain `$ref: '#/components/parameters/XAtlasPurpose'`. It is optional, so no caller breaks.
- The `200` of `getApproval`, `decideApproval`, `executeApproval` and `cancelApproval` becomes:

  ```yaml
              schema:
                oneOf:
                  - $ref: '#/components/schemas/Approval'
                  - $ref: '#/components/schemas/OperationsApproval'
  ```

  The `201` of `createApproval` changes the same way in P6-4, with the request that makes it true. The `202` of `updateOrganizationMember` stays `Approval`.
- The `200` of `listApprovals` becomes a `oneOf` of two pages. Move the present inline schema, unchanged, to `ApprovalPage`.
- `ApprovalStatus` is unchanged. `execution_failed` is in it already, and from here on something produces it.
- `Problem.code` gains `LEDGER_REVERSAL_NOT_PERMITTED` (409), `LEDGER_ACCOUNT_CLOSED` (409) and `WALLET_UNDER_VERIFICATION` (409). The first two are in `ERROR_CATALOG.md`; the third is new and gets its row: *The newest verification run cannot explain this wallet's account; it stays frozen until a run is clean* (409, not retryable).

```yaml
    # under components.schemas, beside Approval
    ApprovalPage:
      type: object
      additionalProperties: false
      required: [data, page]
      properties:
        data:
          type: array
          items: {$ref: '#/components/schemas/Approval'}
        page: {$ref: '#/components/schemas/PageInfo'}
    OperationsApprovalPage:
      description: The answer to a member of the workforce. An organization's member never sees it.
      type: object
      additionalProperties: false
      required: [scope, data, page]
      properties:
        scope: {type: string, const: platform}
        data:
          type: array
          items: {$ref: '#/components/schemas/OperationsApproval'}
        page: {$ref: '#/components/schemas/PageInfo'}
    OperationsApproval:
      description: |
        A change to a customer's money or wallet that one member of the workforce asked for
        and another one decides. It belongs to no organization.
      type: object
      additionalProperties: false
      required:
        [id, scope, action_type, payload, payload_digest, status, requester_principal_id,
         purpose, version, expires_at, created_at]
      properties:
        id: {$ref: '#/components/schemas/OpaqueId'}
        scope: {type: string, const: platform}
        action_type: {type: string, enum: [transfer.reverse, wallet.unfreeze]}
        payload: {$ref: '#/components/schemas/OperationsApprovalPayload'}
        payload_digest:
          type: string
          pattern: '^[a-f0-9]{64}$'
          description: SHA-256 over the RFC 8785 canonical form of `payload`, which is the form it is sent in.
        status: {$ref: '#/components/schemas/ApprovalStatus'}
        failure_category:
          description: Present when `status` is `execution_failed`. Nothing was changed; ask again.
          type: string
          enum: [recipient_funds_unavailable, account_closed, variance_open, target_state_changed]
        requester_principal_id: {$ref: '#/components/schemas/OpaqueId'}
        decider_principal_id: {$ref: '#/components/schemas/OpaqueId'}
        purpose: {$ref: '#/components/schemas/Purpose'}
        decision_reason: {type: string, maxLength: 500}
        version: {type: integer, minimum: 1}
        expires_at: {type: string, format: date-time}
        created_at: {type: string, format: date-time}
        decided_at: {type: string, format: date-time}
        executed_at: {type: string, format: date-time}
    OperationsApprovalPayload:
      description: What the approval is for. These are the members its digest is computed over.
      type: object
      additionalProperties: false
      required: [target_type, target_id, expected_version, case_id, reason, purpose]
      properties:
        target_type: {type: string, enum: [transfer, wallet]}
        target_id: {$ref: '#/components/schemas/OpaqueId'}
        expected_version:
          description: The target's version when the change was asked for. Another version at execution refuses it.
          type: integer
          minimum: 1
        case_id: {$ref: '#/components/schemas/OpaqueId'}
        reason: {type: string, minLength: 3, maxLength: 2000}
        purpose: {$ref: '#/components/schemas/Purpose'}
        amount:
          description: What goes back. Present for transfer.reverse.
          allOf: [{$ref: '#/components/schemas/Money'}]
        source_wallet_id:
          description: The wallet that sent it and gets it back. Present for transfer.reverse.
          allOf: [{$ref: '#/components/schemas/OpaqueId'}]
        destination_wallet_id:
          description: The wallet that received it and gives it back. Present for transfer.reverse.
          allOf: [{$ref: '#/components/schemas/OpaqueId'}]
```

Optional members of the new schemas are absent when there is nothing to say, and never `null`. Regenerate the web types. The approvals screen of R5-3 reads `Approval`; its query narrows the union with `"organization_id" in approval`, and its page with `!("scope" in page)`.

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_approval_platform_scope.sql` | below |
| `db/migrations/NNNN_approval_open_platform_key.sql`, `NNNN_approval_platform_idx.sql` | below; one statement each, outside a transaction (S-10, S-11) |
| `db/migrations/NNNN_identity_financial_approval_permissions.sql` | the six permissions named `approvals.*_financial`, `transfer.reversal.request` and `wallet.unfreeze.request` and their grants (§2), in the form the identity baseline uses |
| `internal/platform/id/any.go` | below: an identifier whose kind is a value |
| `internal/approval/platform.go` | below |
| `internal/approval/platform_payload.go` | below |
| `cmd/api/internal/server/approvals.go` | exists; gains the wire type, `act` and `possible`, below |
| tests | below |

```sql
-- file: db/migrations/NNNN_approval_platform_scope.sql

-- An approval belongs to an organization, as before, or to the platform: a
-- member of the workforce asks and another one decides.
ALTER TABLE atlas_approval.approvals
    ADD COLUMN scope            text   NOT NULL DEFAULT 'organization',
    ADD COLUMN wallet_ids       uuid[] NOT NULL DEFAULT '{}',  -- whose money or state the action changes
    ADD COLUMN failure_category text,                          -- why an approved action could not be done
    ALTER COLUMN tenant_id DROP NOT NULL,
    ALTER COLUMN target_principal_id DROP NOT NULL,
    DROP CONSTRAINT approvals_action_type_check,
    DROP CONSTRAINT approvals_target_type_check,
    DROP CONSTRAINT approvals_purpose_check,
    DROP CONSTRAINT approvals_payload_canonical_check,
    ADD CONSTRAINT approvals_scope_action_type_target_type_purpose_check CHECK (
        (scope = 'organization' AND target_type = 'membership' AND purpose = 'organization_administration'
            AND action_type IN ('identity.organization.membership.change_admin',
                                'identity.organization.membership.remove_admin'))
        OR (scope = 'platform' AND target_type = 'transfer' AND purpose = 'financial_correction'
            AND action_type = 'transfer.reverse')
        OR (scope = 'platform' AND target_type = 'wallet' AND purpose = 'operations_investigation'
            AND action_type = 'wallet.unfreeze')
    ),
    ADD CONSTRAINT approvals_scope_tenant_id_check
        CHECK ((scope = 'organization') = (tenant_id IS NOT NULL)),
    ADD CONSTRAINT approvals_scope_target_principal_id_check
        CHECK ((scope = 'organization') = (target_principal_id IS NOT NULL)),
    ADD CONSTRAINT approvals_scope_wallet_ids_check
        CHECK (cardinality(wallet_ids) BETWEEN 0 AND 2 AND (scope = 'platform') = (cardinality(wallet_ids) > 0)),
    -- A reason is at most 2,000 characters, which is at most 8,000 bytes.
    ADD CONSTRAINT approvals_payload_canonical_check
        CHECK (octet_length(payload_canonical) BETWEEN 64 AND 10240),
    ADD CONSTRAINT approvals_failure_category_check CHECK (failure_category IN (
        'recipient_funds_unavailable', 'account_closed', 'variance_open', 'target_state_changed')),
    ADD CONSTRAINT approvals_status_failure_category_check
        CHECK ((status = 'execution_failed') = (failure_category IS NOT NULL));

GRANT UPDATE (failure_category) ON atlas_approval.approvals TO atlas_api;
```

`status` keeps the constraint it has, which lists `execution_failed` already. If R4-7's baseline dropped the value because nothing produced it, this file replaces `approvals_status_check` too. The composite foreign key from `(target_id, tenant_id)` to the memberships does not apply to a platform row: PostgreSQL does not check a composite key of which one column is `NULL`. So a transfer or a wallet may be a target without a foreign key, and the target is checked where it is used. The constraints are added validated, which reads the table under its lock. An approval is a decision of two people; the table has thousands of rows and not millions, and the runner's `lock_timeout` bounds the wait.

```sql
-- atlas:no-transaction
-- file: db/migrations/NNNN_approval_open_platform_key.sql
CREATE UNIQUE INDEX CONCURRENTLY IF NOT EXISTS approvals_action_type_target_id_key
    ON atlas_approval.approvals (action_type, target_id)
    WHERE scope = 'platform' AND status IN ('pending', 'approved');
```

```sql
-- atlas:no-transaction
-- file: db/migrations/NNNN_approval_platform_idx.sql
CREATE INDEX CONCURRENTLY IF NOT EXISTS approvals_approval_id_idx
    ON atlas_approval.approvals (approval_id)
    WHERE scope = 'platform';
```

The first index is what makes two people who ask for the same reversal at once end with one request (ADV-LED-014). It holds only open requests, so it also answers "which open request touches this wallet" (P6-5) by reading a handful of entries. The second serves the workforce list.

```go
// file: internal/platform/id/any.go

// Any is an identifier whose kind is known only when the program runs: the
// target of an audit entry, the subject of a case. Use ID wherever the kind
// is known when the code is written.
type Any struct {
	prefix string
	value  uuid.UUID
}

// AnyOf returns the identifier of the kind prefix names with the given bytes.
func AnyOf(prefix string, raw [16]byte) Any { return Any{prefix: prefix, value: raw} }

// Any returns i with its kind as a value.
func (i ID[K]) Any() Any {
	var kind K
	return Any{prefix: kind.Prefix(), value: i.value}
}

// ParseAny reads the wire form of an identifier of any kind and rejects every
// spelling but the canonical one.
func ParseAny(s string) (Any, error) {
	prefix, body, found := strings.Cut(s, "_")
	if !found || len(body) != bodyLen || len(prefix) < 2 || len(prefix) > 8 ||
		strings.ContainsFunc(prefix, func(r rune) bool { return r < 'a' || r > 'z' }) {
		return Any{}, ErrInvalid
	}
	parsed := Any{prefix: prefix}
	if _, err := crockford.Decode(parsed.value[:], []byte(body)); err != nil {
		return Any{}, ErrInvalid
	}
	if parsed.IsZero() || parsed.String() != s {
		return Any{}, ErrInvalid
	}
	return parsed, nil
}

// Prefix returns the kind: the part of the wire form before the underscore.
func (a Any) Prefix() string { return a.prefix }

func (a Any) IsZero() bool    { return a.value == uuid.UUID{} }
func (a Any) Bytes() [16]byte { return a.value }

func (a Any) String() string { return a.prefix + "_" + crockford.EncodeToString(a.value[:]) }

func (a Any) MarshalText() ([]byte, error) { return []byte(a.String()), nil }

func (a *Any) UnmarshalText(text []byte) error {
	parsed, err := ParseAny(string(text))
	if err != nil {
		return err
	}
	*a = parsed
	return nil
}
```

`Any` has no `UUIDValue`: a column of one kind is written from an `ID`, and one of several kinds stores the type beside `Bytes()`.

```go
// file: internal/approval/platform_payload.go

// Payload is what a platform approval is for. Its canonical JSON is what the
// checker is shown and what the digest covers. The identifiers are of kinds
// this package does not know.
type Payload struct {
	Amount          money.Amount `json:"amount,omitzero"`
	Case            id.Any       `json:"case_id"`
	Destination     id.Any       `json:"destination_wallet_id,omitzero"`
	ExpectedVersion int64        `json:"expected_version"`
	Purpose         string       `json:"purpose"`
	Reason          string       `json:"reason"`
	Source          id.Any       `json:"source_wallet_id,omitzero"`
	Target          id.Any       `json:"target_id"`
	TargetType      string       `json:"target_type"`
}

// encode returns the RFC 8785 form of p.
func (p Payload) encode() (jsontext.Value, error) {
	raw, err := json.Marshal(p)
	if err != nil {
		return nil, fmt.Errorf("encode approval payload: %w", err)
	}
	canonical := jsontext.Value(raw)
	if err := canonical.Canonicalize(); err != nil {
		return nil, fmt.Errorf("canonicalize approval payload: %w", err)
	}
	return canonical, nil
}

// decodePayload reads stored bytes and refuses any that encode would not
// have written: what is executed is exactly what was digested.
func decodePayload(canonical jsontext.Value) (Payload, error) {
	var p Payload
	if err := json.Unmarshal(canonical, &p, json.RejectUnknownMembers(true)); err != nil {
		return Payload{}, fmt.Errorf("decode approval payload: %w", err)
	}
	again, err := p.encode()
	if err != nil {
		return Payload{}, err
	}
	if !bytes.Equal(again, canonical) {
		return Payload{}, errors.New("approval payload is not canonical")
	}
	return p, nil
}
```

`json` is `encoding/json/v2` and `jsontext` is `encoding/json/jsontext` (G-42).

```go
// file: internal/approval/platform.go

// The actions a platform approval can carry. Two people of the workforce are
// needed for each.
const (
	TransferReverse Action = "transfer.reverse"
	WalletUnfreeze  Action = "wallet.unfreeze"
)

// platformAction is what an action fixes about its approval.
type platformAction struct {
	target  string              // the type of its target
	purpose string              // the purpose it is asked for under
	asks    identity.Permission // what the maker must hold, when asking and at execution
}

var platformActions = map[Action]platformAction{
	TransferReverse: {target: "transfer", purpose: identity.PurposeFinancialCorrection, asks: identity.TransferReversalRequest},
	WalletUnfreeze:  {target: "wallet", purpose: identity.PurposeOperationsInvestigation, asks: identity.WalletUnfreezeRequest},
}

// Failure is why an approved action could not be done. It is an error so that
// the module that owns the action can return it. Returning one promises that
// nothing was changed.
type Failure string

const (
	FundsUnavailable Failure = "recipient_funds_unavailable"
	AccountClosed    Failure = "account_closed"
	VarianceOpen     Failure = "variance_open"
	TargetChanged    Failure = "target_state_changed"
)

func (f Failure) Error() string { return "approval: action not possible: " + string(f) }

// Agreed is an action two people agreed on, read from the bytes the checker
// was shown.
type Agreed struct {
	ID     ID
	Action Action
	Payload
}

// Act does something with an approved action inside the caller's transaction.
// The edge supplies it, because this package knows no other module's
// (R4-5: no registry).
type Act func(ctx context.Context, tx pgx.Tx, what Agreed) error

// Request is a platform approval asked for by the module that owns the action.
type Request struct {
	Action  Action
	Target  id.Any
	Version int64      // of the target, as the maker saw it
	Wallets [][16]byte // one or two: whose money or state the action changes
	Case    id.Any
	Reason  string

	// Of a reversal only.
	Amount              money.Amount
	Source, Destination id.Any
}

const retireExpired = `
	UPDATE atlas_approval.approvals
	SET status = 'superseded', version = version + 1, updated_at = $3
	WHERE scope = 'platform' AND action_type = $1 AND target_id = $2
		AND status IN ('pending', 'approved') AND expires_at <= $3`

const insertPlatform = `
	INSERT INTO atlas_approval.approvals
		(approval_id, scope, action_type, target_type, target_id, target_version, wallet_ids,
		 payload_canonical, payload_sha256, requester_principal_id, requester_session_id,
		 purpose, status, version, expires_at, created_at, updated_at)
	VALUES ($1, 'platform', $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, 'pending', 1, $12, $13, $13)
	ON CONFLICT (action_type, target_id) WHERE scope = 'platform' AND status IN ('pending', 'approved') DO NOTHING`

// Submit stores a request for a second person to decide. It does not
// authorize: the use case that calls it has required the action's own
// permission and audits that decision. It returns ErrStateConflict while
// another request for the same action on the same target is open.
func Submit(ctx context.Context, tx pgx.Tx, actor identity.Actor, r Request, at time.Time) (Approval, error) {
	kind, ok := platformActions[r.Action]
	if !ok {
		return Approval{}, fmt.Errorf("submit approval: unknown action %q", r.Action)
	}
	canonical, err := Payload{
		Amount: r.Amount, Case: r.Case, Destination: r.Destination, ExpectedVersion: r.Version,
		Purpose: kind.purpose, Reason: r.Reason, Source: r.Source, Target: r.Target, TargetType: kind.target,
	}.encode()
	if err != nil {
		return Approval{}, err
	}
	// The index knows no clock: a request that ran out would block the target
	// for ever. The one that replaces it retires it.
	if _, err := tx.Exec(ctx, retireExpired, string(r.Action), r.Target.Bytes(), at); err != nil {
		return Approval{}, fmt.Errorf("retire expired approval: %w", err)
	}
	a := Approval{
		ID: id.New[kindOfApproval](), Scope: Platform, Action: r.Action, Canonical: canonical,
		Digest: sha256.Sum256(canonical), Requester: actor.PrincipalID, Purpose: kind.purpose,
		Status: Pending, Version: 1, ExpiresAt: at.Add(lifetime), CreatedAt: at,
	}
	tag, err := tx.Exec(ctx, insertPlatform,
		a.ID, string(a.Action), kind.target, r.Target.Bytes(), r.Version, r.Wallets,
		[]byte(canonical), a.Digest[:], a.Requester, actor.SessionID, a.Purpose, a.ExpiresAt, at)
	if err != nil {
		return Approval{}, fmt.Errorf("insert platform approval: %w", err)
	}
	if tag.RowsAffected() == 0 {
		return Approval{}, ErrStateConflict
	}
	return a, nil
}

const openTargets = `
	SELECT target_id
	FROM atlas_approval.approvals
	WHERE scope = 'platform' AND status IN ('pending', 'approved') AND expires_at > $3
		AND action_type = $1 AND target_id = ANY($2)`

// Open returns which of targets have a request for action that is waiting to
// be decided or executed. It does not authorize.
func Open(ctx context.Context, db pg.DB, action Action, at time.Time, targets ...[16]byte) (map[[16]byte]bool, error) {
	if len(targets) == 0 {
		return nil, nil
	}
	rows, err := db.Query(ctx, openTargets, string(action), targets, at)
	if err != nil {
		return nil, fmt.Errorf("select open approvals: %w", err)
	}
	open := make(map[[16]byte]bool)
	var target [16]byte
	if _, err := pgx.ForEachRow(rows, []any{&target}, func() error {
		open[target] = true
		return nil
	}); err != nil {
		return nil, fmt.Errorf("select open approvals: %w", err)
	}
	return open, nil
}

// decidePlatform records the second person's answer. possible says whether
// the action can still be done; it changes nothing.
func (s *Service) decidePlatform(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd Decide, possible Act) (Approval, error) {
	res := identity.Resource{Type: "approval", ID: cmd.ID.Bytes()}
	a, err := lockPlatform(ctx, tx, cmd.ID)
	if errors.Is(err, pgx.ErrNoRows) {
		return Approval{}, s.authz.Missing(ctx, tx, actor, identity.ApprovalsDecideFinancial, res)
	}
	if err != nil {
		return Approval{}, err
	}
	allowed, err := s.authz.Require(ctx, tx, actor, identity.ApprovalsDecideFinancial, res)
	if err != nil {
		return Approval{}, err
	}
	if actor.PrincipalID == a.Requester {
		return Approval{}, s.authz.Deny(ctx, res, "maker_checker_same_principal")
	}
	at := s.now()
	if a.Version != cmd.Version {
		return Approval{}, allowed.Refuse(ErrVersionMismatch)
	}
	if a.EffectiveStatus(at) != Pending {
		return Approval{}, allowed.Refuse(ErrStateConflict)
	}
	a.Status = Rejected
	if cmd.Approve {
		what, reason := a.approved()
		if reason != "" {
			return s.supersede(ctx, tx, allowed, a, reason, at)
		}
		if err := possible(ctx, tx, what); err != nil {
			if why, ok := errors.AsType[Failure](err); ok {
				return Approval{}, allowed.Refuse(why) // it stays pending
			}
			return Approval{}, err
		}
		a.Status = Approved
	}
	a.Decider, a.DeciderSession, a.DecisionReason, a.DecidedAt = actor.PrincipalID, actor.SessionID, cmd.Reason, at
	if a, err = saveDecision(ctx, tx, a, at); err != nil {
		return Approval{}, err
	}
	return a, allowed.Audit(ctx, tx, at)
}

// executePlatform does what two people agreed on. apply and the change of
// the approval's status are one transaction: both are there or neither is.
func (s *Service) executePlatform(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd Execute, apply Act) (Approval, error) {
	res := identity.Resource{Type: "approval", ID: cmd.ID.Bytes()}
	a, err := lockPlatform(ctx, tx, cmd.ID)
	if errors.Is(err, pgx.ErrNoRows) {
		return Approval{}, s.authz.Missing(ctx, tx, actor, identity.ApprovalsExecuteFinancial, res)
	}
	if err != nil {
		return Approval{}, err
	}
	allowed, err := s.authz.Require(ctx, tx, actor, identity.ApprovalsExecuteFinancial, res)
	if err != nil {
		return Approval{}, err
	}
	at := s.now()
	if a.Version != cmd.Version {
		return Approval{}, allowed.Refuse(ErrVersionMismatch)
	}
	if a.EffectiveStatus(at) != Approved {
		return Approval{}, allowed.Refuse(ErrStateConflict)
	}
	what, reason := a.approved()
	if reason != "" {
		return s.supersede(ctx, tx, allowed, a, reason, at)
	}
	for _, who := range []struct {
		principal identity.PrincipalID
		holds     identity.Permission
		reason    string
	}{
		{a.Requester, platformActions[a.Action].asks, "maker_permission_revoked"},
		{a.Decider, identity.ApprovalsDecideFinancial, "checker_permission_revoked"},
	} {
		still, err := s.authz.Holds(ctx, tx, who.principal, identity.TenantID{}, who.holds)
		if err != nil {
			return Approval{}, err
		}
		if !still {
			return Approval{}, s.authz.Deny(ctx, res, who.reason)
		}
	}

	if err := apply(ctx, tx, what); err != nil {
		why, ok := errors.AsType[Failure](err)
		if !ok {
			return Approval{}, err // nothing of this transaction stays
		}
		a.Status, a.Failure = ExecutionFailed, why
		if a, err = saveOutcome(ctx, tx, a, at); err != nil {
			return Approval{}, err
		}
		return a, allowed.AuditRefusal(ctx, tx, string(why), at)
	}
	a.Status, a.ExecutedAt = Executed, at
	if a, err = saveOutcome(ctx, tx, a, at); err != nil {
		return Approval{}, err
	}
	return a, allowed.Audit(ctx, tx, at)
}

// approved checks the stored payload and returns the action it describes, or
// one of the three integrity reasons of R4-5.
func (a Approval) approved() (Agreed, string) {
	if sha256.Sum256(a.Canonical) != a.Digest {
		return Agreed{}, "payload_digest_mismatch"
	}
	p, err := decodePayload(a.Canonical)
	if err != nil {
		return Agreed{}, "payload_canonicalization_invalid"
	}
	kind := platformActions[a.Action]
	if p.Target.Bytes() != a.target || p.TargetType != kind.target ||
		p.ExpectedVersion != a.targetVersion || p.Purpose != a.Purpose || p.Purpose != kind.purpose {
		return Agreed{}, "payload_binding_mismatch"
	}
	return Agreed{ID: a.ID, Action: a.Action, Payload: p}, ""
}
```

How it joins what R4-5 and R4-8 built. Where this text uses a name for something R4-5 left unnamed, keep the name the code has:

- **`Approval`** gains exported fields `Scope Scope`, `Canonical jsontext.Value` and `Failure Failure`, and unexported `target [16]byte` and `targetVersion int64`. `Scope` is a string type with the constants `Organization` and `Platform`. The status constants (`Pending`, `Approved`, `Rejected`, `Executed`, `Superseded`, and `ExecutionFailed`, which is new here) are R4-5's; keep the names it gave them. `kindOfApproval` stands for the module's own identifier kind, and `lifetime` for the 24 hours `Create` uses.
- **The public methods choose by the kind of the actor.** `Decide` gains the parameter `possible Act` and `Execute` the parameter `apply Act`. Each begins with `if actor.Kind == identity.KindWorkforce { return s.decidePlatform(…) }` (or `executePlatform`) and is otherwise the code R4-8 left. `Get`, `List` and `Cancel` do the same with `ApprovalsReadFinancial` and `ApprovalsCancelFinancial`. This is a choice between two sets of rows. It is not an authorization: each branch asks the authorizer.
- **The two sets never mix.** Every query of the old branch names the tenant, so a platform row, whose tenant is `NULL`, never matches it. Every query of the new branch says `scope = 'platform'`. `lockPlatform` is `SELECT … WHERE approval_id = $1 AND scope = 'platform' FOR NO KEY UPDATE`. The list is `WHERE scope = 'platform' AND approval_id < $1 ORDER BY approval_id DESC LIMIT $2`, and `$1` is the cursor's `Bytes()`, or sixteen `0xff` bytes for the first page: a zero identifier passed as itself is written as `NULL` (R2-3), and nothing is less than `NULL`.
- **`supersede`** is R4-5's step 1 of `Execute` made a method: count the reason, mark the row `superseded`, `AuditRefusal`, return the approval. Both branches call it.
- **`saveDecision` and `saveOutcome`** each run one `UPDATE … WHERE approval_id = $1 AND version = $2`, raise the version by one and return the approval as stored. `RowsAffected() != 1` is an error of the system: the row is locked.
- **The order of locks** in an execution is: the approval's row, the actor's grant (shared), then what `apply` locks: the target's row, then the ledger's balance rows. No code that holds a target's row or a balance row asks for an approval's row lock. `Submit` is called by use cases that have only read their target.
- **Nobody can revoke a workforce role through Atlas**, so the two `Holds` checks race with nothing but an operator's own SQL. If an operation to change `principal_roles` is ever added, it takes the exclusive grant lock (6.11), and these two reads must then run under the shared one.

```go
// file: cmd/api/internal/server/approvals.go, additions

type operationsApprovalResponse struct {
	ID              approval.ID          `json:"id"`
	Scope           string               `json:"scope"`
	ActionType      string               `json:"action_type"`
	Payload         jsontext.Value       `json:"payload"`
	PayloadDigest   string               `json:"payload_digest"`
	Status          string               `json:"status"`
	FailureCategory string               `json:"failure_category,omitzero"`
	Requester       identity.PrincipalID `json:"requester_principal_id"`
	Decider         identity.PrincipalID `json:"decider_principal_id,omitzero"`
	Purpose         string               `json:"purpose"`
	DecisionReason  string               `json:"decision_reason,omitzero"`
	Version         int64                `json:"version"`
	ExpiresAt       time.Time            `json:"expires_at"`
	CreatedAt       time.Time            `json:"created_at"`
	DecidedAt       time.Time            `json:"decided_at,omitzero"`
	ExecutedAt      time.Time            `json:"executed_at,omitzero"`
}

// The payload is the stored bytes themselves: the checker reads exactly what
// the digest covers.
func toOperationsApprovalResponse(v approval.Approval, now time.Time) operationsApprovalResponse {
	return operationsApprovalResponse{
		ID: v.ID, Scope: string(v.Scope), ActionType: string(v.Action),
		Payload: v.Canonical, PayloadDigest: hex.EncodeToString(v.Digest[:]),
		Status: string(v.EffectiveStatus(now)), FailureCategory: string(v.Failure),
		Requester: v.Requester, Decider: v.Decider, Purpose: v.Purpose, DecisionReason: v.DecisionReason,
		Version: v.Version, ExpiresAt: v.ExpiresAt, CreatedAt: v.CreatedAt,
		DecidedAt: v.DecidedAt, ExecutedAt: v.ExecutedAt,
	}
}

// approvalBody returns the response for an approval of either scope.
func (a *API) approvalBody(v approval.Approval) any {
	if v.Scope == approval.Platform {
		return toOperationsApprovalResponse(v, a.now())
	}
	return toApprovalResponse(v, a.now())
}

// apply does an approved action. Each action is one case, added by the slice
// that builds it (P6-3, P6-4).
func (a *API) apply(actor identity.Actor) approval.Act {
	return func(ctx context.Context, tx pgx.Tx, what approval.Agreed) error {
		switch what.Action {
		default:
			return fmt.Errorf("approval %s: no code executes %q", what.ID, what.Action)
		}
	}
}

// possible says whether an approved action could still be done. It is asked
// before a checker's yes is recorded. It changes nothing.
func (a *API) possible() approval.Act {
	return func(ctx context.Context, tx pgx.Tx, what approval.Agreed) error {
		switch what.Action {
		default:
			return fmt.Errorf("approval %s: no code checks %q", what.ID, what.Action)
		}
	}
}
```

The execution handler answers the approval it gets back. When its status is `executed` that is `200` with the body and the `ETag`. When it is `superseded` it sets `refuse: approval.ErrStateConflict`, as R4-5 wrote it. When it is `execution_failed` it sets `refuse: v.Failure`: the change of the approval stays, the caller is refused with the code of the failure, and a repeat of the key replays that refusal. The decision handler sets `refuse` for `superseded` in the same way.

**Modify**

- `internal/identity/permissions.go`: the constants `ApprovalsReadFinancial`, `ApprovalsDecideFinancial`, `ApprovalsExecuteFinancial`, `ApprovalsCancelFinancial`, `TransferReversalRequest`, `WalletUnfreezeRequest`; `PurposeOperationsInvestigation`, `PurposeFinancialCorrection`, both accepted by `KnownPurpose`; and the six rules of §2, each `kinds: []Kind{KindWorkforce}, scope: scopeAny`. The step-ups `StepUpRequestReversal` (`transfer.reversal.request`) and `StepUpRequestUnfreeze` (`wallet.unfreeze.request`) are declared here, because two rules name them; `Known()` accepts each only from the slice that adds it to the contract.
- `internal/identity/authorize.go`: `Holds` accepts a zero `tenant`, and then reads the principal's workforce roles: *"A zero tenant asks about a member of the workforce, whose roles belong to no organization."* It is still step 6 of `Require` and nothing else. A merchant principal with a zero tenant holds nothing.
- `cmd/api/internal/server/errors.go`, one line each, none retryable: `approval.FundsUnavailable` → 409 `LEDGER_REVERSAL_NOT_PERMITTED`; `approval.AccountClosed` → 409 `LEDGER_ACCOUNT_CLOSED`; `approval.VarianceOpen` → 409 `WALLET_UNDER_VERIFICATION`; `approval.TargetChanged` → 409 `APPROVAL_STATE_CONFLICT`. `errors.Is` compares the values, which are strings.
- `cmd/api/internal/server/routes.go`: nothing. The handlers of `listApprovals` and `getApproval` read `statedPurpose`.
- R4-5 test 11: a workforce actor who asks to execute an organization's approval is now refused by the platform branch. Without the step-up the answer stays 403; `operations` with the step-up gets the concealed 404. There is still one `denied` entry and never a 500. Change the test's expectation and say so in the pull request.
- `db/db_test.go` `TestRolePrivileges`: `atlas_api` may also `UPDATE` `failure_category`, and still no other new column.
- The matrix tests of R4-3 gain the six permissions.

**Tests first**

`internal/platform/id`: 1. `TestAnyReadsEveryKindAndOneSpelling` — a wallet identifier parses to the prefix `wal` and the same bytes; lower-case body, 25 and 27 characters, a one-letter prefix, `WAL_…`, no underscore and the zero value are each `ErrInvalid`; `ParseAny(x.String()) == x` for 1,000 random values.

`internal/approval` (real database; requests are stored with `Submit`; `apply` and `possible` are functions of the test that record their calls, because no action exists yet; the reversal used throughout is NGN 2,500.00 of transfer T from wallet A to wallet B, at version 1, with case C):

2. `TestPlatformPayloadIsCanonical` — the bytes of that reversal equal a literal in the test, whose members are in the order `amount`, `case_id`, `destination_wallet_id`, `expected_version`, `purpose`, `reason`, `source_wallet_id`, `target_id`, `target_type`, and the digest equals a second literal. An unfreeze has no `amount` and neither wallet member. A reason with a newline, a quotation mark, `<script>` and `₦` comes back equal. The bytes with one space appended do not decode. A reason of 2,000 four-byte characters is stored.
3. `TestPlatformAndOrganizationApprovalsNeverMeet` — a `merchant_security_admin` reads, lists, decides, cancels and executes: a platform approval is the concealed `*identity.DeniedError` that a missing one is, and no list shows it. `operations` and `risk_analyst` get the same for an organization's approval.
4. `TestFinancialApprovalsFollowTheRole` — table of the seven workforce roles by the four permissions: exactly the grants of §2; `platform_administrator` can do none of the four.
5. `TestTheMakerCannotCheck` — `risk_analyst` R1 asks for an unfreeze and decides it: denied, `maker_checker_same_principal`, still `pending`; R2 decides it. As the migration role, writing the maker as the decider fails with `23514`.
6. `TestApprovedActionRunsOnce` — approved; two executions at a barrier under two keys: one `executed`, one `ErrVersionMismatch` or `ErrStateConflict`, `apply` was called once, and there is one `allowed` entry whose target is the approval.
7. `TestExecutionRechecksMakerAndChecker` — table: the maker's role is ended after the approval (`maker_permission_revoked`); the checker's (`checker_permission_revoked`). `apply` is not called and the approval stays `approved`. PRD phase 10 test 8.
8. `TestATamperedPlatformPayloadIsNeverExecuted` — as the migration role: another digest; other canonical bytes with their own digest where the amount is 2,500.01 and the target is another transfer; bytes that are not canonical. The reasons are `payload_digest_mismatch`, `payload_binding_mismatch`, `payload_canonicalization_invalid`; each approval reads `superseded`, the integrity counter rose by one, `apply` was not called. ADV-LED-015.
9. `TestAFailedActionEndsTheApproval` — `apply` returns `FundsUnavailable`: the approval reads `execution_failed` with that category, there is one `refused` entry with it, and a second execution is `ErrStateConflict` without a call. `TestAnErrorOfTheSystemEndsNothing` — `apply` returns any other error: the transaction rolls back, the approval is still `approved`, and the next execution succeeds.
10. `TestADecisionIsRefusedWhenTheActionIsNoLongerPossible` — `possible` returns `TargetChanged`: a yes is refused and the approval stays `pending`; a no is recorded, and `possible` is not asked.
11. `TestOneOpenRequestForATarget` — eight goroutines submit the same reversal: one approval, seven `ErrStateConflict`. After it is rejected a new one is accepted. After one expires unanswered a new one is accepted, and the old one reads `superseded`.
12. `TestOpenSaysWhichTargetsWait` — pending and approved count; expired, rejected, executed and failed do not; no targets makes no query.

`cmd/api/internal/server` (through `apitest`; the approval is stored by the test in the database):

13. `TestAWorkforceListIsNotAnEmptyMerchantList` — with no approval at all, `operations` gets a body with `scope`, and a merchant one without it; each validates against exactly one alternative of the contract.
14. `TestFinancialDecisionNeedsItsStepUpAndPurpose` — without the step-up 403 `STEP_UP_REQUIRED`; without `X-Atlas-Purpose` a read is still answered, and a decision states its purpose in its body as before.
15. Every test of R4-5 and R4-8 passes unchanged, but for the expectation named above.

**Steps**

1. Contract; `task contracts` must report warnings only: one for each operation whose response is wrapped. That is what oasdiff 1.46.0 reported for the whole of P6-0 to P6-5 at once, against the present contract with stand-ins for what R4-5 and R4-8 add to `Approval` and `CreateApprovalRequest`. If it reports an error, stop and say so. R4-5's required `payload` in `Approval` passes the same check (tried: a new required member of a response is reported as information). It must be on `main` before this change: `Approval` may not change in the pull request that wraps it.
2. `id.Any`, test 1. Permissions, purposes, `Holds`.
3. The three migrations; `platform_payload.go`; tests 2, 8.
4. `Submit`, the platform branch, tests 3 to 12. Run test 6 and test 11 with `task test:db:repeat PKG=./internal/approval RUN='TestApprovedActionRunsOnce|TestOneOpenRequestForATarget' COUNT=20`.
5. The edge, tests 13 to 15.

**Accept** `task check`; `task test:db`; the repeat of step 4; `task db:drill`.

**Do not** add a registry of actions, a table of approval policies, a number of approvers, a delegation or an editable request. Do not let `internal/approval` import `wallet`, `transfer` or `cases`. Do not change what an organization's member is answered.

**Commit** `approval: platform approvals decided by a second person`

---

## P6-1 · Find and read

**Goal** A member of the workforce finds an object by exactly what a customer read out to them, and reads who did what to it. Both leave a trace that says who looked, at what, and why.

**Needs** P6-0 (`id.Any`); P6-2 for the type `case`, `AuditTargets` and `subjects.go`; P3-2, P4-6 for the references searched; P4-4 (`payout.ErrNotFound`); P4-2 (`Resource.target()`, which lets a refused search or list be audited although it has no one target).

**Read first** `http.md` H-5…H-7, H-12, §8; R2-6 (`audit_entries`); R3-4 (`Limiter`, `limited`); R4-3 (`Require`, `Decision`).

**Contract first** Move `searchOperationsObjects` and `listAuditEvents` out of `openapi.planned.yaml`. The query members `customer` and `payment` of the search do not move, and neither does `risk_marker`: nothing answers them (`http.md` H-15 lets them come later: a request enumeration may grow, and an object that has not been published may still change). `external_transfer` is added.

```yaml
  /v1/operations/search:
    get:
      operationId: searchOperationsObjects
      tags: [Operations]
      summary: Find an object by its identifier or by an exact reference
      description: |
        For the workforce, with `X-Atlas-Purpose` `operations_investigation` or
        `financial_correction`. `q` is an object's identifier, or exactly the reference its owner
        or the provider gave it. Nothing is matched in part. At most 20 objects are returned from
        each list looked in, newest first, and the answer does not say whether more match.
        Every search is audited with the objects it showed.
      parameters:
        - $ref: '#/components/parameters/XAtlasPurpose'
        - name: q
          in: query
          required: true
          schema: {type: string, minLength: 3, maxLength: 200}
        - name: type
          in: query
          description: |
            Look only here. `wallet` and `case` have no reference of their own and need an
            identifier. `provider_reference` answers with the payout that carries it.
          schema: {type: string, enum: [wallet, transfer, external_transfer, provider_reference, case]}
      responses:
        '200':
          description: The objects found; an empty list when there is none
          headers:
            Cache-Control: {$ref: '#/components/headers/CacheControl'}
          content:
            application/json:
              schema: {$ref: '#/components/schemas/OperationsSearchResults'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '429': {$ref: '#/components/responses/RateLimited'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}

  /v1/audit-events:
    get:
      operationId: listAuditEvents
      tags: [Reporting]
      summary: Who did what, newest first
      description: |
        For the workforce, with `X-Atlas-Purpose` `security_review` or `operations_investigation`.
        The filters are combined. Reading this list is itself audited.
      parameters:
        - $ref: '#/components/parameters/XAtlasPurpose'
        - $ref: '#/components/parameters/PageSize'
        - $ref: '#/components/parameters/Cursor'
        - name: actor_id
          in: query
          description: A principal. Work the system did has no actor and is never matched.
          schema: {$ref: '#/components/schemas/OpaqueId'}
        - name: action
          in: query
          schema: {type: string, minLength: 1, maxLength: 200}
        - name: correlation_id
          in: query
          schema: {$ref: '#/components/schemas/OpaqueId'}
      responses:
        '200':
          description: One page of the audit trail
          headers:
            Cache-Control: {$ref: '#/components/headers/CacheControl'}
          content:
            application/json:
              schema: {$ref: '#/components/schemas/AuditEventPage'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}
```

```yaml
    # under components.schemas
    OperationsSearchResults:
      type: object
      additionalProperties: false
      required: [data]
      properties:
        data:
          type: array
          maxItems: 100
          items: {$ref: '#/components/schemas/OperationsSearchResult'}
    OperationsSearchResult:
      description: Enough to recognise an object. It holds no amount, no name and nothing a customer wrote.
      type: object
      additionalProperties: false
      required: [type, id, primary_label, secondary_label]
      properties:
        type: {type: string, enum: [wallet, transfer, external_transfer, case]}
        id: {$ref: '#/components/schemas/OpaqueId'}
        primary_label: {type: string, maxLength: 200}
        secondary_label: {type: string, maxLength: 200}
    AuditEventPage:
      type: object
      additionalProperties: false
      required: [data, page]
      properties:
        data:
          type: array
          items: {$ref: '#/components/schemas/AuditEvent'}
        page: {$ref: '#/components/schemas/PageInfo'}
    AuditEvent:
      type: object
      additionalProperties: false
      required: [id, actor, action, decision, occurred_at]
      properties:
        id: {$ref: '#/components/schemas/OpaqueId'}
        actor:
          type: object
          additionalProperties: false
          required: [type]
          properties:
            type: {type: string, enum: [customer, merchant_user, workforce, machine, system]}
            id:
              description: Absent when the system acted.
              allOf: [{$ref: '#/components/schemas/OpaqueId'}]
        organization_id:
          description: The organization the actor acted for. Absent for the workforce and the system.
          allOf: [{$ref: '#/components/schemas/OpaqueId'}]
        action:
          description: The permission that was used, or the route of a request refused before one was asked for.
          type: string
          maxLength: 200
        target:
          description: Absent when the action has none, such as a search that found nothing.
          allOf: [{$ref: '#/components/schemas/SubjectReference'}]
        decision:
          description: |
            `allowed`: it was permitted, and done in the same transaction. `denied`: the actor may
            not. `refused`: the actor may, and the state of things forbade it.
          type: string
          enum: [allowed, denied, refused]
        reason_category: {type: string, maxLength: 120}
        assurance: {type: string, enum: [none, baseline, stepped-up, phishing-resistant]}
        purpose: {$ref: '#/components/schemas/Purpose'}
        occurred_at: {type: string, format: date-time}
        correlation_id: {$ref: '#/components/schemas/OpaqueId'}
```

The planned schema was written before R2-6 decided what is recorded, so the moved one says what is true. How each differs, and why:

| Planned | Moved | Why |
|---|---|---|
| `decision`: `allowed`, `denied`, `executed`, `failed` | `allowed`, `denied`, `refused` | the three outcomes stored. `executed` would repeat `allowed`: the entry commits with the change. Folding `refused` into `denied` would lose the difference between "may not" and "not now" |
| `target`, `correlation_id`, `actor.id` required | optional | a search that finds nothing has no target, a worker's job has no request, the system has no principal |
| actor type | `merchant` is stored and `merchant_user` answered | the contract's word is kept |
| `SubjectReference.type` | the target types the packages write (P6-2 has added the schema); a stored `payout` is answered as `external_transfer` | `customer`, `payment_intent`, `refund` and `provider_attempt` do not exist |

A parameter that cannot be read is 400 naming it (`http.md` §8); the unbuilt values `customer` and `payment` are refused in that way.

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_audit_read.sql`, `NNNN_payout_attempts_read.sql` | the two grants, below |
| `db/migrations/NNNN_audit_principal_idx.sql`, `NNNN_audit_action_idx.sql`, `NNNN_audit_correlation_idx.sql` | below, one statement each |
| `db/migrations/NNNN_transfer_client_reference_idx.sql`, `NNNN_payout_client_reference_idx.sql`, `NNNN_payout_provider_reference_idx.sql` | below, one statement each |
| `db/migrations/NNNN_identity_operations_search_permission.sql` | `operations.search` and its four grants (§2) |
| `internal/operations/operations.go`, `search.go`, `trail.go` | below |
| `internal/platform/audit/read.go` | below |
| `cmd/api/internal/server/operations.go` | below |
| tests | below |

```sql
-- file: db/migrations/NNNN_audit_read.sql
-- The audit trail becomes readable through the API, to those operations.AuditTrail lets in.
GRANT SELECT ON atlas_platform.audit_entries TO atlas_api;
```

```sql
-- file: db/migrations/NNNN_payout_attempts_read.sql
-- The search by the provider's reference looks here. P4-6 gave the API nothing on this table.
GRANT SELECT (payout_id, provider_reference) ON atlas_payout.attempts TO atlas_api;
```

```sql
-- atlas:no-transaction
-- file: db/migrations/NNNN_audit_principal_idx.sql
CREATE INDEX CONCURRENTLY IF NOT EXISTS audit_entries_principal_id_entry_id_idx
    ON atlas_platform.audit_entries (principal_id, entry_id);
```

```sql
-- atlas:no-transaction
-- file: db/migrations/NNNN_audit_action_idx.sql
CREATE INDEX CONCURRENTLY IF NOT EXISTS audit_entries_action_entry_id_idx
    ON atlas_platform.audit_entries (action, entry_id);
```

```sql
-- atlas:no-transaction
-- file: db/migrations/NNNN_audit_correlation_idx.sql
CREATE INDEX CONCURRENTLY IF NOT EXISTS audit_entries_correlation_id_entry_id_idx
    ON atlas_platform.audit_entries (correlation_id, entry_id);
```

```sql
-- atlas:no-transaction
-- file: db/migrations/NNNN_transfer_client_reference_idx.sql
CREATE INDEX CONCURRENTLY IF NOT EXISTS transfers_client_reference_transfer_id_idx
    ON atlas_transfer.transfers (client_reference, transfer_id);
```

```sql
-- atlas:no-transaction
-- file: db/migrations/NNNN_payout_client_reference_idx.sql
CREATE INDEX CONCURRENTLY IF NOT EXISTS payouts_client_reference_payout_id_idx
    ON atlas_payout.payouts (client_reference, payout_id);
```

```sql
-- atlas:no-transaction
-- file: db/migrations/NNNN_payout_provider_reference_idx.sql
CREATE INDEX CONCURRENTLY IF NOT EXISTS attempts_provider_reference_payout_id_idx
    ON atlas_payout.attempts (provider_reference, payout_id)
    WHERE provider_reference IS NOT NULL;
```

**A bet:** three more indexes on `audit_entries`, the table every command writes to. It is assumed that they cost a transfer less than 5 % of its throughput. Measure `BenchmarkCreateTransfer` (P3-6) before and after this slice and put both in the pull request. If the loss is larger, drop the index on `action` first (an action alone is the least useful filter), and answer `action` only beside `actor_id` or `correlation_id`.

```go
// file: internal/platform/audit/read.go

// Stored is an entry as it was recorded.
type Stored struct {
	ID            [16]byte
	At            time.Time
	ActorKind     string
	Principal     [16]byte // zero when the system acted
	Tenant        [16]byte // zero for none
	Assurance     string
	Purpose       string // "" for none
	Action        string
	Outcome       Outcome
	Reason        string // "" when allowed
	Target        Target // zero for none
	CorrelationID string // "" for none
}

// Query selects entries. Its filters are combined; a zero one is not applied.
type Query struct {
	Before        [16]byte // the last entry already seen; zero for the newest
	Limit         int
	Principal     [16]byte
	Action        string
	CorrelationID string
}

const listAll = `
	SELECT entry_id, occurred_at, actor_kind, principal_id, tenant_id, assurance, COALESCE(purpose, ''),
		action, outcome, COALESCE(reason, ''), COALESCE(target_type, ''), target_id, COALESCE(correlation_id, '')
	FROM atlas_platform.audit_entries
	WHERE entry_id < $1
	ORDER BY entry_id DESC
	LIMIT $2`

const listByCorrelation = `
	SELECT entry_id, occurred_at, actor_kind, principal_id, tenant_id, assurance, COALESCE(purpose, ''),
		action, outcome, COALESCE(reason, ''), COALESCE(target_type, ''), target_id, COALESCE(correlation_id, '')
	FROM atlas_platform.audit_entries
	WHERE entry_id < $1 AND correlation_id = $3
		AND ($4::uuid IS NULL OR principal_id = $4) AND ($5 = '' OR action = $5)
	ORDER BY entry_id DESC
	LIMIT $2`

const listByPrincipal = `
	SELECT entry_id, occurred_at, actor_kind, principal_id, tenant_id, assurance, COALESCE(purpose, ''),
		action, outcome, COALESCE(reason, ''), COALESCE(target_type, ''), target_id, COALESCE(correlation_id, '')
	FROM atlas_platform.audit_entries
	WHERE entry_id < $1 AND principal_id = $3 AND ($4 = '' OR action = $4)
	ORDER BY entry_id DESC
	LIMIT $2`

const listByAction = `
	SELECT entry_id, occurred_at, actor_kind, principal_id, tenant_id, assurance, COALESCE(purpose, ''),
		action, outcome, COALESCE(reason, ''), COALESCE(target_type, ''), target_id, COALESCE(correlation_id, '')
	FROM atlas_platform.audit_entries
	WHERE entry_id < $1 AND action = $3
	ORDER BY entry_id DESC
	LIMIT $2`

// List returns entries, newest first. It does not authorize. It reads by the
// filter that leaves the fewest rows, each of which has an index: a
// correlation, then a principal, then an action.
func List(ctx context.Context, db pg.DB, q Query) ([]Stored, error) {
	before := q.Before
	if before == [16]byte{} {
		before = [16]byte(bytes.Repeat([]byte{0xff}, 16))
	}
	var rows pgx.Rows
	var err error
	switch {
	case q.CorrelationID != "":
		rows, err = db.Query(ctx, listByCorrelation, before, q.Limit, q.CorrelationID, nullable(q.Principal), q.Action)
	case q.Principal != [16]byte{}:
		rows, err = db.Query(ctx, listByPrincipal, before, q.Limit, q.Principal, q.Action)
	case q.Action != "":
		rows, err = db.Query(ctx, listByAction, before, q.Limit, q.Action)
	default:
		rows, err = db.Query(ctx, listAll, before, q.Limit)
	}
	if err != nil {
		return nil, fmt.Errorf("select audit entries: %w", err)
	}
	found, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (Stored, error) { return scanStored(row) })
	if err != nil {
		return nil, fmt.Errorf("select audit entries: %w", err)
	}
	return found, nil
}
```

`nullable` is the helper R2-6 wrote for `Record`; `scanStored` reads the thirteen columns and turns a `NULL` identifier into the zero array. A filter beside `actor_id` reads that principal's entries until the page is full: a rare action of a busy principal reads many. Reads have the API's statement timeout, and one person's entries are bounded by what one person does.

```go
// file: internal/operations/operations.go

// Package operations answers the workforce's questions about objects other
// modules own. It stores nothing and changes nothing.
package operations

// ErrInvalidQuery reports a search for something that cannot be what the
// caller says it is, such as a wallet by a reference.
var ErrInvalidQuery = errors.New("operations: not something this kind of object can be found by")

// Service holds what the reads depend on.
type Service struct {
	now      func() time.Time
	authz    *identity.Authorizer
	searches metric.Int64Counter
}

func New(now func() time.Time, authz *identity.Authorizer, meter metric.Meter) (*Service, error) {
	searches, err := meter.Int64Counter("atlas.operations.searches",
		metric.WithDescription("Searches by the workforce, by what they looked in and whether they found anything."))
	if err != nil {
		return nil, fmt.Errorf("create searches counter: %w", err)
	}
	return &Service{now: now, authz: authz, searches: searches}, nil
}
```

```go
// file: internal/operations/search.go

// Kind is where a search looks. The empty Kind is everywhere.
type Kind string

const (
	Wallets            Kind = "wallet"
	Transfers          Kind = "transfer"
	Payouts            Kind = "external_transfer"
	ProviderReferences Kind = "provider_reference"
	Cases              Kind = "case"
)

// perKind is how many objects one list contributes. A reference is not
// unique; more than this many equal ones need another way in.
const perKind = 20

// Search is what somebody typed.
type Search struct {
	Text string
	In   Kind
}

// Found is one object, described without amount, name or anything a customer wrote.
type Found struct {
	Kind      Kind
	ID        id.Any
	Primary   string // what it is and its state
	Secondary string // its currency, or its kind of case, and the day it was made
}

// Find returns the objects s names. The actor is authorized before anything
// is looked up, and what is found is recorded, so a search that finds a
// wallet leaves an entry that names the wallet.
func (s *Service) Find(ctx context.Context, tx pgx.Tx, actor identity.Actor, q Search) ([]Found, error) {
	allowed, err := s.authz.Require(ctx, tx, actor, identity.OperationsSearch, identity.Resource{})
	if err != nil {
		return nil, err
	}
	found, err := lookUp(ctx, tx, q)
	if err != nil {
		return nil, err
	}
	targets := make([]identity.Resource, len(found))
	for i, f := range found {
		targets[i] = identity.Resource{Type: string(f.Kind), ID: f.ID.Bytes()}
		if f.Kind == Payouts {
			targets[i].Type = "payout" // the audit trail's word for it (P4-4)
		}
	}
	s.searches.Add(ctx, 1, metric.WithAttributes(
		attribute.String("in", cmp.Or(string(q.In), "any")), attribute.Bool("found", len(found) > 0)))
	return found, allowed.AuditTargets(ctx, tx, targets, s.now())
}

func lookUp(ctx context.Context, db pg.DB, q Search) ([]Found, error) {
	if named, err := id.ParseAny(q.Text); err == nil {
		if kind, ok := kindOf[named.Prefix()]; ok {
			if q.In != "" && q.In != kind {
				return nil, ErrInvalidQuery
			}
			return byID(ctx, db, kind, named)
		}
	}
	if q.In == Wallets || q.In == Cases {
		return nil, ErrInvalidQuery
	}
	return byReference(ctx, db, q)
}

var kindOf = map[string]Kind{"wal": Wallets, "trf": Transfers, "pay": Payouts, "cas": Cases}

// byID returns the one object an identifier names, or nothing.
func byID(ctx context.Context, db pg.DB, kind Kind, named id.Any) ([]Found, error) {
	text := []byte(named.String())
	switch kind {
	case Wallets:
		var walletID wallet.ID
		if err := walletID.UnmarshalText(text); err != nil {
			return nil, err
		}
		v, err := wallet.Look(ctx, db, walletID)
		return one(ofWallet(v), err, wallet.ErrNotFound)
	case Transfers:
		var transferID transfer.ID
		if err := transferID.UnmarshalText(text); err != nil {
			return nil, err
		}
		t, err := transfer.Find(ctx, db, transferID)
		return one(ofTransfer(t), err, transfer.ErrNotFound)
	case Payouts:
		var payoutID payout.ID
		if err := payoutID.UnmarshalText(text); err != nil {
			return nil, err
		}
		p, err := payout.Find(ctx, db, payoutID)
		return one(ofPayout(p), err, payout.ErrNotFound)
	case Cases:
		var caseID cases.ID
		if err := caseID.UnmarshalText(text); err != nil {
			return nil, err
		}
		c, err := cases.Find(ctx, db, caseID)
		return one(ofCase(c), err, cases.ErrNotFound)
	}
	return nil, fmt.Errorf("search: no lookup for %q", kind)
}

// one returns f as the only result, or none when err says it does not exist.
func one(f Found, err, notFound error) ([]Found, error) {
	if errors.Is(err, notFound) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	return []Found{f}, nil
}

func byReference(ctx context.Context, db pg.DB, q Search) ([]Found, error) {
	var found []Found
	if q.In == "" || q.In == Transfers {
		ts, err := transfer.FindByReference(ctx, db, q.Text, perKind)
		if err != nil {
			return nil, err
		}
		for _, t := range ts {
			found = append(found, ofTransfer(t))
		}
	}
	if q.In == "" || q.In == Payouts {
		ps, err := payout.FindByReference(ctx, db, q.Text, perKind)
		if err != nil {
			return nil, err
		}
		for _, p := range ps {
			found = append(found, ofPayout(p))
		}
	}
	if q.In == "" || q.In == ProviderReferences {
		ps, err := payout.FindByProviderReference(ctx, db, q.Text, perKind)
		if err != nil {
			return nil, err
		}
		for _, p := range ps {
			if f := ofPayout(p); !slices.Contains(found, f) {
				found = append(found, f)
			}
		}
	}
	return found, nil
}

func ofWallet(v wallet.View) Found {
	return Found{
		Kind: Wallets, ID: v.ID.Any(), Primary: "Wallet, " + string(v.Balance.Status),
		Secondary: v.Currency.Code() + ", " + day(v.CreatedAt),
	}
}

func ofTransfer(t transfer.Transfer) Found {
	return Found{
		Kind: Transfers, ID: t.ID.Any(), Primary: "Transfer, " + t.Status(),
		Secondary: t.Amount.Currency().Code() + ", " + day(t.CreatedAt),
	}
}

func ofPayout(p payout.Payout) Found {
	return Found{
		Kind: Payouts, ID: p.ID.Any(), Primary: "Payout, " + string(p.Status),
		Secondary: p.Amount.Currency().Code() + ", " + day(p.CreatedAt),
	}
}

func ofCase(c cases.Case) Found {
	return Found{
		Kind: Cases, ID: c.ID.Any(), Primary: "Case, " + string(c.Status),
		Secondary: string(c.Type) + ", " + day(c.CreatedAt),
	}
}

func day(t time.Time) string { return t.UTC().Format(time.DateOnly) }
```

The value a zero object describes is never used: `one` looks at the error first. `Found` is comparable, so `slices.Contains` works on it.

```go
// file: internal/operations/trail.go

// AuditTrail returns audit entries, newest first, and records that it was read.
func (s *Service) AuditTrail(ctx context.Context, tx pgx.Tx, actor identity.Actor, q audit.Query) ([]audit.Stored, error) {
	target := identity.Resource{}
	if q.Principal != [16]byte{} {
		target = identity.Resource{Type: "principal", ID: q.Principal}
	}
	allowed, err := s.authz.Require(ctx, tx, actor, identity.AuditEventsRead, target)
	if err != nil {
		return nil, err
	}
	found, err := audit.List(ctx, tx, q)
	if err != nil {
		return nil, err
	}
	return found, allowed.Audit(ctx, tx, s.now())
}
```

The entry is written after the list is read, so a first page never shows the reading of itself. Reading one person's trail names that person as the target. `subject`, `subjectPrefix` and `subjectBody` are in `subjects.go` (P6-2).

```go
// file: cmd/api/internal/server/operations.go

type searchResult struct {
	Type      string `json:"type"`
	ID        id.Any `json:"id"`
	Primary   string `json:"primary_label"`
	Secondary string `json:"secondary_label"`
}

type searchResults struct {
	Data []searchResult `json:"data"`
}

func (a *API) searchOperationsObjects(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
	purpose, err := statedPurpose(r)
	if err != nil {
		return err
	}
	actor.Purpose = purpose
	query := r.URL.Query()
	q := operations.Search{Text: query.Get("q"), In: operations.Kind(query.Get("type"))}
	if !label(q.Text, 3, 200) {
		return invalidParameter("q")
	}
	switch q.In {
	case operations.Wallets, operations.Transfers, operations.Payouts, operations.ProviderReferences, operations.Cases:
	case "":
		if query.Has("type") {
			return invalidParameter("type")
		}
	default:
		return invalidParameter("type")
	}
	var found []operations.Found
	err = pg.InTx(r.Context(), a.pool, func(tx pgx.Tx) error {
		var err error
		found, err = a.operations.Find(r.Context(), tx, actor, q)
		return err
	})
	if errors.Is(err, operations.ErrInvalidQuery) {
		return invalidParameter("q")
	}
	if err != nil {
		return err
	}
	body := searchResults{Data: make([]searchResult, len(found))}
	for i, f := range found {
		body.Data[i] = searchResult{Type: string(f.Kind), ID: f.ID, Primary: f.Primary, Secondary: f.Secondary}
	}
	return respond(w, http.StatusOK, body)
}

type auditActorBody struct {
	Type string `json:"type"`
	ID   id.Any `json:"id,omitzero"`
}

type auditEventResponse struct {
	ID            id.Any         `json:"id"`
	Actor         auditActorBody `json:"actor"`
	Organization  id.Any         `json:"organization_id,omitzero"`
	Action        string         `json:"action"`
	Target        subjectBody    `json:"target,omitzero"`
	Decision      string         `json:"decision"`
	Reason        string         `json:"reason_category,omitzero"`
	Assurance     string         `json:"assurance"`
	Purpose       string         `json:"purpose,omitzero"`
	OccurredAt    time.Time      `json:"occurred_at"`
	CorrelationID string         `json:"correlation_id,omitzero"`
}

type auditEventPage struct {
	Data []auditEventResponse `json:"data"`
	Page pageInfo             `json:"page"`
}

func toAuditEventResponse(e audit.Stored) (auditEventResponse, error) {
	res := auditEventResponse{
		ID: id.AnyOf("aud", e.ID), Actor: auditActorBody{Type: e.ActorKind}, Action: e.Action,
		Decision: string(e.Outcome), Reason: e.Reason, Assurance: e.Assurance, Purpose: e.Purpose,
		OccurredAt: e.At, CorrelationID: e.CorrelationID,
	}
	if e.ActorKind == "merchant" {
		res.Actor.Type = "merchant_user"
	}
	if e.Principal != [16]byte{} {
		res.Actor.ID = id.AnyOf(subjectPrefix["principal"], e.Principal)
	}
	if e.Tenant != [16]byte{} {
		res.Organization = id.AnyOf(subjectPrefix["organization"], e.Tenant)
	}
	if e.Target.Type != "" {
		target, err := subject(e.Target.Type, e.Target.ID)
		if err != nil {
			return auditEventResponse{}, err
		}
		res.Target = target
	}
	return res, nil
}
```

`listAuditEvents` is the list handler of `http.md` §8 with `statedPurpose` before it and the use case inside `pg.InTx`, as above. `actor_id` is read as an `identity.PrincipalID`, the cursor as an `aud_` identifier through `id.ParseAny`, whose prefix it checks. `action` and `correlation_id` are `label`s of at most 200 and 64 characters.

**Modify**

- `internal/identity/permissions.go`: `OperationsSearch` with its rule; `AuditEventsRead: {kinds: []Kind{KindWorkforce}, purposes: []string{PurposeSecurityReview, PurposeOperationsInvestigation}, scope: scopeAny}` in place of its empty rule. Nobody is granted it anew.
- Named additions to the modules read. None authorizes; each says so in its comment: `wallet.Look(ctx, db, ID) (View, error)`, which is the reading half of `Get`, and `Get` now calls it; `transfer.Find(ctx, db, ID) (Transfer, error)` and `transfer.ErrNotFound`, which `Get` uses from here on; `transfer.FindByReference(ctx, db, reference string, limit int) ([]Transfer, error)`; `func (t Transfer) Status() string`, which answers `"completed"` until P6-3; `payout.Find`, `payout.FindByReference` and `payout.FindByProviderReference`, next.
- `internal/payout/read.go` (P4-4), on top of what it has: `payoutRows`, `selectPayout`, `load`, `scanPayout` and `ErrNotFound`.

  ```go
  // Find returns a payout, or ErrNotFound. It does not authorize.
  func Find(ctx context.Context, db pg.DB, payout ID) (Payout, error) {
  	return load(ctx, db, selectPayout, payout)
  }

  const selectByReference = payoutRows + `
  	WHERE p.client_reference = $1 ORDER BY p.payout_id DESC LIMIT $2`

  // The attempts have every reference the provider ever gave; the payout has
  // the one that ended it.
  const selectByProviderReference = payoutRows + `
  	WHERE p.payout_id IN (SELECT a.payout_id FROM atlas_payout.attempts a WHERE a.provider_reference = $1)
  	ORDER BY p.payout_id DESC LIMIT $2`

  // FindByReference returns the payouts their owners gave this reference,
  // newest first. It does not authorize.
  func FindByReference(ctx context.Context, db pg.DB, reference string, limit int) ([]Payout, error) {
  	return find(ctx, db, selectByReference, reference, limit)
  }

  // FindByProviderReference returns the payouts the provider gave this
  // reference, newest first, each once. It does not authorize.
  func FindByProviderReference(ctx context.Context, db pg.DB, reference string, limit int) ([]Payout, error) {
  	return find(ctx, db, selectByProviderReference, reference, limit)
  }

  func find(ctx context.Context, db pg.DB, query, reference string, limit int) ([]Payout, error) {
  	rows, err := db.Query(ctx, query, reference, limit)
  	if err != nil {
  		return nil, fmt.Errorf("select payouts by reference: %w", err)
  	}
  	found, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (Payout, error) { return scanPayout(row) })
  	if err != nil {
  		return nil, fmt.Errorf("select payouts by reference: %w", err)
  	}
  	return found, nil
  }
  ```

- `cmd/api/internal/server/ratelimit.go`: `searchPolicy = ratelimit.Policy{Name: "operations_search", Limit: 60, Window: time.Minute, Fallback: 10}` and

  ```go
  // perPrincipal limits what one signed-in person may ask for. It runs after
  // the session is known and before anything is authorized or read.
  func (a *API) perPrincipal(policy ratelimit.Policy, next actorHandler) actorHandler {
  	return func(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
  		if d := a.limiter.Allow(r.Context(), policy, actor.PrincipalID.String()); !d.Allowed {
  			return tooMany(w, d)
  		}
  		return next(w, r, actor)
  	}
  }
  ```

  `tooMany` is the refusal `limited` already gives, taken out of it so that both share it. `http.md` H-12 says a session route has no limit unless a package names one; this is the one.
- `routes.go`: `rt.handle("GET", "/v1/operations/search", a.session(a.perPrincipal(searchPolicy, a.searchOperationsObjects)), "q", "type")` and `rt.handle("GET", "/v1/audit-events", a.session(a.listAuditEvents), "page_size", "cursor", "actor_id", "action", "correlation_id")`. `http.md` H-6 already excepts a read that records what it disclosed.
- `internal/layout_test.go`: `operations: {identity, wallet, transfer, payout, cases}`.
- `db/db_test.go` and R2-6 test 5: `atlas_api` may `SELECT` from `audit_entries`, and still may not `UPDATE`, `DELETE` or `TRUNCATE`; it may `SELECT` two columns of `atlas_payout.attempts` and no other.

OPS-006 asks for alerts on unusual volume. This slice supplies the counter, the limit and entries that name the person, and claims no alert. The person is not a label of the counter: it would make one series for each employee.

**Tests first**

`internal/operations` (real database):

1. `TestSearchFindsByIdentifier` — one wallet, transfer, payout and case: each is found by its identifier, with and without its `type`; the labels are `Wallet, active` and `NGN, 2026-12-25` (the clock's day); one `allowed` entry with the target and the purpose. `TestSearchLabelsHoldNothingPrivate` — the amount, the description, the client reference and both organizations' names appear nowhere in the result.
2. `TestSearchFindsByExactReference` — two transfers of two organizations with the reference `INV-7`, and a payout with it: three results. `inv-7`, `INV-` and `INV-7 ` find none. A provider reference finds its payout once although two attempts carry it.
3. `TestSearchIsCappedForEachList` — 25 transfers with one reference: the newest 20. A wallet or a case by a reference, and a wallet identifier with `type` `transfer`, are `ErrInvalidQuery`. PRD phase 10 test 1: the result is `[]Found` and there is no count.
4. `TestSearchFollowsKindRoleAndPurpose` — each workforce role as §2 says; the purpose `self_service` is refused with `purpose_not_accepted`; a customer, a merchant administrator and a machine credential are refused with `kind_not_allowed`. Each is one `denied` entry through the edge. PRD phase 06 test 14, phase 10 test 11.
5. `TestSearchDoesNotReadBeforeItIsAllowed` — a refused search of an object that exists and of one that does not return equal errors, and a `pg.DB` that fails on any table outside `atlas_identity` is not touched.
6. `TestASearchThatFindsNothingIsRecorded` — one `allowed` entry without a target.

`cmd/api/internal/server`:

7. `TestSearchIsLimitedForEachPerson` — 60 pass, the 61st is 429 with `Retry-After`; another person's first passes; the window reopens when the clock moves.
8. `TestSearchIsCounted` — the counter has `in` and `found`, and no identifier of a person in any attribute.
9. `TestAuditTrailPagesNewestFirst` — 55 entries, pages of 25: 25, 25, 5, every identifier once, while another goroutine records entries. `TestAuditTrailFiltersCombine` — by person, by action, by correlation, by all three; `page_size` 101 and a cursor of another kind are 400.
10. `TestOneCorrelationShowsTheWholeStory` — a transfer made under one correlation identifier: the filter returns the entry that names its wallet, and the journal's `correlation_id` is the same.
11. `TestAuditTrailIsForTheWorkforce` — `security_auditor` and `platform_administrator` with each purpose; `support` and `merchant_security_admin`, who holds the permission, are refused.
12. `TestReadingTheTrailIsRecorded` — a read with `actor_id` leaves one entry whose target is that principal, and the page that was read does not hold it.
13. `TestEveryAuditedTargetHasAPrefix` — the conformance suite ends by selecting the distinct `target_type` of the whole run: each, by its own name or through `contractType`, has a prefix and is in the contract's enumeration. `TestAuditRowsMapToTheContract` — table: the system without an identifier, a `merchant` actor as `merchant_user`, an entry without a target, an entry whose target is a `payout` as `external_transfer`.
14. `TestAuditQueriesUseTheirIndexes` — `EXPLAIN` of the four queries over 100,000 entries: an index scan and no sort. The same for the three reference searches.
15. The conformance suite gains both operations.

**Steps**

1. P3-6's benchmark on `main`; keep the figures.
2. Contract. Permissions, `perPrincipal`.
3. Migrations; the finders in `wallet`, `transfer`, `payout`; `internal/operations`, tests 1 to 6.
4. `audit.List`; the edge, tests 7 to 15.
5. The benchmark again.

**Accept** `task check`; `task test:db`; `task db:drill`; both benchmark results in the pull request.

**Do not** add a fuzzy, prefix or name search, a trigram index, a search table, a count, a cursor to the search, an export of the audit trail, or a workforce view of a transfer. Do not put `q` in a log, a metric or an audit entry: a person may paste a name into it.

**Commit** `operations: exact search and the audit trail for the workforce`

---

## P6-2 · Cases

**Goal** Everything somebody has to look into is a case: opened once for each source, moved by named transitions, owned by one person, with a record of what was said and done that nobody can edit.

**Needs** P6-0 (the purposes, `id.Any`), R2-8 (the worker), R4-3, P4-2 (`etag`, `ifMatch`), P5-4 (reconciliation exceptions).

**Read first** `go.md` G-14…G-30; `http.md` H-5, H-6, H-13, H-14, §5, §8; `sql.md` §1, §3; the case operations in `openapi.planned.yaml`; `reconciliation.exception.created.v1` in `asyncapi.yaml`.

### The state machine

Chosen by the plan, within the five states of D-37. Every row needs a reason; nothing else is possible, and each other pair is 409 `CASE_STATE_CONFLICT`.

| From | To | Means | Also needs |
|---|---|---|---|
| `open` | `investigating` | somebody looks into it | |
| `investigating` | `pending_approval` | a correction waits for a second person | |
| `investigating` | `resolved` | it is settled | `resolution_code` |
| `pending_approval` | `investigating` | the correction was refused or failed | |
| `pending_approval` | `resolved` | the correction was made | `resolution_code` |
| `resolved` | `investigating` | reopened | clears the `resolution_code`; the note of the first resolution keeps it |
| `resolved` | `closed` | final | keeps the `resolution_code` |

`closed` leads nowhere. No transition follows from an approval by itself: executing a reversal does not resolve its case. A person reads the result and says so.

**Contract first** Move `listCases`, `createCase`, `getCase`, `updateCaseMetadata` and `transitionCase`; add `assignCase`, `addCaseNote` and `listCaseNotes`. The path parameter `CaseId` moves with them. `Problem.code` gains `CASE_STATE_CONFLICT` (409), which gets its row in `ERROR_CATALOG.md`: *The case is not in a state that allows this*, not retryable. `PRECONDITION_FAILED` is there since R4-5.

```yaml
  /v1/cases:
    get:
      operationId: listCases
      tags: [Operations]
      summary: Cases, newest first
      parameters:
        - $ref: '#/components/parameters/XAtlasPurpose'
        - $ref: '#/components/parameters/PageSize'
        - $ref: '#/components/parameters/Cursor'
        - name: status
          in: query
          schema: {$ref: '#/components/schemas/CaseStatus'}
        - name: assigned_to_me
          in: query
          description: Only `true` is accepted. Leave it out for everybody's cases.
          schema: {type: boolean, const: true}
      responses:
        '200':
          description: One page of cases
          content:
            application/json:
              schema: {$ref: '#/components/schemas/CasePage'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}
    post:
      operationId: createCase
      tags: [Operations]
      summary: Open a case
      parameters:
        - $ref: '#/components/parameters/XAtlasCSRFToken'
        - $ref: '#/components/parameters/IdempotencyKey'
        - $ref: '#/components/parameters/XAtlasPurpose'
      requestBody:
        required: true
        content:
          application/json:
            schema: {$ref: '#/components/schemas/CreateCaseRequest'}
      responses:
        '201':
          description: The case, in state `open`
          headers:
            Location: {$ref: '#/components/headers/Location'}
            ETag: {$ref: '#/components/headers/ETag'}
            Idempotency-Replayed: {$ref: '#/components/headers/IdempotencyReplayed'}
          content:
            application/json:
              schema: {$ref: '#/components/schemas/Case'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '409': {$ref: '#/components/responses/Conflict'}
        '413': {$ref: '#/components/responses/RequestTooLarge'}
        '415': {$ref: '#/components/responses/UnsupportedMediaType'}
        '422': {$ref: '#/components/responses/ValidationFailed'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}

  /v1/cases/{case_id}:
    parameters:
      - $ref: '#/components/parameters/CaseId'
    get:
      operationId: getCase
      tags: [Operations]
      summary: One case, without its notes
      parameters:
        - $ref: '#/components/parameters/XAtlasPurpose'
      responses:
        '200':
          description: The case
          headers:
            ETag: {$ref: '#/components/headers/ETag'}
          content:
            application/json:
              schema: {$ref: '#/components/schemas/Case'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}
    patch:
      operationId: updateCaseMetadata
      tags: [Operations]
      summary: Change the priority or the due date
      parameters:
        - $ref: '#/components/parameters/XAtlasCSRFToken'
        - $ref: '#/components/parameters/IdempotencyKey'
        - $ref: '#/components/parameters/IfMatch'
        - $ref: '#/components/parameters/XAtlasPurpose'
      requestBody:
        required: true
        content:
          application/merge-patch+json:
            schema:
              type: object
              additionalProperties: false
              minProperties: 1
              properties:
                priority: {$ref: '#/components/schemas/CasePriority'}
                due_at:
                  description: '`null` removes it.'
                  type: [string, 'null']
                  format: date-time
      responses:
        '200': {$ref: '#/components/responses/CaseChanged'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '409': {$ref: '#/components/responses/Conflict'}
        '412': {$ref: '#/components/responses/PreconditionFailed'}
        '413': {$ref: '#/components/responses/RequestTooLarge'}
        '415': {$ref: '#/components/responses/UnsupportedMediaType'}
        '422': {$ref: '#/components/responses/ValidationFailed'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}

  /v1/cases/{case_id}/transitions:
    parameters:
      - $ref: '#/components/parameters/CaseId'
    post:
      operationId: transitionCase
      tags: [Operations]
      summary: Move a case to another state
      parameters:
        - $ref: '#/components/parameters/XAtlasCSRFToken'
        - $ref: '#/components/parameters/IdempotencyKey'
        - $ref: '#/components/parameters/IfMatch'
        - $ref: '#/components/parameters/XAtlasPurpose'
      requestBody:
        required: true
        content:
          application/json:
            schema: {$ref: '#/components/schemas/CaseTransitionRequest'}
      responses:
        '200': {$ref: '#/components/responses/CaseChanged'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '409': {$ref: '#/components/responses/Conflict'}
        '412': {$ref: '#/components/responses/PreconditionFailed'}
        '413': {$ref: '#/components/responses/RequestTooLarge'}
        '415': {$ref: '#/components/responses/UnsupportedMediaType'}
        '422': {$ref: '#/components/responses/ValidationFailed'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}

  /v1/cases/{case_id}/assignments:
    parameters:
      - $ref: '#/components/parameters/CaseId'
    post:
      operationId: assignCase
      tags: [Operations]
      summary: Give a case to somebody, or to nobody
      parameters:
        - $ref: '#/components/parameters/XAtlasCSRFToken'
        - $ref: '#/components/parameters/IdempotencyKey'
        - $ref: '#/components/parameters/IfMatch'
        - $ref: '#/components/parameters/XAtlasPurpose'
      requestBody:
        required: true
        content:
          application/json:
            schema:
              type: object
              additionalProperties: false
              required: [assignee]
              properties:
                assignee:
                  description: A member of the workforce who may work on cases; `null` for nobody.
                  oneOf:
                    - $ref: '#/components/schemas/OpaqueId'
                    - {type: 'null'}
      responses:
        '200': {$ref: '#/components/responses/CaseChanged'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '409': {$ref: '#/components/responses/Conflict'}
        '412': {$ref: '#/components/responses/PreconditionFailed'}
        '413': {$ref: '#/components/responses/RequestTooLarge'}
        '415': {$ref: '#/components/responses/UnsupportedMediaType'}
        '422': {$ref: '#/components/responses/ValidationFailed'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}

  /v1/cases/{case_id}/notes:
    parameters:
      - $ref: '#/components/parameters/CaseId'
    get:
      operationId: listCaseNotes
      tags: [Operations]
      summary: What was written about a case and what happened to it, newest first
      parameters:
        - $ref: '#/components/parameters/XAtlasPurpose'
        - $ref: '#/components/parameters/PageSize'
        - $ref: '#/components/parameters/Cursor'
      responses:
        '200':
          description: One page of notes
          content:
            application/json:
              schema: {$ref: '#/components/schemas/CaseNotePage'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}
    post:
      operationId: addCaseNote
      tags: [Operations]
      summary: Write a note; it can never be changed or removed
      description: Takes no `If-Match`. Two people who write at once both succeed.
      parameters:
        - $ref: '#/components/parameters/XAtlasCSRFToken'
        - $ref: '#/components/parameters/IdempotencyKey'
        - $ref: '#/components/parameters/XAtlasPurpose'
      requestBody:
        required: true
        content:
          application/json:
            schema:
              type: object
              additionalProperties: false
              required: [body]
              properties:
                body: {type: string, minLength: 1, maxLength: 4000}
      responses:
        '201':
          description: The note
          headers:
            Idempotency-Replayed: {$ref: '#/components/headers/IdempotencyReplayed'}
          content:
            application/json:
              schema: {$ref: '#/components/schemas/CaseNote'}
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
    # under components.responses
    CaseChanged:
      description: The case as it is now
      headers:
        ETag: {$ref: '#/components/headers/ETag'}
        Idempotency-Replayed: {$ref: '#/components/headers/IdempotencyReplayed'}
      content:
        application/json:
          schema: {$ref: '#/components/schemas/Case'}
```

```yaml
    # under components.schemas
    CaseId:
      allOf: [{$ref: '#/components/schemas/OpaqueId'}]
    CaseType:
      type: string
      enum:
        - transaction_dispute
        - ambiguous_provider_outcome
        - reconciliation_exception
        - ledger_integrity_incident
        - account_restriction_review
    CasePriority: {type: string, enum: [low, medium, high, critical]}
    CaseStatus: {type: string, enum: [open, investigating, pending_approval, resolved, closed]}
    CaseResolutionCode:
      type: string
      enum: [no_action, corrected, reversed, refunded_by_provider, duplicate, invalid]
    CreateCaseRequest:
      type: object
      additionalProperties: false
      required: [type, priority, subjects, reason]
      properties:
        type: {$ref: '#/components/schemas/CaseType'}
        priority: {$ref: '#/components/schemas/CasePriority'}
        subjects:
          description: |
            What it is about, each once. Accepted types are organization, wallet, transfer,
            external_transfer, beneficiary, settlement_file, settlement_batch, reconciliation_run
            and reconciliation_exception.
          type: array
          minItems: 1
          maxItems: 20
          items: {$ref: '#/components/schemas/SubjectReference'}
        reason: {type: string, minLength: 3, maxLength: 2000}
    CaseTransitionRequest:
      type: object
      additionalProperties: false
      required: [to_status, reason]
      properties:
        to_status: {type: string, enum: [investigating, pending_approval, resolved, closed]}
        reason: {type: string, minLength: 3, maxLength: 2000}
        resolution_code:
          description: Required when `to_status` is `resolved`, and refused otherwise.
          allOf: [{$ref: '#/components/schemas/CaseResolutionCode'}]
    Case:
      type: object
      additionalProperties: false
      required: [id, type, priority, status, subjects, reason, created_at, updated_at, version]
      properties:
        id: {$ref: '#/components/schemas/CaseId'}
        type: {$ref: '#/components/schemas/CaseType'}
        priority: {$ref: '#/components/schemas/CasePriority'}
        status: {$ref: '#/components/schemas/CaseStatus'}
        subjects:
          type: array
          items: {$ref: '#/components/schemas/SubjectReference'}
        reason:
          description: Why it was opened. Plain text; show it as text.
          type: string
          maxLength: 2000
        resolution_code: {$ref: '#/components/schemas/CaseResolutionCode'}
        opened_by:
          description: Absent when the system opened it.
          allOf: [{$ref: '#/components/schemas/OpaqueId'}]
        assigned_to:
          description: Absent when it is nobody's.
          allOf: [{$ref: '#/components/schemas/OpaqueId'}]
        due_at: {type: string, format: date-time}
        created_at: {type: string, format: date-time}
        updated_at: {type: string, format: date-time}
        version: {type: integer, minimum: 1}
    CasePage:
      type: object
      additionalProperties: false
      required: [data, page]
      properties:
        data:
          type: array
          items: {$ref: '#/components/schemas/Case'}
        page: {$ref: '#/components/schemas/PageInfo'}
    CaseNote:
      type: object
      additionalProperties: false
      required: [id, kind, created_at]
      properties:
        id: {$ref: '#/components/schemas/OpaqueId'}
        kind:
          description: |
            `note`: a person wrote it. `transition`: the state changed; `body` is the reason.
            `assignment`: the owner changed; without `assigned_to` it was given back.
            `system`: Atlas reports a fact.
          type: string
          enum: [note, transition, assignment, system]
        body:
          description: Plain text, exactly as it was written. Show it as text.
          type: string
          maxLength: 4000
        author_id: {$ref: '#/components/schemas/OpaqueId'}
        to_status: {$ref: '#/components/schemas/CaseStatus'}
        resolution_code: {$ref: '#/components/schemas/CaseResolutionCode'}
        assigned_to: {$ref: '#/components/schemas/OpaqueId'}
        created_at: {type: string, format: date-time}
    CaseNotePage:
      type: object
      additionalProperties: false
      required: [data, page]
      properties:
        data:
          type: array
          items: {$ref: '#/components/schemas/CaseNote'}
        page: {$ref: '#/components/schemas/PageInfo'}
    SubjectReference:
      type: object
      additionalProperties: false
      required: [type, id]
      properties:
        type:
          type: string
          enum:
            - principal
            - session
            - organization
            - membership
            - invitation
            - api_credential
            - approval
            - wallet
            - transfer
            - external_transfer
            - beneficiary
            - quote
            - funding_instruction
            - settlement_file
            - settlement_batch
            - settlement_line
            - reconciliation_run
            - reconciliation_exception
            - case
            - payout_pause
            - notice_delivery
        id: {$ref: '#/components/schemas/OpaqueId'}
```

What changes against the planned text: `type` is an enumeration of the five types built; `reason`, `opened_by` and `resolution_code` are added; `updated_at` is required; `assigned_to` and `due_at` are absent instead of `null`; `PATCH` takes an `Idempotency-Key`, because every change of state is idempotent. `SubjectReference` is the planned one with the types that Atlas has, for the audit trail (P6-1) as well as for cases; P6-6 and P6-7 add a value each. A case accepts nine of them (`caseSubjects` below).

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_cases.sql` | below |
| `db/migrations/NNNN_identity_case_permissions.sql` | the six permissions `cases.read`, `create`, `note`, `update`, `assign`, `transition` with the grants of §2, and `cases.open` with none |
| `internal/cases/cases.go` | types, the transition table, `Service`, `Open`, the use cases, below |
| `internal/cases/system.go` | what the system does to a case, below |
| `internal/cases/read.go` | `Find`, `Get`, `List`, `Notes`, the row readers |
| `cmd/api/internal/server/cases.go` | wire types and eight handlers |
| `cmd/api/internal/server/subjects.go` | what kind of identifier each audited or case-bound object has, below |
| `cmd/worker/reconciliation_cases.go` | the consumer, below |
| tests | below |

```sql
-- file: db/migrations/NNNN_cases.sql
CREATE SCHEMA atlas_cases AUTHORIZATION atlas_migration;
REVOKE ALL ON SCHEMA atlas_cases FROM PUBLIC;
GRANT USAGE ON SCHEMA atlas_cases TO atlas_api, atlas_worker, atlas_reporting_read;

CREATE TABLE atlas_cases.cases (
    case_id         uuid        NOT NULL,
    case_type       text        NOT NULL,
    priority        text        NOT NULL,
    status          text        NOT NULL,
    reason          text        NOT NULL,  -- why it was opened
    source_key      text,                  -- what opened it, when that was not a member of the workforce
    resolution_code text,
    assigned_to     uuid,
    due_at          timestamptz,
    opened_by       uuid,                  -- NULL when the system opened it
    version         bigint      NOT NULL,
    created_at      timestamptz NOT NULL,
    updated_at      timestamptz NOT NULL,
    CONSTRAINT cases_pkey PRIMARY KEY (case_id),
    -- One source opens one case of a type, ever. A case a person opened has no
    -- source, and NULLs are distinct.
    CONSTRAINT cases_case_type_source_key_key UNIQUE (case_type, source_key),
    CONSTRAINT cases_assigned_to_fkey FOREIGN KEY (assigned_to) REFERENCES atlas_identity.principals (principal_id),
    CONSTRAINT cases_opened_by_fkey FOREIGN KEY (opened_by) REFERENCES atlas_identity.principals (principal_id),
    CONSTRAINT cases_case_type_check CHECK (case_type IN (
        'transaction_dispute', 'ambiguous_provider_outcome', 'reconciliation_exception',
        'ledger_integrity_incident', 'account_restriction_review')),
    CONSTRAINT cases_priority_check CHECK (priority IN ('low', 'medium', 'high', 'critical')),
    CONSTRAINT cases_status_check CHECK (status IN (
        'open', 'investigating', 'pending_approval', 'resolved', 'closed')),
    CONSTRAINT cases_reason_check CHECK (char_length(reason) BETWEEN 1 AND 2000),
    CONSTRAINT cases_source_key_check CHECK (char_length(source_key) BETWEEN 1 AND 100),
    CONSTRAINT cases_resolution_code_check CHECK (resolution_code IN (
        'no_action', 'corrected', 'reversed', 'refunded_by_provider', 'duplicate', 'invalid')),
    CONSTRAINT cases_status_resolution_code_check
        CHECK ((status IN ('resolved', 'closed')) = (resolution_code IS NOT NULL)),
    CONSTRAINT cases_version_check CHECK (version >= 1),
    CONSTRAINT cases_updated_at_check CHECK (updated_at >= created_at)
);

-- The three lists: every case, the cases in one state, and one person's cases.
-- The first is served by the primary key.
CREATE INDEX cases_status_case_id_idx ON atlas_cases.cases (status, case_id);
CREATE INDEX cases_assigned_to_case_id_idx ON atlas_cases.cases (assigned_to, case_id);
-- Serves the foreign key.
CREATE INDEX cases_opened_by_idx ON atlas_cases.cases (opened_by);

CREATE TABLE atlas_cases.case_subjects (
    case_id      uuid    NOT NULL,
    subject_type text    NOT NULL,
    subject_id   uuid    NOT NULL,
    position     integer NOT NULL,  -- the order they were given in
    CONSTRAINT case_subjects_pkey PRIMARY KEY (case_id, subject_type, subject_id),
    CONSTRAINT case_subjects_case_id_position_key UNIQUE (case_id, position),
    CONSTRAINT case_subjects_case_id_fkey FOREIGN KEY (case_id) REFERENCES atlas_cases.cases (case_id),
    CONSTRAINT case_subjects_subject_type_check CHECK (subject_type IN (
        'organization', 'wallet', 'transfer', 'external_transfer', 'beneficiary',
        'settlement_file', 'settlement_batch', 'reconciliation_run', 'reconciliation_exception')),
    CONSTRAINT case_subjects_position_check CHECK (position BETWEEN 1 AND 20)
);

-- What happened to a case, oldest first: what people wrote, each change of
-- state with its reason, each change of owner. Rows are only ever added.
CREATE TABLE atlas_cases.case_notes (
    note_id         uuid        NOT NULL,
    case_id         uuid        NOT NULL,
    kind            text        NOT NULL,
    body            text,                  -- NULL for a change of owner
    author_id       uuid,                  -- NULL when the system wrote it
    to_status       text,                  -- the state a transition led to
    resolution_code text,
    assigned_to     uuid,                  -- the new owner; NULL when the case was given back
    created_at      timestamptz NOT NULL,
    CONSTRAINT case_notes_pkey PRIMARY KEY (note_id),
    CONSTRAINT case_notes_case_id_fkey FOREIGN KEY (case_id) REFERENCES atlas_cases.cases (case_id),
    CONSTRAINT case_notes_author_id_fkey FOREIGN KEY (author_id) REFERENCES atlas_identity.principals (principal_id),
    CONSTRAINT case_notes_assigned_to_fkey FOREIGN KEY (assigned_to) REFERENCES atlas_identity.principals (principal_id),
    CONSTRAINT case_notes_kind_check CHECK (kind IN ('note', 'transition', 'assignment', 'system')),
    CONSTRAINT case_notes_body_check CHECK (char_length(body) BETWEEN 1 AND 4000),
    CONSTRAINT case_notes_to_status_check CHECK (to_status IN (
        'investigating', 'pending_approval', 'resolved', 'closed')),
    CONSTRAINT case_notes_resolution_code_check CHECK (resolution_code IN (
        'no_action', 'corrected', 'reversed', 'refunded_by_provider', 'duplicate', 'invalid')),
    CONSTRAINT case_notes_kind_body_check CHECK ((kind = 'assignment') = (body IS NULL)),
    CONSTRAINT case_notes_kind_to_status_check CHECK ((kind = 'transition') = (to_status IS NOT NULL)),
    CONSTRAINT case_notes_to_status_resolution_code_check
        CHECK (resolution_code IS NULL OR to_status = 'resolved'),
    CONSTRAINT case_notes_kind_assigned_to_check CHECK (assigned_to IS NULL OR kind = 'assignment'),
    CONSTRAINT case_notes_kind_author_id_check CHECK ((kind = 'system') = (author_id IS NULL))
);

CREATE INDEX case_notes_case_id_note_id_idx ON atlas_cases.case_notes (case_id, note_id);
-- Serve the foreign keys.
CREATE INDEX case_notes_author_id_idx ON atlas_cases.case_notes (author_id);
CREATE INDEX case_notes_assigned_to_idx ON atlas_cases.case_notes (assigned_to);

-- The API opens, reads and changes cases. The worker opens the ones the system
-- opens and adds notes to them. Nobody changes or removes a note or a subject.
GRANT SELECT, INSERT ON atlas_cases.cases, atlas_cases.case_subjects, atlas_cases.case_notes TO atlas_api, atlas_worker;
GRANT UPDATE (priority, status, resolution_code, assigned_to, due_at, version, updated_at)
    ON atlas_cases.cases TO atlas_api;
GRANT SELECT ON atlas_cases.cases, atlas_cases.case_subjects, atlas_cases.case_notes TO atlas_reporting_read;
```

A subject has no foreign key: it is one of nine kinds in seven schemas. The system's openers write subjects they have just read. A person's request is checked for the right kind of identifier and not for existence: a person must be able to open a case about something that turns out not to exist. Nothing acts on a subject; a reversal checks its own transfer (P6-3).

```go
// file: internal/cases/cases.go

// Package cases keeps what the workforce has to look into. A case changes
// nothing but itself: money and access are changed by the modules that own them.
package cases

type caseKind struct{}

func (caseKind) Prefix() string { return "cas" }

// ID identifies a case.
type ID = id.ID[caseKind]

type noteKind struct{}

func (noteKind) Prefix() string { return "cnt" }

// NoteID identifies one entry of a case's record.
type NoteID = id.ID[noteKind]

type (
	Type       string
	Priority   string
	Status     string
	Resolution string
)

const (
	TransactionDispute       Type = "transaction_dispute"
	AmbiguousProviderOutcome Type = "ambiguous_provider_outcome"
	ReconciliationException  Type = "reconciliation_exception"
	LedgerIntegrityIncident  Type = "ledger_integrity_incident"
	AccountRestrictionReview Type = "account_restriction_review"

	Low      Priority = "low"
	Medium   Priority = "medium"
	High     Priority = "high"
	Critical Priority = "critical"

	StatusOpen      Status = "open"
	Investigating   Status = "investigating"
	PendingApproval Status = "pending_approval"
	Resolved        Status = "resolved"
	Closed          Status = "closed"

	NoAction           Resolution = "no_action"
	Corrected          Resolution = "corrected"
	Reversed           Resolution = "reversed"
	RefundedByProvider Resolution = "refunded_by_provider"
	Duplicate          Resolution = "duplicate"
	Invalid            Resolution = "invalid"
)

// transitions is every change of state there is.
var transitions = map[Status][]Status{
	StatusOpen:      {Investigating},
	Investigating:   {PendingApproval, Resolved},
	PendingApproval: {Investigating, Resolved},
	Resolved:        {Investigating, Closed},
	Closed:          {},
}

var (
	// ErrNotFound reports a case that does not exist. Only Find returns it.
	ErrNotFound = errors.New("cases: not found")
	// ErrVersionMismatch reports a change made against an old version.
	ErrVersionMismatch = errors.New("cases: version mismatch")
	// ErrStateConflict reports something the case's state does not allow.
	ErrStateConflict = errors.New("cases: not possible in this state")
	// ErrSettled reports a case a correction cannot name: it is resolved or
	// closed, or there is none. It does not say which.
	ErrSettled = errors.New("cases: no work goes on with this case")
	// ErrAssignee reports an assignee who may not work on cases.
	ErrAssignee = errors.New("cases: the assignee may not work on cases")
	// ErrResolution reports a missing or superfluous resolution code.
	ErrResolution = errors.New("cases: a resolution code belongs to a resolution")
)

// Subject is something a case is about.
type Subject struct {
	Type string
	ID   [16]byte
}

// Case is something to look into.
type Case struct {
	ID         ID
	Type       Type
	Priority   Priority
	Status     Status
	Reason     string
	Subjects   []Subject // in the order they were given
	Resolution Resolution
	AssignedTo identity.PrincipalID // zero for nobody
	DueAt      time.Time            // zero for none
	OpenedBy   identity.PrincipalID // zero for the system
	Version    int64
	CreatedAt  time.Time
	UpdatedAt  time.Time
}

// Names reports whether the case is about s.
func (c Case) Names(s Subject) bool { return slices.Contains(c.Subjects, s) }

func (c Case) resource() identity.Resource {
	return identity.Resource{Type: "case", ID: c.ID.Bytes()}
}

// Opening is a case about to exist.
type Opening struct {
	Type     Type
	Priority Priority
	Reason   string
	Subjects []Subject
	// Source names what the case comes from, and makes it the only case of
	// its type that ever does. Empty when a person opens it by hand.
	Source string
}

const insertCase = `
	INSERT INTO atlas_cases.cases
		(case_id, case_type, priority, status, reason, source_key, opened_by, version, created_at, updated_at)
	VALUES ($1, $2, $3, 'open', $4, NULLIF($5, ''), $6, 1, $7, $7)
	ON CONFLICT ON CONSTRAINT cases_case_type_source_key_key DO NOTHING`

const insertSubjects = `
	INSERT INTO atlas_cases.case_subjects (case_id, subject_type, subject_id, position)
	SELECT $1, s.subject_type, s.subject_id, s.position
	FROM unnest($2::text[], $3::uuid[]) WITH ORDINALITY AS s (subject_type, subject_id, position)`

// Open opens a case, or returns the one its source has already opened and
// false. by is zero when nobody asked for it. It does not authorize: the
// module whose use case needs the case has authorized that, and audits it.
func Open(ctx context.Context, tx pgx.Tx, o Opening, by identity.PrincipalID, at time.Time) (Case, bool, error) {
	c := Case{
		ID: id.New[caseKind](), Type: o.Type, Priority: o.Priority, Status: StatusOpen, Reason: o.Reason,
		Subjects: o.Subjects, OpenedBy: by, Version: 1, CreatedAt: at, UpdatedAt: at,
	}
	var opener *identity.PrincipalID
	if !by.IsZero() {
		opener = &by
	}
	tag, err := tx.Exec(ctx, insertCase, c.ID, string(c.Type), string(c.Priority), c.Reason, o.Source, opener, at)
	if err != nil {
		return Case{}, false, fmt.Errorf("insert case: %w", err)
	}
	if tag.RowsAffected() == 0 {
		existing, err := bySource(ctx, tx, o.Type, o.Source)
		return existing, false, err
	}
	kinds := make([]string, len(o.Subjects))
	ids := make([][16]byte, len(o.Subjects))
	for i, s := range o.Subjects {
		kinds[i], ids[i] = s.Type, s.ID
	}
	if _, err := tx.Exec(ctx, insertSubjects, c.ID, kinds, ids); err != nil {
		return Case{}, false, fmt.Errorf("insert case subjects: %w", err)
	}
	return c, true, nil
}

// Service holds what case use cases depend on.
type Service struct {
	now    func() time.Time
	authz  *identity.Authorizer
	opened metric.Int64Counter
}

func New(now func() time.Time, authz *identity.Authorizer, meter metric.Meter) (*Service, error) {
	opened, err := meter.Int64Counter("atlas.cases.opened",
		metric.WithDescription("Cases opened by the system or by hand, by type."))
	if err != nil {
		return nil, fmt.Errorf("create opened cases counter: %w", err)
	}
	return &Service{now: now, authz: authz, opened: opened}, nil
}

func (s *Service) count(ctx context.Context, t Type) {
	s.opened.Add(ctx, 1, metric.WithAttributes(attribute.String("type", string(t))))
}

// Create opens a case by hand.
func (s *Service) Create(ctx context.Context, tx pgx.Tx, actor identity.Actor, o Opening) (Case, error) {
	allowed, err := s.authz.Require(ctx, tx, actor, identity.CasesCreate, identity.Resource{})
	if err != nil {
		return Case{}, err
	}
	at := s.now()
	o.Source = "" // only the system and a dispute have one
	c, _, err := Open(ctx, tx, o, actor.PrincipalID, at)
	if err != nil {
		return Case{}, err
	}
	s.count(ctx, c.Type)
	return c, allowed.AuditTargets(ctx, tx, []identity.Resource{c.resource()}, at)
}

// Transition asks for another state. Version is the case's version as the
// caller last saw it (If-Match).
type Transition struct {
	ID         ID
	Version    int64
	To         Status
	Reason     string
	Resolution Resolution
}

func (s *Service) Transition(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd Transition) (Case, error) {
	c, allowed, err := s.lock(ctx, tx, actor, identity.CasesTransition, cmd.ID, cmd.Version)
	if err != nil {
		return Case{}, err
	}
	if !slices.Contains(transitions[c.Status], cmd.To) {
		return Case{}, allowed.Refuse(ErrStateConflict)
	}
	if (cmd.To == Resolved) != (cmd.Resolution != "") {
		return Case{}, allowed.Refuse(ErrResolution)
	}
	at := s.now()
	c.Status = cmd.To
	if cmd.To != Closed { // closing keeps how it was resolved
		c.Resolution = cmd.Resolution
	}
	if c, err = save(ctx, tx, c, at); err != nil {
		return Case{}, err
	}
	n := Note{Kind: noteTransition, Body: cmd.Reason, Author: actor.PrincipalID, To: cmd.To, Resolution: cmd.Resolution}
	if _, err := addNote(ctx, tx, c.ID, n, at); err != nil {
		return Case{}, err
	}
	return c, allowed.Audit(ctx, tx, at)
}

// Assign asks for another owner; a zero To is nobody.
type Assign struct {
	ID      ID
	Version int64
	To      identity.PrincipalID
}

func (s *Service) Assign(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd Assign) (Case, error) {
	c, allowed, err := s.lock(ctx, tx, actor, identity.CasesAssign, cmd.ID, cmd.Version)
	if err != nil {
		return Case{}, err
	}
	if c.Status == Closed {
		return Case{}, allowed.Refuse(ErrStateConflict)
	}
	if !cmd.To.IsZero() {
		able, err := s.authz.Holds(ctx, tx, cmd.To, identity.TenantID{}, identity.CasesTransition)
		if err != nil {
			return Case{}, err
		}
		if !able {
			return Case{}, allowed.Refuse(ErrAssignee)
		}
	}
	at := s.now()
	c.AssignedTo = cmd.To
	if c, err = save(ctx, tx, c, at); err != nil {
		return Case{}, err
	}
	if _, err := addNote(ctx, tx, c.ID, Note{Kind: noteAssignment, Author: actor.PrincipalID, AssignedTo: cmd.To}, at); err != nil {
		return Case{}, err
	}
	return c, allowed.Audit(ctx, tx, at)
}

// Update changes what is not a state. A nil member stays as it is.
type Update struct {
	ID       ID
	Version  int64
	Priority *Priority
	DueAt    *time.Time // the zero time removes it
}

func (s *Service) Update(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd Update) (Case, error) {
	c, allowed, err := s.lock(ctx, tx, actor, identity.CasesUpdate, cmd.ID, cmd.Version)
	if err != nil {
		return Case{}, err
	}
	if c.Status == Closed {
		return Case{}, allowed.Refuse(ErrStateConflict)
	}
	if cmd.Priority != nil {
		c.Priority = *cmd.Priority
	}
	if cmd.DueAt != nil {
		c.DueAt = *cmd.DueAt
	}
	at := s.now()
	if c, err = save(ctx, tx, c, at); err != nil {
		return Case{}, err
	}
	return c, allowed.Audit(ctx, tx, at)
}

// AddNote writes a note. It does not change the case or its version, so two
// people who write at once do not stand in each other's way.
func (s *Service) AddNote(ctx context.Context, tx pgx.Tx, actor identity.Actor, caseID ID, body string) (Note, error) {
	c, allowed, err := s.load(ctx, tx, actor, identity.CasesNote, caseID)
	if err != nil {
		return Note{}, err
	}
	if c.Status == Closed {
		return Note{}, allowed.Refuse(ErrStateConflict)
	}
	at := s.now()
	n, err := addNote(ctx, tx, c.ID, Note{Kind: noteWritten, Body: body, Author: actor.PrincipalID}, at)
	if err != nil {
		return Note{}, err
	}
	return n, allowed.Audit(ctx, tx, at)
}

// load locks a case the actor may use p on. The lock is what orders a note
// and the closing of the case.
func (s *Service) load(ctx context.Context, tx pgx.Tx, actor identity.Actor, p identity.Permission, caseID ID) (Case, identity.Decision, error) {
	c, err := lockCase(ctx, tx, caseID)
	if errors.Is(err, ErrNotFound) {
		return Case{}, identity.Decision{}, s.authz.Missing(ctx, tx, actor, p, identity.Resource{Type: "case", ID: caseID.Bytes()})
	}
	if err != nil {
		return Case{}, identity.Decision{}, err
	}
	allowed, err := s.authz.Require(ctx, tx, actor, p, c.resource())
	return c, allowed, err
}

// lock is load for a change of the case itself, made against a version.
func (s *Service) lock(ctx context.Context, tx pgx.Tx, actor identity.Actor, p identity.Permission, caseID ID, version int64) (Case, identity.Decision, error) {
	c, allowed, err := s.load(ctx, tx, actor, p, caseID)
	if err != nil {
		return Case{}, identity.Decision{}, err
	}
	if c.Version != version {
		return Case{}, identity.Decision{}, allowed.Refuse(ErrVersionMismatch)
	}
	return c, allowed, nil
}

// Note is one entry of a case's record.
type Note struct {
	ID         NoteID
	Kind       string
	Body       string               // "" for an assignment
	Author     identity.PrincipalID // zero for the system
	To         Status               // of a transition
	Resolution Resolution           // of a transition to Resolved
	AssignedTo identity.PrincipalID // of an assignment; zero when it was given back
	CreatedAt  time.Time
}

const (
	noteWritten    = "note"
	noteTransition = "transition"
	noteAssignment = "assignment"
	noteSystem     = "system"
)
```

`save` is one `UPDATE atlas_cases.cases SET priority, status, resolution_code, assigned_to, due_at, version = version + 1, updated_at WHERE case_id = $1 AND version = $2`; it returns the case with its new version, and a row count other than one is an error of the system, because the row is locked. `lockCase` is `SELECT … FOR NO KEY UPDATE` on the case and then its subjects ordered by `position`. `shareCase` is the same with `FOR SHARE`, so two corrections can name one case at once and a transition waits for both. `addNote` inserts and returns the note with its identifier and time. `bySource` reads by `(case_type, source_key)`: `ON CONFLICT` has waited for the transaction that won, so its row is visible.

```go
// file: internal/cases/system.go

// OpenSystem opens a case nobody asked for, as the system, and records that.
// A repeat for the same source returns the first case, records nothing and
// reports false. o.Source is required.
func (s *Service) OpenSystem(ctx context.Context, tx pgx.Tx, o Opening) (Case, bool, error) {
	if o.Source == "" {
		return Case{}, false, errors.New("open case: the system names its source")
	}
	allowed, err := s.authz.Require(ctx, tx, identity.System(), identity.CasesOpen, identity.Resource{})
	if err != nil {
		return Case{}, false, err
	}
	at := s.now()
	c, opened, err := Open(ctx, tx, o, identity.PrincipalID{}, at)
	if err != nil || !opened {
		return c, false, err
	}
	s.count(ctx, c.Type)
	return c, true, allowed.AuditTargets(ctx, tx, []identity.Resource{c.resource()}, at)
}

// NoteSystem adds what Atlas has to report to the case source opened. It
// reports false when there is none. It writes on a closed case too: a fact
// that arrives late is still a fact, and a person decides what it means.
func NoteSystem(ctx context.Context, tx pgx.Tx, t Type, source, body string, at time.Time) (bool, error) {
	c, err := bySource(ctx, tx, t, source)
	if errors.Is(err, ErrNotFound) {
		return false, nil
	}
	if err != nil {
		return false, err
	}
	_, err = addNote(ctx, tx, c.ID, Note{Kind: noteSystem, Body: body}, at)
	return err == nil, err
}

// Unsettled returns a case that work goes on with, for another module whose
// action needs one, and keeps it from being resolved until tx ends. Any other
// case, and none, is ErrSettled. It does not authorize.
func Unsettled(ctx context.Context, tx pgx.Tx, caseID ID) (Case, error) {
	c, err := shareCase(ctx, tx, caseID)
	if errors.Is(err, ErrNotFound) {
		return Case{}, ErrSettled
	}
	if err != nil {
		return Case{}, err
	}
	if c.Status == Resolved || c.Status == Closed {
		return Case{}, ErrSettled
	}
	return c, nil
}

// Report adds a fact Atlas states about a case whose identifier the caller
// holds: a reversal was asked for, a wallet was unfrozen.
func Report(ctx context.Context, tx pgx.Tx, caseID ID, body string, at time.Time) error {
	_, err := addNote(ctx, tx, caseID, Note{Kind: noteSystem, Body: body}, at)
	return err
}

// NotePerson adds a note for a person whose action in another module is
// about the case. Like Open, it does not authorize. Call it for
// a case Unsettled returned or Open just opened.
func NotePerson(ctx context.Context, tx pgx.Tx, caseID ID, body string, by identity.PrincipalID, at time.Time) error {
	_, err := addNote(ctx, tx, caseID, Note{Kind: noteWritten, Body: body, Author: by}, at)
	return err
}
```

```go
// file: internal/cases/read.go

// Find returns a case. It does not authorize.
func Find(ctx context.Context, db pg.DB, caseID ID) (Case, error)

// Get returns a case and records who read it.
func (s *Service) Get(ctx context.Context, tx pgx.Tx, actor identity.Actor, caseID ID) (Case, error)

// List is what a list of cases is narrowed to.
type List struct {
	Before ID // the last case already seen; zero for the newest
	Limit  int
	Status Status // "" for any
	Mine   bool   // only the actor's
}

// List returns cases, newest first, and records that they were listed.
func (s *Service) List(ctx context.Context, tx pgx.Tx, actor identity.Actor, q List) ([]Case, error)

// Notes is what a page of a case's record is.
type Notes struct {
	Case   ID
	Before NoteID
	Limit  int
}

// Notes returns a case's record, newest first, and records who read it.
func (s *Service) Notes(ctx context.Context, tx pgx.Tx, actor identity.Actor, q Notes) ([]Note, error)
```

`Get` and `Notes` answer a missing case with `authz.Missing(CasesRead)`, and audit with the case as target. `List` audits once, without a target. A list has four constant queries: all, by status, by `assigned_to`, by both; the last reads `cases_assigned_to_case_id_idx` and filters the status. Each of them, and the query of `Notes`, pages with `< $n ORDER BY … DESC` on the identifier, and is given `Before.Bytes()`, or sixteen `0xff` bytes when `Before` is zero, as `before` does it in P4-2. A zero identifier passed as itself is written as `NULL` (R2-3), and the first page would be empty. The subjects of a page are read with one query, `WHERE case_id = ANY($1) ORDER BY case_id, position`.

The edge, in `cmd/api/internal/server/cases.go`. The five commands run through `a.command` and set `actor.Purpose` from `statedPurpose` before it; the three reads run their use case inside `pg.InTx`. What the handlers check themselves:

```go
// file: cmd/api/internal/server/cases.go, the parts that are new here

// prose reports whether s is lo to hi characters of text a person may write
// over several lines: a newline and a tab are allowed, and nothing else that
// controls a terminal or turns text around. It is stored as it came.
func prose(s string, lo, hi int) bool {
	if n := utf8.RuneCountInString(s); n < lo || n > hi || strings.TrimSpace(s) == "" {
		return false
	}
	return !strings.ContainsFunc(s, func(r rune) bool {
		return r != '\n' && r != '\t' && (unicode.IsControl(r) || unicode.Is(unicode.Bidi_Control, r))
	})
}

type createCaseRequest struct {
	Type     string        `json:"type"`
	Priority string        `json:"priority"`
	Subjects []subjectBody `json:"subjects"`
	Reason   string        `json:"reason"`
}

var (
	caseTypes = []cases.Type{
		cases.TransactionDispute, cases.AmbiguousProviderOutcome, cases.ReconciliationException,
		cases.LedgerIntegrityIncident, cases.AccountRestrictionReview,
	}
	casePriorities = []cases.Priority{cases.Low, cases.Medium, cases.High, cases.Critical}
	caseSubjects   = []string{
		"organization", "wallet", "transfer", "external_transfer", "beneficiary",
		"settlement_file", "settlement_batch", "reconciliation_run", "reconciliation_exception",
	}
)

func (q createCaseRequest) command() (cases.Opening, error) {
	o := cases.Opening{Type: cases.Type(q.Type), Priority: cases.Priority(q.Priority), Reason: q.Reason}
	switch {
	case !slices.Contains(caseTypes, o.Type):
		return cases.Opening{}, invalidField("type")
	case !slices.Contains(casePriorities, o.Priority):
		return cases.Opening{}, invalidField("priority")
	case len(q.Subjects) < 1 || len(q.Subjects) > 20:
		return cases.Opening{}, invalidField("subjects")
	case !prose(q.Reason, 3, 2000):
		return cases.Opening{}, invalidField("reason")
	}
	for i, s := range q.Subjects {
		subject := cases.Subject{Type: s.Type, ID: s.ID.Bytes()}
		if !slices.Contains(caseSubjects, s.Type) || s.ID.IsZero() || s.ID.Prefix() != subjectPrefix[s.Type] ||
			slices.Contains(o.Subjects, subject) {
			return cases.Opening{}, invalidField(fmt.Sprintf("subjects/%d", i))
		}
		o.Subjects = append(o.Subjects, subject)
	}
	return o, nil
}

// updateCaseRequest is a merge patch: a member that is absent changes
// nothing, and null removes the due date.
type updateCaseRequest struct {
	Priority *string        `json:"priority"`
	DueAt    jsontext.Value `json:"due_at"`
}

func (q updateCaseRequest) command() (cases.Update, error) {
	var cmd cases.Update
	if q.Priority == nil && q.DueAt == nil {
		return cases.Update{}, invalidField("")
	}
	if q.Priority != nil {
		priority := cases.Priority(*q.Priority)
		if !slices.Contains(casePriorities, priority) {
			return cases.Update{}, invalidField("priority")
		}
		cmd.Priority = &priority
	}
	if q.DueAt != nil {
		var due time.Time // stays zero for null
		if q.DueAt.Kind() != 'n' {
			if err := json.Unmarshal(q.DueAt, &due); err != nil || due.IsZero() {
				return cases.Update{}, invalidField("due_at")
			}
		}
		cmd.DueAt = &due
	}
	return cmd, nil
}
```

`"priority": null` decodes to a nil pointer, so alone it is an empty patch and is refused. `decode` accepts `application/json` only: split it into `decodeAs[T](w, r, mediaType)`, which does what it does with the media type as an argument, and `decode[T]`, which calls that with `application/json`. `updateCaseMetadata` is the one caller of the other, with `application/merge-patch+json`. `If-Match` is read by `ifMatch`, and a response with a case carries its version as `ETag` by `etag`: P4-2 added both.

```go
// file: cmd/api/internal/server/subjects.go

// subjectPrefix is the kind of identifier each type of audited or case-bound
// object has. The database keeps a type and sixteen bytes; the contract wants
// the identifier a person can paste.
var subjectPrefix = map[string]string{
	"principal": prefixOf[identity.PrincipalID](), "session": prefixOf[identity.SessionID](),
	"organization": prefixOf[identity.TenantID](), "membership": prefixOf[identity.MemberID](),
	"invitation": prefixOf[identity.InvitationID](), "api_credential": prefixOf[identity.CredentialID](),
	"approval": prefixOf[approval.ID](), "wallet": prefixOf[wallet.ID](), "transfer": prefixOf[transfer.ID](),
	"external_transfer": prefixOf[payout.ID](), "beneficiary": prefixOf[payout.BeneficiaryID](),
	"quote": prefixOf[payout.QuoteID](), "funding_instruction": prefixOf[settlement.InstructionID](),
	"settlement_file": prefixOf[settlement.FileID](), "settlement_batch": prefixOf[settlement.BatchID](),
	"settlement_line":          "stl", // settlement keeps the type of a line's identifier to itself
	"reconciliation_run":       prefixOf[settlement.RunID](),
	"reconciliation_exception": prefixOf[settlement.ExceptionID](), "case": prefixOf[cases.ID](),
	"payout_pause": prefixOf[payout.PauseID](), "notice_delivery": prefixOf[notification.DeliveryID](),
}

// contractType is the contract's word for an object the audit trail stores
// under another: internal/payout calls a payout what it is.
var contractType = map[string]string{"payout": "external_transfer"}

func prefixOf[T fmt.Stringer]() string {
	var zero T
	prefix, _, _ := strings.Cut(zero.String(), "_")
	return prefix
}

type subjectBody struct {
	Type string `json:"type"`
	ID   id.Any `json:"id"`
}

// subject returns the wire form of a stored object. An unknown type is a
// fault of this program: TestEveryAuditedTargetHasAPrefix (P6-1) finds it
// first.
func subject(kind string, raw [16]byte) (subjectBody, error) {
	if name, ok := contractType[kind]; ok {
		kind = name
	}
	prefix, ok := subjectPrefix[kind]
	if !ok {
		return subjectBody{}, fmt.Errorf("no identifier prefix for a %q", kind)
	}
	return subjectBody{Type: kind, ID: id.AnyOf(prefix, raw)}, nil
}
```

An audit entry about a payout is stored with the type `payout` (P4-4), and the contract calls the same object an `external_transfer`. A case stores the contract's word, because a person sends it. A pause after a restore (P4-6) and one notice to one person (P4-8) are audited under the types `payout_pause` and `notice_delivery`; saving the beneficiary a notice is about is audited under `beneficiary`. P6-6 adds `statement` to the map and P6-7 `audit_manifest`.

`errors.go`, one line each, none retryable: `cases.ErrVersionMismatch` → 412 `PRECONDITION_FAILED`; `cases.ErrStateConflict` → 409 `CASE_STATE_CONFLICT`; `cases.ErrAssignee` → 422 `VALIDATION_FAILED` and `cases.ErrResolution` → 422 `VALIDATION_FAILED`. For the last two the handler adds the field (`assignee`, `resolution_code`) with `errors.Join(invalidField(…), err)`, as `createTransfer` does.

### A reconciliation exception opens a case

P5-4 records exceptions and tells nobody. Its run now also writes one outbox message for each exception, in the transaction that inserts the exception:

- topic `settlement.TopicExceptionCreated`, `reconciliation.exception.created`; the payload is the `data` of `reconciliation.exception.created.v1` in `asyncapi.yaml`: `exception_id`, `class`, `settlement_batch_id`, and `amount` when the exception has one. The two optional references are left out: nothing here needs them.
- The rows and the messages are written in the chunks the run already uses. A run with 10,000 exceptions opens 10,000 cases; that is a finding about the provider and not about this queue, and `atlas.cases.opened` shows it.

In `internal/settlement/reconcile.go` (P5-4) the run gains its batch, and `writeFindings` the message:

- `run` gains the field `batch BatchID`; `selectRunForUpdate` reads `r.batch_id` after `r.run_id`, and `lockRun` scans it there.
- `compare` calls `writeFindings(ctx, tx, &r, findings, w.Now())`.

```go
// file: internal/settlement/reconcile.go, changed

// TopicExceptionCreated carries one message for each exception of a run.
const TopicExceptionCreated = "reconciliation.exception.created"

type exceptionCreated struct {
	Exception ExceptionID  `json:"exception_id"`
	Class     string       `json:"class"`
	Batch     BatchID      `json:"settlement_batch_id"`
	Amount    money.Amount `json:"amount,omitzero"` // the provider's, or ours when the provider has no line
}

func writeFindings(ctx context.Context, tx pgx.Tx, r *run, findings []finding, at time.Time) error {
	var (
		batch   pgx.Batch
		created []exceptionCreated
	)
	for _, f := range findings {
		r.add(f)
		if f.class == "" {
			continue
		}
		e := exceptionCreated{Exception: id.New[exceptionKind](), Class: f.class, Batch: r.batch, Amount: f.external}
		if e.Amount.Currency().IsZero() {
			e.Amount = f.internal
		}
		created = append(created, e)
		external, externalCurrency := columns(f.external)
		internal, internalCurrency := columns(f.internal)
		batch.Queue(insertException, e.Exception, r.id, r.found(), f.class, f.line, f.payout,
			external, externalCurrency, internal, internalCurrency)
	}
	if len(created) == 0 {
		return nil
	}
	if err := tx.SendBatch(ctx, &batch).Close(); err != nil {
		return fmt.Errorf("insert reconciliation exceptions: %w", err)
	}
	for _, e := range created {
		payload, err := json.Marshal(e)
		if err != nil {
			return fmt.Errorf("encode reconciliation exception: %w", err)
		}
		if err := outbox.Add(ctx, tx, e.Exception.Bytes(), TopicExceptionCreated, payload, at); err != nil {
			return err
		}
	}
	return nil
}
```

```go
// file: cmd/worker/reconciliation_cases.go

type exceptionCreated struct {
	Exception settlement.ExceptionID `json:"exception_id"`
	Class     string                 `json:"class"`
	Batch     settlement.BatchID     `json:"settlement_batch_id"`
}

// openExceptionCase opens the case for one reconciliation exception.
// Delivered twice, it opens one: the exception is the source.
func openExceptionCase(pool *pgxpool.Pool, service *cases.Service) outbox.Handler {
	return func(ctx context.Context, m outbox.Message) error {
		var e exceptionCreated
		if err := json.Unmarshal(m.Payload, &e); err != nil {
			return fmt.Errorf("decode reconciliation exception: %w", err)
		}
		return pg.InTx(ctx, pool, func(tx pgx.Tx) error {
			_, _, err := service.OpenSystem(ctx, tx, cases.Opening{
				Type: cases.ReconciliationException, Priority: cases.Medium,
				Reason: "Reconciliation found a difference: " + e.Class + ".",
				Subjects: []cases.Subject{
					{Type: "reconciliation_exception", ID: e.Exception.Bytes()},
					{Type: "settlement_batch", ID: e.Batch.Bytes()},
				},
				Source: e.Exception.String(),
			})
			return err
		})
	}
}
```

The payload's `amount` is ignored on purpose, and unknown members are allowed: a consumer must survive a producer that adds one. A rerun of a reconciliation makes new exceptions and so new cases. That is P5's rule that a run is a new fact; the older case is resolved as `duplicate`.

**Modify**

- `internal/identity/permissions.go`: `CasesRead`, `CasesCreate`, `CasesNote`, `CasesUpdate`, `CasesAssign`, `CasesTransition` with the rules of §2, all `scopeAny`; `CasesOpen: {kinds: []Kind{KindSystem}}`.
- `internal/identity/authorize.go`: `AuditTargets`, for an action that touches several objects or none, and for one whose object does not exist when it is authorized, as a new case. The search of P6-1 uses it too:

  ```go
  // AuditTargets records the allowed action once for each of targets, or once
  // without a target when there is none. Use it for a read that shows several
  // objects. The entries share this decision.
  func (d Decision) AuditTargets(ctx context.Context, tx pgx.Tx, targets []Resource, at time.Time) error {
  	if len(targets) == 0 {
  		return d.Audit(ctx, tx, at)
  	}
  	for _, target := range targets {
  		d.resource = target
  		if err := d.Audit(ctx, tx, at); err != nil {
  			return err
  		}
  	}
  	return nil
  }
  ```

- `internal/settlement/reconcile.go` (P5-4): the outbox message, above. `ExceptionID` and `BatchID` are exported there already.
- `docs/atlas-prd/03-contracts/asyncapi.yaml`: the enumeration `class` of `ReconciliationExceptionCreatedData` gains `status_mismatch`, a class P5-4 records and the document lacks. P5 left that to this slice. `EVENT_CATALOG.md` does not change: it names the member and not its values.
- `cmd/worker/main.go`: the handler, under `settlement.TopicExceptionCreated`.
- `cmd/api/internal/server/routes.go`: eight lines, all `a.session`.
- `internal/layout_test.go`: `cases: {identity}`.
- `db/db_test.go` `TestRolePrivileges`: as the migration says; no role may `UPDATE` or `DELETE` a note or a subject.
- `cmd/api/main.go` and `cmd/worker/main.go` build the service with `cases.New(now, authz, meter)`. Its counter `atlas.cases.opened` with `type` has one purpose, to see a flood. It counts what `OpenSystem` and `Create` open. A dispute and a freeze (P6-3, P6-4) call the package's `Open` and are not in it: each is one request of one person. A transaction that rolls back afterwards has been counted all the same.

**Tests first**

`internal/cases` (real database):

1. `TestCreateOpensACase` — type, priority, two subjects in their order, the reason, `open`, version 1; one `allowed` entry whose target is the case.
2. `TestCasesFollowTheRole` — table of the seven workforce roles by the six permissions: exactly §2. A customer, a merchant administrator and a machine credential get `kind_not_allowed` for a case that exists, and the same for one that does not.
3. `TestTransitionsFollowTheTable` — all 25 pairs of states: the seven of the table succeed, each with one note that holds the reason; the other eighteen are `ErrStateConflict` and change nothing.
4. `TestResolutionNeedsACode` — to `resolved` without a code, and to `investigating` with one: `ErrResolution`. Resolved as `reversed`, reopened: the case has no code and the note keeps it; resolved as `corrected` and closed: `corrected` stays. As the migration role, `resolved` without a code fails with `23514`.
5. `TestEveryChangeNeedsTheCurrentVersion` — transition, assignment and update with the version before: `ErrVersionMismatch`, nothing changed, one `refused` entry each.
6. `TestTwoAnalystsWithOneVersion` — an assignment and a transition with version 3 at a barrier, 50 rounds: one succeeds, the other is `ErrVersionMismatch`, the version is 4. PRD phase 10 test 5.
7. `TestAssigneeMustBeAbleToWork` — to `support`, to a customer, to a principal that does not exist: `ErrAssignee`; to `risk_analyst`, then to nobody: two assignment notes, the second without an owner.
8. `TestAClosedCaseTakesNoMoreWork` — transition, assignment, update and a person's note: `ErrStateConflict`; `NoteSystem` still writes. A note and the closing at a barrier, 50 rounds: no person's note is newer than the closing.
9. `TestOneSourceOpensOneCase` — `OpenSystem` from eight goroutines with one source: one case, one `true`, one audit entry; the same source with another type opens another; without a source an error.
10. `TestNotesAreForEver` — as `atlas_api` and as `atlas_worker`, `UPDATE` and `DELETE` on `case_notes` and `case_subjects` fail with `42501`.

`cmd/api/internal/server`:

11. `TestNotesComeBackAsTheyWereWritten` — table: `<script>alert(1)</script>`, `[x](javascript:alert(1))`, `=HYPERLINK("http://x","y")`, `password=hunter2`, three lines with a tab, an emoji joined with U+200D: the bytes read equal the bytes sent, and the response is `application/json` with `nosniff`. An escape character, a carriage return, NUL and U+202E: 422 `/body`. 4,000 characters pass, 4,001 do not. PRD phase 10 test 6; no secret is detected (CAS-004 is not built), and the screens show text as text (P6-9).
12. `TestCaseListPagesWhileCasesChange` — 55 cases, pages of 25, while another goroutine assigns and transitions: with no filter every case appears once. `assigned_to_me` returns only the actor's; with `status` too, only those in that state. `assigned_to_me=false`, and `status=done`, are 400.
13. `TestAReconciliationExceptionOpensACase` (`cmd/worker`) — a run with two exceptions: two messages in the run's transaction, two cases with their subjects; each message delivered twice: still two. A run that rolls back leaves no message. One run with an exception of each class P5-4 has: every payload validates against `ReconciliationExceptionCreatedData`, `status_mismatch` included.
14. `TestCaseRequestsAreChecked` — table with one pointer each: an unknown type; no subjects; 21 subjects; the same subject twice (`/subjects/1`); a wallet's identifier as a `transfer`; a subject of type `approval`; a reason of two characters. The merge patch: `application/json` is 415; `{}` is 422; `{"due_at": null}` removes it; `{"due_at": "tomorrow"}` is 422 `/due_at`; the same key twice with one body changes the case once.
15. `TestReadingACaseIsRecorded` — `getCase` and `listCaseNotes` leave an entry with the case and the purpose; `self_service` is refused.
16. The conformance suite gains the eight operations.

**Steps**

1. Contract and types. Permissions, `AuditTargets`.
2. Migration; `internal/cases`, tests 1 to 10.
3. The edge, tests 11, 12, 14 to 16.
4. The message in `internal/settlement` and the consumer, test 13.

**Accept** `task check`; `task test:db`; `task test:db:repeat PKG=./internal/cases RUN='TestTwoAnalystsWithOneVersion|TestAClosedCaseTakesNoMoreWork|TestOneSourceOpensOneCase' COUNT=20`; `task db:drill`.

**Do not** add attachments, waiting states, queues, a due-date alarm, visibility levels, mentions, editing of a note, a case number, or a view of a case for its customer. Do not let a transition change money or access. Do not strip or escape what a person wrote: the screen escapes.

**Commit** `cases: open, assign, note and resolve, one case for each source`

---

## P6-3 · Disputes and reversal

**Goal** A customer says a transfer was wrong, and somebody has to look at it. If the money must go back, one operator asks, a second person decides, and the ledger posts one compensating journal or refuses.

**Needs** P6-0, P6-2, P6-1 (`transfer.Find`, `Transfer.Status`), P3-1, P3-2.

**Read first** `go.md` G-18, G-29; `http.md` H-5, H-13…H-15, §5; `sql.md` S-10, S-11, S-16…S-18; [P1-ledger.md](P1-ledger.md) P1-2 (`reverse_journal`, `Ledger.Reverse`); [P3-transfers.md](P3-transfers.md) P3-1, P3-2; P6-0 above.

**Contract first** Two operations are added. `StepUpChallengeRequest.action` gains `transfer.reversal.request`. `Problem.code` has `TRANSFER_STATE_CONFLICT` (409) since P4-4. `Transfer` does not change: `TransferStatus` moved whole in P3-1, and from here on `reversal_pending` and `reversed` are answered. Its description says so.

`TransactionSummary` (P3-3) gains one optional member. Without it only the sender would ever learn a transfer's identifier, and the receiver could not dispute it. The check allows a new member in a response.

```yaml
        transfer_id:
          description: |
            The transfer behind this entry, for a `transfer` and for the `reversal` of one. Absent for
            every other entry. Either side can dispute it.
          allOf: [{$ref: '#/components/schemas/TransferId'}]
```

```yaml
  /v1/transfers/{transfer_id}/disputes:
    parameters:
      - $ref: '#/components/parameters/TransferId'
    post:
      operationId: createTransferDispute
      tags: [Transfers]
      summary: Say that a transfer was wrong
      description: |
        Either side of the transfer may dispute it. Atlas looks into it; no money moves. An
        organization disputes a transfer once: a repeat answers with the first dispute and stores
        nothing new.
      parameters:
        - $ref: '#/components/parameters/XAtlasCSRFToken'
        - $ref: '#/components/parameters/IdempotencyKey'
      requestBody:
        required: true
        content:
          application/json:
            schema:
              type: object
              additionalProperties: false
              required: [reason_category, description]
              properties:
                reason_category:
                  type: string
                  enum: [unauthorised, wrong_recipient, wrong_amount, duplicate, other]
                description: {type: string, minLength: 1, maxLength: 1000}
      responses:
        '201':
          description: The dispute was received
          headers:
            Idempotency-Replayed: {$ref: '#/components/headers/IdempotencyReplayed'}
          content:
            application/json:
              schema: {$ref: '#/components/schemas/TransferDispute'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '409': {$ref: '#/components/responses/Conflict'}
        '413': {$ref: '#/components/responses/RequestTooLarge'}
        '415': {$ref: '#/components/responses/UnsupportedMediaType'}
        '422': {$ref: '#/components/responses/ValidationFailed'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}

  /v1/operations/transfers/{transfer_id}/reversal-requests:
    parameters:
      - $ref: '#/components/parameters/TransferId'
    post:
      operationId: createTransferReversalRequest
      tags: [Operations]
      summary: Ask for a transfer to be reversed
      description: |
        For the workforce, with `X-Atlas-Purpose` `financial_correction` and a fresh step-up.
        Nothing moves until a second person has approved the request and it is executed. The whole
        amount goes back or none of it.
      parameters:
        - $ref: '#/components/parameters/XAtlasCSRFToken'
        - $ref: '#/components/parameters/IdempotencyKey'
        - $ref: '#/components/parameters/XAtlasPurpose'
      requestBody:
        required: true
        content:
          application/json:
            schema:
              type: object
              additionalProperties: false
              required: [case_id, reason]
              properties:
                case_id:
                  description: A case that names this transfer and is not resolved.
                  allOf: [{$ref: '#/components/schemas/CaseId'}]
                reason: {type: string, minLength: 3, maxLength: 2000}
      responses:
        '202':
          description: The request waits for a second person
          headers:
            Location: {$ref: '#/components/headers/Location'}
            ETag: {$ref: '#/components/headers/ETag'}
            Idempotency-Replayed: {$ref: '#/components/headers/IdempotencyReplayed'}
          content:
            application/json:
              schema: {$ref: '#/components/schemas/OperationsApproval'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/StepUpRequired'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '409': {$ref: '#/components/responses/Conflict'}
        '413': {$ref: '#/components/responses/RequestTooLarge'}
        '415': {$ref: '#/components/responses/UnsupportedMediaType'}
        '422': {$ref: '#/components/responses/ValidationFailed'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}
```

```yaml
    # under components.schemas
    TransferDispute:
      type: object
      additionalProperties: false
      required: [reference, status]
      properties:
        reference:
          description: Quote this when you ask about the dispute.
          allOf: [{$ref: '#/components/schemas/OpaqueId'}]
        status: {type: string, const: received}
```

The reference is the case's identifier. It opens nothing: every case operation refuses a customer by kind. The customer is not told what the workforce decided. What they see is the transfer, which reads `reversed` when it was.

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_ledger_reversal_api.sql` | below |
| `db/migrations/NNNN_transfer_reversal.sql`, `NNNN_transfer_reversal_validate.sql`, `NNNN_transfer_reversal_key.sql` | below |
| `db/migrations/NNNN_transfer_outgoing_idx.sql`, `NNNN_transfer_outgoing_idx_drop.sql` | below: the index of the wallet's daily total |
| `db/migrations/NNNN_identity_dispute_permission.sql` | `transfer.dispute` for `customer_self`, `merchant_viewer`, `merchant_operator`, `merchant_admin` |
| `internal/transfer/dispute.go`, `reversal.go` | below |
| `cmd/api/internal/server/disputes.go` | two handlers |
| tests | below |

```sql
-- file: db/migrations/NNNN_ledger_reversal_api.sql
SET LOCAL ROLE atlas_ledger_owner;

-- Which login roles may reverse a journal of this type. The API reverses
-- transfers and nothing else: a compromised API process still cannot take
-- back a deposit or a payout.
ALTER TABLE atlas_ledger.journal_types
    ADD COLUMN reversed_by text[] NOT NULL DEFAULT '{atlas_worker}';
UPDATE atlas_ledger.journal_types SET reversed_by = '{atlas_api,atlas_worker}' WHERE journal_type = 'transfer';
UPDATE atlas_ledger.journal_types SET posted_by = '{atlas_api,atlas_worker}' WHERE journal_type = 'reversal';

-- As P1-2 wrote it, and one check more: the second IF below.
CREATE OR REPLACE FUNCTION atlas_ledger.reverse_journal(
    p_journal_id     uuid,
    p_original_id    uuid,
    p_now            timestamptz,
    p_actor_id       uuid,
    p_correlation_id text,
    OUT o_outcome    text,
    OUT o_journal_id uuid
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_original atlas_ledger.journals%ROWTYPE;
    v_accounts uuid[];
    v_sides    text[];
    v_amounts  bigint[];
BEGIN
    SELECT j.* INTO v_original FROM atlas_ledger.journals j WHERE j.journal_id = p_original_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'ledger: unknown journal' USING ERRCODE = 'AL002';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM atlas_ledger.journal_types t
                    WHERE t.journal_type = v_original.journal_type
                      AND session_user::text = ANY (t.reversed_by))
    THEN
        RAISE EXCEPTION 'ledger: this role may not reverse this journal type' USING ERRCODE = '42501';
    END IF;
    IF v_original.reversal_of IS NOT NULL THEN
        RAISE EXCEPTION 'ledger: a reversal cannot be reversed' USING ERRCODE = 'AL001';
    END IF;

    SELECT array_agg(p.account_id ORDER BY p.line_no),
           array_agg(CASE p.side WHEN 'debit' THEN 'credit' ELSE 'debit' END ORDER BY p.line_no),
           array_agg(p.amount_minor ORDER BY p.line_no)
      INTO v_accounts, v_sides, v_amounts
      FROM atlas_ledger.postings p
     WHERE p.journal_id = p_original_id;

    SELECT r.o_outcome, r.o_journal_id INTO o_outcome, o_journal_id
      FROM atlas_ledger._post(
               p_journal_id, 'reversal', 'journal', p_original_id, p_original_id,
               v_original.currency, p_now, p_now, p_actor_id, p_correlation_id,
               v_accounts, v_sides, v_amounts, NULL, 0) AS r;
END;
$$;

REVOKE ALL ON FUNCTION atlas_ledger.reverse_journal FROM PUBLIC;
GRANT EXECUTE ON FUNCTION atlas_ledger.reverse_journal TO atlas_api, atlas_worker;

RESET ROLE;
```

P1-2 kept `reverse_journal` from the API because a reversal takes money back, deposits included. The new column keeps that true for everything but a transfer. `posted_by` alone cannot say it: it knows the type `reversal`, not what is being reversed. The column has a constant default, so the table is not rewritten; it has fewer than ten rows.

```sql
-- file: db/migrations/NNNN_transfer_reversal.sql

-- The journal that undid a transfer, and when. NULL while it stands.
ALTER TABLE atlas_transfer.transfers
    ADD COLUMN reversal_journal_id uuid,
    ADD COLUMN reversed_at         timestamptz,
    ADD CONSTRAINT transfers_reversal_journal_id_fkey
        FOREIGN KEY (reversal_journal_id) REFERENCES atlas_ledger.journals (journal_id) NOT VALID,
    ADD CONSTRAINT transfers_reversal_journal_id_reversed_at_check
        CHECK ((reversal_journal_id IS NULL) = (reversed_at IS NULL)) NOT VALID;

-- These two columns and no other. The grant also lets the API lock a row.
GRANT UPDATE (reversal_journal_id, reversed_at) ON atlas_transfer.transfers TO atlas_api;

-- What leaves a wallet: a transfer that stands (P3-1), and a payout from the
-- moment its money is reserved until it failed or was cancelled (P4-4). A
-- reversed transfer has come back, and its room with it. The option is repeated
-- because a replaced view keeps none of its old ones.
CREATE OR REPLACE VIEW atlas_wallet.outgoing WITH (security_invoker = true) AS
SELECT source_wallet_id AS wallet_id, amount_minor, created_at
FROM atlas_transfer.transfers
WHERE reversal_journal_id IS NULL
UNION ALL
SELECT source_wallet_id, amount_minor, created_at
FROM atlas_payout.payouts
WHERE status NOT IN ('failed', 'cancelled');
```

```sql
-- file: db/migrations/NNNN_transfer_reversal_validate.sql
ALTER TABLE atlas_transfer.transfers VALIDATE CONSTRAINT transfers_reversal_journal_id_fkey;
ALTER TABLE atlas_transfer.transfers VALIDATE CONSTRAINT transfers_reversal_journal_id_reversed_at_check;
```

```sql
-- atlas:no-transaction
-- file: db/migrations/NNNN_transfer_reversal_key.sql
CREATE UNIQUE INDEX CONCURRENTLY IF NOT EXISTS transfers_reversal_journal_id_key
    ON atlas_transfer.transfers (reversal_journal_id);
```

```sql
-- atlas:no-transaction
-- file: db/migrations/NNNN_transfer_outgoing_idx.sql
-- What a wallet has sent since a moment and what of it came back, answered from
-- the index alone.
CREATE INDEX CONCURRENTLY IF NOT EXISTS transfers_source_wallet_id_created_at_reversal_journal_id_idx
    ON atlas_transfer.transfers (source_wallet_id, created_at) INCLUDE (amount_minor, reversal_journal_id);
```

```sql
-- atlas:no-transaction
-- file: db/migrations/NNNN_transfer_outgoing_idx_drop.sql
-- The one before serves everything this one served.
DROP INDEX CONCURRENTLY IF EXISTS atlas_transfer.transfers_source_wallet_id_created_at_idx;
```

**The daily total.** The view's second half is P4-4's, unchanged, and nothing in `internal/wallet`, `internal/transfer` or `internal/payout` changes for it. Without the new index each transfer in the total would be looked up in the table to see whether it was reversed. The new index also serves the foreign key on `source_wallet_id` (S-6), so the old one goes: a second index that differs in one column would be written with every transfer for nothing. S-11 forbids a `DROP` that takes something from the release that is still running. An index is not such a thing: that release gets the same answers without it. **The race with the limit stays closed.** `Reverse` marks the transfer after the ledger has locked the balances of both wallets, and a transfer or a payout reads the total after the ledger has locked its wallet's (P3-1). So one of the two waits for the other, and each total sees a reversal whole or not at all.

The unique index also serves the foreign key. A transfer has no status column: `reversed` is read from these two columns, `reversal_pending` from the open approvals, and there is no third place that could disagree.

```go
// file: internal/transfer/dispute.go

// Category is what a customer says was wrong.
type Category string

const (
	Unauthorised   Category = "unauthorised"
	WrongRecipient Category = "wrong_recipient"
	WrongAmount    Category = "wrong_amount"
	Duplicate      Category = "duplicate"
	Other          Category = "other"
)

// Dispute is the input to Service.Dispute.
type Dispute struct {
	Transfer    ID
	Category    Category
	Description string
}

// Dispute opens the case for an organization that says a transfer it was part
// of was wrong, or returns the one it opened before. It moves no money and
// changes nothing about the transfer.
func (s *Service) Dispute(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd Dispute) (cases.ID, error) {
	res := identity.Resource{Type: "transfer", ID: cmd.Transfer.Bytes()}
	t, err := Find(ctx, tx, cmd.Transfer)
	if errors.Is(err, ErrNotFound) {
		return cases.ID{}, s.authz.Missing(ctx, tx, actor, identity.TransferDispute, res)
	}
	if err != nil {
		return cases.ID{}, err
	}
	dst, err := wallet.Find(ctx, tx, t.Destination)
	if err != nil {
		return cases.ID{}, err
	}
	// The transfer belongs to its sender. For this one question it belongs to
	// its recipient too.
	res.Tenant = t.Owner
	if actor.TenantID == dst.Owner {
		res.Tenant = dst.Owner
	}
	allowed, err := s.authz.Require(ctx, tx, actor, identity.TransferDispute, res)
	if err != nil {
		return cases.ID{}, err
	}
	at := s.now()
	priority := cases.Medium
	if cmd.Category == Unauthorised {
		priority = cases.High
	}
	c, _, err := cases.Open(ctx, tx, cases.Opening{
		Type: cases.TransactionDispute, Priority: priority,
		Reason: string(cmd.Category) + ": " + cmd.Description,
		Subjects: []cases.Subject{
			{Type: "transfer", ID: t.ID.Bytes()},
			{Type: "organization", ID: res.Tenant.Bytes()},
		},
		Source: t.ID.String() + ":" + res.Tenant.String(),
	}, actor.PrincipalID, at)
	if err != nil {
		return cases.ID{}, err
	}
	return c.ID, allowed.Audit(ctx, tx, at)
}
```

```go
// file: internal/transfer/reversal.go

var (
	// ErrAlreadyReversed reports a transfer whose money has gone back.
	ErrAlreadyReversed = errors.New("transfer: already reversed")
	// ErrCase reports a case that cannot carry this reversal: none, one that
	// is resolved, or one about something else.
	ErrCase = errors.New("transfer: the case does not cover this transfer")
)

// RequestReversal is the input to Service.RequestReversal.
type RequestReversal struct {
	Transfer ID
	Case     cases.ID
	Reason   string
}

// RequestReversal asks for a transfer to be undone and leaves the decision to
// a second person. It moves nothing. That the recipient has spent the money is
// no reason to refuse the request: that can change before it is executed, and
// only the ledger judges funds.
func (s *Service) RequestReversal(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd RequestReversal) (approval.Approval, error) {
	res := identity.Resource{Type: "transfer", ID: cmd.Transfer.Bytes()}
	t, err := Find(ctx, tx, cmd.Transfer)
	if errors.Is(err, ErrNotFound) {
		return approval.Approval{}, s.authz.Missing(ctx, tx, actor, identity.TransferReversalRequest, res)
	}
	if err != nil {
		return approval.Approval{}, err
	}
	allowed, err := s.authz.Require(ctx, tx, actor, identity.TransferReversalRequest, res)
	if err != nil {
		return approval.Approval{}, err
	}
	if !t.Reversal.IsZero() {
		return approval.Approval{}, allowed.Refuse(ErrAlreadyReversed)
	}
	c, err := cases.Unsettled(ctx, tx, cmd.Case)
	if errors.Is(err, cases.ErrSettled) || err == nil && !c.Names(t.subject()) {
		return approval.Approval{}, allowed.Refuse(ErrCase)
	}
	if err != nil {
		return approval.Approval{}, err
	}
	src, dst, err := s.ends(ctx, tx, t)
	if err != nil {
		return approval.Approval{}, err
	}
	if src.Balance.Status == ledger.Closed || dst.Balance.Status == ledger.Closed {
		return approval.Approval{}, allowed.Refuse(approval.AccountClosed)
	}

	at := s.now()
	a, err := approval.Submit(ctx, tx, actor, approval.Request{
		Action: approval.TransferReverse, Target: t.ID.Any(), Version: t.Version(),
		Wallets: [][16]byte{t.Source.Bytes(), t.Destination.Bytes()},
		Case:    c.ID.Any(), Reason: cmd.Reason,
		Amount: t.Amount, Source: t.Source.Any(), Destination: t.Destination.Any(),
	}, at)
	if errors.Is(err, approval.ErrStateConflict) {
		return approval.Approval{}, allowed.Refuse(err)
	}
	if err != nil {
		return approval.Approval{}, err
	}
	if err := cases.Report(ctx, tx, c.ID, "Reversal of "+t.ID.String()+" requested: "+a.ID.String()+".", at); err != nil {
		return approval.Approval{}, err
	}
	return a, allowed.Audit(ctx, tx, at)
}

// Reversible says whether an approved reversal could still be done. It is
// asked before a checker's yes is recorded.
func (s *Service) Reversible(ctx context.Context, tx pgx.Tx, what approval.Agreed) error {
	named, err := agreed(what)
	if err != nil {
		return err
	}
	t, err := Find(ctx, tx, named.transfer)
	if err != nil {
		return err
	}
	return stillDue(ctx, tx, t, named)
}

const markReversed = `
	UPDATE atlas_transfer.transfers
	SET reversal_journal_id = $2, reversed_at = $3
	WHERE transfer_id = $1 AND reversal_journal_id IS NULL`

// Reverse undoes a transfer two people agreed to undo, in the transaction
// that marks their approval executed. It returns an approval.Failure, having
// changed nothing, when that is not possible.
func (s *Service) Reverse(ctx context.Context, tx pgx.Tx, actor identity.Actor, what approval.Agreed) error {
	named, err := agreed(what)
	if err != nil {
		return err
	}
	t, err := lockTransfer(ctx, tx, named.transfer)
	if err != nil {
		return err // the approval named a transfer that existed, and none is ever deleted
	}
	allowed, err := s.authz.Require(ctx, tx, actor, identity.ApprovalsExecuteFinancial,
		identity.Resource{Type: "transfer", ID: t.ID.Bytes()})
	if err != nil {
		return err
	}
	if err := stillDue(ctx, tx, t, named); err != nil {
		return err
	}
	at := s.now()
	journal, err := s.ledger.Reverse(ctx, tx, ledger.Reversal{Journal: t.Journal, Actor: actor.Subject(), At: at})
	switch {
	case errors.Is(err, ledger.ErrInsufficientFunds):
		return approval.FundsUnavailable
	case errors.Is(err, ledger.ErrAccountNotActive):
		return approval.AccountClosed // a reversal posts to a frozen account
	case err != nil:
		return err
	}
	tag, err := tx.Exec(ctx, markReversed, t.ID, journal, at)
	if err != nil {
		return fmt.Errorf("mark transfer reversed: %w", err)
	}
	if tag.RowsAffected() != 1 {
		return fmt.Errorf("mark transfer %s reversed: it was not waiting for it", t.ID)
	}
	if err := cases.Report(ctx, tx, named.about, t.ID.String()+" was reversed by "+journal.String()+".", at); err != nil {
		return err
	}
	return allowed.Audit(ctx, tx, at)
}

// agreement is an approved reversal with its identifiers read as what they are.
type agreement struct {
	approval.Agreed
	transfer ID
	about    cases.ID
}

func agreed(what approval.Agreed) (agreement, error) {
	named := agreement{Agreed: what}
	err := errors.Join(
		named.transfer.UnmarshalText([]byte(what.Target.String())),
		named.about.UnmarshalText([]byte(what.Case.String())),
	)
	if err != nil {
		return agreement{}, fmt.Errorf("approval %s: %w", what.ID, err)
	}
	return named, nil
}

// stillDue compares what was agreed with what is there now.
func stillDue(ctx context.Context, tx pgx.Tx, t Transfer, what agreement) error {
	if t.Version() != what.ExpectedVersion {
		return approval.TargetChanged
	}
	if t.Amount != what.Amount || t.Source.Any() != what.Source || t.Destination.Any() != what.Destination {
		return fmt.Errorf("approval %s does not describe transfer %s", what.ID, t.ID)
	}
	_, err := cases.Unsettled(ctx, tx, what.about)
	if errors.Is(err, cases.ErrSettled) {
		return approval.TargetChanged // nobody is working on it any more
	}
	return err
}
```

```go
// file: internal/transfer/read.go, added

const selectByJournal = `
	SELECT journal_id, transfer_id
	FROM atlas_transfer.transfers
	WHERE journal_id = ANY($1) AND $2 IN (source_wallet_id, destination_wallet_id)`

// ByJournal returns the transfers that the given journals moved into or out
// of w, by journal. It does not authorize: the caller has already been
// allowed to read w's history, and nothing about a transfer that did not
// touch w is returned.
func ByJournal(ctx context.Context, db pg.DB, w wallet.ID, journals [][16]byte) (map[[16]byte]ID, error) {
	if len(journals) == 0 {
		return nil, nil
	}
	rows, err := db.Query(ctx, selectByJournal, journals, w)
	if err != nil {
		return nil, fmt.Errorf("read transfers by journal: %w", err)
	}
	var (
		journal [16]byte
		moved   ID
		found   = make(map[[16]byte]ID, len(journals))
	)
	if _, err := pgx.ForEachRow(rows, []any{&journal, &moved}, func() error {
		found[journal] = moved
		return nil
	}); err != nil {
		return nil, fmt.Errorf("read transfers by journal: %w", err)
	}
	return found, nil
}
```

It reads by `transfers_journal_id_key`, once for a page.

What the text above leaves to its reader:

- `Transfer` gains `Reversal ledger.JournalID`, `ReversedAt time.Time` and `ReversalPending bool`. `Version()` is 2 once `Reversal` is set and 1 before. `Status()`, which P6-1 introduced, is `reversed`, or `reversal_pending`, or `completed`. `subject()` is `cases.Subject{Type: "transfer", ID: t.ID.Bytes()}`. `scanTransfer` reads the two new columns.
- `ends` reads both wallets with `wallet.Look`.
- `lockTransfer` is `Find` with `FOR NO KEY UPDATE`.
- `Get` and `List` set `ReversalPending` with one call, `approval.Open(ctx, db, approval.TransferReverse, s.now(), ids…)`, for the transfers they return. `Create` does not ask: a new transfer has no request.
- **Locks**, in this order: the approval (P6-0), the transfer, the case (shared), the ledger's balances. A transition of a case holds only the case.
- The case row is held shared until the reversal commits, so a case cannot be resolved as `no_action` while its reversal is being posted.

In `cmd/api/internal/server/wallets.go` (P3-3), `transactionResponse` gains `Transfer id.Any` with the tag `json:"transfer_id,omitzero"`, and `toTransactionResponse` takes it as its third argument. `listWalletTransactions` collects the references of the entries of kind `reversal` beside those of kind `transfer`. The reference of a transfer's journal is the transfer. That of a reversal is the journal it undid, so the handler asks `transfer.ByJournal` for them, and an original that is no transfer has no answer and leaves the member out:

```go
	// undone, err := transfer.ByJournal(ctx, a.pool, walletID, reversed), before the loop
	var of id.Any
	switch e.Kind {
	case "transfer":
		of = id.AnyOf("trf", e.Reference)
	case "reversal":
		if t, ok := undone[e.Reference]; ok {
			of = t.Any()
		}
	}
```

In `cmd/api/internal/server`: `apply` gains `case approval.TransferReverse: return a.transfers.Reverse(ctx, tx, actor, what)` and `possible` gains `case approval.TransferReverse: return a.transfers.Reversible(ctx, tx, what)`. The two handlers run through `a.command`. `createTransferDispute` checks the category against the five and the description with `prose(…, 1, 1000)`, and answers 201 with `{"reference": …, "status": "received"}`, for a first dispute and for a repeat. `createTransferReversalRequest` sets the purpose from `statedPurpose`, checks `case_id` and `prose(reason, 3, 2000)`, and answers 202 with `toOperationsApprovalResponse`, `Location: /v1/approvals/{id}` and the approval's `ETag`. `toTransferResponse` answers `t.Status()`, `t.Version()`, both journals when there are two, and `updated_at` as `ReversedAt` when it is set. `completed_at` stays what it was.

**Modify**

- `internal/identity`: `TransferDispute: {kinds: customer and merchant, scope: scopeTenant}`; `TransferReversalRequest` and its step-up exist since P6-0; `StepUp.Known()` accepts `transfer.reversal.request`.
- `errors.go`: `transfer.ErrAlreadyReversed` → 409 `TRANSFER_STATE_CONFLICT`; `transfer.ErrCase` → 422 `VALIDATION_FAILED`, with `invalidField("case_id")` joined by the handler. None is retryable.
- `internal/layout_test.go`: `transfer: {identity, ledger, wallet, approval, cases}`.
- P1-2 test 8, second half: `TestTheAPIRoleCannotReverse` becomes `TestTheAPIRoleReversesTransfersOnly`, below.
- P4-4 test 26, `TestTheOutgoingViewListsPayoutsToo`: it gains a reversed transfer, which the view leaves out, and the name of the first index becomes `transfers_source_wallet_id_created_at_reversal_journal_id_idx`. Any test of P3-1 that names the old index changes in the same way.
- `db/db_test.go` `TestRolePrivileges`: `EXECUTE` on `reverse_journal` for `atlas_api` too; `UPDATE` on two columns of `transfers` for `atlas_api`; still no `DELETE`.
- P3-1's comment on `toTransferResponse` and its **Do not** about a version: a transfer still has no version *column*.

**Tests first**

`internal/transfer` (real database; every test that posts ends with `ledgertest.AssertConsistent`):

1. `TestDisputeOpensACaseAndMovesNothing` — A sent B `250000`. A disputes it as `unauthorised`: a case of type `transaction_dispute`, priority `high`, with the transfer and A as its subjects; both balances, their versions and the number of journals are what they were; one `allowed` entry on the transfer. As `other` it is `medium`.
2. `TestOneOrganizationDisputesATransferOnce` — A twice with two keys, and eight goroutines at once: one case, the same reference each time, the first description. B disputes it too: a second case. A third organization, and an unknown transfer: the same concealed refusal. PRD phase 06 test 16.
3. `TestReversalNeedsTwoPeopleAndRestoresBothBalances` — operator O asks, risk analyst R approves, O executes: A has its `250000` back, B is at `0`; one `reversal` journal whose `reversal_of` is the transfer's; the transfer reads `reversed`, version 2, with both journals; the approval reads `executed`; the case has two `system` notes and is still open; the transfer and the approval each have an `allowed` entry for the execution. Before R approved, nothing had moved.
4. `TestReversalRequestIsRefused` — table: no such case, a resolved case, a case about another transfer (`ErrCase`); a reversed transfer (`ErrAlreadyReversed`); a closed wallet on either side (`approval.AccountClosed`); a request already open (`approval.ErrStateConflict`); without the purpose; without the step-up; as `support`, as `finance_operator`. Nothing is stored. `TestAFrozenWalletDoesNotStopAReversal` — either side; with it the rows *reverse a transfer* and *dispute one of its transfers* of P6-4's matrix are proven.
5. `TestReversalIsCheckedAgainWhenItIsDecidedAndExecuted` — the case is resolved after the request: a yes is refused with `TargetChanged` and the approval stays `pending`. The case is resolved after the yes: the execution ends the approval as `execution_failed`, `target_state_changed`, and no journal exists.
6. `TestTwoReversalRequestsAtOnce` — two operators with two cases, 50 rounds: one request, one `ErrStateConflict`. Its execution from eight goroutines: one journal. ADV-LED-014.
7. `TestReversalIsNotForcedOnARecipientWhoSpentIt` — B has sent `1` on: the execution is `execution_failed`, `recipient_funds_unavailable`; balances unchanged, the case open, the transfer `completed` again. Funds arrive at B, a new request is approved and executed: reversed. Part of the money is never taken.
8. `TestAReversalRepeatedAfterARestorePostsOnce` — reversed; then, as the migration role, the transfer's two columns and the approval are set back to what an older backup would hold. The execution runs again: the ledger answers with the first reversal, the transfer names it, there is one reversal journal. PRD phase 06 test 11.
9. `TestTheAPIRoleReversesTransfersOnly` (`internal/ledger`) — as `atlas_api`: a transfer is reversed; a deposit, a payout and a reversal are each `42501`; as `atlas_worker` a deposit is reversed as before.
10. `TestReversalRacesTheRecipientsNextTransfer` — B holds exactly `250000`; the reversal and a transfer of `200000` from B to C at a barrier, 100 rounds. Exactly one succeeds, B is never below zero, and the loser's answer is its documented one. With `500000` both succeed. PRD phase 06 test 10.
11. `TestRandomTransfersAndReversalsMatchModelProperty` (`rapid`) — P3-1 test 16 with one more action, the reversal of a random earlier transfer: each result and every balance equal the model's; `ledger.Verify` reports nothing. PRD phase 06 test 15.
12. `TestAReversalFreesTheDailyRoomOnce` — four transfers of `500000000` are sent: one of `1` is `ErrLimitExceeded`. A reversal of the first is asked for and approved: still `ErrLimitExceeded`. It is executed: a fifth of `500000000` goes through, and one of `1` after it is `ErrLimitExceeded`. Then what must free nothing more: the execution under the same key and from eight goroutines, a second request for the same transfer (`ErrAlreadyReversed`), and the restored approval of test 8. After each, one of `1` is `ErrLimitExceeded` and the view's sum for the wallet is `2000000000`. A reversal that ended `execution_failed` frees nothing. A transfer sent 25 hours ago and reversed now frees nothing either: it no longer counted.

`cmd/api/internal/server`:

13. `TestADisputeCanBeFollowedToItsReversal` — over HTTP, from the dispute to the execution; then search finds the case, the transfer and its audit entries; the case names the approval, the approval the transfer, the transfer both journals. ITR-042.
14. `TestPendingReversalIsShown` — the sender's `getTransfer` and `listTransfers` answer `reversal_pending` from the request to the decision and the execution, and `completed` after a rejection and after the request expires.
15. `TestDisputeRequestsAreChecked` — an unknown category (`/reason_category`), an empty and a 1,001-character description (`/description`).
16. The conformance suite gains both operations, the four `409`s with their codes, and the case of `TestOthersResourcesLookLikeMissingOnes`.
17. `TestTheReceiverFindsTheTransferAndDisputesIt` — A sent B `250000`. B reads `GET /v1/wallets/{id}/transactions`: the entry of type `transfer` has the `transfer_id` that A was given. B disputes that identifier: 201. After the reversal both histories have a line `reversal` with the same `transfer_id`. A deposit, and the reversal of a deposit, have no such member. `transfer.ByJournal` for B's wallet and the journal of a transfer between A and C returns nothing.
18. `TestAReversalRacesTheDailyLimit` (here because it needs payouts too, as P4-4 tests 24 and 25 do) — `1500000000` has left the wallet in three transfers, and one of them has an approved reversal. Its execution, eight transfers and six payouts of `100000000` start together, 20 rounds. At least five of the fourteen get through and at most ten, depending on when the reversal came; each of the others is its module's `ErrLimitExceeded`; the view's sum is not above `2000000000`. Then the rest are sent again one after the other: ten have got through in all, the next is refused, and the sum is `2000000000`. A transaction that ends in `55P03` has decided nothing and is run again, as in P4-4 test 25.

**Steps**

1. Contract, permissions.
2. The ledger migration and test 9; then the transfer migrations and P4-4 test 26.
3. `Dispute`, tests 1 and 2. `RequestReversal`, `Reversible`, `Reverse`, tests 3 to 12.
4. The edge, tests 13 to 18.
5. `task test:db:repeat PKG=./internal/transfer RUN='TestTwoReversalRequestsAtOnce|TestReversalRacesTheRecipientsNextTransfer' COUNT=20`.

**Accept** `task check`; `task test:db`; the repeat of step 5; `task db:drill`.

**Do not** add a partial reversal, a reversal of a payout or of a deposit, a reversal without a case, a debt of the recipient, a status column on `transfers`, a dispute deadline, a message to the customer, or a way to withdraw a dispute.

**Commit** `transfer: disputes, and reversal decided by a second person`

---

## P6-4 · Freeze and unfreeze

**Goal** One member of the workforce stops a wallet in one request. Two are needed to let it go again, and even two cannot let go an account the books cannot explain.

**Needs** P6-0, P6-2, P6-1 (`wallet.Look`), P4-1 (holds), P5-3 (suspense).

**Read first** `sql.md` S-16…S-19; [P1-ledger.md](P1-ledger.md) §3 (locks, `posts_to_frozen`) and P1-3; [P2-wallets.md](P2-wallets.md) P2-1; P6-0 above.

### The freeze matrix

What happens to a frozen wallet, and what makes it so (WAL-020, LED-003). The rule is in the ledger in every row but the last two, so no caller can forget it.

| Attempt | Outcome | Enforced by |
|---|---|---|
| send a transfer from it | refused, 423 `WALLET_FROZEN` | `_post`: `account_not_active`, because `transfer.posts_to_frozen` is false; `transfer.notActive` names the reason to the owner |
| create a payout from it | refused, 423 `WALLET_FROZEN` | `place_hold`: `account_not_active` |
| receive a transfer | refused, `TRANSFER_DESTINATION_UNAVAILABLE`; the sender is not told why | `_post`, as the first row |
| receive a deposit | the money goes to suspense | `_post` refuses `deposit`; P5-3 then posts `suspense_deposit` |
| place any new hold | refused | `place_hold` |
| capture a payout's hold placed before the freeze | allowed: the money has left | `payout.posts_to_frozen` is true (P4-1) |
| release or expire a hold | allowed: it only gives back; one that is committed is released by the worker alone and never expires (P4-1) | `resolve_hold` does not look at the account's status |
| a hold that exists | stays as it is (WAL-023: preserve) | `freeze_account` touches no hold |
| reverse a transfer | allowed, either way | `reversal.posts_to_frozen` is true |
| close it | refused, 423 `WALLET_FROZEN` | `close_account`: `account_frozen` (P6-5) |
| read it, its history, its statements | allowed | no read looks at the status |
| dispute one of its transfers | allowed | nothing in P6-3 looks at the status |

**A payout reserved before the freeze is still sent.** `commit_hold` (P4-1) looks at the hold and not at the account's status, so the worker submits what was waiting, and the capture is the row above. The freeze keeps a payout from being created and does not take one back. The owner may still cancel one that is `funds_reserved`.

**WAL-021 is not taken, on purpose.** It says that credits *may* be allowed while debits are blocked. Atlas has one frozen state (D-29). A wallet is frozen because somebody suspects it, and money that keeps arriving in it is money that has to be recovered later. A deposit is parked in suspense, where finance sees it and nobody has to find it. A transfer to it is refused, so the money stays with the sender. If a later decision wants a state that receives and does not send, it is a new status with its own row here, and not a flag.

**Contract first** One operation is added, and `createApproval` accepts a third request. `StepUpChallengeRequest.action` gains `wallet.freeze` and `wallet.unfreeze.request`.

```yaml
  /v1/operations/wallets/{wallet_id}/freezes:
    parameters:
      - $ref: '#/components/parameters/WalletId'
    post:
      operationId: freezeWallet
      tags: [Operations]
      summary: Stop a wallet at once
      description: |
        For the workforce, with `X-Atlas-Purpose` `operations_investigation` and a fresh step-up.
        It takes effect before this request is answered. It takes no `If-Match`: a freeze must not
        lose to a stale page. Freezing a frozen wallet is not an error, and is recorded; a request to
        unfreeze it that was open before then can no longer be carried out. Without a
        `case_id` it opens a case of type `account_restriction_review`. Ending the freeze needs an
        approval: `createApproval` with the action `wallet.unfreeze`.
      parameters:
        - $ref: '#/components/parameters/XAtlasCSRFToken'
        - $ref: '#/components/parameters/IdempotencyKey'
        - $ref: '#/components/parameters/XAtlasPurpose'
      requestBody:
        required: true
        content:
          application/json:
            schema:
              type: object
              additionalProperties: false
              required: [reason]
              properties:
                reason:
                  description: Becomes part of the case.
                  type: string
                  minLength: 3
                  maxLength: 2000
                case_id:
                  description: A case that is not resolved.
                  allOf: [{$ref: '#/components/schemas/CaseId'}]
      responses:
        '200':
          description: The wallet is frozen
          headers:
            Idempotency-Replayed: {$ref: '#/components/headers/IdempotencyReplayed'}
          content:
            application/json:
              schema: {$ref: '#/components/schemas/WalletFreeze'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/StepUpRequired'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '409': {$ref: '#/components/responses/Conflict'}
        '413': {$ref: '#/components/responses/RequestTooLarge'}
        '415': {$ref: '#/components/responses/UnsupportedMediaType'}
        '422': {$ref: '#/components/responses/ValidationFailed'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}
```

```yaml
    # under components.schemas
    WalletFreeze:
      type: object
      additionalProperties: false
      required: [wallet, case_id]
      properties:
        wallet: {$ref: '#/components/schemas/Wallet'}
        case_id:
          description: The case that holds the reason.
          allOf: [{$ref: '#/components/schemas/CaseId'}]

    # in place of the present CreateApprovalRequest
    CreateApprovalRequest:
      oneOf:
        - $ref: '#/components/schemas/CreateRoleChangeApprovalRequest'
        - $ref: '#/components/schemas/CreateRemovalApprovalRequest'
        - $ref: '#/components/schemas/CreateUnfreezeApprovalRequest'
    CreateUnfreezeApprovalRequest:
      description: For the workforce, with a fresh step-up.
      type: object
      additionalProperties: false
      required: [action_type, payload]
      properties:
        action_type:
          type: string
          const: wallet.unfreeze
        payload:
          type: object
          additionalProperties: false
          required: [wallet_id, expected_wallet_version, case_id, reason, purpose]
          properties:
            wallet_id: {$ref: '#/components/schemas/WalletId'}
            expected_wallet_version:
              description: The version of the wallet you looked at. A freeze since then refuses this.
              type: integer
              minimum: 1
            case_id:
              description: A case that is not resolved.
              allOf: [{$ref: '#/components/schemas/CaseId'}]
            reason: {type: string, minLength: 3, maxLength: 2000}
            purpose: {type: string, const: operations_investigation}
```

The `201` of `createApproval` becomes the `oneOf` of `Approval` and `OperationsApproval` that P6-0 gave the other operations, and it gains the `404`, `412`, `413` and `415` it lacks. `Wallet.version` is described as *Increases when the wallet is frozen by a person, unfrozen or closed, and when it is frozen again while a request to unfreeze it is open; not when its balance changes.*

How a workforce member learns the wallet's version: the answer of `freezeWallet` holds it, and every freeze also writes it into its case as a note of the system. The newest such note is what the person who asks for the unfreeze goes by, who may be somebody else, or the same person after a second step-up has loaded the page anew (P6-9). For a wallet that verification froze there is no case yet: they freeze it again. That changes nothing, is recorded, and gives the wallet a case that states its version. No workforce read of a wallet is added.

**Chosen by the plan: a freeze ends an unfreeze that was asked for before it.** Two people may have agreed to let a wallet go when a third sees the next fraud and freezes it. The wallet is frozen already, so the ledger has nothing to change; without more, the agreed request would open the wallet minutes later. So `Freeze` raises the version when a request is open, and the request is then about a version that is gone: it ends `execution_failed`, `target_state_changed`, or it is refused when somebody wants to approve it and has to be rejected or cancelled before the next one. `Freeze`, the request and its execution all hold the wallet's row, so none slips between. The second freeze, if it names no case, opens one of its own: it is a new decision.

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_ledger_freeze.sql` | below |
| `db/migrations/NNNN_wallet_version.sql` | below |
| `db/migrations/NNNN_identity_wallet_freeze_permission.sql` | `wallet.freeze` for `operations`, `risk_analyst` |
| `internal/ledger/status.go` | below |
| `internal/wallet/freeze.go` | below |
| tests | below |

```sql
-- file: db/migrations/NNNN_ledger_freeze.sql
SET LOCAL ROLE atlas_ledger_owner;

-- The newest run, which unfreeze_account asks about.
CREATE INDEX verification_runs_started_at_run_id_idx
    ON atlas_ledger.verification_runs (started_at, run_id);

-- Stops ordinary journals and new holds on an owner's account. What is already
-- held stays held. A journal that has the balance row's lock finishes first,
-- and every journal after this one sees the account frozen.
-- o_outcome: 'frozen' | 'already_frozen' | 'account_closed'.
CREATE FUNCTION atlas_ledger.freeze_account(p_account_id uuid, OUT o_outcome text)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_status text;
    v_owner  uuid;
BEGIN
    PERFORM 1 FROM atlas_ledger.balances b WHERE b.account_id = p_account_id FOR NO KEY UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'ledger: unknown account' USING ERRCODE = 'AL002';
    END IF;
    SELECT a.status, a.owner_id INTO v_status, v_owner
      FROM atlas_ledger.accounts a
     WHERE a.account_id = p_account_id;
    IF v_owner IS NULL THEN
        RAISE EXCEPTION 'ledger: a platform account is not frozen by request' USING ERRCODE = 'AL001';
    END IF;

    IF v_status = 'closed' THEN
        o_outcome := 'account_closed';
    ELSIF v_status = 'frozen' THEN
        o_outcome := 'already_frozen';
    ELSE
        UPDATE atlas_ledger.accounts a SET status = 'frozen' WHERE a.account_id = p_account_id;
        o_outcome := 'frozen';
    END IF;
END;
$$;

-- Lets ordinary journals post again. An account the newest verification run
-- could not explain stays frozen, whoever froze it first: a person's word does
-- not end a variance, a clean run does. A variance names the account itself or
-- a journal with a line on it.
-- o_outcome: 'active' | 'already_active' | 'account_closed' | 'variance_open'.
CREATE FUNCTION atlas_ledger.unfreeze_account(p_account_id uuid, OUT o_outcome text)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_status text;
    v_owner  uuid;
    v_run    uuid;
BEGIN
    PERFORM 1 FROM atlas_ledger.balances b WHERE b.account_id = p_account_id FOR NO KEY UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'ledger: unknown account' USING ERRCODE = 'AL002';
    END IF;
    SELECT a.status, a.owner_id INTO v_status, v_owner
      FROM atlas_ledger.accounts a
     WHERE a.account_id = p_account_id;
    IF v_owner IS NULL THEN
        RAISE EXCEPTION 'ledger: a platform account is not unfrozen by request' USING ERRCODE = 'AL001';
    END IF;

    IF v_status = 'closed' THEN
        o_outcome := 'account_closed';
        RETURN;
    END IF;
    IF v_status = 'active' THEN
        o_outcome := 'already_active';
        RETURN;
    END IF;

    SELECT r.run_id INTO v_run
      FROM atlas_ledger.verification_runs r
     ORDER BY r.started_at DESC, r.run_id DESC
     LIMIT 1;
    IF EXISTS (SELECT 1 FROM atlas_ledger.verification_variances v
                WHERE v.run_id = v_run AND v.account_id = p_account_id)
       OR EXISTS (SELECT 1 FROM atlas_ledger.verification_variances v
                    JOIN atlas_ledger.postings p ON p.journal_id = v.journal_id
                   WHERE v.run_id = v_run AND p.account_id = p_account_id)
    THEN
        o_outcome := 'variance_open';
        RETURN;
    END IF;

    UPDATE atlas_ledger.accounts a SET status = 'active' WHERE a.account_id = p_account_id;
    o_outcome := 'active';
END;
$$;

REVOKE ALL ON FUNCTION atlas_ledger.freeze_account, atlas_ledger.unfreeze_account FROM PUBLIC;
GRANT EXECUTE ON FUNCTION atlas_ledger.freeze_account, atlas_ledger.unfreeze_account TO atlas_api;

RESET ROLE;
```

The functions take the balance row's lock first, as every posting does (P1 §3). `verification_runs` gets one row every fifteen minutes, so an ordinary index is built in an instant and needs no file of its own.

A variance is an outcome and not an exception (`sql.md` S-18): two people may well agree on an unfreeze that the books forbid, and that is no fault of the program.

```sql
-- file: db/migrations/NNNN_wallet_version.sql

-- Increases when somebody freezes, unfreezes or closes the wallet, or freezes
-- it again while an unfreeze is asked for, and not when its balance moves:
-- the balance has a version of its own in the ledger.
ALTER TABLE atlas_wallet.wallets
    ADD COLUMN version bigint NOT NULL DEFAULT 1,
    ADD CONSTRAINT wallets_version_check CHECK (version >= 1);

-- This column and no other. The grant also lets the API lock a wallet's row.
GRANT UPDATE (version) ON atlas_wallet.wallets TO atlas_api;
```

The constraint is checked against a table with two rows for each organization, all of them 1.

```go
// file: internal/ledger/status.go

var (
	// ErrAccountClosed reports an account that is closed for good.
	ErrAccountClosed = errors.New("ledger: account closed")
	// ErrVarianceOpen reports an account the newest verification run could
	// not explain.
	ErrVarianceOpen = errors.New("ledger: account has an open variance")
)

const freezeAccount = `SELECT o_outcome FROM atlas_ledger.freeze_account($1)`

// Freeze stops ordinary journals and new holds on an owner's account and
// reports whether it changed anything. Every journal and hold that commits
// after this transaction sees the account frozen.
func Freeze(ctx context.Context, tx pgx.Tx, account AccountID) (bool, error) {
	var outcome string
	if err := tx.QueryRow(ctx, freezeAccount, account).Scan(&outcome); err != nil {
		return false, fmt.Errorf("freeze account: %w", err)
	}
	switch outcome {
	case "frozen":
		return true, nil
	case "already_frozen":
		return false, nil
	case "account_closed":
		return false, ErrAccountClosed
	}
	return false, fmt.Errorf("freeze account: unexpected outcome %q", outcome)
}

const unfreezeAccount = `SELECT o_outcome FROM atlas_ledger.unfreeze_account($1)`

// Unfreeze lets ordinary journals post again and reports whether it changed
// anything. It returns ErrVarianceOpen, whoever froze the account, while the
// newest verification run cannot explain it.
func Unfreeze(ctx context.Context, tx pgx.Tx, account AccountID) (bool, error) {
	var outcome string
	if err := tx.QueryRow(ctx, unfreezeAccount, account).Scan(&outcome); err != nil {
		return false, fmt.Errorf("unfreeze account: %w", err)
	}
	switch outcome {
	case "active":
		return true, nil
	case "already_active":
		return false, nil
	case "account_closed":
		return false, ErrAccountClosed
	case "variance_open":
		return false, ErrVarianceOpen
	}
	return false, fmt.Errorf("unfreeze account: unexpected outcome %q", outcome)
}
```

```go
// file: internal/wallet/freeze.go

var (
	// ErrVersionMismatch reports a change asked for against an old version.
	ErrVersionMismatch = errors.New("wallet: version mismatch")
	// ErrCase reports a case that cannot carry a freeze or an unfreeze: none,
	// or one that is resolved.
	ErrCase = errors.New("wallet: no work goes on with this case")
)

// Freeze is the input to Service.Freeze.
type Freeze struct {
	Wallet ID
	Reason string
	Case   cases.ID // zero to open one
}

// Freeze stops a wallet on one person's word. Repeated, it is recorded again
// and changes nothing, except that an unfreeze asked for before it is off. It
// returns the case that holds the reason.
func (s *Service) Freeze(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd Freeze) (View, cases.ID, error) {
	w, allowed, err := s.lock(ctx, tx, actor, identity.WalletFreeze, cmd.Wallet)
	if err != nil {
		return View{}, cases.ID{}, err
	}
	caseID := cmd.Case
	if !caseID.IsZero() {
		if _, err := cases.Unsettled(ctx, tx, caseID); errors.Is(err, cases.ErrSettled) {
			return View{}, cases.ID{}, allowed.Refuse(ErrCase)
		} else if err != nil {
			return View{}, cases.ID{}, err
		}
	}
	changed, err := ledger.Freeze(ctx, tx, w.Account)
	if errors.Is(err, ledger.ErrAccountClosed) {
		return View{}, cases.ID{}, allowed.Refuse(err)
	}
	if err != nil {
		return View{}, cases.ID{}, err
	}
	at := s.now()
	if !changed {
		// Somebody may have agreed to end the freeze before this one was asked for.
		open, err := approval.Open(ctx, tx, approval.WalletUnfreeze, at, w.ID.Bytes())
		if err != nil {
			return View{}, cases.ID{}, err
		}
		changed = open[w.ID.Bytes()]
	}
	if changed {
		if w.Version, err = raiseVersion(ctx, tx, w.ID); err != nil {
			return View{}, cases.ID{}, err
		}
	}
	if caseID.IsZero() {
		if caseID, err = freezeCase(ctx, tx, w, cmd.Reason, actor.PrincipalID, at); err != nil {
			return View{}, cases.ID{}, err
		}
	} else if err := cases.NotePerson(ctx, tx, caseID, w.ID.String()+" frozen. "+cmd.Reason, actor.PrincipalID, at); err != nil {
		return View{}, cases.ID{}, err
	}
	// Whoever asks for the unfreeze needs the version, and reads it here.
	fact := "Wallet " + w.ID.String() + " is frozen. Its version is " + strconv.FormatInt(w.Version, 10) + "."
	if err := cases.Report(ctx, tx, caseID, fact, at); err != nil {
		return View{}, cases.ID{}, err
	}
	v, err := withBalance(ctx, tx, w)
	if err != nil {
		return View{}, cases.ID{}, err
	}
	return v, caseID, allowed.Audit(ctx, tx, at)
}

// freezeCase returns the case for a freeze that named none. One freeze has
// one: a repeat, which did not raise the wallet's version, finds it again and
// adds its reason, unless the case has been settled since.
func freezeCase(ctx context.Context, tx pgx.Tx, w Wallet, reason string, by identity.PrincipalID, at time.Time) (cases.ID, error) {
	o := cases.Opening{
		Type: cases.AccountRestrictionReview, Priority: cases.High, Reason: reason,
		Subjects: []cases.Subject{{Type: "wallet", ID: w.ID.Bytes()}},
		Source:   w.ID.String() + ":" + strconv.FormatInt(w.Version, 10),
	}
	c, opened, err := cases.Open(ctx, tx, o, by, at)
	if err != nil || opened {
		return c.ID, err
	}
	if _, err := cases.Unsettled(ctx, tx, c.ID); errors.Is(err, cases.ErrSettled) {
		o.Source = ""
		c, _, err = cases.Open(ctx, tx, o, by, at)
		return c.ID, err
	} else if err != nil {
		return cases.ID{}, err
	}
	return c.ID, cases.NotePerson(ctx, tx, c.ID, "Frozen again. "+reason, by, at)
}

// RequestUnfreeze is the input to Service.RequestUnfreeze.
type RequestUnfreeze struct {
	Wallet  ID
	Version int64
	Case    cases.ID
	Reason  string
}

// RequestUnfreeze asks for a freeze to end and leaves the decision to a
// second person.
func (s *Service) RequestUnfreeze(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd RequestUnfreeze) (approval.Approval, error) {
	w, allowed, err := s.lock(ctx, tx, actor, identity.WalletUnfreezeRequest, cmd.Wallet)
	if err != nil {
		return approval.Approval{}, err
	}
	if w.Version != cmd.Version {
		return approval.Approval{}, allowed.Refuse(ErrVersionMismatch)
	}
	v, err := withBalance(ctx, tx, w)
	if err != nil {
		return approval.Approval{}, err
	}
	if v.Balance.Status != ledger.Frozen {
		return approval.Approval{}, allowed.Refuse(approval.TargetChanged)
	}
	if _, err := cases.Unsettled(ctx, tx, cmd.Case); errors.Is(err, cases.ErrSettled) {
		return approval.Approval{}, allowed.Refuse(ErrCase)
	} else if err != nil {
		return approval.Approval{}, err
	}
	at := s.now()
	a, err := approval.Submit(ctx, tx, actor, approval.Request{
		Action: approval.WalletUnfreeze, Target: w.ID.Any(), Version: w.Version,
		Wallets: [][16]byte{w.ID.Bytes()}, Case: cmd.Case.Any(), Reason: cmd.Reason,
	}, at)
	if errors.Is(err, approval.ErrStateConflict) {
		return approval.Approval{}, allowed.Refuse(err)
	}
	if err != nil {
		return approval.Approval{}, err
	}
	if err := cases.Report(ctx, tx, cmd.Case, "End of the freeze of "+w.ID.String()+" requested: "+a.ID.String()+".", at); err != nil {
		return approval.Approval{}, err
	}
	return a, allowed.Audit(ctx, tx, at)
}

// Unfreezable says whether an approved unfreeze could still be done. A
// variance is found by the ledger when it is executed.
func (s *Service) Unfreezable(ctx context.Context, tx pgx.Tx, what approval.Agreed) error {
	named, err := agreed(what)
	if err != nil {
		return err
	}
	v, err := Look(ctx, tx, named.wallet)
	if err != nil {
		return err
	}
	return stillDue(ctx, tx, v, named)
}

// Unfreeze ends a freeze two people agreed to end, in the transaction that
// marks their approval executed. It returns an approval.Failure, having
// changed nothing, when that is not possible.
func (s *Service) Unfreeze(ctx context.Context, tx pgx.Tx, actor identity.Actor, what approval.Agreed) error {
	named, err := agreed(what)
	if err != nil {
		return err
	}
	w, allowed, err := s.lock(ctx, tx, actor, identity.ApprovalsExecuteFinancial, named.wallet)
	if err != nil {
		return err
	}
	v, err := withBalance(ctx, tx, w)
	if err != nil {
		return err
	}
	if err := stillDue(ctx, tx, v, named); err != nil {
		return err
	}
	changed, err := ledger.Unfreeze(ctx, tx, w.Account)
	switch {
	case errors.Is(err, ledger.ErrVarianceOpen):
		return approval.VarianceOpen
	case errors.Is(err, ledger.ErrAccountClosed):
		return approval.AccountClosed
	case err != nil:
		return err
	case !changed:
		return approval.TargetChanged
	}
	if _, err := raiseVersion(ctx, tx, w.ID); err != nil {
		return err
	}
	at := s.now()
	if err := cases.Report(ctx, tx, named.about, w.ID.String()+" is no longer frozen.", at); err != nil {
		return err
	}
	return allowed.Audit(ctx, tx, at)
}

// agreement is an approved unfreeze with its identifiers read as what they are.
type agreement struct {
	approval.Agreed
	wallet ID
	about  cases.ID
}

func agreed(what approval.Agreed) (agreement, error) {
	named := agreement{Agreed: what}
	err := errors.Join(
		named.wallet.UnmarshalText([]byte(what.Target.String())),
		named.about.UnmarshalText([]byte(what.Case.String())),
	)
	if err != nil {
		return agreement{}, fmt.Errorf("approval %s: %w", what.ID, err)
	}
	return named, nil
}

// stillDue compares what was agreed with what is there now.
func stillDue(ctx context.Context, tx pgx.Tx, v View, what agreement) error {
	if v.Version != what.ExpectedVersion || v.Balance.Status != ledger.Frozen {
		return approval.TargetChanged
	}
	_, err := cases.Unsettled(ctx, tx, what.about)
	if errors.Is(err, cases.ErrSettled) {
		return approval.TargetChanged
	}
	return err
}

// lock locks a wallet's row for a change of the wallet itself. Postings do
// not take this lock: the ledger's is the one that stops money.
func (s *Service) lock(ctx context.Context, tx pgx.Tx, actor identity.Actor, p identity.Permission, walletID ID) (Wallet, identity.Decision, error) {
	w, err := lockWallet(ctx, tx, walletID)
	if errors.Is(err, ErrNotFound) {
		return Wallet{}, identity.Decision{}, s.authz.Missing(ctx, tx, actor, p, identity.Resource{Type: "wallet", ID: walletID.Bytes()})
	}
	if err != nil {
		return Wallet{}, identity.Decision{}, err
	}
	allowed, err := s.authz.Require(ctx, tx, actor, p, w.Resource())
	return w, allowed, err
}

const raiseWalletVersion = `
	UPDATE atlas_wallet.wallets SET version = version + 1 WHERE wallet_id = $1 RETURNING version`

func raiseVersion(ctx context.Context, tx pgx.Tx, walletID ID) (int64, error) {
	var version int64
	if err := tx.QueryRow(ctx, raiseWalletVersion, walletID).Scan(&version); err != nil {
		return 0, fmt.Errorf("raise wallet version: %w", err)
	}
	return version, nil
}
```

`Wallet` gains `Version int64`, which `scanWallet` reads and `toWalletResponse` answers in place of the constant 1. `lockWallet` is `Find` with `FOR NO KEY UPDATE`. `withBalance` is the second half of `Get`, taken out of it so that `Get`, `Look` and this file share it.

**Locks**, in order: the approval, the wallet, the case (shared), the account's balance row. `Freeze` that names no case opens it after the ledger call; a new case is waited for by nobody, and a repeat finds its row under the wallet's lock.

A note that names a wallet and a reason of 2,000 characters fits in 4,000.

**Modify**

- `cmd/api/internal/server`: `freezeWallet` runs through `a.command`, reads the purpose from the header, checks `prose(reason, 3, 2000)` and answers 200. `createApproval`, which reads `action_type` first, gains `wallet.unfreeze`: it decodes that request, sets `actor.Purpose` from the body, calls `a.wallets.RequestUnfreeze` and answers 201 with `toOperationsApprovalResponse`. `apply` gains `case approval.WalletUnfreeze: return a.wallets.Unfreeze(ctx, tx, actor, what)`, and `possible` the same with `Unfreezable`.
- `errors.go`: `wallet.ErrVersionMismatch` → 412 `PRECONDITION_FAILED`; `ledger.ErrAccountClosed` → 409 `LEDGER_ACCOUNT_CLOSED`; `wallet.ErrCase` → 422 `VALIDATION_FAILED`, with `invalidField("case_id")` (`payload/case_id` for the approval) joined by the handler. None is retryable.
- `internal/identity`: `WalletFreeze` with `StepUpFreezeWallet` (`wallet.freeze`); `Known()` accepts both step-ups of this slice.
- `internal/layout_test.go`: `wallet: {identity, ledger, approval, cases}`.
- `db/db_test.go` `TestRolePrivileges`: `EXECUTE` on the two functions for `atlas_api` and nobody else; `UPDATE` on `wallets.version` for `atlas_api`. The worker freezes through `verify` alone.
- P2-1's **Do not** names a `version` column: this slice is the first that needs one, and adds it.
- `docs/runbooks/LEDGER_VARIANCE.md` (P1-3): how a frozen account is let go. The runbook ends with: find the cause; correct it by a journal or a repair; run `dbctl verify` until it is clean; then two people unfreeze the account through the API. Remove the SQL it gave for the last step.

**Tests first**

`internal/ledger` and `internal/wallet` (real database; every test that posts ends with `ledgertest.AssertConsistent`, except those that tamper):

1. `TestFreezeFollowsRolePurposeAndStepUp` — `operations` and `risk_analyst` with the purpose and the step-up; each of the other five workforce roles, each missing piece, a customer on their own wallet, and a merchant administrator: refused, and the wallet is active. PRD phase 10 test 11.
2. `TestFreezeWithACaseAddsTheReasonToIt` — one note by the actor holds the reason, and one of the system the version; version 2; status `frozen`; no case is opened. A resolved case and an unknown one are `ErrCase`, and the wallet is still active.
3. `TestFreezeWithoutACaseOpensOne` — one case of type `account_restriction_review`, priority `high`, whose reason is the request's. Frozen again: the same case with two notes more, the person's reason and the system's version, version still 2, a second `allowed` entry. Frozen again after that case was resolved: a new case. Eight goroutines at once: one case, version 2. A wallet that `verify` froze: a case is opened, the version stays 1. `TestAFreezeStatesTheVersionInItsCase` — a freeze, the same freeze again, and a freeze of a wallet that verification froze each add one note of the system with the wallet's identifier and its version, `2`, `2` and `1`.
4. `TestFrozenWalletFollowsTheMatrix` — one row for each of the nine attempts of the matrix that exist by now, with the outcome and code it states, on a wallet that holds `500000` and an active payout hold of `100000`. The deposit is applied through P5-3 and is in suspense afterwards. PRD phase 04 test 15. The other three rows belong to slices built later: *reverse* and *dispute* are P6-3 test 4, *close* is P6-5 test 3.
5. `TestFreezeRacesATransfer` — 100 rounds, a transfer and the freeze at a barrier: the transfer is there with both postings, or it was refused with `WALLET_FROZEN` and nothing was posted; after both have ended the wallet is frozen, and a second transfer is refused. No round deadlocks. ADV-WAL-006.
6. `TestFreezeBetweenHoldAndCapture` — the hold is placed, the wallet frozen, the hold committed and captured by the worker: posted, `held` is 0. The same with a hold committed before the freeze, and with a release of each. PRD phase 04 test 7.
7. `TestAStaleVersionCannotEndAFreeze` — frozen (2), unfrozen by two people (3), frozen again (4): a request that says 2 is `ErrVersionMismatch`. A request at 4 is approved; then a third person freezes the wallet again, and its version is 5: the execution ends `execution_failed`, `target_state_changed`, and the wallet is still frozen. The same with the second freeze before the decision: a yes is refused with `TargetChanged`, and after a rejection a request at 5 succeeds. The execution and the second freeze at a barrier, 50 rounds: whichever comes last decides, and when the freeze did, the wallet is frozen. PRD phase 04 test 11.
8. `TestUnfreezeIsRefused` — table: an active wallet (`TargetChanged`), a case that is resolved, a request already open, a closed wallet; at execution, a variance (`VarianceOpen`).
9. `TestAFreezeWithoutItsAuditEntryDoesNotHappen` — in a scratch database `INSERT` on `audit_entries` is taken from the API's role: the freeze fails, and the wallet is active, at version 1, with no case. PRD phase 10 test 14.
10. `TestTwoPeopleEndAFreeze` — O freezes and asks; O cannot decide; R decides; O executes: `active`, version 3, three notes of the system (frozen, end requested, no longer frozen), and a transfer goes through. R froze and R decides what O asked: allowed.
11. `TestAVarianceOutlivesTwoSignatures` — the account's balance is altered as the owner and `verify` freezes it. An unfreeze is asked for, approved and executed: `execution_failed`, `variance_open`, still frozen. The balance is repaired; before the next run the answer is the same; after a clean run a new request succeeds. The same for a variance on a journal that has a line on the account.
12. `TestStatusFunctionsRefuseWhatTheyMust` — a platform account is `AL001` and an unknown one `AL002`, for each function; as `atlas_worker` each is `42501`.

`cmd/api/internal/server`:

13. `TestOwnerSeesTheFreezeAndNotTheReason` — `getWallet` answers `frozen` and version 2; nothing the owner can read holds the reason, the case or who did it.
14. `TestUnfreezeRequestOverHTTP` — a merchant who sends `wallet.unfreeze` is refused; `payload` with `target_id`, or without `case_id`, is refused; the answer validates against `OperationsApproval` and not against `Approval`.
15. The conformance suite gains `freezeWallet` and the third request of `createApproval`.

**Steps**

1. Contract; permissions.
2. Migrations and `status.go`; tests 6, 11 (the ledger's half), 12.
3. `internal/wallet`, tests 1 to 11.
4. The edge, tests 13 to 15. The runbook.
5. `task test:db:repeat PKG=./internal/wallet RUN='TestFreezeRacesATransfer|TestFreezeWithoutACaseOpensOne' COUNT=20`.

**Accept** `task check`; `task test:db`; the repeat of step 5; `task db:drill`.

**Do not** add a freeze that ends by itself, a one-person unfreeze for emergencies, a partial restriction, a freeze of an organization or of a person, a bulk freeze, or a message to the owner. Do not store the status in the wallet's table.

**Commit** `wallet: freeze at once, unfreeze by two people`

---

## P6-5 · Wallet closing

**Goal** An owner closes an empty wallet, and it stays closed. A wallet with money, or with anything on its way, cannot be closed, whatever a page still shows.

**Needs** P6-0, P6-4.

**Read first** `sql.md` S-16…S-18; `http.md` §5; [P1-ledger.md](P1-ledger.md) §3 (locks); P6-4 above.

**Chosen by the plan: closing happens in the request.** The PRD's path says *closure-requests*, and its state `closing` allows for one that waits. Nothing here has to be waited for: either every condition holds under the lock or the answer says which does not. So the wallet goes from `active` to `closed`, and `closing` is never answered. Of the values of `WalletStatus`, `active`, `frozen` and `closed` are answered; `pending`, `restricted` and `closing` stay reserved.

**Contract first** One operation is added. `StepUpChallengeRequest.action` gains `wallet.close`. `Problem.code` gains `WALLET_NOT_EMPTY` (409) and `WALLET_HAS_PENDING_ACTIVITY` (409), with their rows in `ERROR_CATALOG.md`: *The wallet still holds money; move it first* and *Something is still on its way from this wallet, or a decision about it is open; try again when it has ended*. Neither is retryable as it stands.

```yaml
  /v1/wallets/{wallet_id}/closure-requests:
    parameters:
      - $ref: '#/components/parameters/WalletId'
    post:
      operationId: createWalletClosureRequest
      tags: [Wallets]
      summary: Close an empty wallet for good
      description: |
        Needs a fresh step-up. The wallet is closed when this is answered. It cannot be opened
        again, and an organization has one wallet for each currency, so it will not have another in
        this one. A closed wallet and its history stay readable. The request has no body.
      parameters:
        - $ref: '#/components/parameters/XAtlasCSRFToken'
        - $ref: '#/components/parameters/IdempotencyKey'
      responses:
        '201':
          description: The wallet, closed
          headers:
            Idempotency-Replayed: {$ref: '#/components/headers/IdempotencyReplayed'}
          content:
            application/json:
              schema: {$ref: '#/components/schemas/Wallet'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/StepUpRequired'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '409': {$ref: '#/components/responses/Conflict'}
        '423': {$ref: '#/components/responses/Locked'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}
```

**What blocks it**, in the order it is looked at:

| Blocker | Answer | Where |
|---|---|---|
| an open approval that names the wallet: a reversal on either side, an unfreeze | 409 `WALLET_HAS_PENDING_ACTIVITY` | `approval.OpenForWallet` |
| the wallet is frozen | 423 `WALLET_FROZEN` | `close_account`: `account_frozen` |
| an active hold | 409 `WALLET_HAS_PENDING_ACTIVITY` | `close_account`: `hold_active` |
| money | 409 `WALLET_NOT_EMPTY` | `close_account`: `balance_not_zero` |

A payout that is reserved, submitted or unknown has an active hold until its outcome is known (P4-4, P4-6), so the hold is the one place to look, and it is looked at under the lock that placing a hold takes. Whether the hold is committed makes no difference: `held_minor` counts both, and committing one changes no balance (P4-1). No query over payouts is needed, and one would be a second answer to the same question.

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_ledger_close.sql` | below |
| `db/migrations/NNNN_identity_wallet_close_permission.sql` | `wallet.close` for `customer_self`, `merchant_admin` |
| `internal/ledger/status.go` | exists; gains `Close`, below |
| `internal/wallet/close.go` | below |
| `internal/approval/platform.go` | exists; gains `OpenForWallet`, below |
| tests | below |

```sql
-- file: db/migrations/NNNN_ledger_close.sql
SET LOCAL ROLE atlas_ledger_owner;

-- Closes an owner's account for good. Its postings, holds and balance row stay
-- readable. Nothing may be on it or reserved on it, and both are read under
-- the lock every posting and every hold takes first, so neither can arrive
-- between the check and the change.
-- o_outcome: 'closed' | 'already_closed' | 'account_frozen' | 'hold_active' | 'balance_not_zero'.
CREATE FUNCTION atlas_ledger.close_account(p_account_id uuid, p_now timestamptz, OUT o_outcome text)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_balance atlas_ledger.balances%ROWTYPE;
    v_status  text;
    v_owner   uuid;
BEGIN
    IF p_now IS NULL THEN
        RAISE EXCEPTION 'ledger: malformed account request' USING ERRCODE = 'AL001';
    END IF;
    SELECT b.* INTO v_balance FROM atlas_ledger.balances b WHERE b.account_id = p_account_id FOR NO KEY UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'ledger: unknown account' USING ERRCODE = 'AL002';
    END IF;
    SELECT a.status, a.owner_id INTO v_status, v_owner
      FROM atlas_ledger.accounts a
     WHERE a.account_id = p_account_id;
    IF v_owner IS NULL THEN
        RAISE EXCEPTION 'ledger: a platform account cannot be closed' USING ERRCODE = 'AL001';
    END IF;

    IF v_status = 'closed' THEN
        o_outcome := 'already_closed';
    ELSIF v_status = 'frozen' THEN
        o_outcome := 'account_frozen';
    ELSIF v_balance.held_minor <> 0 THEN
        o_outcome := 'hold_active';
    ELSIF v_balance.balance_minor <> 0 THEN
        o_outcome := 'balance_not_zero';
    ELSE
        UPDATE atlas_ledger.accounts a
           SET status = 'closed', closed_at = p_now
         WHERE a.account_id = p_account_id;
        o_outcome := 'closed';
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION atlas_ledger.close_account FROM PUBLIC;
GRANT EXECUTE ON FUNCTION atlas_ledger.close_account TO atlas_api;

RESET ROLE;
```

```go
// file: internal/ledger/status.go, added

var (
	// ErrAccountFrozen reports an account that has to be let go first.
	ErrAccountFrozen = errors.New("ledger: account frozen")
	// ErrHoldActive reports an account with money reserved on it.
	ErrHoldActive = errors.New("ledger: account has an active hold")
	// ErrBalanceNotZero reports an account that still has a balance.
	ErrBalanceNotZero = errors.New("ledger: account balance not zero")
)

const closeAccount = `SELECT o_outcome FROM atlas_ledger.close_account($1, $2)`

// Close closes an owner's empty account for good and reports whether it
// changed anything. Nothing can post to it afterwards, a reversal included.
func Close(ctx context.Context, tx pgx.Tx, account AccountID, at time.Time) (bool, error) {
	var outcome string
	if err := tx.QueryRow(ctx, closeAccount, account, at).Scan(&outcome); err != nil {
		return false, fmt.Errorf("close account: %w", err)
	}
	switch outcome {
	case "closed":
		return true, nil
	case "already_closed":
		return false, nil
	case "account_frozen":
		return false, ErrAccountFrozen
	case "hold_active":
		return false, ErrHoldActive
	case "balance_not_zero":
		return false, ErrBalanceNotZero
	}
	return false, fmt.Errorf("close account: unexpected outcome %q", outcome)
}
```

```go
// file: internal/approval/platform.go, added

const openForWallet = `
	SELECT EXISTS (
		SELECT 1
		FROM atlas_approval.approvals
		WHERE scope = 'platform' AND status IN ('pending', 'approved') AND expires_at > $2
			AND $1 = ANY (wallet_ids))`

// OpenForWallet reports whether a request that would change this wallet's
// money or state waits to be decided or executed. It does not authorize.
func OpenForWallet(ctx context.Context, db pg.DB, wallet [16]byte, at time.Time) (bool, error) {
	var open bool
	if err := db.QueryRow(ctx, openForWallet, wallet, at).Scan(&open); err != nil {
		return false, fmt.Errorf("select open approvals of a wallet: %w", err)
	}
	return open, nil
}
```

The query reads the partial index of open platform approvals (P6-0), which holds what the workforce has in hand: tens of rows.

```go
// file: internal/wallet/close.go

var (
	// ErrFrozen reports a wallet that cannot be closed because it is frozen.
	ErrFrozen = errors.New("wallet: frozen")
	// ErrNotEmpty reports a wallet that still holds money.
	ErrNotEmpty = errors.New("wallet: not empty")
	// ErrPendingActivity reports money on its way out, or an open decision.
	ErrPendingActivity = errors.New("wallet: pending activity")
)

// Close closes an empty wallet for its owner, for good. Asked again it
// answers the same and changes nothing.
func (s *Service) Close(ctx context.Context, tx pgx.Tx, actor identity.Actor, walletID ID) (View, error) {
	w, allowed, err := s.lock(ctx, tx, actor, identity.WalletClose, walletID)
	if err != nil {
		return View{}, err
	}
	at := s.now()
	open, err := approval.OpenForWallet(ctx, tx, w.ID.Bytes(), at)
	if err != nil {
		return View{}, err
	}
	if open {
		return View{}, allowed.Refuse(ErrPendingActivity)
	}
	changed, err := ledger.Close(ctx, tx, w.Account, at)
	switch {
	case errors.Is(err, ledger.ErrAccountFrozen):
		return View{}, allowed.Refuse(ErrFrozen)
	case errors.Is(err, ledger.ErrHoldActive):
		return View{}, allowed.Refuse(ErrPendingActivity)
	case errors.Is(err, ledger.ErrBalanceNotZero):
		return View{}, allowed.Refuse(ErrNotEmpty)
	case err != nil:
		return View{}, err
	}
	if changed {
		if w.Version, err = raiseVersion(ctx, tx, w.ID); err != nil {
			return View{}, err
		}
	}
	v, err := withBalance(ctx, tx, w)
	if err != nil {
		return View{}, err
	}
	return v, allowed.Audit(ctx, tx, at)
}
```

**What happens afterwards.** A transfer to the wallet is refused like one to a frozen wallet, and the confirmation of P3-0 no longer finds it able to receive. A deposit for its funding instruction goes to suspense (P5-3). A reversal of one of its old transfers is refused when it is asked for. A reversal request that arrives in the instant between the look at the approvals and the closing is not lost: its execution ends as `execution_failed`, `account_closed`. The approvals are looked at first so that this is rare, and no lock is spent on making it impossible.

**Modify**

- `internal/ledger`: `Balance` gains `ClosedAt time.Time`, zero while the account is open, which `Balances` reads from `accounts.closed_at`.
- `cmd/api/internal/server/wallets.go`: `walletResponse` gains `ClosedAt time.Time` as `closed_at,omitzero`, which the contract's `Wallet` has had since P2-1. The handler `createWalletClosureRequest` refuses a body with `noBody`, runs through `a.command` with an empty raw body, and answers 201.
- `errors.go`: `wallet.ErrFrozen` → 423 `WALLET_FROZEN`; `wallet.ErrNotEmpty` → 409 `WALLET_NOT_EMPTY`; `wallet.ErrPendingActivity` → 409 `WALLET_HAS_PENDING_ACTIVITY`. None is retryable.
- `internal/identity`: `WalletClose: {kinds: customer and merchant, scope: scopeTenant, stepUp: StepUpCloseWallet}` with the step-up `wallet.close`, which `Known()` accepts.
- `db/db_test.go` `TestRolePrivileges`: `EXECUTE` on `close_account` for `atlas_api` only.
- `routes.go`: one line, `a.session`.

**Tests first**

`internal/wallet` (real database):

1. `TestAnEmptyWalletIsClosed` — never used, and used and emptied: `closed`, `closed_at` is the clock's time, version 2, one `allowed` entry. Closed again with another key: the same answer, version 2.
2. `TestClosingNeedsZero` — a balance of `1` is `ErrNotEmpty`; nothing changes. After it is sent on, the wallet closes, and `ledgertest.AssertConsistent` holds: its postings still prove its balance.
3. `TestPendingActivityBlocksClosing` — table: a payout reserved, submitted, and unknown, each for the whole balance; an open reversal request with the wallet on either side; a frozen wallet; a frozen wallet with an unfreeze request. Each has the answer of the table above. After the payout fails and the money is sent on, it closes; after the request is rejected, or expires, it closes. PRD phase 04 test 8.
4. `TestClosingRacesANewHold` — 100 rounds. The wallet is empty; a deposit of `100`, a hold of `100` as soon as the money is there, and the closing run at once. Afterwards the account is closed with a balance and a held amount of zero, or it is open with what the others did; no hold is active on a closed account. The same with an incoming transfer in place of the deposit. ADV-WAL-010.
5. `TestClosedIsFinal` — a transfer in, a transfer out, a payout, a freeze, an unfreeze as the ledger's function, a hold and a reversal of an old transfer: each has its documented refusal; a deposit is in suspense; `Open` for the same organization and currency returns the closed wallet and opens nothing.
6. `TestAClosedWalletStaysReadable` — `Get`, `List`, `History` and the transfers of the wallet answer as before the closing.
7. `TestClosingFollowsTheRole` — `customer_self` and `merchant_admin` with the step-up; without it `step_up_required`; `merchant_operator`, `merchant_viewer` and every workforce role are refused; another organization's wallet looks like one that does not exist.

`cmd/api/internal/server`:

8. `TestClosingTakesNoBody` — `{}` is 400. The conformance suite gains the operation with each of its codes and the case of `TestOthersResourcesLookLikeMissingOnes`.

**Steps**

1. Contract; permission; step-up.
2. The migration and `ledger.Close`; tests 2 and 4 at the ledger.
3. `OpenForWallet`, `Service.Close`, tests 1 to 7.
4. The edge, test 8.
5. `task test:db:repeat PKG=./internal/wallet RUN=TestClosingRacesANewHold COUNT=20`.

**Accept** `task check`; `task test:db`; the repeat of step 5; `task db:drill`.

**Do not** sweep a remaining balance anywhere, add a way to open a closed wallet, a closing by the workforce, a waiting period, a `closing` state, or a reason. Do not close an organization.

**Commit** `wallet: close an empty wallet for good`

---

## P6-6 · Statements

**Goal** The owner of a wallet asks for a period and gets what moved in it as PDF, CSV and JSON. The three agree with the ledger and with each other to the last minor unit, or nothing is issued.

**Needs** P2-1, P3-3 (`ledger.Entry`, `transfer.Descriptions`), P4-4 (payouts), P5-0 (`internal/platform/objects`), P6-2 (`subjects.go`), P6-5 (test 14), R2-8 (the worker).

**Read first** `go.md` G-5, G-14…G-30, G-37; `http.md` H-5, H-6, H-9, §5, §6, §8; `sql.md` §1, §3; [P5-0](P5-settlement.md); [P3-3](P3-transfers.md); `DECISIONS.md` 5.1 to 5.6.

**The PDF library is `codeberg.org/go-pdf/fpdf` v0.12.0.** The standard library writes no PDF (G-5). Checked on 2026-12-25 at each project's own repository and at the module proxy:

| | `codeberg.org/go-pdf/fpdf` | `github.com/go-pdf/fpdf` | `github.com/signintech/gopdf` |
|---|---|---|---|
| Latest | v0.12.0, 2026-05-18; last commit 2026-09-14 | v0.9.0, 2023: the old address of the same project | v0.40.0, 2026-12-19 |
| Licence, cgo | MIT, none | MIT, none | MIT, none |
| For us | tables, page breaks, repeated headers, UTF-8 fonts from memory, fixed dates | superseded | places text only: page breaks and headers are ours to write |

Pin the version exactly. The proxy also lists a v1.4.3 of the first that its authors have retracted. It brings `boombuler/barcode`, `phpdave11/gofpdi`, `ruudk/golang-pdf417`, `golang.org/x/image` and `pkg/errors` into `go.sum`; no code of ours calls them. If the library cannot be used, the fallback is `signintech/gopdf` v0.40.0 behind the same `renderPDF`.

**The font is DejaVu Sans Condensed.** PDF's built-in fonts have no ẹ, ọ, ṣ or ₦, and neither have the Go fonts. The file `DejaVuSansCondensed.ttf` (680,264 bytes) is in the library's own module under `font/`. Its licence (Bitstream Vera and Arev) allows it to be shipped inside a larger program with its notices, under its own name while it is unchanged. Copy the file and its licence text to `internal/statement/font/`. An embedded subset goes into each PDF.

**Contract first** Move `createStatement`, `listStatements`, `getStatement`, the parameter `StatementId` and the schema `StatementId` out of `openapi.planned.yaml`. `Statement` moves **changed**, as §2 says. `createStatementDownload` is new. `Problem.code` gains `REPORT_NOT_READY` and `EXPORT_EXPIRED`, which the error catalogue has, and `STATEMENT_FAILED` (409, not retryable), whose row in `ERROR_CATALOG.md` is *The statement could not be made; ask for a new one*. In the catalogue the text of `EXPORT_EXPIRED` becomes *The files have been removed; ask for a new statement*. `SubjectReference.type` gains `statement`: a value more in an enumeration is allowed.

```yaml
  /v1/statements:
    post:
      operationId: createStatement
      tags: [Reporting]
      summary: Ask for a statement of one wallet
      description: |
        The period is whole days in `timezone`, the first and the last included: at most 366 days,
        ending no later than today there. An entry belongs to the day it took effect. A statement
        is true for the moment in `cutoff_at` and never changes afterwards. An organization may
        have ten in the making; an eleventh is answered 429.
      parameters:
        - $ref: '#/components/parameters/XAtlasCSRFToken'
        - $ref: '#/components/parameters/IdempotencyKey'
      requestBody:
        required: true
        content:
          application/json:
            schema:
              type: object
              additionalProperties: false
              required: [wallet_id, period_start, period_end, formats]
              properties:
                wallet_id: {$ref: '#/components/schemas/WalletId'}
                period_start: {type: string, format: date}
                period_end: {type: string, format: date}
                timezone:
                  description: A name of the IANA time zone database.
                  type: string
                  default: Africa/Lagos
                  minLength: 1
                  maxLength: 64
                formats:
                  type: array
                  minItems: 1
                  maxItems: 3
                  uniqueItems: true
                  items: {$ref: '#/components/schemas/StatementFormat'}
      responses:
        '202':
          description: The statement will be made
          headers:
            Location: {$ref: '#/components/headers/Location'}
            Idempotency-Replayed: {$ref: '#/components/headers/IdempotencyReplayed'}
          content:
            application/json:
              schema: {$ref: '#/components/schemas/Statement'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '409': {$ref: '#/components/responses/Conflict'}
        '413': {$ref: '#/components/responses/RequestTooLarge'}
        '415': {$ref: '#/components/responses/UnsupportedMediaType'}
        '422': {$ref: '#/components/responses/ValidationFailed'}
        '429': {$ref: '#/components/responses/RateLimited'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}
    get:
      operationId: listStatements
      tags: [Reporting]
      summary: The organization's statements, newest first
      parameters:
        - $ref: '#/components/parameters/PageSize'
        - $ref: '#/components/parameters/Cursor'
      responses:
        '200':
          description: One page of statements
          headers:
            Cache-Control: {$ref: '#/components/headers/CacheControl'}
          content:
            application/json:
              schema:
                type: object
                additionalProperties: false
                required: [data, page]
                properties:
                  data: {type: array, items: {$ref: '#/components/schemas/Statement'}}
                  page: {$ref: '#/components/schemas/PageInfo'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}

  /v1/statements/{statement_id}:
    parameters:
      - $ref: '#/components/parameters/StatementId'
    get:
      operationId: getStatement
      tags: [Reporting]
      summary: One statement and how far it has come
      responses:
        '200':
          description: The statement. Its files come from `createStatementDownload`.
          headers:
            Cache-Control: {$ref: '#/components/headers/CacheControl'}
          content:
            application/json:
              schema: {$ref: '#/components/schemas/Statement'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}

  /v1/statements/{statement_id}/downloads:
    parameters:
      - $ref: '#/components/parameters/StatementId'
    post:
      operationId: createStatementDownload
      tags: [Reporting]
      summary: Download one file of a statement
      description: |
        Whether the caller may read the statement is decided now, for every download, and recorded.
        The answer is the file. There is no address that works later or for anybody else. The
        operation takes no `Idempotency-Key`: repeating it is harmless, and an answer is never
        stored. A file that breaks off, or whose SHA-256 is not the one in `artifacts`, is not the
        statement: download it again.
      parameters:
        - $ref: '#/components/parameters/XAtlasCSRFToken'
      requestBody:
        required: true
        content:
          application/json:
            schema:
              type: object
              additionalProperties: false
              required: [format]
              properties:
                format: {$ref: '#/components/schemas/StatementFormat'}
      responses:
        '200':
          description: The file
          headers:
            Cache-Control: {$ref: '#/components/headers/CacheControl'}
            Content-Disposition:
              schema: {type: string}
              example: attachment; filename="stm_01j9z3k4m5n6p7q8r9s0t1v2w3.pdf"
            Repr-Digest:
              description: The file's SHA-256 as RFC 9530 writes it.
              schema: {type: string, pattern: '^sha-256=:[A-Za-z0-9+/]{43}=:$'}
          content:
            application/pdf:
              schema: {type: string, contentMediaType: application/pdf}
            text/csv:
              schema: {type: string}
            application/json:
              schema: {$ref: '#/components/schemas/StatementDocument'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '409': {$ref: '#/components/responses/Conflict'}
        '410':
          description: The files have been removed
          content:
            application/problem+json:
              schema: {$ref: '#/components/schemas/Problem'}
        '413': {$ref: '#/components/responses/RequestTooLarge'}
        '415': {$ref: '#/components/responses/UnsupportedMediaType'}
        '422': {$ref: '#/components/responses/ValidationFailed'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}
```

```yaml
    # under components.schemas
    StatementFormat: {type: string, enum: [pdf, csv, json]}
    Statement:
      type: object
      additionalProperties: false
      required: [id, wallet_id, period_start, period_end, timezone, status, formats, created_at]
      properties:
        id: {$ref: '#/components/schemas/StatementId'}
        wallet_id: {$ref: '#/components/schemas/WalletId'}
        period_start: {type: string, format: date}
        period_end: {type: string, format: date}
        timezone: {type: string}
        status:
          description: |
            `failed` is final; `failure_category` says why. `expired`: the files have been removed,
            30 days after the statement was ready.
          type: string
          enum: [queued, generating, ready, failed, expired]
        failure_category:
          description: |
            Present when `status` is `failed`. `inconsistent`: the figures did not agree, so
            nothing was issued. `too_long`: more than 20,000 entries; ask for a shorter period.
          type: string
          enum: [inconsistent, too_long, not_finished]
        formats:
          type: array
          items: {$ref: '#/components/schemas/StatementFormat'}
        cutoff_at:
          description: What the statement is true for. Absent until it is being made.
          type: string
          format: date-time
        opening_balance: {$ref: '#/components/schemas/Money'}
        closing_balance: {$ref: '#/components/schemas/Money'}
        held_at_cutoff:
          description: Reserved at `cutoff_at`, and still part of the wallet's balance then.
          allOf: [{$ref: '#/components/schemas/Money'}]
        artifacts:
          description: One for each format, once the statement is ready.
          type: array
          items:
            type: object
            additionalProperties: false
            required: [format, sha256, bytes]
            properties:
              format: {$ref: '#/components/schemas/StatementFormat'}
              sha256: {type: string, pattern: '^[a-f0-9]{64}$'}
              bytes: {type: integer, format: int64, minimum: 1}
        created_at: {type: string, format: date-time}
        ready_at: {type: string, format: date-time}
        expires_at: {type: string, format: date-time}
    StatementDocument:
      description: The JSON form of a statement. The PDF and the CSV say the same.
      type: object
      additionalProperties: false
      required: [content_version, statement_id, wallet_id, currency, period_start, period_end, timezone, from, to,
        cutoff, opening_balance, total_credits, total_debits, closing_balance, held_at_cutoff, lines]
      properties:
        content_version: {description: The rules it was rendered by., type: integer, minimum: 1}
        statement_id: {$ref: '#/components/schemas/StatementId'}
        wallet_id: {$ref: '#/components/schemas/WalletId'}
        currency: {$ref: '#/components/schemas/Currency'}
        period_start: {type: string, format: date}
        period_end: {type: string, format: date}
        timezone: {type: string}
        from: {description: The first instant of the period., type: string, format: date-time}
        to: {description: The first instant after the period., type: string, format: date-time}
        cutoff:
          type: object
          additionalProperties: false
          required: [sequence, at]
          properties:
            sequence:
              description: The wallet's last entry the statement knows of.
              type: string
              pattern: '^(0|[1-9][0-9]{0,18})$'
            at: {type: string, format: date-time}
        opening_balance: {$ref: '#/components/schemas/Money'}
        total_credits: {$ref: '#/components/schemas/Money'}
        total_debits: {$ref: '#/components/schemas/Money'}
        closing_balance: {$ref: '#/components/schemas/Money'}
        held_at_cutoff: {$ref: '#/components/schemas/Money'}
        lines:
          type: array
          maxItems: 20000
          items:
            type: object
            additionalProperties: false
            required: [number, entry_id, type, effective_at, posted_at, direction, amount, balance]
            properties:
              number: {type: integer, minimum: 1}
              entry_id: {$ref: '#/components/schemas/OpaqueId'}
              type: {description: The kind of entry in the ledger., type: string, maxLength: 64}
              reference:
                description: The transfer or the payout that caused the entry.
                allOf: [{$ref: '#/components/schemas/OpaqueId'}]
              reverses:
                description: The entry this one undoes.
                allOf: [{$ref: '#/components/schemas/OpaqueId'}]
              effective_at: {type: string, format: date-time}
              posted_at: {type: string, format: date-time}
              description: {type: string}
              counterparty: {description: For a payout. The account number is masked., type: string}
              direction: {type: string, enum: [in, out]}
              amount: {$ref: '#/components/schemas/Money'}
              fee:
                description: The part of `amount` that is Atlas's fee.
                allOf: [{$ref: '#/components/schemas/Money'}]
              balance: {$ref: '#/components/schemas/Money'}
```

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_statements.sql` | below |
| `db/migrations/NNNN_identity_statement_permissions.sql` | the four permissions of §2 with their role rows, in the form of P3's `NNNN_identity_transfer_resolve_permission.sql` |
| `internal/statement/statement.go`, `period.go`, `document.go`, `render.go`, `pdf.go`, `generate.go`, `sweep.go`, `read.go`, `scan.go` | below |
| `internal/statement/font/DejaVuSansCondensed.ttf`, `font/LICENSE` | copied from the module, unchanged |
| `internal/ledger/extract.go` | below |
| `internal/payout/note.go` | below |
| `cmd/api/internal/server/statements.go`, `downloads.go` | below |
| tests | below |

```sql
-- file: db/migrations/NNNN_statements.sql
CREATE SCHEMA atlas_statement AUTHORIZATION atlas_migration;
REVOKE ALL ON SCHEMA atlas_statement FROM PUBLIC;
GRANT USAGE ON SCHEMA atlas_statement TO atlas_api, atlas_worker, atlas_reporting_read;

CREATE TABLE atlas_statement.statements (
    statement_id    uuid        NOT NULL,
    owner_id        uuid        NOT NULL,  -- the organization that owns the wallet
    wallet_id       uuid        NOT NULL,
    currency        text        NOT NULL,
    period_start    date        NOT NULL,  -- the first day, in time_zone
    period_end      date        NOT NULL,  -- the last day, included
    time_zone       text        NOT NULL,  -- an IANA name
    from_at         timestamptz NOT NULL,  -- the same period as instants, fixed when it was asked for:
    to_at           timestamptz NOT NULL,  -- a later change of the zone's rules moves nothing
    formats         text[]      NOT NULL,
    status          text        NOT NULL,
    content_version integer     NOT NULL,  -- the rendering rules in force
    cutoff_seq      bigint,                -- the account's last posting when generation began
    cutoff_at       timestamptz,
    held_minor      bigint,                -- held at the cutoff
    opening_minor   bigint,
    closing_minor   bigint,
    line_count      integer,
    failure_code    text,
    created_by      uuid        NOT NULL,
    created_at      timestamptz NOT NULL,
    ready_at        timestamptz,
    expires_at      timestamptz,
    CONSTRAINT statements_pkey PRIMARY KEY (statement_id),
    CONSTRAINT statements_wallet_id_fkey FOREIGN KEY (wallet_id) REFERENCES atlas_wallet.wallets (wallet_id),
    CONSTRAINT statements_currency_check CHECK (currency ~ '^[A-Z]{3}$'),
    CONSTRAINT statements_period_check CHECK (period_start <= period_end AND from_at < to_at),
    CONSTRAINT statements_time_zone_check CHECK (char_length(time_zone) BETWEEN 1 AND 64),
    CONSTRAINT statements_formats_check CHECK (
        cardinality(formats) BETWEEN 1 AND 3 AND formats <@ ARRAY['pdf', 'csv', 'json']),
    CONSTRAINT statements_status_check CHECK (status IN ('queued', 'generating', 'ready', 'failed', 'expired')),
    CONSTRAINT statements_failure_code_check CHECK (
        (status = 'failed') = (failure_code IS NOT NULL)
        AND failure_code IN ('inconsistent', 'too_long', 'not_finished')),
    -- The cutoff is one fact in three columns.
    CONSTRAINT statements_cutoff_check CHECK (
        num_nulls(cutoff_seq, cutoff_at, held_minor) IN (0, 3)
        AND (status NOT IN ('generating', 'ready', 'expired') OR cutoff_seq IS NOT NULL)),
    -- What a finished statement says is there, whole, exactly when it is finished.
    CONSTRAINT statements_result_check CHECK (
        num_nulls(opening_minor, closing_minor, line_count, ready_at)
        = CASE WHEN status IN ('ready', 'expired') THEN 0 ELSE 4 END),
    -- When its files go. A failed one has a time only while files of it may exist.
    CONSTRAINT statements_expires_at_check CHECK (
        status = 'failed' OR (expires_at IS NOT NULL) = (status IN ('ready', 'expired'))),
    CONSTRAINT statements_amounts_check CHECK (held_minor >= 0 AND opening_minor >= 0 AND closing_minor >= 0)
);
-- An organization's statements, newest first (listStatements).
CREATE INDEX statements_owner_id_statement_id_idx ON atlas_statement.statements (owner_id, statement_id);
-- The foreign key.
CREATE INDEX statements_wallet_id_idx ON atlas_statement.statements (wallet_id);
-- How many an organization has in the making (createStatement).
CREATE INDEX statements_unfinished_owner_id_idx ON atlas_statement.statements (owner_id)
    WHERE status IN ('queued', 'generating');
-- Those whose generation never ended, oldest first (the sweep).
CREATE INDEX statements_unfinished_created_at_idx ON atlas_statement.statements (created_at)
    WHERE status IN ('queued', 'generating');
-- Those whose files are due for removal, soonest first (the sweep).
CREATE INDEX statements_expires_at_idx ON atlas_statement.statements (expires_at)
    WHERE status IN ('ready', 'failed') AND expires_at IS NOT NULL;

-- One file of a statement. The row is made when generation begins, so that
-- every later run writes the same object; the digest is added when all files are
-- stored. The row stays when the file is removed: it says what was issued.
CREATE TABLE atlas_statement.artifacts (
    statement_id   uuid   NOT NULL,
    format         text   NOT NULL,
    object_id      uuid   NOT NULL,  -- in the statements bucket
    content_sha256 bytea,
    size_bytes     bigint,
    CONSTRAINT artifacts_pkey PRIMARY KEY (statement_id, format),
    CONSTRAINT artifacts_statement_id_fkey FOREIGN KEY (statement_id) REFERENCES atlas_statement.statements (statement_id),
    CONSTRAINT artifacts_format_check CHECK (format IN ('pdf', 'csv', 'json')),
    CONSTRAINT artifacts_content_sha256_check CHECK (octet_length(content_sha256) = 32),
    CONSTRAINT artifacts_size_bytes_check CHECK (size_bytes > 0),
    CONSTRAINT artifacts_stored_check CHECK ((content_sha256 IS NULL) = (size_bytes IS NULL))
);

-- The API asks for statements and reads them; it can never say that one is ready.
GRANT SELECT, INSERT ON atlas_statement.statements TO atlas_api;
GRANT SELECT ON atlas_statement.artifacts TO atlas_api;
-- The worker makes them; it can change how far one has come, never what was asked for.
GRANT SELECT, UPDATE (status, cutoff_seq, cutoff_at, held_minor, opening_minor, closing_minor,
                      line_count, failure_code, ready_at, expires_at)
    ON atlas_statement.statements TO atlas_worker;
GRANT SELECT, INSERT, UPDATE (content_sha256, size_bytes) ON atlas_statement.artifacts TO atlas_worker;
GRANT SELECT ON atlas_statement.statements, atlas_statement.artifacts TO atlas_reporting_read;
```

`from_at` and `to_at` are stored because the rules of a time zone change. A statement asked for in March and rendered again in April covers the same instants. The two partial indexes on unfinished statements stay tiny; everything finished leaves them.

```go
// file: internal/statement/statement.go

// Package statement makes account statements: what moved on a wallet in a
// period, taken from the ledger, in formats that agree with each other.
package statement

type kind struct{}

func (kind) Prefix() string { return "stm" }

// ID identifies a statement.
type ID = id.ID[kind]

// Format is a form a statement is produced in.
type Format string

const (
	PDF  Format = "pdf"
	CSV  Format = "csv"
	JSON Format = "json"
)

// Known reports whether f is a format a statement can be produced in.
func (f Format) Known() bool { return f == PDF || f == CSV || f == JSON }

// Status says how far a statement has come.
type Status string

const (
	Queued     Status = "queued"     // asked for
	Generating Status = "generating" // its cutoff is fixed; the files are being made
	Ready      Status = "ready"      // every file is stored and its digest recorded
	Failed     Status = "failed"     // it will not be made; Failure says why
	Expired    Status = "expired"    // its files have been removed
)

// Why a statement failed.
const (
	FailureInconsistent = "inconsistent" // the figures did not agree, so nothing was issued
	FailureTooLong      = "too_long"     // more lines than one statement may have
	FailureNotFinished  = "not_finished" // generation did not end in time
)

const (
	contentVersion = 1     // the rendering rules; raised when a rule changes
	maxUnfinished  = 10    // statements one organization may have in the making
	maxLines       = 20000 // lines in one statement
	keptFor        = 30 * 24 * time.Hour
	generationTime = time.Hour // after which an unfinished statement has failed
)

// TopicGenerate is the outbox topic that asks the worker to make a statement.
const TopicGenerate = "statement.generate"

var (
	// ErrPeriod reports a period that is empty, too long or not over yet.
	ErrPeriod = errors.New("statement: invalid period")
	// ErrTimeZone reports a time zone that is not in the IANA database.
	ErrTimeZone = errors.New("statement: unknown time zone")
	// ErrFormat reports a format the statement was not asked for in.
	ErrFormat = errors.New("statement: format not produced")
	// ErrTooMany reports an organization with too many statements in the making.
	ErrTooMany = errors.New("statement: too many unfinished statements")
	// ErrNotReady reports a statement whose files are not made yet.
	ErrNotReady = errors.New("statement: not ready")
	// ErrFailed reports a statement that will never be ready.
	ErrFailed = errors.New("statement: generation failed")
	// ErrExpired reports a statement whose files have been removed.
	ErrExpired = errors.New("statement: expired")
)

// Statement is one request for a statement and what became of it.
type Statement struct {
	ID        ID
	Owner     identity.TenantID
	Wallet    wallet.ID
	Currency  money.Currency
	Period    Period
	Formats   []Format
	Status    Status
	Failure   string       // empty unless Status is Failed
	Cutoff    Cutoff       // zero until generation begins
	Held      money.Amount // at the cutoff
	Opening   money.Amount // of the period; meaningful once Ready
	Closing   money.Amount
	Artifacts []Artifact // empty until Ready
	CreatedAt time.Time
	ReadyAt   time.Time // zero until Ready
	ExpiresAt time.Time // zero until Ready
}

// Cutoff is the moment a statement is true for: only the first Seq postings
// of the account exist as far as the statement is concerned.
type Cutoff struct {
	Seq int64
	At  time.Time
}

// Artifact is one stored file of a statement.
type Artifact struct {
	Format Format
	SHA256 [32]byte
	Size   int64
}

// Service holds what the use cases of the API depend on.
type Service struct {
	now   func() time.Time
	authz *identity.Authorizer
}

// New returns a Service.
func New(now func() time.Time, authz *identity.Authorizer) *Service {
	return &Service{now: now, authz: authz}
}

// Create is the input to Service.Create.
type Create struct {
	Wallet     wallet.ID
	Start, End string // dates, both included, as YYYY-MM-DD
	TimeZone   string // an IANA name
	Formats    []Format
}

const countUnfinished = `
	SELECT count(*) FROM atlas_statement.statements
	WHERE owner_id = $1 AND status IN ('queued', 'generating')`

const insertStatement = `
	INSERT INTO atlas_statement.statements
	    (statement_id, owner_id, wallet_id, currency, period_start, period_end, time_zone,
	     from_at, to_at, formats, status, content_version, created_by, created_at)
	VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, 'queued', $11, $12, $13)`

// Create asks for a statement. The worker makes it.
func (s *Service) Create(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd Create) (Statement, error) {
	at := s.now()
	w, err := wallet.Find(ctx, tx, cmd.Wallet)
	if errors.Is(err, wallet.ErrNotFound) {
		return Statement{}, s.authz.Missing(ctx, tx, actor, identity.StatementCreate,
			identity.Resource{Type: "wallet", ID: cmd.Wallet.Bytes()})
	}
	if err != nil {
		return Statement{}, err
	}
	allowed, err := s.authz.Require(ctx, tx, actor, identity.StatementCreate, w.Resource())
	if err != nil {
		return Statement{}, err
	}
	period, err := NewPeriod(cmd.Start, cmd.End, cmd.TimeZone, at)
	if err != nil {
		return Statement{}, allowed.Refuse(err)
	}
	var unfinished int
	if err := tx.QueryRow(ctx, countUnfinished, w.Owner).Scan(&unfinished); err != nil {
		return Statement{}, fmt.Errorf("count unfinished statements: %w", err)
	}
	if unfinished >= maxUnfinished {
		return Statement{}, allowed.Refuse(ErrTooMany)
	}

	st := Statement{
		ID: id.New[kind](), Owner: w.Owner, Wallet: w.ID, Currency: w.Currency, Period: period,
		Formats: slices.Sorted(slices.Values(cmd.Formats)), Status: Queued, CreatedAt: at,
	}
	formats := make([]string, len(st.Formats))
	for i, f := range st.Formats {
		formats[i] = string(f)
	}
	_, err = tx.Exec(ctx, insertStatement, st.ID, st.Owner, st.Wallet, st.Currency,
		period.Start, period.End, period.TimeZone, period.From, period.To, formats, contentVersion, actor.PrincipalID, at)
	if err != nil {
		return Statement{}, fmt.Errorf("insert statement: %w", err)
	}
	if err := allowed.Audit(ctx, tx, at); err != nil {
		return Statement{}, err
	}
	payload, err := json.Marshal(generate{Statement: st.ID})
	if err != nil {
		return Statement{}, fmt.Errorf("encode %s: %w", TopicGenerate, err)
	}
	if err := outbox.Add(ctx, tx, id.New[kind]().Bytes(), TopicGenerate, payload, at); err != nil {
		return Statement{}, err
	}
	return st, nil
}

// generate is the payload of TopicGenerate.
type generate struct {
	Statement ID `json:"statement_id"`
}
```

The count of unfinished statements is not under a lock: two requests at one moment can make eleven. The limit protects the worker, and eleven do it no harm.

```go
// file: internal/statement/period.go

const maxDays = 366

// Period is a run of whole days in one time zone.
type Period struct {
	Start, End string    // the first and the last day, as YYYY-MM-DD
	TimeZone   string    // an IANA name
	From, To   time.Time // the same period as instants: From is in it, To is not
}

// NewPeriod reads the period from start to end, both days included, as days
// of zone. It may not end after the day that now falls on there.
func NewPeriod(start, end, zone string, now time.Time) (Period, error) {
	// LoadLocation takes "" for UTC and "Local" for the machine's own zone.
	if zone == "" || strings.EqualFold(zone, "local") {
		return Period{}, ErrTimeZone
	}
	loc, err := time.LoadLocation(zone)
	if err != nil {
		return Period{}, ErrTimeZone
	}
	first, err := time.Parse(time.DateOnly, start)
	if err != nil {
		return Period{}, ErrPeriod
	}
	last, err := time.Parse(time.DateOnly, end)
	if err != nil {
		return Period{}, ErrPeriod
	}
	if first.Year() < 1970 || last.Before(first) || !last.Before(first.AddDate(0, 0, maxDays)) || end > now.In(loc).Format(time.DateOnly) {
		return Period{}, ErrPeriod
	}
	p := Period{
		Start: start, End: end, TimeZone: zone,
		From: startOfDay(first, loc), To: startOfDay(last.AddDate(0, 0, 1), loc),
	}
	if !p.From.Before(p.To) {
		return Period{}, ErrPeriod // a day the zone skipped when it changed sides of the date line
	}
	return p, nil
}

// startOfDay returns the first instant of a calendar day in loc; day holds the
// date as midnight UTC. time.Date alone does not answer this: where the clocks
// change at midnight, 00:00 happens twice or not at all, and it may return
// either side.
func startOfDay(day time.Time, loc *time.Location) time.Time {
	var first time.Time
	for _, near := range []time.Time{day.Add(-36 * time.Hour), day.Add(36 * time.Hour)} {
		_, offset := near.In(loc).Zone()
		at := day.Add(-time.Duration(offset) * time.Second).In(loc)
		if at.Format(time.DateTime) == day.Format(time.DateTime) && (first.IsZero() || at.Before(first)) {
			first = at
		}
	}
	if first.IsZero() { // no midnight: the day begins when the clocks change
		first, _ = time.Date(day.Year(), day.Month(), day.Day(), 12, 0, 0, 0, loc).ZoneBounds()
	}
	return first.UTC()
}
```

`time.Date` with an hour that does not exist, or exists twice, returns one of two answers and does not say so. `startOfDay` asks for the offset in force on each side of the day, tries midnight under both, and takes the earlier one that really is midnight there. Where the clocks skip midnight, the day begins at the change.

### What the ledger provides

```go
// file: internal/ledger/extract.go

// Position is where an account stood at one moment: how many postings it had,
// and how much of its balance was held.
type Position struct {
	Seq  int64
	Held money.Amount
}

const selectPosition = `
	SELECT b.posting_seq, a.currency, b.held_minor
	FROM atlas_ledger.balances b
	JOIN atlas_ledger.accounts a ON a.account_id = b.account_id
	WHERE b.account_id = $1`

// PositionOf returns the present position of account. Both figures come from
// one row, so they are true at the same moment.
func PositionOf(ctx context.Context, db pg.DB, account AccountID) (Position, error) {
	var (
		p        Position
		currency money.Currency
		held     int64
	)
	if err := db.QueryRow(ctx, selectPosition, account).Scan(&p.Seq, &currency, &held); err != nil {
		return Position{}, fmt.Errorf("read account position: %w", err)
	}
	var err error
	if p.Held, err = money.New(held, currency); err != nil {
		return Position{}, fmt.Errorf("read account position: %w", err)
	}
	return p, nil
}

// Period is the part of an account's history an extract covers: what took
// effect from From up to and not including To, among the first Through
// postings of the account.
type Period struct {
	From, To time.Time
	Through  int64
}

// Movement is one posting of an extract.
type Movement struct {
	Entry
	Reverses JournalID // the journal it undoes; zero unless Kind is "reversal"
}

// Extract is a period of one account's history with what is needed to check
// it. Every figure but Recorded is added up from the postings. Recorded is the
// running balance the ledger stored when posting number Through was applied.
type Extract struct {
	Opening   money.Amount // what took effect before From
	Closing   money.Amount // what took effect before To
	Later     money.Amount // what took effect at To or after it
	Recorded  money.Amount // must equal Closing and Later together
	Movements []Movement   // by effective time, money that left after the money it came from
}

const selectExtractTotals = `
	SELECT a.currency,
	       COALESCE(sum(s.signed_minor) FILTER (WHERE s.effective_at < $2), 0)::bigint,
	       COALESCE(sum(s.signed_minor) FILTER (WHERE s.effective_at < $3), 0)::bigint,
	       COALESCE(sum(s.signed_minor) FILTER (WHERE s.effective_at >= $3), 0)::bigint,
	       COALESCE(max(s.balance_after_minor) FILTER (WHERE s.account_seq = $4), 0)
	FROM atlas_ledger.accounts a
	LEFT JOIN LATERAL (
	    SELECT CASE WHEN p.side = a.normal_side THEN p.amount_minor ELSE -p.amount_minor END AS signed_minor,
	           p.account_seq, p.balance_after_minor, j.effective_at
	    FROM atlas_ledger.postings p
	    JOIN atlas_ledger.journals j ON j.journal_id = p.journal_id
	    WHERE p.account_id = a.account_id AND p.account_seq <= $4
	) s ON true
	WHERE a.account_id = $1
	GROUP BY a.currency`

const selectMovements = `
	SELECT p.account_seq, p.journal_id, j.journal_type, j.reference_id, j.reversal_of,
	       p.amount_minor, p.currency, p.side = a.normal_side, j.effective_at, j.posted_at
	FROM atlas_ledger.postings p
	JOIN atlas_ledger.journals j ON j.journal_id = p.journal_id
	JOIN atlas_ledger.accounts a ON a.account_id = p.account_id
	WHERE p.account_id = $1 AND p.account_seq <= $4
	  AND j.effective_at >= $2 AND j.effective_at < $3
	ORDER BY j.effective_at, p.account_seq
	LIMIT $5` // ExtractOf puts them in their final order

// ExtractOf returns a period of account's history with at most limit
// movements. Postings never change and their numbers have no gaps, so the same
// Period gives the same Extract whenever it is asked for.
func ExtractOf(ctx context.Context, db pg.DB, account AccountID, p Period, limit int) (Extract, error) {
	var (
		x        Extract
		currency money.Currency
		minor    [4]int64
	)
	err := db.QueryRow(ctx, selectExtractTotals, account, p.From, p.To, p.Through).
		Scan(&currency, &minor[0], &minor[1], &minor[2], &minor[3])
	if err != nil {
		return Extract{}, fmt.Errorf("add up extract: %w", err)
	}
	for i, total := range []*money.Amount{&x.Opening, &x.Closing, &x.Later, &x.Recorded} {
		if *total, err = money.New(minor[i], currency); err != nil {
			return Extract{}, fmt.Errorf("add up extract: %w", err)
		}
	}
	rows, err := db.Query(ctx, selectMovements, account, p.From, p.To, p.Through, limit)
	if err != nil {
		return Extract{}, fmt.Errorf("read movements: %w", err)
	}
	if x.Movements, err = pgx.CollectRows(rows, scanMovement); err != nil {
		return Extract{}, fmt.Errorf("read movements: %w", err)
	}
	inOrder(x.Movements)
	return x, nil
}

// inOrder sorts movements by effective time, and puts one that took money
// after those that had brought it. The two can disagree: each process takes
// the effective time from its own clock before it waits for the account, so
// money that came and left within an instant may carry its times the wrong
// way round. The order of posting is the one the ledger checked.
func inOrder(movements []Movement) {
	slices.SortFunc(movements, func(a, b Movement) int { return cmp.Compare(a.Seq, b.Seq) })
	at := make(map[int64]time.Time, len(movements))
	var brought time.Time // the latest effective time of the money that came so far
	for _, m := range movements {
		at[m.Seq] = m.EffectiveAt
		if m.Increase && m.EffectiveAt.After(brought) {
			brought = m.EffectiveAt
		}
		if !m.Increase && brought.After(m.EffectiveAt) {
			at[m.Seq] = brought
		}
	}
	slices.SortFunc(movements, func(a, b Movement) int {
		return cmp.Or(at[a.Seq].Compare(at[b.Seq]), cmp.Compare(a.Seq, b.Seq))
	})
}

func scanMovement(row pgx.CollectableRow) (Movement, error) {
	var (
		m        Movement
		minor    int64
		currency money.Currency
	)
	err := row.Scan(&m.Seq, &m.Journal, &m.Kind, &m.Reference, &m.Reverses,
		&minor, &currency, &m.Increase, &m.EffectiveAt, &m.PostedAt)
	if err != nil {
		return Movement{}, err
	}
	m.Amount, err = money.New(minor, currency)
	return m, err
}
```

`inOrder` cannot print a balance below zero that the ledger did not have: before each movement that took money stand all those that had brought money when the ledger allowed it. It works inside one period. See §3 for what is left at its edge.

`Opening`, `Closing` and `Later` are sums over postings in the order of effect. `Recorded` is a figure the ledger wrote when it posted, in the order of posting. Both orders end at the same total, whatever happened between, so `Closing + Later = Recorded` is a check that neither side can satisfy by accident.

`ledger.Entry` and `ledger.JournalID` are P3-3's. A reader of `Reverses` gets the original's journal identifier, which is the `entry_id` of the original's line in whichever statement it is.

**A bet:** the totals are added up from the account's first posting, so a statement costs time in proportion to the account's whole history. The measurement in §2 has 1,000,000 postings inside the worker's 5 s for one query. P7-1's `statement` workload repeats it on the reference data. If the query of totals takes more than 2 s there, add a table `atlas_ledger.checkpoints (account_id, account_seq, effective_before, balance_minor)` that the sweep writes for each account and month, and start the sum from the newest one. That is a change to P1's schema and needs the owner's approval.

### What the payout says about a line

```go
// file: internal/payout/note.go

// Note is what a wallet's history says about a payout. It is read from what
// the payout stored when it was made, so a beneficiary changed or removed
// later does not change it.
type Note struct {
	Beneficiary string // the name the owner gave, the bank and the masked account number
	Description string
	Fee         money.Amount
}

// IDOf returns the payout a ledger journal's reference names.
func IDOf(reference [16]byte) ID { return id.Of[kind](reference) }

const selectNotes = `
	SELECT p.payout_id, p.beneficiary_name, i.name, p.account_last4,
	       COALESCE(p.description, ''), p.fee_minor, p.currency
	FROM atlas_payout.payouts p
	JOIN atlas_payout.institutions i ON i.institution_code = p.institution_code
	WHERE p.payout_id = ANY($1) AND p.source_wallet_id = $2`

// Notes returns the notes of the given payouts that left w. It does not
// authorize: the caller has already been allowed to read w's history, and
// nothing about a payout of another wallet is returned.
func Notes(ctx context.Context, db pg.DB, w wallet.ID, payouts [][16]byte) (map[[16]byte]Note, error) {
	if len(payouts) == 0 {
		return nil, nil
	}
	rows, err := db.Query(ctx, selectNotes, payouts, w)
	if err != nil {
		return nil, fmt.Errorf("read payout notes: %w", err)
	}
	defer rows.Close()
	notes := make(map[[16]byte]Note, len(payouts))
	for rows.Next() {
		var (
			key               [16]byte
			name, bank, last4 string
			n                 Note
			fee               int64
			currency          money.Currency
		)
		if err := rows.Scan(&key, &name, &bank, &last4, &n.Description, &fee, &currency); err != nil {
			return nil, fmt.Errorf("read payout notes: %w", err)
		}
		if n.Fee, err = money.New(fee, currency); err != nil {
			return nil, fmt.Errorf("read payout notes: %w", err)
		}
		n.Beneficiary = name + ", " + bank + " ****" + last4
		notes[key] = n
	}
	if err := rows.Err(); err != nil {
		return nil, fmt.Errorf("read payout notes: %w", err)
	}
	return notes, nil
}
```

The columns are P4-4's and P4-2's. The name and the masked number are read from the payout's own snapshot and never from `beneficiaries`; the bank's name comes from `institutions`, which only a migration changes. `transfer.IDOf(reference [16]byte) ID` is the same one line in `internal/transfer`. Both use one addition to `internal/platform/id`:

```go
// file: internal/platform/id/id.go, added

// Of returns the identifier of kind K whose 16 bytes are b. It is for a value
// that another module stored without its kind, such as the reference of a
// ledger journal.
func Of[K Kind](b [16]byte) ID[K] { return ID[K]{value: b} }
```

### The document and its three forms

```go
// file: internal/statement/document.go

// errInconsistent reports figures that do not agree. The statement fails: a
// wrong one is never issued.
var errInconsistent = errors.New("statement: figures do not agree")

// document is a statement's whole content. The three renderers read it and
// nothing else, so they cannot disagree about a figure or an identifier. Its
// JSON form is the JSON statement (the contract's StatementDocument).
type document struct {
	ContentVersion int          `json:"content_version"`
	Statement      ID           `json:"statement_id"`
	Wallet         wallet.ID    `json:"wallet_id"`
	Currency       string       `json:"currency"`
	PeriodStart    string       `json:"period_start"`
	PeriodEnd      string       `json:"period_end"`
	TimeZone       string       `json:"timezone"`
	From           time.Time    `json:"from"`
	To             time.Time    `json:"to"`
	Cutoff         cutoff       `json:"cutoff"`
	Opening        money.Amount `json:"opening_balance"`
	Credits        money.Amount `json:"total_credits"`
	Debits         money.Amount `json:"total_debits"`
	Closing        money.Amount `json:"closing_balance"`
	Held           money.Amount `json:"held_at_cutoff"`
	Lines          []line       `json:"lines"`
}

type cutoff struct {
	Sequence string    `json:"sequence"`
	At       time.Time `json:"at"`
}

type line struct {
	Number       int              `json:"number"`
	Entry        ledger.JournalID `json:"entry_id"`
	Type         string           `json:"type"`
	Reference    string           `json:"reference,omitzero"`
	Reverses     ledger.JournalID `json:"reverses,omitzero"`
	EffectiveAt  time.Time        `json:"effective_at"`
	PostedAt     time.Time        `json:"posted_at"`
	Description  string           `json:"description,omitzero"`
	Counterparty string           `json:"counterparty,omitzero"`
	Direction    string           `json:"direction"` // in or out
	Amount       money.Amount     `json:"amount"`
	Fee          *money.Amount    `json:"fee,omitzero"` // the part of Amount that is a fee; nil when none is
	Balance      money.Amount     `json:"balance"`
}

// notes is what the modules that caused the movements say about them, by the
// reference of the journal.
type notes struct {
	transfers map[[16]byte]string
	payouts   map[[16]byte]payout.Note
}

// build puts a statement together and proves its arithmetic. It adds the
// movements up itself, one by one, and compares the result with two figures it
// did not compute: the total PostgreSQL added up from the postings, and the
// running balance the ledger stored when it applied the last posting before
// the cutoff.
func build(st Statement, x ledger.Extract, n notes) (document, error) {
	d := document{
		ContentVersion: contentVersion, Statement: st.ID, Wallet: st.Wallet, Currency: st.Currency.Code(),
		PeriodStart: st.Period.Start, PeriodEnd: st.Period.End, TimeZone: st.Period.TimeZone,
		From: st.Period.From.UTC(), To: st.Period.To.UTC(),
		Cutoff:  cutoff{Sequence: strconv.FormatInt(st.Cutoff.Seq, 10), At: st.Cutoff.At.UTC()},
		Opening: x.Opening, Credits: money.Zero(st.Currency), Debits: money.Zero(st.Currency), Held: st.Held,
		Lines: make([]line, 0, len(x.Movements)),
	}
	running, err := x.Opening, error(nil)
	if running.IsNegative() {
		return document{}, errInconsistent
	}
	for i, m := range x.Movements {
		l := newLine(i+1, m, n)
		if m.Increase {
			if d.Credits, err = d.Credits.Add(m.Amount); err != nil {
				return document{}, fmt.Errorf("add up credits: %w", err)
			}
			running, err = running.Add(m.Amount)
		} else {
			if d.Debits, err = d.Debits.Add(m.Amount); err != nil {
				return document{}, fmt.Errorf("add up debits: %w", err)
			}
			running, err = running.Subtract(m.Amount)
		}
		if err != nil {
			return document{}, fmt.Errorf("add up balance: %w", err)
		}
		if running.IsNegative() {
			return document{}, errInconsistent // a wallet never owes: a line is missing or doubled
		}
		l.Balance = running
		d.Lines = append(d.Lines, l)
	}
	d.Closing = running

	everything, err := x.Closing.Add(x.Later)
	if err != nil {
		return document{}, fmt.Errorf("add up account: %w", err)
	}
	if d.Closing != x.Closing || everything != x.Recorded {
		return document{}, errInconsistent
	}
	return d, nil
}

func newLine(number int, m ledger.Movement, n notes) line {
	l := line{
		Number: number, Entry: m.Journal, Type: m.Kind, Reverses: m.Reverses,
		EffectiveAt: m.EffectiveAt.UTC(), PostedAt: m.PostedAt.UTC(), Direction: "out", Amount: m.Amount,
	}
	if m.Increase {
		l.Direction = "in"
	}
	switch m.Kind {
	case "transfer":
		l.Reference = transfer.IDOf(m.Reference).String()
		l.Description = n.transfers[m.Reference]
	case "payout":
		p := n.payouts[m.Reference]
		l.Reference = payout.IDOf(m.Reference).String()
		l.Description, l.Counterparty = p.Description, p.Beneficiary
		if p.Fee.IsPositive() {
			l.Fee = &p.Fee
		}
	}
	return l
}
```

```go
// file: internal/statement/render.go

// renderers makes a document's bytes in each format. Each is a pure function:
// the same document gives the same bytes, however often it is rendered.
var renderers = map[Format]func(document) ([]byte, error){
	JSON: renderJSON, CSV: renderCSV, PDF: renderPDF,
}

func renderJSON(d document) ([]byte, error) {
	raw, err := json.Marshal(d, json.Deterministic(true))
	if err != nil {
		return nil, fmt.Errorf("render json: %w", err)
	}
	return append(raw, '\n'), nil
}

// The columns of the CSV. An amount is in debit or in credit, so no amount
// column ever holds a minus sign.
var csvHeader = []string{
	"record", "number", "effective_at", "posted_at", "entry_id", "type", "reference", "reverses",
	"description", "counterparty", "debit", "credit", "fee", "balance", "currency",
}

func renderCSV(d document) ([]byte, error) {
	var (
		out    bytes.Buffer
		failed error
	)
	w := csv.NewWriter(&out)
	w.UseCRLF = true // RFC 4180
	write := func(cells ...string) {
		for i := range cells {
			cells[i] = guard(cells[i])
		}
		failed = errors.Join(failed, w.Write(cells))
	}
	amount := func(a money.Amount) string {
		text, err := decimal(a)
		failed = errors.Join(failed, err)
		return text
	}
	total := func(record string, at time.Time, debit, credit, balance string) {
		write(record, "", stamp(at), "", "", "", "", "", "", "", debit, credit, "", balance, d.Currency)
	}

	write(csvHeader...)
	total("opening_balance", d.From, "", "", amount(d.Opening))
	for _, l := range d.Lines {
		var debit, credit, fee, reverses string
		if l.Direction == "in" {
			credit = amount(l.Amount)
		} else {
			debit = amount(l.Amount)
		}
		if l.Fee != nil {
			fee = amount(*l.Fee)
		}
		if !l.Reverses.IsZero() {
			reverses = l.Reverses.String()
		}
		write("line", strconv.Itoa(l.Number), stamp(l.EffectiveAt), stamp(l.PostedAt), l.Entry.String(), l.Type,
			l.Reference, reverses, l.Description, l.Counterparty, debit, credit, fee, amount(l.Balance), d.Currency)
	}
	total("totals", d.To, amount(d.Debits), amount(d.Credits), "")
	total("closing_balance", d.To, "", "", amount(d.Closing))
	total("held_at_cutoff", d.Cutoff.At, "", "", amount(d.Held))
	w.Flush()
	if err := errors.Join(failed, w.Error()); err != nil {
		return nil, fmt.Errorf("render csv: %w", err)
	}
	return out.Bytes(), nil
}

// guard keeps a spreadsheet from reading a cell as a formula. It is applied to
// every cell, with no exception for amounts: an amount begins with a digit.
func guard(cell string) string {
	if cell != "" && strings.IndexByte("=+-@\t\r", cell[0]) >= 0 {
		return "'" + cell
	}
	return cell
}

func stamp(at time.Time) string { return at.UTC().Format(time.RFC3339Nano) }

// decimal writes an amount in major units: digits, and a point when the
// currency has minor units. It refuses a negative amount: a statement has none.
func decimal(a money.Amount) (string, error) {
	if a.IsNegative() {
		return "", errInconsistent
	}
	digits, exponent := a.MinorUnitsString(), int(a.Currency().Exponent())
	if exponent == 0 {
		return digits, nil
	}
	if pad := exponent + 1 - len(digits); pad > 0 {
		digits = strings.Repeat("0", pad) + digits
	}
	point := len(digits) - exponent
	return digits[:point] + "." + digits[point:], nil
}
```

A CSV has two amount columns, `debit` and `credit`, so that no number in it is negative and `guard` needs no exception. A guard with an exception for "columns that hold numbers" would turn `-500` into text or let `-2+3` through. The file is UTF-8 without a byte order mark, comma-separated, with CRLF. A point is always the decimal separator and there is no separator of thousands, so the meaning of a number does not depend on who opens the file. A spreadsheet in a locale with a decimal comma must be told so when it imports; the file says the same to everybody.

| `record` | What the row says |
|---|---|
| `opening_balance` | `balance` at the start of the period |
| `line` | one entry |
| `totals` | the sums of `debit` and of `credit` |
| `closing_balance` | `balance` at the end |
| `held_at_cutoff` | what was reserved when the statement was made |

```go
// file: internal/statement/pdf.go

//go:embed font/DejaVuSansCondensed.ttf
var fontFile []byte

const (
	fontName  = "DejaVu"
	margin    = 10 // millimetres, on a landscape A4 page of 297 by 210
	rowHeight = 5
	dateWidth = 38
	textWidth = 119
	sumWidth  = 40
)

func renderPDF(d document) ([]byte, error) {
	zone, err := time.LoadLocation(d.TimeZone)
	if err != nil {
		return nil, fmt.Errorf("render pdf: %w", err)
	}
	var failed error
	amount := func(a money.Amount) string {
		text, err := decimal(a)
		failed = errors.Join(failed, err)
		return grouped(text)
	}
	local := func(at time.Time) string { return at.In(zone).Format(time.DateTime) }

	pdf := fpdf.New("L", "mm", "A4", "")
	// The file's own dates are the cutoff, and its tables are written in a
	// fixed order: nothing in the file depends on when or where it was made.
	pdf.SetCreationDate(d.Cutoff.At.UTC())
	pdf.SetModificationDate(d.Cutoff.At.UTC())
	pdf.SetCatalogSort(true)
	pdf.SetProducer("Atlas", true)
	pdf.SetTitle("Statement "+d.Statement.String(), true)
	pdf.AddUTF8FontFromBytes(fontName, "", fontFile)
	pdf.SetMargins(margin, margin, margin)
	pdf.SetAutoPageBreak(true, 15)
	pdf.AliasNbPages("{pages}")

	text := func(s string) { pdf.CellFormat(0, rowHeight, s, "", 1, "L", false, 0, "") }
	row := func(date, what, debit, credit, balance string) {
		pdf.CellFormat(dateWidth, rowHeight, date, "", 0, "L", false, 0, "")
		pdf.CellFormat(textWidth, rowHeight, what, "", 0, "L", false, 0, "")
		pdf.CellFormat(sumWidth, rowHeight, debit, "", 0, "R", false, 0, "")
		pdf.CellFormat(sumWidth, rowHeight, credit, "", 0, "R", false, 0, "")
		pdf.CellFormat(sumWidth, rowHeight, balance, "", 1, "R", false, 0, "")
	}
	pdf.SetHeaderFunc(func() {
		pdf.SetFont(fontName, "", 9)
		text("Atlas statement " + d.Statement.String() + " (synthetic data, no real money)")
		text("Wallet " + d.Wallet.String() + ", " + d.Currency + ", " + d.PeriodStart + " to " + d.PeriodEnd + " (" + d.TimeZone + ")")
		row("Effective", "Entry", "Debit", "Credit", "Balance")
	})
	pdf.SetFooterFunc(func() {
		pdf.SetY(-12)
		pdf.SetFont(fontName, "", 9)
		pdf.CellFormat(0, rowHeight, "Page "+strconv.Itoa(pdf.PageNo())+" of {pages}", "", 0, "R", false, 0, "")
	})

	pdf.AddPage()
	pdf.SetFont(fontName, "", 9)
	row(d.PeriodStart, "Opening balance", "", "", amount(d.Opening))
	for _, l := range d.Lines {
		var debit, credit string
		if l.Direction == "in" {
			credit = amount(l.Amount)
		} else {
			debit = amount(l.Amount)
		}
		row(local(l.EffectiveAt), l.Type+" "+l.Entry.String(), debit, credit, amount(l.Balance))
		for _, detail := range details(l, amount) {
			pdf.SetX(margin + dateWidth)
			pdf.MultiCell(textWidth, rowHeight, printable(detail), "", "L", false)
		}
	}
	row(d.PeriodEnd, "Totals", amount(d.Debits), amount(d.Credits), "")
	row(d.PeriodEnd, "Closing balance", "", "", amount(d.Closing))
	row(local(d.Cutoff.At), "Held when this statement was made (still part of the balance)", "", "", amount(d.Held))

	var out bytes.Buffer
	if err := errors.Join(failed, pdf.Output(&out)); err != nil {
		return nil, fmt.Errorf("render pdf: %w", err)
	}
	return out.Bytes(), nil
}

// details is what the PDF prints under a line, one row each.
func details(l line, amount func(money.Amount) string) []string {
	var out []string
	add := func(label, value string) {
		if value != "" {
			out = append(out, label+" "+value)
		}
	}
	add("Reference", l.Reference)
	if !l.Reverses.IsZero() {
		add("Reverses", l.Reverses.String())
	}
	add("To", l.Counterparty)
	if l.Fee != nil {
		add("Including a fee of", amount(*l.Fee))
	}
	add("Note:", l.Description)
	return out
}

// grouped puts commas between the thousands of a decimal amount.
func grouped(plain string) string {
	whole, fraction, hasFraction := strings.Cut(plain, ".")
	var out strings.Builder
	for i := range len(whole) {
		if i > 0 && (len(whole)-i)%3 == 0 {
			out.WriteByte(',')
		}
		out.WriteByte(whole[i])
	}
	if hasFraction {
		out.WriteString("." + fraction)
	}
	return out.String()
}

// printable replaces what the font format cannot address: characters outside
// the basic multilingual plane, such as emoji. The CSV and the JSON keep them.
func printable(s string) string {
	return strings.Map(func(r rune) rune {
		if r > 0xFFFF {
			return '\uFFFD'
		}
		return r
	}, s)
}
```

`grouped` puts commas in the PDF only: a person reads it, and no program should. The PDF prints a character outside the basic plane, such as an emoji, as U+FFFD. The other two formats keep it. The words "synthetic data, no real money" are on every page.

### Making it

```go
// file: internal/statement/generate.go

var errNotStored = errors.New("statement: stored file differs from the one made")

// contentTypes are the media types the files are served as.
var contentTypes = map[Format]string{
	PDF: "application/pdf", CSV: "text/csv; charset=utf-8", JSON: "application/json",
}

// Generator makes the files of statements. It runs in the worker.
type Generator struct {
	pool     *pgxpool.Pool
	files    *objects.Store
	now      func() time.Time
	authz    *identity.Authorizer
	finished metric.Int64Counter
}

// NewGenerator returns a Generator that keeps its files in files.
func NewGenerator(pool *pgxpool.Pool, files *objects.Store, now func() time.Time,
	authz *identity.Authorizer, meter metric.Meter) (*Generator, error) {
	finished, err := meter.Int64Counter("atlas.statement.finished",
		metric.WithDescription("Statements that reached an end, by outcome."))
	if err != nil {
		return nil, fmt.Errorf("register statement metrics: %w", err)
	}
	return &Generator{pool: pool, files: files, now: now, authz: authz, finished: finished}, nil
}

// Handle makes one statement: it is the handler of TopicGenerate. It may be
// run again at any point, by a second delivery or after a crash. The cutoff is
// fixed by the first run and the renderers are pure, so a later run writes the
// same bytes to the same objects.
func (g *Generator) Handle(ctx context.Context, m outbox.Message) error {
	var ask generate
	if err := json.Unmarshal(m.Payload, &ask); err != nil {
		return fmt.Errorf("decode %s: %w", TopicGenerate, err)
	}
	var (
		st   Statement
		doc  document
		into map[Format]objects.ID
		open bool
	)
	err := pg.InTx(ctx, g.pool, func(tx pgx.Tx) error {
		var err error
		if st, open, err = g.begin(ctx, tx, ask.Statement); err != nil || !open {
			return err
		}
		if into, err = objectsOf(ctx, tx, st.ID); err != nil {
			return err
		}
		doc, err = assemble(ctx, tx, st)
		return err
	})
	switch {
	case errors.Is(err, errInconsistent):
		return g.fail(ctx, st, FailureInconsistent)
	case errors.Is(err, errTooLong):
		return g.fail(ctx, st, FailureTooLong)
	case err != nil:
		return err
	case !open:
		return nil
	}

	made := make([]Artifact, 0, len(st.Formats))
	for _, f := range st.Formats {
		body, err := renderers[f](doc)
		if err != nil {
			return err
		}
		a := Artifact{Format: f, SHA256: sha256.Sum256(body), Size: int64(len(body))}
		if err := g.store(ctx, into[f], a, body); err != nil {
			return err
		}
		made = append(made, a)
	}
	return g.finish(ctx, st, doc, made)
}

const lockStatement = `
	SELECT s.statement_id, s.owner_id, s.wallet_id, s.currency, s.period_start::text, s.period_end::text,
	       s.time_zone, s.from_at, s.to_at, s.formats, s.status, s.cutoff_seq, s.cutoff_at, s.held_minor, s.created_at
	FROM atlas_statement.statements s
	WHERE s.statement_id = $1
	FOR NO KEY UPDATE`

const insertArtifacts = `
	INSERT INTO atlas_statement.artifacts (statement_id, format, object_id)
	SELECT $1, f.format, f.object_id FROM unnest($2::text[], $3::uuid[]) AS f (format, object_id)`

const beginStatement = `
	UPDATE atlas_statement.statements
	SET status = 'generating', cutoff_seq = $2, cutoff_at = $3, held_minor = $4
	WHERE statement_id = $1`

// begin locks the statement and, the first time, fixes its cutoff. It reports
// false when there is nothing left to do.
func (g *Generator) begin(ctx context.Context, tx pgx.Tx, id ID) (Statement, bool, error) {
	st, err := scanForWork(tx.QueryRow(ctx, lockStatement, id))
	if err != nil {
		return Statement{}, false, fmt.Errorf("lock statement: %w", err)
	}
	if st.Status == Generating {
		return st, true, nil
	}
	if st.Status != Queued {
		return st, false, nil
	}
	w, err := wallet.Find(ctx, tx, st.Wallet)
	if err != nil {
		return Statement{}, false, err
	}
	position, err := ledger.PositionOf(ctx, tx, w.Account)
	if err != nil {
		return Statement{}, false, err
	}
	// In microseconds, as the row keeps it: the next run reads it from there and
	// must print the same.
	st.Status, st.Held = Generating, position.Held
	st.Cutoff = Cutoff{Seq: position.Seq, At: g.now().Truncate(time.Microsecond)}
	_, err = tx.Exec(ctx, beginStatement, st.ID, st.Cutoff.Seq, st.Cutoff.At, st.Held.MinorUnits())
	if err != nil {
		return Statement{}, false, fmt.Errorf("begin statement: %w", err)
	}
	made := make([]objects.ID, len(st.Formats))
	for i := range made {
		made[i] = objects.NewID()
	}
	if _, err := tx.Exec(ctx, insertArtifacts, st.ID, st.Formats, made); err != nil {
		return Statement{}, false, fmt.Errorf("begin statement files: %w", err)
	}
	return st, true, nil
}

const selectObjects = `SELECT format, object_id FROM atlas_statement.artifacts WHERE statement_id = $1`

// objectsOf returns the object each file of a statement is stored as.
func objectsOf(ctx context.Context, db pg.DB, id ID) (map[Format]objects.ID, error) {
	rows, err := db.Query(ctx, selectObjects, id)
	if err != nil {
		return nil, fmt.Errorf("read statement files: %w", err)
	}
	found := make(map[Format]objects.ID)
	var (
		f      Format
		object objects.ID
	)
	_, err = pgx.ForEachRow(rows, []any{&f, &object}, func() error {
		found[f] = object
		return nil
	})
	if err != nil {
		return nil, fmt.Errorf("read statement files: %w", err)
	}
	return found, nil
}

var errTooLong = errors.New("statement: too many lines")

// assemble reads what the statement says and proves its arithmetic.
func assemble(ctx context.Context, tx pgx.Tx, st Statement) (document, error) {
	w, err := wallet.Find(ctx, tx, st.Wallet)
	if err != nil {
		return document{}, err
	}
	x, err := ledger.ExtractOf(ctx, tx, w.Account,
		ledger.Period{From: st.Period.From, To: st.Period.To, Through: st.Cutoff.Seq}, maxLines+1)
	if err != nil {
		return document{}, err
	}
	if len(x.Movements) > maxLines {
		return document{}, errTooLong
	}
	var transfers, payouts [][16]byte
	for _, m := range x.Movements {
		switch m.Kind {
		case "transfer":
			transfers = append(transfers, m.Reference)
		case "payout":
			payouts = append(payouts, m.Reference)
		}
	}
	var n notes
	if n.transfers, err = transfer.Descriptions(ctx, tx, st.Wallet, transfers); err != nil {
		return document{}, err
	}
	if n.payouts, err = payout.Notes(ctx, tx, st.Wallet, payouts); err != nil {
		return document{}, err
	}
	return build(st, x, n)
}

// store writes one file and reads it back. A statement is not ready until the
// store has returned the very bytes whose digest will be published.
func (g *Generator) store(ctx context.Context, object objects.ID, a Artifact, body []byte) error {
	if err := g.files.Put(ctx, object, bytes.NewReader(body), a.Size); err != nil {
		return fmt.Errorf("store statement file: %w", err)
	}
	stored, err := g.files.Get(ctx, object, a.Size)
	if err != nil {
		return fmt.Errorf("read statement file back: %w", err)
	}
	defer stored.Close()
	sum := sha256.New()
	if _, err := io.Copy(sum, stored); err != nil {
		return fmt.Errorf("read statement file back: %w", err)
	}
	if [32]byte(sum.Sum(nil)) != a.SHA256 {
		return errNotStored
	}
	return nil
}

const finishStatement = `
	UPDATE atlas_statement.statements
	SET status = 'ready', opening_minor = $2, closing_minor = $3, line_count = $4, ready_at = $5, expires_at = $6
	WHERE statement_id = $1 AND status = 'generating'`

const recordArtifact = `
	UPDATE atlas_statement.artifacts SET content_sha256 = $3, size_bytes = $4
	WHERE statement_id = $1 AND format = $2`

// finish publishes the files. Only one run of a statement gets past the
// UPDATE; another finds it no longer generating and changes nothing.
func (g *Generator) finish(ctx context.Context, st Statement, d document, made []Artifact) error {
	first := false
	err := pg.InTx(ctx, g.pool, func(tx pgx.Tx) error {
		at := g.now()
		tag, err := tx.Exec(ctx, finishStatement, st.ID, d.Opening.MinorUnits(), d.Closing.MinorUnits(),
			len(d.Lines), at, at.Add(keptFor))
		if err != nil {
			return fmt.Errorf("finish statement: %w", err)
		}
		if first = tag.RowsAffected() == 1; !first {
			return nil
		}
		for _, a := range made {
			if _, err := tx.Exec(ctx, recordArtifact, st.ID, string(a.Format), a.SHA256[:], a.Size); err != nil {
				return fmt.Errorf("record statement file: %w", err)
			}
		}
		allowed, err := g.authz.Require(ctx, tx, identity.System(), identity.StatementGenerate, st.resource())
		if err != nil {
			return err
		}
		return allowed.Audit(ctx, tx, at)
	})
	if err == nil && first {
		g.count(ctx, "ready", 1)
	}
	return err
}

func (g *Generator) count(ctx context.Context, outcome string, n int) {
	g.finished.Add(ctx, int64(n), metric.WithAttributes(attribute.String("outcome", outcome)))
}

const failStatement = `
	UPDATE atlas_statement.statements SET status = 'failed', failure_code = $2
	WHERE statement_id = $1 AND status IN ('queued', 'generating')`

// fail ends a statement that must not be issued. The message is done: trying
// again would find the same figures.
func (g *Generator) fail(ctx context.Context, st Statement, why string) error {
	first := false
	err := pg.InTx(ctx, g.pool, func(tx pgx.Tx) error {
		tag, err := tx.Exec(ctx, failStatement, st.ID, why)
		if err != nil {
			return fmt.Errorf("fail statement: %w", err)
		}
		if first = tag.RowsAffected() == 1; !first {
			return nil
		}
		return g.recordFailure(ctx, tx, st, why)
	})
	if err == nil && first {
		g.count(ctx, why, 1)
	}
	return err
}

func (g *Generator) recordFailure(ctx context.Context, tx pgx.Tx, st Statement, why string) error {
	allowed, err := g.authz.Require(ctx, tx, identity.System(), identity.StatementGenerate, st.resource())
	if err != nil {
		return err
	}
	return allowed.AuditRefusal(ctx, tx, why, g.now())
}
```

What happens when the worker dies, step by step:

| It dies | What is left | What the next run does |
|---|---|---|
| before the first commit | `queued`, no object | starts from the beginning |
| after it, before or between the files | `generating`, a cutoff, the object identifiers, some objects | makes the same bytes, and writes the same objects again |
| after the last file, before the last commit | the same, all objects | the same |
| after the last commit | `ready` | finds nothing to do |

The object identifiers are recorded in the first transaction so that no object is ever stored under a name nobody knows. `begin` holds the row's lock only for the first transaction. Two runs at once write equal bytes to equal names, and only one of them passes `finishStatement`. That holds because both print what the row holds: the cutoff is cut to the microseconds PostgreSQL keeps before the first run uses it, and every instant is printed in UTC whatever the zone of the process.

A failure of the store returns an error, and the outbox tries again with its backoff. If it is quarantined, the sweep fails the statement after an hour.

```go
// file: internal/statement/sweep.go

const failUnfinished = `
	UPDATE atlas_statement.statements
	SET status = 'failed', failure_code = 'not_finished', expires_at = CASE WHEN status = 'generating' THEN $3::timestamptz END
	WHERE statement_id IN (
	    SELECT statement_id FROM atlas_statement.statements
	    WHERE status IN ('queued', 'generating') AND created_at < $1
	    ORDER BY created_at LIMIT $2 FOR NO KEY UPDATE SKIP LOCKED)
	RETURNING statement_id, owner_id`

const selectExpired = `
	SELECT statement_id, owner_id FROM atlas_statement.statements
	WHERE status IN ('ready', 'failed') AND expires_at <= $1
	ORDER BY expires_at LIMIT $2`

// A failed statement stays failed; that nothing of it is stored any more shows
// in its empty expires_at.
const expireStatement = `
	UPDATE atlas_statement.statements
	SET status = CASE WHEN status = 'ready' THEN 'expired' ELSE status END,
	    expires_at = CASE WHEN status = 'ready' THEN expires_at END
	WHERE statement_id = $1 AND status IN ('ready', 'failed') AND expires_at <= $2`

// Sweep fails statements whose generation never ended and removes the files of
// those that are too old, at most limit of each. A statement that failed while
// it was being made may have files too, which nobody will ever read: they go an
// hour later, when no run of it can still be writing.
func (g *Generator) Sweep(ctx context.Context, limit int) error {
	now := g.now()
	var ended []Statement
	err := pg.InTx(ctx, g.pool, func(tx pgx.Tx) error {
		rows, err := tx.Query(ctx, failUnfinished, now.Add(-generationTime), limit, now.Add(generationTime))
		if err != nil {
			return fmt.Errorf("fail unfinished statements: %w", err)
		}
		ended, err = pgx.CollectRows(rows, func(row pgx.CollectableRow) (st Statement, err error) {
			return st, row.Scan(&st.ID, &st.Owner)
		})
		if err != nil {
			return fmt.Errorf("fail unfinished statements: %w", err)
		}
		for _, st := range ended {
			if err := g.recordFailure(ctx, tx, st, FailureNotFinished); err != nil {
				return err
			}
		}
		return nil
	})
	if err != nil {
		return err
	}
	g.count(ctx, FailureNotFinished, len(ended))

	rows, err := g.pool.Query(ctx, selectExpired, now, limit)
	if err != nil {
		return fmt.Errorf("read expired statements: %w", err)
	}
	old, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (st Statement, err error) {
		return st, row.Scan(&st.ID, &st.Owner)
	})
	if err != nil {
		return fmt.Errorf("read expired statements: %w", err)
	}
	var failed error
	for _, st := range old {
		failed = errors.Join(failed, g.expire(ctx, st, now)) // one that cannot be removed does not keep the others
	}
	return failed
}

// expire removes a statement's files and then says so. If it stops between
// the two, the next sweep removes nothing twice and says so then.
func (g *Generator) expire(ctx context.Context, st Statement, now time.Time) error {
	stored, err := objectsOf(ctx, g.pool, st.ID)
	if err != nil {
		return err
	}
	for _, object := range stored {
		if err := g.files.Delete(ctx, object); err != nil {
			return fmt.Errorf("delete statement file: %w", err)
		}
	}
	return pg.InTx(ctx, g.pool, func(tx pgx.Tx) error {
		tag, err := tx.Exec(ctx, expireStatement, st.ID, now)
		if err != nil {
			return fmt.Errorf("expire statement: %w", err)
		}
		if tag.RowsAffected() == 0 {
			return nil // another worker was first
		}
		allowed, err := g.authz.Require(ctx, tx, identity.System(), identity.StatementExpire, st.resource())
		if err != nil {
			return err
		}
		return allowed.Audit(ctx, tx, g.now())
	})
}
```

The files go before the row says so. A download that has begun may break off, and the reader sees a failed download. A download that begins later finds `expires_at` in the past and is refused, whether or not the sweep has run. An owner sees `expires_at` only of a statement that was ready.

### Reading and downloading

```go
// file: internal/statement/read.go

// ErrNotFound reports a statement that does not exist.
var ErrNotFound = errors.New("statement: not found")

func scanForWork(row pgx.Row) (Statement, error) {
	var (
		st       Statement
		formats  []string
		seq      *int64
		cutoffAt *time.Time
		held     *int64
	)
	err := row.Scan(&st.ID, &st.Owner, &st.Wallet, &st.Currency, &st.Period.Start, &st.Period.End,
		&st.Period.TimeZone, &st.Period.From, &st.Period.To, &formats, &st.Status, &seq, &cutoffAt, &held, &st.CreatedAt)
	if err != nil {
		return Statement{}, err
	}
	for _, f := range formats {
		st.Formats = append(st.Formats, Format(f))
	}
	if seq == nil {
		return st, nil
	}
	st.Cutoff = Cutoff{Seq: *seq, At: *cutoffAt}
	st.Held, err = money.New(*held, st.Currency)
	return st, err
}

const selectStatements = `
	SELECT s.statement_id, s.owner_id, s.wallet_id, s.currency, s.period_start::text, s.period_end::text,
	       s.time_zone, s.from_at, s.to_at, s.formats, s.status, COALESCE(s.failure_code, ''), s.cutoff_at,
	       s.held_minor, s.opening_minor, s.closing_minor, s.created_at, s.ready_at, s.expires_at,
	       COALESCE((SELECT jsonb_agg(jsonb_build_object('format', a.format,
	                    'sha256', encode(a.content_sha256, 'hex'), 'bytes', a.size_bytes) ORDER BY a.format)
	                 FROM atlas_statement.artifacts a
	                 WHERE a.statement_id = s.statement_id AND a.content_sha256 IS NOT NULL), '[]')
	FROM atlas_statement.statements s`

const (
	statementByID   = selectStatements + ` WHERE s.statement_id = $1`
	statementsOfOrg = selectStatements + `
	WHERE s.owner_id = $1 AND ($2::uuid IS NULL OR s.statement_id < $2)
	ORDER BY s.statement_id DESC LIMIT $3`
)

func (st Statement) resource() identity.Resource {
	return identity.Resource{Type: "statement", ID: st.ID.Bytes(), Tenant: st.Owner}
}

// Get returns one statement of the actor's organization.
func (s *Service) Get(ctx context.Context, db pg.DB, actor identity.Actor, id ID) (Statement, error) {
	st, _, err := s.find(ctx, db, actor, id)
	return st, err
}

func (s *Service) find(ctx context.Context, db pg.DB, actor identity.Actor, id ID) (Statement, identity.Decision, error) {
	st, err := scanStatement(db.QueryRow(ctx, statementByID, id))
	if errors.Is(err, pgx.ErrNoRows) {
		return Statement{}, identity.Decision{}, s.authz.Missing(ctx, db, actor, identity.StatementRead,
			identity.Resource{Type: "statement", ID: id.Bytes()})
	}
	if err != nil {
		return Statement{}, identity.Decision{}, fmt.Errorf("read statement: %w", err)
	}
	allowed, err := s.authz.Require(ctx, db, actor, identity.StatementRead, st.resource())
	if err != nil {
		return Statement{}, identity.Decision{}, err
	}
	return st, allowed, nil
}

// List is the input to Service.List.
type List struct {
	Before ID // zero for the first page
	Limit  int
}

// List returns the statements of the actor's organization, newest first.
func (s *Service) List(ctx context.Context, db pg.DB, actor identity.Actor, q List) ([]Statement, error) {
	res := identity.Resource{Type: "organization", ID: actor.TenantID.Bytes(), Tenant: actor.TenantID}
	if _, err := s.authz.Require(ctx, db, actor, identity.StatementRead, res); err != nil {
		return nil, err
	}
	var before any
	if !q.Before.IsZero() {
		before = q.Before
	}
	rows, err := db.Query(ctx, statementsOfOrg, actor.TenantID, before, q.Limit)
	if err != nil {
		return nil, fmt.Errorf("list statements: %w", err)
	}
	found, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (Statement, error) { return scanStatement(row) })
	if err != nil {
		return nil, fmt.Errorf("list statements: %w", err)
	}
	return found, nil
}

// File says which stored file answers a download.
type File struct {
	Artifact
	Object      objects.ID
	ContentType string
	Name        string // what the browser saves it as
}

// Open authorizes one download, now, and records it. The caller streams the
// file after the transaction has committed. A download is not a change of the
// statement, but it discloses it, so the decision is audited.
func (s *Service) Open(ctx context.Context, tx pgx.Tx, actor identity.Actor, id ID, f Format) (File, error) {
	st, allowed, err := s.find(ctx, tx, actor, id)
	if err != nil {
		return File{}, err
	}
	if !slices.Contains(st.Formats, f) {
		return File{}, allowed.Refuse(ErrFormat)
	}
	at := s.now()
	switch {
	case st.Status == Failed:
		return File{}, allowed.Refuse(ErrFailed)
	case st.Status == Expired, st.Status == Ready && !at.Before(st.ExpiresAt):
		return File{}, allowed.Refuse(ErrExpired)
	case st.Status != Ready:
		return File{}, allowed.Refuse(ErrNotReady)
	}
	stored, err := objectsOf(ctx, tx, id)
	if err != nil {
		return File{}, err
	}
	i := slices.IndexFunc(st.Artifacts, func(a Artifact) bool { return a.Format == f })
	if i < 0 {
		return File{}, fmt.Errorf("statement is ready without its %s file", f)
	}
	if err := allowed.Audit(ctx, tx, at); err != nil {
		return File{}, err
	}
	return File{
		Artifact: st.Artifacts[i], Object: stored[f], ContentType: contentTypes[f],
		Name: id.String() + "." + string(f),
	}, nil
}
```

```go
// file: internal/statement/scan.go

func scanStatement(row pgx.Row) (Statement, error) {
	var (
		st                     Statement
		formats                []string
		cutoffAt, ready, until *time.Time
		held, opening, closing *int64
		files                  []struct {
			Format Format `json:"format"`
			SHA256 string `json:"sha256"`
			Bytes  int64  `json:"bytes"`
		}
	)
	err := row.Scan(&st.ID, &st.Owner, &st.Wallet, &st.Currency, &st.Period.Start, &st.Period.End,
		&st.Period.TimeZone, &st.Period.From, &st.Period.To, &formats, &st.Status, &st.Failure, &cutoffAt,
		&held, &opening, &closing, &st.CreatedAt, &ready, &until, &files)
	if err != nil {
		return Statement{}, err
	}
	for _, f := range formats {
		st.Formats = append(st.Formats, Format(f))
	}
	for i, at := range []*time.Time{cutoffAt, ready, until} {
		if at != nil {
			*[]*time.Time{&st.Cutoff.At, &st.ReadyAt, &st.ExpiresAt}[i] = *at
		}
	}
	for i, minor := range []*int64{held, opening, closing} {
		if minor == nil {
			continue
		}
		if *[]*money.Amount{&st.Held, &st.Opening, &st.Closing}[i], err = money.New(*minor, st.Currency); err != nil {
			return Statement{}, err
		}
	}
	for _, f := range files {
		a := Artifact{Format: f.Format, Size: f.Bytes}
		if n, err := hex.Decode(a.SHA256[:], []byte(f.SHA256)); err != nil || n != len(a.SHA256) {
			return Statement{}, fmt.Errorf("statement file digest of %d bytes", n)
		}
		st.Artifacts = append(st.Artifacts, a)
	}
	return st, nil
}
```

```go
// file: cmd/api/internal/server/downloads.go

var errFileDiffers = errors.New("stored file differs from its recorded digest")

// sendFile streams a stored file. It holds the last bytes back until the whole
// file has the recorded digest: a file that was changed in the store arrives
// shorter than Content-Length says, which every client reports as a failed
// download, and never as a complete and wrong one.
func sendFile(w http.ResponseWriter, f statement.File, stored io.Reader) error {
	h := w.Header()
	h.Set("Content-Type", f.ContentType)
	h.Set("Content-Disposition", `attachment; filename="`+f.Name+`"`)
	h.Set("Content-Length", strconv.FormatInt(f.Size, 10))
	h.Set("Repr-Digest", "sha-256=:"+base64.StdEncoding.EncodeToString(f.SHA256[:])+":") // RFC 9530
	h.Set("Cache-Control", "no-store")
	w.WriteHeader(http.StatusOK)

	const held = 32
	sum := sha256.New()
	read := io.TeeReader(io.LimitReader(stored, f.Size), sum)
	if _, err := io.CopyN(w, read, max(f.Size-held, 0)); err != nil {
		return fmt.Errorf("stream statement file: %w", err)
	}
	last, err := io.ReadAll(read)
	if err != nil {
		return fmt.Errorf("stream statement file: %w", err)
	}
	if [32]byte(sum.Sum(nil)) != f.SHA256 {
		return errFileDiffers
	}
	if _, err := w.Write(last); err != nil {
		return fmt.Errorf("stream statement file: %w", err)
	}
	return nil
}
```

`Content-Length` is the size in the database. If the object was replaced, the response ends before its last 32 bytes and the connection is closed: a browser and every HTTP client report that as an error. The digest is checked again by the web app (P6-9).

```go
// file: cmd/api/internal/server/statements.go

// downloadDeadline is how long one file may take to reach its reader. It is
// longer than a request's ten seconds: the largest is some megabytes, and the
// reader may be on a slow line.
const downloadDeadline = 60 * time.Second

// errStoreUnavailable reports an object store that did not give a file.
var errStoreUnavailable = errors.New("object store unavailable")

type createStatementRequest struct {
	WalletID    wallet.ID          `json:"wallet_id"`
	PeriodStart string             `json:"period_start"`
	PeriodEnd   string             `json:"period_end"`
	TimeZone    *string            `json:"timezone"`
	Formats     []statement.Format `json:"formats"`
}

func (q createStatementRequest) command() (statement.Create, error) {
	switch {
	case q.WalletID.IsZero():
		return statement.Create{}, invalidField("wallet_id")
	case !date(q.PeriodStart):
		return statement.Create{}, invalidField("period_start")
	case !date(q.PeriodEnd):
		return statement.Create{}, invalidField("period_end")
	case len(q.Formats) == 0:
		return statement.Create{}, invalidField("formats")
	}
	for i, f := range q.Formats {
		if !f.Known() || slices.Contains(q.Formats[:i], f) {
			return statement.Create{}, invalidField("formats/" + strconv.Itoa(i))
		}
	}
	zone := "Africa/Lagos"
	if q.TimeZone != nil {
		zone = *q.TimeZone
	}
	return statement.Create{
		Wallet: q.WalletID, Start: q.PeriodStart, End: q.PeriodEnd, TimeZone: zone, Formats: q.Formats,
	}, nil
}

// date reports whether s is a day written as YYYY-MM-DD.
func date(s string) bool {
	_, err := time.Parse(time.DateOnly, s)
	return err == nil
}

func (a *API) createStatement(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
	req, raw, err := decode[createStatementRequest](w, r)
	if err != nil {
		return err
	}
	cmd, err := req.command()
	if err != nil {
		return err
	}
	return a.command(w, r, actor, raw, func(ctx context.Context, tx pgx.Tx) (result, error) {
		st, err := a.statements.Create(ctx, tx, actor, cmd)
		switch {
		case errors.Is(err, statement.ErrPeriod):
			return result{}, errors.Join(invalidField("period_end"), err)
		case errors.Is(err, statement.ErrTimeZone):
			return result{}, errors.Join(invalidField("timezone"), err)
		case err != nil:
			return result{}, err
		}
		return result{
			status: http.StatusAccepted,
			header: map[string]string{"Location": "/v1/statements/" + st.ID.String()},
			body:   toStatementResponse(st),
		}, nil
	})
}

type artifactResponse struct {
	Format statement.Format `json:"format"`
	SHA256 string           `json:"sha256"`
	Bytes  int64            `json:"bytes"`
}

type statementResponse struct {
	ID          statement.ID       `json:"id"`
	WalletID    wallet.ID          `json:"wallet_id"`
	PeriodStart string             `json:"period_start"`
	PeriodEnd   string             `json:"period_end"`
	TimeZone    string             `json:"timezone"`
	Status      statement.Status   `json:"status"`
	Failure     string             `json:"failure_category,omitzero"`
	Formats     []statement.Format `json:"formats"`
	CutoffAt    time.Time          `json:"cutoff_at,omitzero"`
	Opening     *money.Amount      `json:"opening_balance,omitzero"`
	Closing     *money.Amount      `json:"closing_balance,omitzero"`
	Held        *money.Amount      `json:"held_at_cutoff,omitzero"`
	Artifacts   []artifactResponse `json:"artifacts,omitzero"`
	CreatedAt   time.Time          `json:"created_at"`
	ReadyAt     time.Time          `json:"ready_at,omitzero"`
	ExpiresAt   time.Time          `json:"expires_at,omitzero"`
}

func toStatementResponse(st statement.Statement) statementResponse {
	res := statementResponse{
		ID: st.ID, WalletID: st.Wallet, PeriodStart: st.Period.Start, PeriodEnd: st.Period.End,
		TimeZone: st.Period.TimeZone, Status: st.Status, Failure: st.Failure, Formats: st.Formats,
		CutoffAt: st.Cutoff.At, CreatedAt: st.CreatedAt, ReadyAt: st.ReadyAt,
	}
	if !st.Cutoff.At.IsZero() {
		res.Held = &st.Held
	}
	if !st.ReadyAt.IsZero() {
		res.Opening, res.Closing, res.ExpiresAt = &st.Opening, &st.Closing, st.ExpiresAt
	}
	for _, f := range st.Artifacts {
		res.Artifacts = append(res.Artifacts, artifactResponse{
			Format: f.Format, SHA256: hex.EncodeToString(f.SHA256[:]), Bytes: f.Size,
		})
	}
	return res
}

type createStatementDownloadRequest struct {
	Format statement.Format `json:"format"`
}

// createStatementDownload authorizes one download in a transaction of its own,
// with the same audited refusal as any command, and streams the file after the
// commit: a transaction is never open while a client reads.
func (a *API) createStatementDownload(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
	var statementID statement.ID
	if err := pathID(r, "statement_id", &statementID); err != nil {
		return err
	}
	req, _, err := decode[createStatementDownloadRequest](w, r)
	if err != nil {
		return err
	}
	if !req.Format.Known() {
		return invalidField("format")
	}
	var (
		file    statement.File // its size stays zero when the download is refused
		refused idempotency.Response
	)
	err = pg.InTx(r.Context(), a.pool, func(tx pgx.Tx) error {
		done, err := a.attempt(r.Context(), tx, r, actor, func(ctx context.Context, tx pgx.Tx) (result, error) {
			var err error
			file, err = a.statements.Open(ctx, tx, actor, statementID, req.Format)
			if errors.Is(err, statement.ErrFormat) {
				err = errors.Join(invalidField("format"), err)
			}
			return result{status: http.StatusOK}, err
		})
		refused = done.live
		return err
	})
	if err != nil {
		return err
	}
	if file.Size == 0 {
		write(w, refused)
		return nil
	}

	// The reader may take longer than the request's own deadline. If the reader
	// goes away, the next write fails and ends this.
	ctx, cancel := context.WithTimeout(context.WithoutCancel(r.Context()), downloadDeadline)
	defer cancel()
	if err := http.NewResponseController(w).SetWriteDeadline(time.Now().Add(downloadDeadline)); err != nil {
		return fmt.Errorf("extend write deadline: %w", err)
	}
	stored, err := a.statementFiles.Get(ctx, file.Object, file.Size)
	if err != nil {
		return fmt.Errorf("%w: %w", errStoreUnavailable, err)
	}
	defer stored.Close()
	if err := sendFile(w, file, stored); err != nil {
		// The status line has gone. The short body tells the client.
		a.log.ErrorContext(ctx, "statement download broke off", "statement", statementID.String(), "error", err)
	}
	return nil
}
```

`listStatements` is the list handler of `http.md` §8 over `statement.List`, with the statement's identifier as cursor. `getStatement` is `pathID`, `Get`, `respond`. A client that goes away makes `sendFile` return an error too; that line is at error level only when `errors.Is(err, errFileDiffers)` or the store failed, and at info level otherwise.

**Modify**

- `go.mod`: `codeberg.org/go-pdf/fpdf v0.12.0`. `go.md` G-5: the module joins the allow-list with "statements as PDF".
- `internal/platform/objects/objects.go` (P5-0) gains one method:

  ```go
  // Delete removes an object. One that is not there is not an error.
  func (s *Store) Delete(ctx context.Context, object ID) error {
  	_, err := s.client.DeleteObject(ctx, &s3.DeleteObjectInput{Bucket: &s.bucket, Key: aws.String(object.String())})
  	if err != nil {
  		if err := failure("delete", err); !errors.Is(err, ErrNotFound) {
  			return err
  		}
  	}
  	return nil
  }
  ```

  P5-0 left this method and the second bucket to this slice.
- **Keys.** Garage gives each key its rights bucket by bucket. After this slice there are four, and no process holds another's:

  | Key in `dev.env` | Settings | Read by | `atlas-settlement-local` | `atlas-statements-local` |
  |---|---|---|---|---|
  | `atlas-local-key` | `ATLAS_OBJECTS_OWNER_KEY_ID`, `ATLAS_OBJECTS_OWNER_SECRET_KEY` | the store's container only | owner | none |
  | `atlas-local-worker` | `ATLAS_OBJECTS_ACCESS_KEY_ID`, `ATLAS_OBJECTS_SECRET_KEY` | the worker | read, write | read, write |
  | `atlas-local-simulator` | `ATLAS_SIMULATOR_OBJECTS_ACCESS_KEY_ID`, `ATLAS_SIMULATOR_OBJECTS_SECRET_KEY` | the simulator | write | none |
  | `atlas-local-api` | `ATLAS_STATEMENTS_ACCESS_KEY_ID`, `ATLAS_STATEMENTS_SECRET_KEY` | the API | none | read |

  The first three keys and their rights on the first bucket are P5-0's. This slice adds the second bucket, the worker's right to it and the fourth key.
- `cmd/worker/config.go`: `ATLAS_STATEMENTS_BUCKET` (`String`). The worker builds a second `*objects.Store` with P5-0's endpoint, its own key and this bucket. `cmd/api/config.go` gains four settings: `ATLAS_OBJECTS_ENDPOINT` (`URL`), `ATLAS_STATEMENTS_BUCKET`, `ATLAS_STATEMENTS_ACCESS_KEY_ID` (`String`) and `ATLAS_STATEMENTS_SECRET_KEY` (`Secret`, which P5-0 added to `env`), with P5-0's rule about `https`. Until here the API read no setting of the store (P5-0). From here it opens this bucket, and it reads neither `ATLAS_OBJECTS_BUCKET` nor another process's key.
- `deploy/local/dev.env`: `ATLAS_STATEMENTS_BUCKET=atlas-statements-local`, `ATLAS_STATEMENTS_ACCESS_KEY_ID=atlas-local-api`, `ATLAS_STATEMENTS_SECRET_KEY=dev-only-statements-secret`.
- `Taskfile.yml`: `up` makes the bucket and gives the two rights with P5-0's task `objects:key`.

  ```yaml
  # file: Taskfile.yml, the last commands of up, after P5-0's
        - '{{.COMPOSE}} exec -T objects /garage bucket info $ATLAS_STATEMENTS_BUCKET > /dev/null 2>&1 || {{.COMPOSE}} exec -T objects /garage bucket create $ATLAS_STATEMENTS_BUCKET'
        - task: objects:key
          vars: { GARAGE: '{{.COMPOSE}} exec -T objects /garage', BUCKET: $ATLAS_STATEMENTS_BUCKET, NAME: worker, ID: $ATLAS_OBJECTS_ACCESS_KEY_ID, SECRET: $ATLAS_OBJECTS_SECRET_KEY, RIGHTS: --read --write }
        - task: objects:key
          vars: { GARAGE: '{{.COMPOSE}} exec -T objects /garage', BUCKET: $ATLAS_STATEMENTS_BUCKET, NAME: api, ID: $ATLAS_STATEMENTS_ACCESS_KEY_ID, SECRET: $ATLAS_STATEMENTS_SECRET_KEY, RIGHTS: --read }
  ```

  They can be repeated, as P5-0's can, and like P5-0's they were not run against a store: if Garage behaves differently, fix them here and say so in the pull request. The test stack gets no second bucket: the tests open the store with `objectstest.New` (P5-0), which has the worker's key, and `Delete` needs no more than its right to write.
- `cmd/worker/main.go`: `statement.NewGenerator`; its `Handle` under `statement.TopicGenerate`; `Sweep(ctx, 100)` in the purge loop.
- `cmd/api/internal/server`: `API` gains `statements *statement.Service` and `statementFiles *objects.Store`. `routes.go`: four lines, all `a.session`. The comment on the download's line says: 60 seconds, not 10 (H-9).
- `cmd/api/internal/server/errors.go`: `statement.ErrNotReady` → 409 `REPORT_NOT_READY`, retryable; `statement.ErrFailed` → 409 `STATEMENT_FAILED`; `statement.ErrExpired` → 410 `EXPORT_EXPIRED`; `statement.ErrTooMany` → 429 `RATE_LIMITED`, retryable; `errStoreUnavailable` → `unavailable`. In `problem`, after the header of a denied request:

  ```go
  	if f.status == http.StatusTooManyRequests {
  		header = map[string]string{"Retry-After": strconv.Itoa(int(waitAfterRefusal.Seconds()))}
  	}
  ```

  `waitAfterRefusal` is a constant of one minute in `command.go`. In `attempt`, the last line becomes:

  ```go
  	kept := outcome{live: refusal, keep: refusal}
  	if f.status == http.StatusTooManyRequests {
  		kept.ttl = waitAfterRefusal // the refusal says "wait": after that the same key asks again
  	}
  	return kept, nil
  ```

  No refusal of a use case had a `Retry-After` before this slice. `limited` (R3-4) and `tooMany` (P6-1) write their own and do not pass here. `http.md` §5 gains the sentence: *A 429 found inside a command is kept for a minute, which is what its `Retry-After` says.* H-6 gains a second exception beside the read that records what it disclosed: *and the download of a statement, which authorizes and audits in one `pg.InTx` through `a.attempt` and streams after the commit, without an `Idempotency-Key`.*
- `internal/identity/permissions.go`: `StatementRead`, `StatementCreate` (kinds customer and merchant, `scopeTenant`), `StatementGenerate`, `StatementExpire` (`kinds: []Kind{KindSystem}`), all from §2. Matrix tests and `identity-access-policy.json` follow.
- `cmd/api/internal/server/subjects.go`: `"statement": prefixOf[statement.ID]()`.
- `internal/layout_test.go`: `statement: {identity, ledger, wallet, transfer, payout}`.
- `db/db_test.go` `TestRolePrivileges`: the grants above. The API cannot update a statement, and nobody can delete one.
- `docs/engineering/DEVELOPMENT.md`: the second bucket; the four keys and what each may do; that the bucket's files are not in the database backup; and that a restored database can name a statement whose files are gone, which answers 503 until it expires.

**Tests first**

`internal/statement`, without a database:

1. `TestPeriodBoundariesInTheirZone` — table, with the clock at 2030-01-01: `Africa/Lagos` 2027-01-01 begins `2026-12-31T23:00:00Z`; `UTC` 2028-02-29 to 2028-02-29 is `[2028-02-29T00:00Z, 2028-03-01T00:00Z)`; `UTC` 2026-12-31 ends at `2027-01-01T00:00:00Z`. `America/New_York`: 2027-03-14 begins at `05:00Z` and is 23 hours long, 2027-11-07 begins at `04:00Z` and is 25 hours long. `America/Havana` 2024-03-10 has no midnight and begins at `05:00Z`; 2024-11-03 has two and begins at the first, `04:00Z`. `Africa/Cairo` 2024-04-26 begins at `2024-04-25T22:00:00Z`.
2. `TestPeriodsThatAreRefused` — the end before the start; 367 days, while 366 pass; an end of tomorrow in the zone, although it is already that day in `Pacific/Kiritimati`; `2027-02-30`; `Pacific/Apia` 2011-12-30, a day that did not happen there; `0000-01-01` and `1969-12-31` as a start, which PostgreSQL could not store or no wallet can need: `ErrPeriod`. The zones `""`, `Local`, `local`, `../etc/passwd` and `Mars/Olympus`: `ErrTimeZone`.
3. `TestBuildRefusesFiguresThatDisagree` — the fixture below builds. With `Closing` one minor unit off, with `Recorded` one off, with one movement missing, with one doubled, and with an opening balance of `-1`: `errInconsistent` each time.

The fixture of tests 3, 4 and 5: opening `9007199254740993` (one more than a `float64` can hold), a transfer out of `150050` with the description `=SUM(A1:A9)`, a payout of `501000` with a fee of `1000` to `Ọmọ́lará Ṣẹ̀gun, Bank ****6789` with the description `ìyàwó ₦ 🎉`, a deposit of `1002500`; held `5`; NGN; `Africa/Lagos`, 2027-01-01 to 2027-01-15; cutoff `2027-01-15T10:00:00Z`.

4. `TestTheThreeFormatsAgree` — closing `9007199255092443`, debits `651050`, credits `1002500`. The test parses the CSV with `encoding/csv`, the JSON with `encoding/json/v2`, and the text out of the PDF's content streams, and compares every total, every line's amount and balance and every identifier. In the PDF the opening balance reads `90,071,992,547,409.93` and the closing one `90,071,992,550,924.43`; in the CSV `90071992547409.93` and `90071992550924.43`. The payout's row has debit `5010.00` and fee `10.00`. The name with its combining marks comes out of all three intact, and the emoji is U+FFFD in the PDF only. The JSON validates against `StatementDocument`. PRD phase 11 tests 6, 8.
5. `TestRenderingIsDeterministic` — each format rendered 20 times is byte-identical, also with `TZ` set to `Asia/Tokyo` in a child process, and with `From`, `To` and the cutoff given in that zone. A golden SHA-256 of the CSV and of the JSON is in the test; when one changes, `contentVersion` must be raised. PRD phase 11 test 7.
6. `TestNoCellIsAFormula` — descriptions beginning `=`, `+`, `-`, `@`, a tab and a carriage return, and `=HYPERLINK("http://x","y")`: each cell begins with `'`. No amount cell does. A comma, a quotation mark and a line break inside a description come back from `encoding/csv` as they went in. `5` minor units of NGN read `0.05`, and `0` reads `0.00`. (`decimal` also serves a currency without minor units. The catalogue has none yet, so nothing tests that branch.) PRD phase 11 tests 11, 12.

With a real database (`pgtest`) and the test bucket:

7. `TestALatePostingBelongsToItsEffectiveDay` — a deposit posted on 2027-01-20 with `effective_at` 2027-01-10: a statement of 1 to 15 January generated on the 16th lacks it, and one generated on the 21st has it, in its place by `effective_at`, with a balance on every later line that includes it. The first statement's files do not change. Its opening and closing equal an independent query of the test's own over the postings. PRD phase 11 test 3. `TestMoneyThatCameAndLeftAtOnce` — number 1 brings `100000` with `effective_at` 10:00:00.002, number 2 takes `100000` with 10:00:00.001: the lines are the credit, balance `100000`, and the debit, balance `0`, each with its own time, and the statement is `ready`. In `internal/ledger`, `TestMovementsNeverPassThroughLessThanTheLedgerHad` (`rapid`): random movements that never go below zero by number, with random times: in the order of `inOrder` the running balance never goes below zero.
8. `TestAReversalIsALineOfItsOwn` — a transfer in January, reversed in February: January has the transfer, and its closing is lower; February has a line `reversal` whose `reverses` is the `entry_id` January printed. PRD phase 11 test 4.
9. `TestALineSaysWhatWasTrueThen` — a payout, then its beneficiary is deactivated and one with another name is created for the same account: the statement shows the name of the payout's snapshot. The receiver of a transfer sees the description and neither the sender's name nor a wallet identifier of the sender. The full account number is in none of the files. PRD phase 11 tests 5, 16.
10. `TestAStatementThatCannotBeRightIsNotIssued` — as superuser, change one posting's `balance_after_minor` at the cutoff: `failed`, `inconsistent`, no digest recorded, the counter `atlas.statement.finished` with `outcome=inconsistent` is 1, one `refused` entry of the system. `TestTooManyLinesFail` — with `maxLines` lowered to 3 by the test and four entries: `too_long`.
11. `TestHoldsAreStatedOnce` — a balance of `100000` and a hold of `30000`: closing `100000`, held `30000`; after the payout completes and a new statement: one line of `30000`, held `0`. PRD phase 11 test 9.
12. `TestGenerationSurvivesACrashAnywhere` — a store that fails on the first, second and third `Put` and on each `Get`, and a pool closed before the last commit: after each, a second delivery ends `ready`, with the cutoff of the first run although a transfer was posted in between, and the bucket holds exactly three objects of this statement. The clock of the test has nanoseconds and is not in UTC, and the bytes of the first and of the second run are equal.
13. `TestTwoDeliveriesMakeOneStatement` — `Handle` from four goroutines, 20 rounds: one `allowed` entry, one count of `ready`, three digests that match what is stored.
14. `TestAClosedWalletHasStatements` — close the wallet (P6-5), then ask, generate, download. PRD phase 11 test 10.
15. `TestStatementsFollowTheRole` — each customer and merchant role by create, read and download as §2 says; every workforce role is `kind_not_allowed`; another organization's wallet and statement look like ones that do not exist. A time zone of `'; DROP TABLE x; --` is refused as a time zone.

`cmd/api/internal/server`:

16. `TestADownloadAsksAgain` — two downloads, then the membership is ended: the third is 401, because that ends the member's sessions (`DECISIONS.md` 6.7), although the browser still shows the page. For an actor whose session was read a moment before the end, `Open` itself is refused and nothing is streamed. Each of the first two left an `allowed` entry with the statement, and the refusal of `Open` a `denied` one. PRD phase 11 test 13.
17. `TestADownloadEndsWithTheStatement` — `queued` and `generating`: 409 `REPORT_NOT_READY`; `failed`: 409 `STATEMENT_FAILED`; a format that was not asked for: 422 `/format`; one second before `expires_at`: 200; at it: 410 `EXPORT_EXPIRED`, before and after the sweep has removed the files.
18. `TestADownloadIsTheStoredFile` — the body's SHA-256 is the one in `artifacts` and in `Repr-Digest`; the four headers and `nosniff` are there; the response holds no address of the store. With one byte of the object changed: the client's read ends with `unexpected EOF`, and 32 bytes are missing. With the object shorter: the same. With the object gone: 503.
19. `TestAnEleventhStatementWaits` — ten unfinished, the eleventh is 429 with `Retry-After: 60`; the same key at once: the same answer, `Idempotency-Replayed: true`; one ends, the clock moves 61 seconds, the same key: 202.
20. `TestSweepRemovesOldFilesOnce` — ready 31 days ago: the objects are gone, `expired`, one entry, the digests are still answered. A store that fails on the second `Delete`: still `ready`, and the next sweep ends it. A statement `queued` for 61 minutes: `failed`, `not_finished`, without an `expires_at`. One that is `generating` with two files stored: `failed`; the sweep an hour later removes both, writes one entry, and it stays `failed`. Of two that are due, a store that refuses to delete the first one's files still loses the second one's.
21. The conformance suite gains the four operations, and `TestOthersResourcesLookLikeMissingOnes` three.
22. P5-0's test 11, `TestAProcessReadsNoStoreKeyButItsOwn`, is extended to the eight settings of the table above and not repeated: the API asks for the two of `ATLAS_STATEMENTS_` and for no other, the worker and the simulator still for their own two; the four key identifiers of `dev.env` differ, and the four secrets.

**Steps**

1. Contract, generated types, permissions, the codes.
2. Migration. `ledger.ExtractOf`, `id.Of`, `payout.Notes`; tests 7 and 11 at the ledger.
3. `period.go`, `document.go`, `render.go`: tests 1, 2, 3, 6. Then `pdf.go`: tests 4, 5. **Open one PDF and look at it.**
4. The object store's additions and the second bucket. `generate.go`, `sweep.go`: tests 8, 9, 10, 12, 13, 14, 20.
5. The edge: tests 15 to 19, 21, 22.
6. `task test:db:repeat PKG=./internal/statement RUN=TestTwoDeliveriesMakeOneStatement COUNT=20`.

**Accept** `task check`; `task test:db`; the repeat of step 6; `task db:drill`; by hand on `task up` and `task run:worker`: ask for a statement of the seeded customer's NGN wallet, download the three files, and compare each `sha256sum` with `artifacts`; and `/garage bucket info` for both buckets lists the keys with the rights of the table above.

**Do not** add a pre-signed address, a public bucket, a template engine, a headless browser, a statement across wallets, a logo, a retry button for a failed statement, or an amount computed in floating point. Do not regenerate a ready statement. Do not exempt a column from `guard`. Do not log a description.

**Commit** `statement: PDF, CSV and JSON from the postings`

---

## P6-7 · Audit manifests

**Goal** Each day's audit records are summed up in one signed manifest. Anybody with the public key can later tell whether a record of that day was changed, removed, added or exchanged, and which one.

**Needs** R2-6 (`audit_entries`), R2-8 (the worker), P6-1 (`audit.List`, `internal/operations`, `perPrincipal`).

**Read first** `sql.md` S-10, §5; `go.md` G-37; `internal/platform/audit`; `cmd/dbctl`; `internal/platform/env`; `DECISIONS.md` 3.1, 6.19, 6.20; RFC 6962 section 2.1; RFC 8785.

**What it is.** A day is `[00:00, 24:00)` UTC by `occurred_at`. Each entry becomes one line of canonical JSON, and its SHA-256 is a leaf. The leaves, in the order of `entry_id`, make a Merkle tree as RFC 6962 defines it. The manifest holds the root, the number of entries, the first and last identifier and the digest of the manifest before it, and is signed with Ed25519.

| Attack | What gives it away |
|---|---|
| an entry's content is changed | its leaf differs: `changed`, with the entry |
| an entry is removed | its leaf is left over: `missing`, with the entry |
| an entry is added to a sealed day, or arrives late | it has no leaf: `unexpected`, with the entry |
| two entries exchange their identifiers, so their order changes | each has the leaf of the other: `reordered`, with both |
| a stored leaf is changed to hide one of these | the leaves no longer lead to the signed root: `leaves_invalid` |
| a manifest is changed, or replaced by one signed with another key | `signature_invalid` |
| a day's manifest is removed | the next one does not follow it: `chain_broken`, on the next day |
| the newest manifests are removed, or sealing has stopped | `VerifyAll` expects a manifest for the day before last: `chain_broken` |

**What it does not show.** Somebody who can write the database as its owner **and** holds the signing key can make a new history that verifies. The manifest protects against anything less, with one gap. Somebody with the owner's access alone can delete the newest manifest and change that day's entries before the worker seals it again. The new manifest has a late `sealed_at`, and its digest is not the one the worker logged the first time: the log line is the witness outside the database. An entry that was never written leaves no trace here at all; that an action and its entry commit together is R2-6's work.

**A late entry.** The worker seals a day ten minutes after its end. An entry's `occurred_at` is read from the clock inside its use case and becomes visible when the transaction commits. A request ends within 10 seconds and an outbox handler within 27, so an entry of the day that is still uncommitted after ten minutes is not expected. PRD phase 11 test 19 lets a late entry go to the next batch. It cannot here: a day is defined by `occurred_at`, and a manifest that took in an entry of another day could not say which day is complete. The entry stays where it is, is never added to the sealed day, and is reported as `unexpected`. The worker checks yesterday's day once more when it seals today's, so a late entry is noticed within a day.

**Contract first** Two operations are added, both at the PRD's paths. `Problem.code` gains `AUDIT_MANIFEST_TOO_LARGE` (422, not retryable), with its row in `ERROR_CATALOG.md`: *The day has more entries than a request can verify; use `dbctl audit verify --day`*. `SubjectReference.type` gains `audit_manifest`.

```yaml
  /v1/audit-manifests:
    get:
      operationId: listAuditManifests
      tags: [Reporting]
      summary: The signed manifests of the audit trail, newest day first
      description: |
        For the workforce, with `X-Atlas-Purpose` `security_review`. Reading this list is itself
        audited.
      parameters:
        - $ref: '#/components/parameters/XAtlasPurpose'
        - $ref: '#/components/parameters/PageSize'
        - $ref: '#/components/parameters/Cursor'
      responses:
        '200':
          description: One page of manifests
          headers:
            Cache-Control: {$ref: '#/components/headers/CacheControl'}
          content:
            application/json:
              schema:
                type: object
                additionalProperties: false
                required: [data, page]
                properties:
                  data: {type: array, items: {$ref: '#/components/schemas/AuditManifest'}}
                  page: {$ref: '#/components/schemas/PageInfo'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}

  /v1/audit-manifests/{manifest_id}/verification-runs:
    parameters:
      - $ref: '#/components/parameters/AuditManifestId'
    post:
      operationId: createAuditManifestVerification
      tags: [Reporting]
      summary: Compare a day's audit records with its manifest
      description: |
        For the workforce, with `X-Atlas-Purpose` `security_review`. The day is read again and
        compared while the caller waits. A day of more than 50,000 entries is answered 422. The
        result is not kept, except as the answer to this `Idempotency-Key`; the audit trail
        records that the day was verified. The request has no body. One person may ask six times a
        minute.
      parameters:
        - $ref: '#/components/parameters/XAtlasCSRFToken'
        - $ref: '#/components/parameters/IdempotencyKey'
        - $ref: '#/components/parameters/XAtlasPurpose'
      responses:
        '200':
          description: What was found
          headers:
            Idempotency-Replayed: {$ref: '#/components/headers/IdempotencyReplayed'}
          content:
            application/json:
              schema: {$ref: '#/components/schemas/AuditManifestVerification'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '409': {$ref: '#/components/responses/Conflict'}
        '422': {$ref: '#/components/responses/ValidationFailed'}
        '429': {$ref: '#/components/responses/RateLimited'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}
```

```yaml
    # under components.parameters
    AuditManifestId:
      name: manifest_id
      in: path
      required: true
      schema: {$ref: '#/components/schemas/OpaqueId'}

    # under components.schemas
    AuditManifest:
      type: object
      additionalProperties: false
      required: [id, day, entry_count, root_sha256, manifest_sha256, key_id, signature, sealed_at]
      properties:
        id: {$ref: '#/components/schemas/OpaqueId'}
        day: {description: A day in UTC., type: string, format: date}
        entry_count: {type: integer, format: int64, minimum: 0}
        first_entry_id:
          description: Absent for a day without entries.
          allOf: [{$ref: '#/components/schemas/OpaqueId'}]
        last_entry_id: {$ref: '#/components/schemas/OpaqueId'}
        root_sha256: {type: string, pattern: '^[a-f0-9]{64}$'}
        previous_manifest_sha256:
          description: The `manifest_sha256` of the day before. Absent for the first manifest of all.
          type: string
          pattern: '^[a-f0-9]{64}$'
        manifest_sha256: {type: string, pattern: '^[a-f0-9]{64}$'}
        key_id: {type: string, maxLength: 64}
        signature: {description: Ed25519, base64url without padding., type: string, pattern: '^[A-Za-z0-9_-]{86}$'}
        sealed_at: {type: string, format: date-time}
    AuditManifestVerification:
      type: object
      additionalProperties: false
      required: [manifest_id, day, result, entry_count, findings_total, findings, verified_at]
      properties:
        manifest_id: {$ref: '#/components/schemas/OpaqueId'}
        day: {type: string, format: date}
        result: {type: string, enum: [intact, altered]}
        entry_count: {description: The entries the manifest covers., type: integer, format: int64, minimum: 0}
        findings_total: {type: integer, minimum: 0}
        findings:
          description: The first hundred.
          type: array
          maxItems: 100
          items:
            type: object
            additionalProperties: false
            required: [kind]
            properties:
              kind:
                type: string
                enum: [changed, missing, unexpected, reordered, leaves_invalid, signature_invalid, chain_broken]
              entry_id:
                description: Absent when the finding is about the manifest and not about one entry.
                allOf: [{$ref: '#/components/schemas/OpaqueId'}]
        verified_at: {type: string, format: date-time}
```

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_audit_manifests.sql` | below |
| `db/migrations/NNNN_audit_occurred_at_idx.sql` | below, one statement |
| `db/migrations/NNNN_identity_audit_manifest_permissions.sql` | the two permissions of §2 and their four role rows |
| `internal/platform/audit/merkle.go`, `manifest.go`, `verify.go` | below |
| `internal/operations/manifests.go` | below |
| `cmd/api/internal/server/manifests.go` | below |
| `cmd/worker/audit.go`, `cmd/dbctl/audit.go` | below |
| `docs/runbooks/AUDIT_MANIFEST.md` | what each finding means, and what to do: keep the database as it is, take a backup, compare the entry with the last backup before `sealed_at`, tell security. How to change the key (below) |
| tests | below |

```sql
-- file: db/migrations/NNNN_audit_manifests.sql
-- The signed summary of one UTC day of audit_entries.
CREATE TABLE atlas_platform.audit_manifests (
    manifest_id     uuid        NOT NULL,
    day             date        NOT NULL,
    entry_count     bigint      NOT NULL,
    root_sha256     bytea       NOT NULL,
    first_entry_id  uuid,                  -- NULL for a day without entries
    last_entry_id   uuid,
    previous_sha256 bytea,                 -- NULL for the first manifest of all
    key_id          text        NOT NULL,
    signature       bytea       NOT NULL,
    sealed_at       timestamptz NOT NULL,
    CONSTRAINT audit_manifests_pkey PRIMARY KEY (manifest_id),
    CONSTRAINT audit_manifests_day_key UNIQUE (day),
    CONSTRAINT audit_manifests_entry_count_check CHECK (
        entry_count >= 0 AND num_nulls(first_entry_id, last_entry_id) = CASE WHEN entry_count = 0 THEN 2 ELSE 0 END),
    CONSTRAINT audit_manifests_root_sha256_check CHECK (octet_length(root_sha256) = 32),
    CONSTRAINT audit_manifests_previous_sha256_check CHECK (octet_length(previous_sha256) = 32),
    CONSTRAINT audit_manifests_key_id_check CHECK (key_id ~ '^[a-z0-9][a-z0-9-]{0,63}$'),
    CONSTRAINT audit_manifests_signature_check CHECK (octet_length(signature) = 64)
);

-- The hash each entry had when its day was sealed. The root alone proves that a
-- day changed; these say which entry did. They are not trusted by themselves:
-- verification first checks that they lead to the signed root.
CREATE TABLE atlas_platform.audit_manifest_leaves (
    manifest_id uuid    NOT NULL,
    part        integer NOT NULL,  -- from 0; 10,000 leaves in each but the last
    leaves      bytea   NOT NULL,  -- in the order of entry_id: 16 bytes of entry_id, 32 of hash, repeated
    CONSTRAINT audit_manifest_leaves_pkey PRIMARY KEY (manifest_id, part),
    CONSTRAINT audit_manifest_leaves_manifest_id_fkey
        FOREIGN KEY (manifest_id) REFERENCES atlas_platform.audit_manifests (manifest_id),
    CONSTRAINT audit_manifest_leaves_part_check CHECK (part >= 0),
    CONSTRAINT audit_manifest_leaves_leaves_check CHECK (
        octet_length(leaves) BETWEEN 48 AND 480000 AND octet_length(leaves) % 48 = 0)
);
-- Hashes do not compress.
ALTER TABLE atlas_platform.audit_manifest_leaves ALTER COLUMN leaves SET STORAGE EXTERNAL;

-- Nobody may change or remove a manifest or a leaf: no role holds UPDATE or DELETE.
GRANT SELECT, INSERT ON atlas_platform.audit_manifests, atlas_platform.audit_manifest_leaves TO atlas_worker;
GRANT SELECT ON atlas_platform.audit_manifests, atlas_platform.audit_manifest_leaves TO atlas_api, atlas_reporting_read;
-- The worker seals a day by reading it.
GRANT SELECT ON atlas_platform.audit_entries TO atlas_worker;
```

```sql
-- atlas:no-transaction
-- file: db/migrations/NNNN_audit_occurred_at_idx.sql
CREATE INDEX CONCURRENTLY IF NOT EXISTS audit_entries_occurred_at_entry_id_idx
    ON atlas_platform.audit_entries (occurred_at, entry_id);
```

The index serves the one query that reads a day page by page, and the first day of all. It is a fourth index on the table every command writes to: P6-1's bet on the cost of its three covers this one too, and its benchmark is run again here.

A manifest without leaves could say only that a day changed. The leaves cost 48 bytes for each entry. They are packed 10,000 to a row because one row for each was tried: 50,000 rows took longer than the worker's 5 seconds for one statement. `leaves` carries no foreign key to the entries: an entry may be the very thing that is gone.

```go
// file: internal/platform/audit/merkle.go

// record is one row of audit_entries. The members are in alphabetical order
// and none is left out when it is empty: a value that became NULL is a change.
type record struct {
	Action      string      `json:"action"`
	ActorKind   string      `json:"actor_kind"`
	Assurance   *string     `json:"assurance"`
	Correlation *string     `json:"correlation_id"`
	Decision    pgtype.UUID `json:"decision_id"`
	ID          pgtype.UUID `json:"entry_id"`
	At          string      `json:"occurred_at"` // UTC, always with six decimals: see instant
	Outcome     string      `json:"outcome"`
	Principal   pgtype.UUID `json:"principal_id"`
	Purpose     *string     `json:"purpose"`
	Reason      *string     `json:"reason"`
	Request     *string     `json:"request_id"`
	Session     pgtype.UUID `json:"session_id"`
	TargetID    pgtype.UUID `json:"target_id"`
	TargetType  *string     `json:"target_type"`
	Tenant      pgtype.UUID `json:"tenant_id"`
}

// instant writes a time the one way a hash can depend on. PostgreSQL keeps
// microseconds, so six decimals lose nothing.
func instant(at time.Time) string { return at.UTC().Format("2006-01-02T15:04:05.000000Z") }

// canonical returns the one byte form of v: JSON as RFC 8785 defines it. A
// hash of it does not depend on how the value was stored or read.
func canonical(v any) ([]byte, error) {
	raw, err := json.Marshal(v)
	if err != nil {
		return nil, fmt.Errorf("encode for hashing: %w", err)
	}
	text := jsontext.Value(raw)
	if err := text.Canonicalize(); err != nil {
		return nil, fmt.Errorf("canonicalize: %w", err)
	}
	return text, nil
}

// leafHash is the hash of one entry. The leading byte keeps an entry from
// ever being mistaken for a node of the tree (RFC 6962, section 2.1).
func leafHash(r record) ([32]byte, error) {
	body, err := canonical(r)
	if err != nil {
		return [32]byte{}, err
	}
	return sha256.Sum256(append([]byte{0x00}, body...)), nil
}

func nodeHash(left, right [32]byte) [32]byte {
	var b [65]byte
	b[0] = 0x01
	copy(b[1:33], left[:])
	copy(b[33:], right[:])
	return sha256.Sum256(b[:])
}

// merkleRoot is the RFC 6962 root of the leaves in their order. It keeps one
// hash for each complete subtree, so its memory does not grow with the day.
func merkleRoot(leaves [][32]byte) [32]byte {
	if len(leaves) == 0 {
		return sha256.Sum256(nil)
	}
	var stack [][32]byte
	for i, h := range leaves {
		// Each trailing one bit of i is a complete subtree to the left.
		for n := i; n&1 == 1; n >>= 1 {
			h = nodeHash(stack[len(stack)-1], h)
			stack = stack[:len(stack)-1]
		}
		stack = append(stack, h)
	}
	root := stack[len(stack)-1]
	for i := len(stack) - 2; i >= 0; i-- {
		root = nodeHash(stack[i], root)
	}
	return root
}
```

R4-5's canonical encoder for approvals is typed to its payload and is not moved. The standard library has the general one, `jsontext.Value.Canonicalize`, which follows RFC 8785. `record` names every column of `audit_entries`. A migration that adds a column must decide whether it is covered: `TestRecordCoversEveryColumn` fails until somebody has. A covered new column changes the canonical form of old entries, so it needs `manifestVersion` 2 and a second `record`; the old days keep the first.

```go
// file: internal/platform/audit/manifest.go

type manifestKind struct{}

func (manifestKind) Prefix() string { return "aum" }

// ManifestID identifies a manifest.
type ManifestID = id.ID[manifestKind]

const (
	manifestVersion = 1
	day             = 24 * time.Hour
	// sealGrace is how long after its end a day is sealed. An entry carries the
	// time its use case read from the clock and is visible once its transaction
	// commits. A request has ten seconds and a handler has 27, so nothing that
	// began before midnight can commit this late.
	sealGrace = 10 * time.Minute
	pageSize  = 10_000  // entries read, and leaves stored, at a time
	leafBytes = 16 + 32 // an entry's identifier and its hash
)

// Manifest is the signed summary of one UTC day of audit entries.
type Manifest struct {
	ID       ManifestID
	Day      time.Time // midnight UTC
	Count    int64
	Root     [32]byte // the Merkle root of the entries, in the order of their identifiers
	First    [16]byte // identifiers of the first and last entry; zero for an empty day
	Last     [16]byte
	Previous [32]byte // the digest of the manifest before; zero only for the first of all
	KeyID    string
	SealedAt time.Time

	Signature []byte
}

// content is what is signed.
type content struct {
	Count    int64      `json:"count"`
	Day      string     `json:"day"`
	First    string     `json:"first_entry_id"`
	KeyID    string     `json:"key_id"`
	Last     string     `json:"last_entry_id"`
	ID       ManifestID `json:"manifest_id"`
	Previous string     `json:"previous_manifest_sha256"`
	Root     string     `json:"root_sha256"`
	SealedAt string     `json:"sealed_at"`
	Version  int        `json:"version"`
}

func (m Manifest) signed() ([]byte, error) {
	return canonical(content{
		Count: m.Count, Day: m.Day.Format(time.DateOnly), First: hex.EncodeToString(m.First[:]), KeyID: m.KeyID,
		Last: hex.EncodeToString(m.Last[:]), ID: m.ID, Previous: hex.EncodeToString(m.Previous[:]),
		Root: hex.EncodeToString(m.Root[:]), SealedAt: instant(m.SealedAt), Version: manifestVersion,
	})
}

// Digest is the SHA-256 of what was signed followed by the signature. The next
// day's manifest carries it, which is what chains the days.
func (m Manifest) Digest() ([32]byte, error) {
	body, err := m.signed()
	if err != nil {
		return [32]byte{}, err
	}
	return sha256.Sum256(append(body, m.Signature...)), nil
}

// VerifyKeys are the public keys manifests may be signed with, by identifier.
// A retired key stays here for as long as a manifest names it.
type VerifyKeys map[string]ed25519.PublicKey

// ParseVerifyKeys reads "id:base64url" items.
func ParseVerifyKeys(items []string) (VerifyKeys, error) {
	keys := make(VerifyKeys, len(items))
	for _, item := range items {
		name, encoded, _ := strings.Cut(item, ":")
		key, err := base64.RawURLEncoding.DecodeString(encoded)
		if name == "" || err != nil || len(key) != ed25519.PublicKeySize || keys[name] != nil {
			return nil, errors.New("audit: a verification key is not id:key, or an id is given twice")
		}
		keys[name] = key
	}
	if len(keys) == 0 {
		return nil, errors.New("audit: no verification key")
	}
	return keys, nil
}

// Sealer signs a manifest of each day that has ended.
type Sealer struct {
	keyID string
	key   ed25519.PrivateKey
	now   func() time.Time
}

// NewSealer returns a Sealer for the 32-byte seed. It refuses a seed whose
// public key is not the one keys holds under keyID: otherwise it would sign
// manifests that nobody can verify.
func NewSealer(keyID string, seed logx.Secret, keys VerifyKeys, now func() time.Time) (*Sealer, error) {
	raw := []byte(seed.Reveal())
	if len(raw) != ed25519.SeedSize {
		return nil, errors.New("audit: the signing key is not 32 bytes")
	}
	key := ed25519.NewKeyFromSeed(raw)
	if known, ok := keys[keyID]; !ok || !known.Equal(key.Public()) {
		return nil, errors.New("audit: the signing key does not match the verification key of its identifier")
	}
	return &Sealer{keyID: keyID, key: key, now: now}, nil
}

// sealLock is the advisory lock that lets one worker seal at a time (sql.md
// section 5).
const sealLock = 7238004

const selectNewest = selectManifests + ` ORDER BY day DESC LIMIT 1`

const selectFirstDay = `SELECT min(occurred_at) FROM atlas_platform.audit_entries`

// SealNext seals the earliest day that has ended, is past its grace and has no
// manifest after it. It reports false when there is none, or when another
// worker is sealing. Days are sealed in order and without gaps, an empty day
// included, so a day that is missing later was removed.
func (s *Sealer) SealNext(ctx context.Context, tx pgx.Tx) (Manifest, bool, error) {
	var locked bool
	if err := tx.QueryRow(ctx, `SELECT pg_try_advisory_xact_lock($1)`, sealLock).Scan(&locked); err != nil {
		return Manifest{}, false, fmt.Errorf("lock audit sealing: %w", err)
	}
	if !locked {
		return Manifest{}, false, nil
	}
	m := Manifest{ID: id.New[manifestKind](), KeyID: s.keyID, SealedAt: s.now().UTC().Truncate(time.Microsecond)}
	switch newest, err := scanManifest(tx.QueryRow(ctx, selectNewest)); {
	case errors.Is(err, pgx.ErrNoRows):
		var first *time.Time
		if err := tx.QueryRow(ctx, selectFirstDay).Scan(&first); err != nil {
			return Manifest{}, false, fmt.Errorf("find first audit day: %w", err)
		}
		if first == nil {
			return Manifest{}, false, nil
		}
		m.Day = first.UTC().Truncate(day)
	case err != nil:
		return Manifest{}, false, fmt.Errorf("read newest manifest: %w", err)
	default:
		m.Day = newest.Day.Add(day)
		if m.Previous, err = newest.Digest(); err != nil {
			return Manifest{}, false, err
		}
	}
	if m.SealedAt.Before(m.Day.Add(day + sealGrace)) {
		return Manifest{}, false, nil
	}

	var leaves []leaf
	err := eachRecord(ctx, tx, m.Day, func(r record, hash [32]byte) {
		leaves = append(leaves, leaf{entry: r.ID.Bytes, hash: hash})
	})
	if err != nil {
		return Manifest{}, false, err
	}
	sortLeaves(leaves)
	m.Count, m.Root = int64(len(leaves)), rootOf(leaves)
	if len(leaves) > 0 {
		m.First, m.Last = leaves[0].entry, leaves[len(leaves)-1].entry
	}
	body, err := m.signed()
	if err != nil {
		return Manifest{}, false, err
	}
	m.Signature = ed25519.Sign(s.key, body)
	if err := insert(ctx, tx, m, leaves); err != nil {
		return Manifest{}, false, err
	}
	return m, true, nil
}

// leaf is the hash of one entry and the entry it belongs to.
type leaf struct {
	entry [16]byte
	hash  [32]byte
}

func rootOf(leaves []leaf) [32]byte {
	hashes := make([][32]byte, len(leaves))
	for i, l := range leaves {
		hashes[i] = l.hash
	}
	return merkleRoot(hashes)
}

const selectRecords = `
	SELECT action, actor_kind, assurance, correlation_id, decision_id, entry_id, occurred_at, outcome,
	       principal_id, purpose, reason, request_id, session_id, target_id, target_type, tenant_id
	FROM atlas_platform.audit_entries
	WHERE occurred_at >= $1 AND occurred_at < $2 AND (occurred_at, entry_id) > ($3, $4)
	ORDER BY occurred_at, entry_id
	LIMIT $5`

// eachRecord calls visit for every entry of a day, a page at a time, so that no
// statement runs long and a day need not fit in memory.
func eachRecord(ctx context.Context, db pg.DB, d time.Time, visit func(record, [32]byte)) error {
	after, last := d, pgtype.UUID{Valid: true}
	for {
		rows, err := db.Query(ctx, selectRecords, d, d.Add(day), after, last, pageSize)
		if err != nil {
			return fmt.Errorf("read audit entries: %w", err)
		}
		n := 0
		var r record
		_, err = pgx.ForEachRow(rows, []any{&r.Action, &r.ActorKind, &r.Assurance, &r.Correlation, &r.Decision,
			&r.ID, &after, &r.Outcome, &r.Principal, &r.Purpose, &r.Reason, &r.Request, &r.Session, &r.TargetID,
			&r.TargetType, &r.Tenant}, func() error {
			n, last, r.At = n+1, r.ID, instant(after)
			hash, err := leafHash(r)
			if err != nil {
				return err
			}
			visit(r, hash)
			return nil
		})
		if err != nil {
			return fmt.Errorf("read audit entries: %w", err)
		}
		if n < pageSize {
			return nil
		}
	}
}

const insertManifest = `
	INSERT INTO atlas_platform.audit_manifests
	    (manifest_id, day, entry_count, root_sha256, first_entry_id, last_entry_id,
	     previous_sha256, key_id, signature, sealed_at)
	VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)`

const insertLeaves = `
	INSERT INTO atlas_platform.audit_manifest_leaves (manifest_id, part, leaves) VALUES ($1, $2, $3)`

func insert(ctx context.Context, tx pgx.Tx, m Manifest, leaves []leaf) error {
	present := func(b [16]byte) pgtype.UUID { return pgtype.UUID{Bytes: b, Valid: m.Count > 0} }
	var previous []byte
	if m.Previous != ([32]byte{}) {
		previous = m.Previous[:]
	}
	_, err := tx.Exec(ctx, insertManifest, m.ID, m.Day, m.Count, m.Root[:], present(m.First), present(m.Last),
		previous, m.KeyID, m.Signature, m.SealedAt)
	if err != nil {
		return fmt.Errorf("insert audit manifest: %w", err)
	}
	part := 0
	for some := range slices.Chunk(leaves, pageSize) {
		packed := make([]byte, 0, len(some)*leafBytes)
		for _, l := range some {
			packed = append(append(packed, l.entry[:]...), l.hash[:]...)
		}
		if _, err := tx.Exec(ctx, insertLeaves, m.ID, part, packed); err != nil {
			return fmt.Errorf("insert manifest leaves: %w", err)
		}
		part++
	}
	return nil
}

const selectManifests = `
	SELECT manifest_id, day, entry_count, root_sha256, first_entry_id, last_entry_id,
	       previous_sha256, key_id, signature, sealed_at
	FROM atlas_platform.audit_manifests`

func scanManifest(row pgx.Row) (Manifest, error) {
	var (
		m              Manifest
		root, previous []byte
		first, last    pgtype.UUID
	)
	err := row.Scan(&m.ID, &m.Day, &m.Count, &root, &first, &last, &previous, &m.KeyID, &m.Signature, &m.SealedAt)
	if err != nil {
		return Manifest{}, err
	}
	copy(m.Root[:], root)
	copy(m.Previous[:], previous)
	m.First, m.Last = first.Bytes, last.Bytes
	return m, nil
}
```

The signed text and the entry's text cannot be taken for each other: the first is signed whole and never hashed as a leaf, the second begins with the byte `0x00` when it is hashed.

```go
// file: internal/platform/audit/verify.go

// FindingKind names what verification found wrong.
type FindingKind string

const (
	Changed          FindingKind = "changed"           // an entry no longer has the content that was sealed
	Missing          FindingKind = "missing"           // a sealed entry is gone from its day
	Unexpected       FindingKind = "unexpected"        // an entry of the day was not there when it was sealed
	Reordered        FindingKind = "reordered"         // an entry has the content that was sealed for another one
	LeavesInvalid    FindingKind = "leaves_invalid"    // the stored hashes do not lead to the signed root
	SignatureInvalid FindingKind = "signature_invalid" // the manifest is not what was signed, or its key is unknown
	ChainBroken      FindingKind = "chain_broken"      // the manifest does not follow the one of the day before
)

// Finding is one thing wrong with one day.
type Finding struct {
	Day   time.Time
	Kind  FindingKind
	Entry [16]byte // the entry concerned; zero when the finding is about the manifest
}

// maxSwaps bounds the search for exchanged entries, which compares every
// changed entry with every other. Beyond it they are reported as changed.
const maxSwaps = 100

const (
	selectManifest = selectManifests + ` WHERE manifest_id = $1`
	selectByDay    = selectManifests + ` WHERE day = $1`
	selectBefore   = selectManifests + ` WHERE day < $1 ORDER BY day DESC LIMIT 1`
	selectAfter    = selectManifests + ` WHERE day > $1 ORDER BY day LIMIT 1`
)

// ErrManifestNotFound reports a manifest that does not exist.
var ErrManifestNotFound = errors.New("audit: manifest not found")

// FindManifest returns one manifest.
func FindManifest(ctx context.Context, db pg.DB, id ManifestID) (Manifest, error) {
	return one(db.QueryRow(ctx, selectManifest, id))
}

// ManifestOf returns the manifest of a day, given as midnight UTC.
func ManifestOf(ctx context.Context, db pg.DB, d time.Time) (Manifest, error) {
	return one(db.QueryRow(ctx, selectByDay, d))
}

// ManifestAfter returns the first manifest of a later day than d.
func ManifestAfter(ctx context.Context, db pg.DB, d time.Time) (Manifest, error) {
	return one(db.QueryRow(ctx, selectAfter, d))
}

func one(row pgx.Row) (Manifest, error) {
	m, err := scanManifest(row)
	if errors.Is(err, pgx.ErrNoRows) {
		return Manifest{}, ErrManifestNotFound
	}
	if err != nil {
		return Manifest{}, fmt.Errorf("read audit manifest: %w", err)
	}
	return m, nil
}

// VerifyDay compares one manifest with its signature, with the manifest before
// it and with the entries of its day as they are now. No finding means that
// the day is what was sealed.
func VerifyDay(ctx context.Context, db pg.DB, keys VerifyKeys, m Manifest) ([]Finding, error) {
	var found []Finding
	add := func(kind FindingKind, entry [16]byte) {
		found = append(found, Finding{Day: m.Day, Kind: kind, Entry: entry})
	}

	body, err := m.signed()
	if err != nil {
		return nil, err
	}
	if key, ok := keys[m.KeyID]; !ok || !ed25519.Verify(key, body, m.Signature) {
		add(SignatureInvalid, [16]byte{})
	}
	follows, err := followsPrevious(ctx, db, m)
	if err != nil {
		return nil, err
	}
	if !follows {
		add(ChainBroken, [16]byte{})
	}

	sealed, err := readLeaves(ctx, db, m.ID)
	if err != nil {
		return nil, err
	}
	if int64(len(sealed)) != m.Count || rootOf(sealed) != m.Root {
		// The list that says which entry had which hash cannot be trusted, so
		// the entries are held against the signed root alone.
		add(LeavesInvalid, [16]byte{})
		var present []leaf
		if err := eachRecord(ctx, db, m.Day, func(r record, hash [32]byte) {
			present = append(present, leaf{entry: r.ID.Bytes, hash: hash})
		}); err != nil {
			return nil, err
		}
		sortLeaves(present)
		if rootOf(present) != m.Root {
			add(Changed, [16]byte{})
		}
		return found, nil
	}

	want := make(map[[16]byte][32]byte, len(sealed))
	for _, l := range sealed {
		want[l.entry] = l.hash
	}
	var changed []record
	err = eachRecord(ctx, db, m.Day, func(r record, hash [32]byte) {
		w, ok := want[r.ID.Bytes]
		switch {
		case !ok:
			add(Unexpected, r.ID.Bytes)
		case w != hash:
			changed = append(changed, r)
		}
		want[r.ID.Bytes] = [32]byte{} // seen; no SHA-256 anyone can produce is zero
	})
	if err != nil {
		return nil, err
	}
	for _, l := range sealed {
		if want[l.entry] != ([32]byte{}) {
			add(Missing, l.entry)
		}
	}
	for _, r := range changed {
		swapped, err := exchanged(r, changed, sealed)
		if err != nil {
			return nil, err
		}
		if swapped {
			add(Reordered, r.ID.Bytes)
		} else {
			add(Changed, r.ID.Bytes)
		}
	}
	return found, nil
}

// exchanged reports whether r has the content that was sealed under the
// identifier of another changed entry.
func exchanged(r record, changed []record, sealed []leaf) (bool, error) {
	if len(changed) > maxSwaps {
		return false, nil
	}
	for _, other := range changed {
		if other.ID == r.ID {
			continue
		}
		as := r
		as.ID = other.ID
		hash, err := leafHash(as)
		if err != nil {
			return false, err
		}
		i, ok := slices.BinarySearchFunc(sealed, other.ID.Bytes, func(l leaf, id [16]byte) int {
			return bytes.Compare(l.entry[:], id[:])
		})
		if ok && sealed[i].hash == hash {
			return true, nil
		}
	}
	return false, nil
}

func followsPrevious(ctx context.Context, db pg.DB, m Manifest) (bool, error) {
	before, err := one(db.QueryRow(ctx, selectBefore, m.Day))
	if errors.Is(err, ErrManifestNotFound) {
		return m.Previous == [32]byte{}, nil
	}
	if err != nil {
		return false, err
	}
	digest, err := before.Digest()
	if err != nil {
		return false, err
	}
	return before.Day.Equal(m.Day.Add(-day)) && digest == m.Previous, nil
}

func sortLeaves(leaves []leaf) {
	slices.SortFunc(leaves, func(a, b leaf) int { return bytes.Compare(a.entry[:], b.entry[:]) })
}

const selectLeaves = `
	SELECT leaves FROM atlas_platform.audit_manifest_leaves
	WHERE manifest_id = $1 AND part = $2`

// readLeaves returns the sealed hashes in their order. It stops at the first
// part that is not there; the count then says that something is missing.
func readLeaves(ctx context.Context, db pg.DB, id ManifestID) ([]leaf, error) {
	var leaves []leaf
	for part := 0; ; part++ {
		var packed []byte
		err := db.QueryRow(ctx, selectLeaves, id, part).Scan(&packed)
		if errors.Is(err, pgx.ErrNoRows) {
			return leaves, nil
		}
		if err != nil {
			return nil, fmt.Errorf("read manifest leaves: %w", err)
		}
		for one := range slices.Chunk(packed, leafBytes) {
			leaves = append(leaves, leaf{entry: [16]byte(one[:16]), hash: [32]byte(one[16:])})
		}
	}
}

// VerifyAll verifies every manifest, oldest first, and that the newest one is
// recent enough: at now, the day before last must have been sealed. It calls
// visit after each day.
func VerifyAll(ctx context.Context, db pg.DB, keys VerifyKeys, now time.Time, visit func(Manifest, []Finding)) error {
	var newest time.Time
	for {
		m, err := ManifestAfter(ctx, db, newest)
		if errors.Is(err, ErrManifestNotFound) {
			break
		}
		if err != nil {
			return err
		}
		found, err := VerifyDay(ctx, db, keys, m)
		if err != nil {
			return err
		}
		visit(m, found)
		newest = m.Day
	}
	var first *time.Time
	if err := db.QueryRow(ctx, selectFirstDay).Scan(&first); err != nil {
		return fmt.Errorf("find first audit day: %w", err)
	}
	due := now.UTC().Truncate(day).Add(-2 * day)
	if first != nil && !first.After(due.Add(day)) && newest.Before(due) {
		visit(Manifest{Day: due}, []Finding{{Day: due, Kind: ChainBroken}})
	}
	return nil
}
```

```go
// file: internal/platform/audit/verify.go, continued

const listManifests = selectManifests + ` WHERE day < $1 ORDER BY day DESC LIMIT $2`

// Manifests returns the manifests of days before before, newest first; a zero
// before begins with the newest. It does not authorize.
func Manifests(ctx context.Context, db pg.DB, before time.Time, limit int) ([]Manifest, error) {
	if before.IsZero() {
		before = time.Date(9999, 12, 31, 0, 0, 0, 0, time.UTC)
	}
	rows, err := db.Query(ctx, listManifests, before, limit)
	if err != nil {
		return nil, fmt.Errorf("list audit manifests: %w", err)
	}
	found, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (Manifest, error) { return scanManifest(row) })
	if err != nil {
		return nil, fmt.Errorf("list audit manifests: %w", err)
	}
	return found, nil
}
```

```go
// file: internal/operations/manifests.go

// maxVerifiable is the largest day a request verifies while its caller waits.
const maxVerifiable = 50_000

// ErrDayTooLarge reports a day that only the command verifies.
var ErrDayTooLarge = errors.New("operations: too many audit entries in the day for one request")

// Verification is what a day was found to be.
type Verification struct {
	Manifest audit.Manifest
	Findings []audit.Finding
	At       time.Time
}

// Manifests returns the manifests of days before before, newest first, and
// records that they were read.
func (s *Service) Manifests(ctx context.Context, tx pgx.Tx, actor identity.Actor, before time.Time, limit int) ([]audit.Manifest, error) {
	allowed, err := s.authz.Require(ctx, tx, actor, identity.AuditManifestsRead, identity.Resource{})
	if err != nil {
		return nil, err
	}
	found, err := audit.Manifests(ctx, tx, before, limit)
	if err != nil {
		return nil, err
	}
	return found, allowed.Audit(ctx, tx, s.now())
}

// VerifyManifest compares a day with its manifest and records that somebody
// did. A day that was altered is a finding, and not an error.
func (s *Service) VerifyManifest(ctx context.Context, tx pgx.Tx, actor identity.Actor, id audit.ManifestID) (Verification, error) {
	target := identity.Resource{Type: "audit_manifest", ID: id.Bytes()}
	m, err := audit.FindManifest(ctx, tx, id)
	if errors.Is(err, audit.ErrManifestNotFound) {
		return Verification{}, s.authz.Missing(ctx, tx, actor, identity.AuditManifestsVerify, target)
	}
	if err != nil {
		return Verification{}, err
	}
	allowed, err := s.authz.Require(ctx, tx, actor, identity.AuditManifestsVerify, target)
	if err != nil {
		return Verification{}, err
	}
	if m.Count > maxVerifiable {
		return Verification{}, allowed.Refuse(ErrDayTooLarge)
	}
	found, err := audit.VerifyDay(ctx, tx, s.keys, m)
	if err != nil {
		return Verification{}, err
	}
	at := s.now()
	return Verification{Manifest: m, Findings: found, At: at}, allowed.Audit(ctx, tx, at)
}
```

P6-1's `operations.Service` gains the field `keys audit.VerifyKeys`, and its constructor a last parameter: `New(now func() time.Time, authz *identity.Authorizer, meter metric.Meter, keys audit.VerifyKeys) (*Service, error)`. `cmd/api/main.go` passes the keys of its configuration.

**A bet:** 50,000 entries. The design asked for 500,000. Measured on the laptop of §2, 50,000 take 1.9 s and 200,000 take 6.9 s, and a request has 10 s in all. If the benchmark of test 12 shows less than 1 s for 50,000 on the machine P7 measures on, raise `maxVerifiable` to 200,000 and the sentence in the contract with it. The command has no limit.

```go
// file: cmd/api/internal/server/manifests.go

type manifestResponse struct {
	ID        audit.ManifestID `json:"id"`
	Day       string           `json:"day"`
	Count     int64            `json:"entry_count"`
	First     id.Any           `json:"first_entry_id,omitzero"`
	Last      id.Any           `json:"last_entry_id,omitzero"`
	Root      string           `json:"root_sha256"`
	Previous  string           `json:"previous_manifest_sha256,omitzero"`
	Digest    string           `json:"manifest_sha256"`
	KeyID     string           `json:"key_id"`
	Signature string           `json:"signature"`
	SealedAt  time.Time        `json:"sealed_at"`
}

func toManifestResponse(m audit.Manifest) (manifestResponse, error) {
	digest, err := m.Digest()
	if err != nil {
		return manifestResponse{}, err
	}
	res := manifestResponse{
		ID: m.ID, Day: m.Day.Format(time.DateOnly), Count: m.Count, Root: hex.EncodeToString(m.Root[:]),
		Digest: hex.EncodeToString(digest[:]), KeyID: m.KeyID,
		Signature: base64.RawURLEncoding.EncodeToString(m.Signature), SealedAt: m.SealedAt,
	}
	if m.Count > 0 {
		res.First, res.Last = id.AnyOf("aud", m.First), id.AnyOf("aud", m.Last)
	}
	if m.Previous != ([32]byte{}) {
		res.Previous = hex.EncodeToString(m.Previous[:])
	}
	return res, nil
}

type findingResponse struct {
	Kind  audit.FindingKind `json:"kind"`
	Entry id.Any            `json:"entry_id,omitzero"`
}

type verificationResponse struct {
	Manifest   audit.ManifestID  `json:"manifest_id"`
	Day        string            `json:"day"`
	Result     string            `json:"result"`
	Count      int64             `json:"entry_count"`
	Total      int               `json:"findings_total"`
	Findings   []findingResponse `json:"findings"`
	VerifiedAt time.Time         `json:"verified_at"`
}

func toVerificationResponse(v operations.Verification) verificationResponse {
	res := verificationResponse{
		Manifest: v.Manifest.ID, Day: v.Manifest.Day.Format(time.DateOnly), Result: "intact",
		Count: v.Manifest.Count, Total: len(v.Findings), Findings: []findingResponse{}, VerifiedAt: v.At,
	}
	if res.Total > 0 {
		res.Result = "altered"
	}
	for _, f := range v.Findings[:min(res.Total, 100)] {
		found := findingResponse{Kind: f.Kind}
		if f.Entry != ([16]byte{}) {
			found.Entry = id.AnyOf("aud", f.Entry)
		}
		res.Findings = append(res.Findings, found)
	}
	return res
}

func (a *API) createAuditManifestVerification(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
	purpose, err := statedPurpose(r)
	if err != nil {
		return err
	}
	actor.Purpose = purpose
	var manifestID audit.ManifestID
	if err := pathID(r, "manifest_id", &manifestID); err != nil {
		return err
	}
	if err := noBody(r); err != nil {
		return err
	}
	return a.command(w, r, actor, nil, func(ctx context.Context, tx pgx.Tx) (result, error) {
		v, err := a.operations.VerifyManifest(ctx, tx, actor, manifestID)
		if err != nil {
			return result{}, err
		}
		return result{status: http.StatusOK, body: toVerificationResponse(v)}, nil
	})
}
```

`listAuditManifests` is the list handler with `statedPurpose` before it and the use case inside `pg.InTx`, as `listAuditEvents` is. Its cursor is the day of the last manifest shown, as `YYYY-MM-DD`; anything else in it is `invalidParameter("cursor")`.

```go
// file: cmd/worker/audit.go

// sealAudit seals every day that is due, oldest first, each in a transaction
// of its own. After each it verifies the day before once more, so that an
// entry that arrived after its day was sealed is noticed within a day.
func sealAudit(ctx context.Context, pool *pgxpool.Pool, s *audit.Sealer, keys audit.VerifyKeys, m auditMetrics, log *slog.Logger) error {
	for {
		var (
			sealed audit.Manifest
			more   bool
		)
		err := pg.InTx(ctx, pool, func(tx pgx.Tx) error {
			var err error
			sealed, more, err = s.SealNext(ctx, tx)
			return err
		})
		if err != nil {
			return fmt.Errorf("seal audit day: %w", err)
		}
		if !more {
			return nil
		}
		digest, err := sealed.Digest()
		if err != nil {
			return err
		}
		// This line is a copy of the digest outside the database.
		log.InfoContext(ctx, "audit day sealed", "day", sealed.Day.Format(time.DateOnly),
			"entries", sealed.Count, "manifest_sha256", hex.EncodeToString(digest[:]), "key", sealed.KeyID)
		m.lastSealed.Record(ctx, sealed.Day.Unix())

		before, err := audit.ManifestOf(ctx, pool, sealed.Day.AddDate(0, 0, -1))
		if errors.Is(err, audit.ErrManifestNotFound) {
			continue // the first day of all
		}
		if err != nil {
			return err
		}
		found, err := audit.VerifyDay(ctx, pool, keys, before)
		if err != nil {
			return fmt.Errorf("verify audit day: %w", err)
		}
		for _, f := range found {
			m.findings.Add(ctx, 1, metric.WithAttributes(attribute.String("kind", string(f.Kind))))
		}
		if len(found) > 0 {
			log.ErrorContext(ctx, "audit day altered", "day", before.Day.Format(time.DateOnly), "findings", len(found))
		}
	}
}
```

`auditMetrics` holds the counter `atlas.audit.manifest.findings` with `kind`, and the gauge `atlas.audit.manifest.last_day` (Unix seconds of the newest sealed day). The condition that needs a person is in the runbook: any finding, or a `last_day` older than two days.

```go
// file: cmd/dbctl/audit.go

// verifyAudit compares sealed days with the audit trail and prints each
// finding. It reports whether every day is intact.
func verifyAudit(ctx context.Context, db pg.DB, keys audit.VerifyKeys, day string, now time.Time, out io.Writer) (bool, error) {
	intact := true
	show := func(m audit.Manifest, found []audit.Finding) {
		if len(found) == 0 {
			fmt.Fprintf(out, "%s intact, %d entries\n", m.Day.Format(time.DateOnly), m.Count)
			return
		}
		intact = false
		for _, f := range found {
			entry := "the manifest"
			if f.Entry != ([16]byte{}) {
				entry = id.AnyOf("aud", f.Entry).String()
			}
			fmt.Fprintf(out, "%s %s: %s\n", f.Day.Format(time.DateOnly), f.Kind, entry)
		}
	}
	if day == "" {
		err := audit.VerifyAll(ctx, db, keys, now, show)
		return intact, err
	}
	d, err := time.Parse(time.DateOnly, day)
	if err != nil {
		return false, errors.New("--day takes a day as YYYY-MM-DD")
	}
	m, err := audit.ManifestOf(ctx, db, d)
	if err != nil {
		return false, err
	}
	found, err := audit.VerifyDay(ctx, db, keys, m)
	if err != nil {
		return false, err
	}
	show(m, found)
	return intact, nil
}
```

**Modify**

- `cmd/dbctl/main.go`: `audit verify` with `--day YYYY-MM-DD` or `--all`, one of them required. It connects as the worker role, as `verify` does (P1-3), and exits 1 when a day is not intact.
- `cmd/worker/config.go`: `ATLAS_AUDIT_SIGNING_KEY` (`Key`, 32 bytes, the Ed25519 seed), `ATLAS_AUDIT_SIGNING_KEY_ID` (`String`), `ATLAS_AUDIT_VERIFY_KEYS` (`List`, items `id:base64url`). The worker does not start when the signing key's public half is not in the list under its identifier. `cmd/api/config.go` and `cmd/dbctl/config.go`: `ATLAS_AUDIT_VERIFY_KEYS` alone. The API never has the signing key.
- `deploy/local/dev.env`: `ATLAS_AUDIT_SIGNING_KEY=dev-only:YXRsYXMtZGV2ZWxvcG1lbnQtYXVkaXQtc2lnbmVyLTE`, `ATLAS_AUDIT_SIGNING_KEY_ID=dev-only-1`, `ATLAS_AUDIT_VERIFY_KEYS=dev-only-1:T4aUb8XovXp3qVRr5-OolYv6DQ_gygJYBjQfGKoFbg8`. The seed is the text `atlas-development-audit-signer-1`. `RefuseDevValues` refuses all three outside `local`, because each contains `dev-only`.
- `cmd/worker/main.go`: a loop that calls `sealAudit` once a minute.
- `internal/identity/permissions.go`: `AuditManifestsRead`, `AuditManifestsVerify`: `{kinds: []Kind{KindWorkforce}, purposes: []string{PurposeSecurityReview}, scope: scopeAny}`.
- `cmd/api/internal/server`: `verifyPolicy = ratelimit.Policy{Name: "audit_verification", Limit: 6, Window: time.Minute, Fallback: 2}`; two lines in `routes.go`, the second inside `a.perPrincipal(verifyPolicy, …)`; `operations.ErrDayTooLarge` → 422 `AUDIT_MANIFEST_TOO_LARGE`; `"audit_manifest": prefixOf[audit.ManifestID]()` in `subjects.go`.
- `sql.md` §5, the table of advisory locks: `7238004`, `audit.Sealer.SealNext`, one worker seals at a time. P4-6 took `7238005` for the pause of payouts and left this number for it; P5 and the other slices of P6 take none, and P7 uses P3-4's `7238003`.
- `db/recovery/verify-restore.sh`: the script runs inside the restored server's container, on a network that nothing outside can reach (P1-3), and `dbctl` is not there. So the drill checks only that both tables came back and belong together. This must answer `0`:

  ```sql
  SELECT count(*) FROM atlas_platform.audit_manifests m
  WHERE m.entry_count <> (
      SELECT COALESCE(sum(octet_length(l.leaves)), 0) / 48
      FROM atlas_platform.audit_manifest_leaves l WHERE l.manifest_id = m.manifest_id);
  ```

  That a restored trail verifies against the public keys is shown by the drills of P7-4, whose restored server can be reached.
- `db/db_test.go` `TestRolePrivileges`: the grants above. `atlas_worker` may now read `audit_entries`.

**To change the key:** add the new public key to `ATLAS_AUDIT_VERIFY_KEYS` everywhere and restart; then give the worker the new seed and identifier. The old public key stays in the list for as long as a manifest names it. If a key has leaked, that is not enough: every manifest signed with it proves nothing any more, except by the digests in the log.

**Tests first**

`internal/platform/audit`, without a database:

1. `TestMerkleRootMatchesPublishedVectors` — the leaves ``, `00`, `10`, `2021`, `3031`, `40414243`, `5051525354555657`, `606162636465666768696a6b6c6d6e6f` (hex). The roots of the first 0 to 8 of them are:

   ```text
   0 e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855
   1 6e340b9cffb37a989ca544e6bb780a2c78901d3fb33738768511a30617afa01d
   2 fac54203e7cc696cf0dfcb42c92a1d9dbaf70ad9e621f4bd8d98662f00e3c125
   3 aeb6bcfe274b70a14fb067a5e5578264db0fa9b51af5e0ba159158f329e06e77
   4 d37ee418976dd95753c1c73862b9398fa2a2cf9b4ff0fdfe8b30cd95209614b7
   5 4e3bbb1f7b478dcfe71fb631631519a3bca12c9aefca1612bfce4c13a86264d4
   6 76e67dadbcdf1e10e1b74ddc608abd2f98dfb16fbce75277b5232a127f2087ef
   7 ddb89be403809e325750d3d263cd78929c2942b7942a34b77e122c9594a74c8c
   8 5dc9da79a70659a9ad559cb701ded9a2ab9d823aad2f4960cfe370eff4604328
   ```

   `TestCanonicalEntryIsFixed` — the entry `019b76da-a800-7000-8000-000000000001`, `wallet.freeze` by the workforce principal `019b76da-a800-7000-8000-000000000002`, `allowed`, at 2027-01-15 10:00:00.12 UTC, reason `a<b & "c"`, target type `wallet`, everything else `NULL`, is

   ```json
   {"action":"wallet.freeze","actor_kind":"workforce","assurance":null,"correlation_id":null,"decision_id":null,"entry_id":"019b76da-a800-7000-8000-000000000001","occurred_at":"2027-01-15T10:00:00.120000Z","outcome":"allowed","principal_id":"019b76da-a800-7000-8000-000000000002","purpose":null,"reason":"a<b & \"c\"","request_id":null,"session_id":null,"target_id":null,"target_type":"wallet","tenant_id":null}
   ```

   and its leaf hash is `d6edd7261fd16544573bb9f2be50875ec3cbcf4a2165cf8692d6842662d6771a`. (The value is for the encoder: the table would refuse a target type without an identifier.) `TestRecordCoversEveryColumn` — the names in `record` equal the columns of `audit_entries` in `information_schema`.

With a real database, sealing as `atlas_worker` and tampering as the superuser:

2. `TestADayIsSealedOnceItIsOver` — 3,000 entries on 2027-01-10, none on the 11th, one on the 12th. At `2027-01-13T00:09:59Z` the 10th and the 11th are sealed, the 11th with a count of 0 and no identifiers, and the 12th is not. At `00:10:00` it is. Each `previous_sha256` is the `Digest` of the day before; the first is `NULL`. An empty trail seals nothing.
3. `TestTwoWorkersSealOneManifest` — two loops at a barrier, 20 days: 20 manifests, one for each day, and one log line for each. PRD phase 11 test 18.
4. `TestTheSignatureIsOverTheWholeManifest` — changing each column of `audit_manifests` in turn gives `signature_invalid`, `previous_sha256` and `sealed_at` included.
5. `TestAKeyChangeKeepsOldDaysValid` — a day under `k1`, the next under `k2`: both intact with both keys; without `k1` in the list the first is `signature_invalid`; `NewSealer` refuses a seed that is not the listed key's. PRD phase 11 test 17, rotation.
6. `TestEachKindOfTamperingIsFound` — one table; the state is put back between the rows. PRD phase 11 test 17.

   | What is done | Findings |
   |---|---|
   | nothing | none |
   | the `reason` of one entry is changed | `changed` 1, that entry |
   | it is changed back | none |
   | one entry gets another identifier | `missing` 1, `unexpected` 1 |
   | two entries exchange identifiers | `reordered` 2 |
   | one of the two is then deleted | `changed` 1, `missing` 1 |
   | an entry is inserted into the day | `unexpected` 1 |
   | one byte of `leaves` is changed | `leaves_invalid` 1 |
   | the same, and an entry is changed | `leaves_invalid` 1, `changed` 1 without an entry |
   | `entry_count` is raised by one | `signature_invalid` 1, `leaves_invalid` 1 |
   | the manifest and leaves of the 11th are deleted | `chain_broken` 1, on the 12th |
   | a manifest is replaced by one signed with an unlisted key | `signature_invalid` 1 on its day, `chain_broken` 1 on the next |
   | the clock is three days later and nothing was sealed | `chain_broken` 1, on the day before last |

7. `TestALateEntryIsReportedAndNotAdopted` — an entry with `occurred_at` on the 10th is recorded after the 10th was sealed: the manifest does not change, `VerifyDay` says `unexpected`, and when the 11th is sealed the counter `atlas.audit.manifest.findings` with `kind=unexpected` is 1 and one line is at error level. PRD phase 11 test 19.
8. `TestNobodyCanChangeAManifest` — `UPDATE`, `DELETE` and `TRUNCATE` on both tables fail with `42501` as `atlas_api`, `atlas_worker` and `atlas_reporting_read`; `INSERT` fails as `atlas_api`.
9. `TestVerifyCommand` (`cmd/dbctl`) — an intact trail exits 0 and prints one line for each day; a changed entry exits 1 and prints the day, the kind and the `aud_` identifier; neither `--day` nor `--all`, and both, are errors.

`internal/operations`, `cmd/api/internal/server`, `cmd/worker`:

10. `TestManifestsAreForSecurityReview` — `security_auditor` and `platform_administrator` with `security_review`; every other role, and any other purpose, is refused; a list and a verification each leave one entry. A manifest that does not exist is 404. A verified day with 101 changed entries has `findings_total` 101 and 100 findings. A day of 50,001 entries (its `entry_count` set by the test) is 422. The seventh verification in a minute is 429. The conformance suite gains both operations.
11. `TestSealingThatFailsStopsNothing` — the database is unreachable for one tick: the error is logged, the next tick seals, and no other loop stopped.
12. `BenchmarkVerifyDay` — 50,000 entries. The number goes under **Measured** in `STATUS.md`.

**Steps**

1. `merkle.go`, test 1.
2. The migrations; `manifest.go`, tests 2, 3, 5.
3. `verify.go`, tests 4, 6, 7, 8. Configuration.
4. The worker's loop and the command: tests 9, 11.
5. Contract, permissions, the edge: test 10.
6. The restore drill. Test 12, and P6-1's `BenchmarkCreateTransfer` once more.

**Accept** `task check`; `task test:db`; `task test:db:repeat PKG=./internal/platform/audit RUN=TestTwoWorkersSealOneManifest COUNT=20`; `task db:drill`; by hand: `dbctl audit verify --all` on the development database exits 0.

**Do not** add a hash column to `audit_entries`, a trigger, a chain from entry to entry, a time-stamping service, a second hash, a table of verification results, or a way to seal a day again. Do not give the API the signing key. Do not delete an audit entry to make a verification pass.

**Commit** `audit: a signed manifest of each day`

---

## P6-8 · Aged unknown payouts and integrity checks

**Goal** A payout whose outcome has stayed unknown for half an hour has a case, without anybody looking for it. The person who works on it can have the provider asked again at once, and the case says when the answer has come. Three things that leave the books in balance open a case in the same way: a reversal nobody approved, a hold without its payout, and a provider that says the opposite of how a payout ended.

**Needs** P4-4 (`authorizedPayout`), P4-6 (the inquiry loop, `next_inquiry_at`, `submitted_at`), P6-10 (the role `atlas_payout_owner`), P6-1 (`external_transfer`), P6-2 (`OpenSystem`, `NoteSystem`, `Unsettled`, `Report`), P6-6 (the kept time of a 429, `payout.IDOf`); for the three checks P4-1 (holds), P4-6 (`atlas_payout.attempts` and its category `contradiction`), P5-4 (`payout.Positions`), P6-0 and P6-3 (approved reversals).

**Read first** `DECISIONS.md` 5.10, 9.4, 9.5; P4-6; `internal/cases/system.go`; `http.md` §5; `sql.md` §3.

| A payout | The watcher | A person |
|---|---|---|
| `submitted` or `outcome_unknown`, younger than the limit | nothing | may have the provider asked, if a case about it exists |
| the same, older | opens one case, once | the same |
| `completed` or `failed`, with a case opened here | writes one note on the case | resolves the case |
| ended, and the provider then says the opposite | the third check opens one case for that answer, once | finds out from the provider what is true |
| `funds_reserved`, `cancelled`, or ended without a case | nothing | is refused: nothing was asked, or nothing is unknown |

**Contract first** One operation is added. `Problem.code` has `RATE_LIMITED` and `TRANSFER_STATE_CONFLICT` already.

```yaml
  /v1/operations/external-transfers/{transfer_id}/provider-queries:
    parameters:
      - $ref: '#/components/parameters/ExternalTransferId'
    post:
      operationId: createProviderQuery
      tags: [Operations]
      summary: Have the provider asked about a payout now
      description: |
        For the workforce, with `X-Atlas-Purpose` `operations_investigation`. The payout's next
        inquiry is brought forward to now; the answer, when it comes, is applied as any other. This
        does not decide the outcome. If the provider last said that it has nothing of this payout,
        and the payout was first sent less than 24 hours ago, the next step is the one that was
        planned anyway: the same payout, sent under the same key. Later than that it is only asked.
        Once a minute for each payout, whoever asks: sooner is answered 429.
      parameters:
        - $ref: '#/components/parameters/XAtlasCSRFToken'
        - $ref: '#/components/parameters/IdempotencyKey'
        - $ref: '#/components/parameters/XAtlasPurpose'
      requestBody:
        required: true
        content:
          application/json:
            schema:
              type: object
              additionalProperties: false
              required: [case_id]
              properties:
                case_id:
                  description: A case that names this payout and is not resolved.
                  allOf: [{$ref: '#/components/schemas/CaseId'}]
      responses:
        '202':
          description: The provider will be asked
          headers:
            Idempotency-Replayed: {$ref: '#/components/headers/IdempotencyReplayed'}
          content:
            application/json:
              schema: {$ref: '#/components/schemas/ProviderQuery'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '404': {$ref: '#/components/responses/NotFoundOrConcealed'}
        '409': {$ref: '#/components/responses/Conflict'}
        '413': {$ref: '#/components/responses/RequestTooLarge'}
        '415': {$ref: '#/components/responses/UnsupportedMediaType'}
        '422': {$ref: '#/components/responses/ValidationFailed'}
        '429': {$ref: '#/components/responses/RateLimited'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}
```

```yaml
    # under components.schemas
    ProviderQuery:
      type: object
      additionalProperties: false
      required: [transfer_id, status, requested_at]
      properties:
        transfer_id: {$ref: '#/components/schemas/ExternalTransferId'}
        status:
          description: The payout's status when the request was accepted. It has not changed yet.
          allOf: [{$ref: '#/components/schemas/ExternalTransferStatus'}]
        requested_at: {type: string, format: date-time}
```

`ExternalTransferId` and `ExternalTransferStatus` are P4-4's.

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_payout_cases.sql` | below |
| `db/migrations/NNNN_payout_cases_validate.sql` | below |
| `db/migrations/NNNN_payout_unresolved_idx.sql`, `NNNN_payout_case_opened_idx.sql` | below, one statement each |
| `db/migrations/NNNN_identity_provider_query_permission.sql` | `payout.provider.query` for `operations` |
| `internal/payout/unresolved.go`, `contradiction.go` | below |
| `cmd/worker/payout_cases.go` | below |
| `cmd/api/internal/server/provider_queries.go` | below |
| `db/migrations/NNNN_integrity_checks.sql`, `NNNN_approval_executed_idx.sql`, `NNNN_payout_contradiction_idx.sql` | the worker's grant and two indexes, below |
| `internal/ledger/integrity.go`, `cmd/worker/integrity.go` | the three checks, below |
| `docs/runbooks/UNKNOWN_PAYOUT.md` | what the case means; ask the provider again; compare with the next settlement file; never make a second payout in its place: the worker alone sends this one again, under its own key, within 24 hours of the first time and only after the provider said it has nothing of it (P4-6, D-42); after those 24 hours nothing sends it, so find out from the provider what became of it, and expect the end from its answer or from a settlement file; when the case is about an answer that contradicts the end of the payout, get the provider's own record of the payment, and correct the books, if they are wrong, by what the settlement file brings (P5) and not by hand; when the outcome comes, read it and resolve the case |
| `docs/runbooks/LEDGER_INTEGRITY.md` | the two incidents. *A reversal without an approval:* freeze both wallets (P6-4); treat the API's database password as known to somebody else and change it; read the audit trail and the API's log around the journal's time. *A hold without its payout:* money of a wallet is set aside and nothing will ever end it; find what removed or never wrote the payout. If the case says that the hold is committed, a request to pay it may have left: find out from the provider, by the payout's identifier, whether the money was paid, before anybody plans to give it back. For both: keep the database as it is and take a backup first; change nothing by hand; a correction is a migration that somebody writes and two people review |
| tests | below |

```sql
-- file: db/migrations/NNNN_payout_cases.sql
ALTER TABLE atlas_payout.payouts
    ADD COLUMN case_opened_at timestamptz,  -- when a case was opened because no outcome came
    ADD COLUMN case_noted_at  timestamptz,  -- when that case was told the outcome
    ADD COLUMN last_query_at  timestamptz,  -- when a person last had the provider asked
    ADD CONSTRAINT payouts_case_noted_at_check
        CHECK (case_noted_at IS NULL OR case_opened_at IS NOT NULL) NOT VALID;

GRANT UPDATE (case_opened_at, case_noted_at) ON atlas_payout.payouts TO atlas_worker;

-- What atlas_payout_owner may do here: read what the function looks at, write
-- what it changes. The role and its USAGE on the schema are P6-10's.
GRANT SELECT (payout_id, status, next_inquiry_at), UPDATE (next_inquiry_at, last_query_at)
    ON atlas_payout.payouts TO atlas_payout_owner;

-- Brings the next inquiry of a payout without an outcome forward to p_at, never
-- back, and notes when somebody asked for it. It answers false, and has changed
-- nothing, when the payout has no outcome to wait for.
CREATE FUNCTION atlas_payout.request_inquiry(p_payout_id uuid, p_at timestamptz, OUT o_requested boolean)
LANGUAGE sql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
    WITH asked AS (
        UPDATE atlas_payout.payouts p
           SET next_inquiry_at = least(p.next_inquiry_at, p_at), last_query_at = p_at
         WHERE p.payout_id = p_payout_id AND p.status IN ('submitted', 'outcome_unknown') AND p_at IS NOT NULL
        RETURNING p.payout_id)
    SELECT EXISTS (SELECT FROM asked);
$$;

REVOKE ALL ON FUNCTION atlas_payout.request_inquiry FROM PUBLIC;
GRANT EXECUTE ON FUNCTION atlas_payout.request_inquiry TO atlas_api;

-- PostgreSQL gives an object only to a role that may create in its schema. The
-- right lasts for this one statement.
GRANT CREATE ON SCHEMA atlas_payout TO atlas_payout_owner;
ALTER FUNCTION atlas_payout.request_inquiry OWNER TO atlas_payout_owner;
REVOKE CREATE ON SCHEMA atlas_payout FROM atlas_payout_owner;
```

```sql
-- file: db/migrations/NNNN_payout_cases_validate.sql
ALTER TABLE atlas_payout.payouts VALIDATE CONSTRAINT payouts_case_noted_at_check;
```

```sql
-- atlas:no-transaction
-- file: db/migrations/NNNN_payout_unresolved_idx.sql
CREATE INDEX CONCURRENTLY IF NOT EXISTS payouts_unresolved_submitted_at_idx
    ON atlas_payout.payouts (submitted_at)
    WHERE status IN ('submitted', 'outcome_unknown');
```

```sql
-- atlas:no-transaction
-- file: db/migrations/NNNN_payout_case_opened_idx.sql
CREATE INDEX CONCURRENTLY IF NOT EXISTS payouts_case_opened_at_idx
    ON atlas_payout.payouts (case_opened_at)
    WHERE case_opened_at IS NOT NULL AND case_noted_at IS NULL;
```

The first index serves the watcher and the gauge, the second the notes. Both hold only what is unfinished.

**The API gets a function and no column.** It may write `status` already, because the owner cancels through it (P4-4). What keeps it from cancelling a payout that was sent is `payouts_open_check` (P4-6): a payout without an outcome has a `next_inquiry_at`, one in any other status has none, and the API may not write that column. With `UPDATE` on it, one statement could call a sent payout `cancelled` or `funds_reserved`. So `request_inquiry` writes it instead, declared and owned as S-17 asks. Its owner, `atlas_payout_owner`, cannot log in and holds what its two functions use and nothing else: with a mistake in the body it still could not write `status`. It is plain SQL, because PL/pgSQL is the ledger's (S-19). It is the second `SECURITY DEFINER` function outside the ledger, after `lift_pause` (P6-10). A later migration that replaces or drops it says `SET LOCAL ROLE atlas_payout_owner` first. The rule of one request a minute is not in it: that rule spares the provider and guards no money, and `AskAgain` keeps it under the payout's lock.

The marks are on the payout, and not looked up in the cases, for two reasons. The payouts module does not read another module's tables. And a payout that has a case leaves the watcher's query at once: looking for "aged and without a case" across two schemas would read every aged payout every minute during an outage. `UNIQUE (case_type, source_key)` in the cases stays the authority on "one case".

```go
// file: internal/payout/unresolved.go

// ErrAskedRecently reports a payout the provider was asked about at somebody's
// request less than a minute ago.
var ErrAskedRecently = errors.New("payout: the provider was asked about it a moment ago")

// askAgainAfter is how long one request to ask the provider stands for all.
const askAgainAfter = time.Minute

const takeAged = `
	UPDATE atlas_payout.payouts SET case_opened_at = $2
	WHERE payout_id = (
	    SELECT payout_id FROM atlas_payout.payouts
	    WHERE status IN ('submitted', 'outcome_unknown') AND case_opened_at IS NULL AND submitted_at <= $1
	    ORDER BY submitted_at LIMIT 1
	    FOR NO KEY UPDATE SKIP LOCKED)
	RETURNING payout_id`

// TakeAged marks the oldest payout that was submitted at or before the given
// time, has no outcome and has no case yet, and returns it. It reports false
// when there is none. The caller opens the case in the same transaction. The
// payout itself does not change: its age is not evidence of anything.
func TakeAged(ctx context.Context, tx pgx.Tx, submitted, at time.Time) (ID, bool, error) {
	var p ID
	err := tx.QueryRow(ctx, takeAged, submitted, at).Scan(&p)
	if errors.Is(err, pgx.ErrNoRows) {
		return ID{}, false, nil
	}
	if err != nil {
		return ID{}, false, fmt.Errorf("take aged payout: %w", err)
	}
	return p, true, nil
}

const takeAnswered = `
	UPDATE atlas_payout.payouts SET case_noted_at = $1
	WHERE payout_id = (
	    SELECT payout_id FROM atlas_payout.payouts
	    WHERE case_opened_at IS NOT NULL AND case_noted_at IS NULL
	      AND status IN ('completed', 'failed', 'cancelled')
	    ORDER BY case_opened_at LIMIT 1
	    FOR NO KEY UPDATE SKIP LOCKED)
	RETURNING payout_id, status`

// TakeAnswered marks a payout that has a case and has since reached its end,
// whichever way the evidence came, and returns it with its final status. It
// reports false when there is none. The caller adds the note to the case in the
// same transaction, so the note is written once.
func TakeAnswered(ctx context.Context, tx pgx.Tx, at time.Time) (ID, Status, bool, error) {
	var (
		p      ID
		status Status
	)
	err := tx.QueryRow(ctx, takeAnswered, at).Scan(&p, &status)
	if errors.Is(err, pgx.ErrNoRows) {
		return ID{}, "", false, nil
	}
	if err != nil {
		return ID{}, "", false, fmt.Errorf("take answered payout: %w", err)
	}
	return p, status, true, nil
}

// Ages counts the payouts without an outcome by how long ago they were
// submitted.
type Ages struct {
	UnderFiveMinutes, UnderThirtyMinutes, UnderFourHours, UnderADay int64
	Older                                                           int64 // no longer sent, only asked about (D-42)
}

const countAges = `
	SELECT count(*) FILTER (WHERE submitted_at > $1::timestamptz - interval '5 minutes'),
	       count(*) FILTER (WHERE submitted_at <= $1::timestamptz - interval '5 minutes'
	                          AND submitted_at > $1::timestamptz - interval '30 minutes'),
	       count(*) FILTER (WHERE submitted_at <= $1::timestamptz - interval '30 minutes'
	                          AND submitted_at > $1::timestamptz - interval '4 hours'),
	       count(*) FILTER (WHERE submitted_at <= $1::timestamptz - interval '4 hours'
	                          AND submitted_at > $1::timestamptz - interval '24 hours'),
	       count(*) FILTER (WHERE submitted_at <= $1::timestamptz - interval '24 hours')
	FROM atlas_payout.payouts
	WHERE status IN ('submitted', 'outcome_unknown')`

// Unresolved returns the ages of the payouts whose outcome is not known.
func Unresolved(ctx context.Context, db pg.DB, at time.Time) (Ages, error) {
	var a Ages
	err := db.QueryRow(ctx, countAges, at).Scan(&a.UnderFiveMinutes, &a.UnderThirtyMinutes, &a.UnderFourHours, &a.UnderADay, &a.Older)
	if err != nil {
		return Ages{}, fmt.Errorf("count unresolved payouts: %w", err)
	}
	return a, nil
}

const lockForQuery = `
	SELECT status, last_query_at FROM atlas_payout.payouts
	WHERE payout_id = $1 FOR NO KEY UPDATE`

const askNow = `SELECT o_requested FROM atlas_payout.request_inquiry($1, $2)`

// AskAgain makes the provider be asked about a payout now instead of when its
// turn comes. It asks nothing itself: it brings the payout's turn in the
// worker's inquiry loop forward, so that there is one path to the provider and
// one place that decides what an answer means. about checks the case the person
// named and writes in it; its refusal is this command's.
func (s *Service) AskAgain(ctx context.Context, tx pgx.Tx, actor identity.Actor, p ID,
	about func(ctx context.Context, tx pgx.Tx, at time.Time) error,
) (Status, time.Time, error) {
	_, allowed, err := s.authorizedPayout(ctx, tx, actor, identity.PayoutProviderQuery, p)
	if err != nil {
		return "", time.Time{}, err
	}
	var (
		status Status
		last   *time.Time
	)
	if err := tx.QueryRow(ctx, lockForQuery, p).Scan(&status, &last); err != nil {
		return "", time.Time{}, fmt.Errorf("lock payout: %w", err)
	}
	at := s.now()
	if status != Submitted && status != OutcomeUnknown {
		return "", time.Time{}, allowed.Refuse(ErrStateConflict)
	}
	if last != nil && at.Before(last.Add(askAgainAfter)) {
		return "", time.Time{}, allowed.Refuse(ErrAskedRecently)
	}
	if err := about(ctx, tx, at); err != nil {
		return "", time.Time{}, allowed.Refuse(err)
	}
	var requested bool
	if err := tx.QueryRow(ctx, askNow, p, at).Scan(&requested); err != nil {
		return "", time.Time{}, fmt.Errorf("ask the provider again: %w", err)
	}
	if !requested { // the row is locked and its status was read above
		return "", time.Time{}, fmt.Errorf("ask the provider again: payout %s was not taken", p)
	}
	return status, at, allowed.Audit(ctx, tx, at)
}
```

`authorizedPayout` is P4-4's: it decides before anything is locked, as every command on a payout does.

```go
// file: cmd/worker/payout_cases.go

// casesPerTick bounds one pass. An outage at the provider can age more payouts
// than this; the next pass takes the rest.
const casesPerTick = 500

// watchPayouts opens a case for each payout that has been without an outcome
// for longer than after, and reports the outcome to the case once there is
// one. Each payout has a transaction of its own.
func watchPayouts(ctx context.Context, pool *pgxpool.Pool, service *cases.Service, now func() time.Time, after time.Duration) error {
	for range casesPerTick {
		more := false
		err := pg.InTx(ctx, pool, func(tx pgx.Tx) error {
			at := now()
			p, found, err := payout.TakeAged(ctx, tx, at.Add(-after), at)
			if more = found; err != nil || !found {
				return err
			}
			_, _, err = service.OpenSystem(ctx, tx, cases.Opening{
				Type: cases.AmbiguousProviderOutcome, Priority: cases.High,
				Reason: fmt.Sprintf("The provider has not said what became of this payout for %s. "+
					"The money is still held. Do not send it again.", after),
				Subjects: []cases.Subject{{Type: "external_transfer", ID: p.Bytes()}},
				Source:   p.String(),
			})
			return err
		})
		if err != nil {
			return fmt.Errorf("open a case for an aged payout: %w", err)
		}
		if !more {
			break
		}
	}
	for range casesPerTick {
		more := false
		err := pg.InTx(ctx, pool, func(tx pgx.Tx) error {
			at := now()
			p, status, found, err := payout.TakeAnswered(ctx, tx, at)
			if more = found; err != nil || !found {
				return err
			}
			_, err = cases.NoteSystem(ctx, tx, cases.AmbiguousProviderOutcome, p.String(),
				"The outcome of the payout is now known: "+string(status)+". Check it and resolve this case.", at)
			return err
		})
		if err != nil {
			return fmt.Errorf("report the outcome of a payout to its case: %w", err)
		}
		if !more {
			break
		}
	}
	return nil
}
```

The mark, the case and its audit entry commit together. The two loops do not wait for each other's locks: `SKIP LOCKED` passes over a payout that the inquiry loop holds, and the next minute finds it. Why the note is found by a query and not sent by the code that ends a payout: a payout ends in four places (submission, inquiry, a settlement file, the hold's expiry), and each would have to remember to tell the case.

**The case is not resolved by the outcome.** A person reads the note and resolves it. If somebody had resolved it before the outcome came, the note is written all the same (PRD phase 10 test 10); the case stays resolved, and the case list shows it as changed.

```go
// file: cmd/api/internal/server/provider_queries.go

type createProviderQueryRequest struct {
	CaseID cases.ID `json:"case_id"`
}

type providerQueryResponse struct {
	TransferID  payout.ID     `json:"transfer_id"`
	Status      payout.Status `json:"status"`
	RequestedAt time.Time     `json:"requested_at"`
}

func (a *API) createProviderQuery(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
	purpose, err := statedPurpose(r)
	if err != nil {
		return err
	}
	actor.Purpose = purpose
	var payoutID payout.ID
	if err := pathID(r, "transfer_id", &payoutID); err != nil {
		return err
	}
	req, raw, err := decode[createProviderQueryRequest](w, r)
	if err != nil {
		return err
	}
	if req.CaseID.IsZero() {
		return invalidField("case_id")
	}
	about := func(ctx context.Context, tx pgx.Tx, at time.Time) error {
		c, err := cases.Unsettled(ctx, tx, req.CaseID)
		if err != nil {
			return err
		}
		if !c.Names(cases.Subject{Type: "external_transfer", ID: payoutID.Bytes()}) {
			return cases.ErrSettled // as if there were no such case: it is not this payout's
		}
		return cases.Report(ctx, tx, c.ID, "The provider is being asked again about "+payoutID.String()+".", at)
	}
	return a.command(w, r, actor, raw, func(ctx context.Context, tx pgx.Tx) (result, error) {
		status, at, err := a.payouts.AskAgain(ctx, tx, actor, payoutID, about)
		if errors.Is(err, cases.ErrSettled) {
			return result{}, errors.Join(invalidField("case_id"), err)
		}
		if err != nil {
			return result{}, err
		}
		return result{status: http.StatusAccepted, body: providerQueryResponse{payoutID, status, at}}, nil
	})
}
```

`about` is a function and not an import, because `payout` does not know cases (`internal/layout_test.go`). Whatever it returns goes through `allowed.Refuse`. That is right for `ErrSettled`, and it does no harm to a failure of the database: the refused error still matches the one inside it (R4-3), so `classify` answers 503 and `attempt` stores nothing. `TestADatabaseFailureInTheCaseIsNotARefusal` holds that.

**A second inquiry does no harm.** If the loop is asking at the very moment somebody presses the button, the provider may be asked twice. It is a `GET`, and an outcome is applied once (P4-6). Where the loop's next step is to send the payout again, after `not_found` and within 24 hours of the first time (D-42), that is what comes sooner. It has the payout's own key, so the provider pays once.

### Three integrity checks

`ledger.Verify` proves the books against themselves, and `VerifyHolds` the holds against the balances. Two corruptions pass both, because the books still agree: a reversal of a transfer that nobody approved, which a compromised API process could post by calling the ledger's function itself (`reversed_by`, P6-3), and money held for a payout that does not exist. Each takes two modules to see. Each module answers for its own tables, and `cmd/worker` compares.

The third is no corruption. A provider may answer `declined` for a payout that is `completed`, or `accepted` for one that is `failed`. P4-6 changes nothing then, rightly, and keeps the answer as an attempt. But one of the two is wrong about real money, and only a person can find out which.

| Check | Reads first | Then | A case when | Metric |
|---|---|---|---|---|
| reversal without an approval | the ledger's reversals of transfers | the executed platform approvals of those transfers | no executed `transfer.reverse` approval names the transfer | `atlas.ledger.unapproved_reversals` |
| hold without its payout | the ledger's active holds of purpose `payout`, committed or not | the payouts they name | no payout has that identifier | `atlas.payout.orphan_holds` |
| contradicting answer | the attempts with `failure_category` `contradiction`, with their payouts | nothing | always | none: `atlas.payout.contradictions` counts the cases opened |

An attempt is never removed, so a gauge of the third would never fall again. The case is what stays open, and the counter says when there is a new one.

The order matters. A reversal and the end of its approval commit together (P6-0), and so do a hold and its payout (P4-4). Whoever sees the first therefore finds the second in a later statement, and a check that runs in the middle of a correct command reports nothing. The other order would.

**What a check does:** it opens one case of type `ledger_integrity_incident`, priority `critical`, with the offending identifier as its source: the reversal's journal, or the hold. For the third the type is `ambiguous_provider_outcome`, the priority also `critical`, and the source the attempt: a payout that already had a case for its age gets this one beside it. It changes nothing: it freezes no wallet, reverses nothing and releases no hold. A person does that, and the audit trail then says who.

```sql
-- file: db/migrations/NNNN_integrity_checks.sql
-- The worker may see which targets have an executed approval, and nothing of
-- what was asked, by whom or why.
GRANT USAGE ON SCHEMA atlas_approval TO atlas_worker;
GRANT SELECT (scope, action_type, status, target_id) ON atlas_approval.approvals TO atlas_worker;
```

```sql
-- atlas:no-transaction
-- file: db/migrations/NNNN_approval_executed_idx.sql
CREATE INDEX CONCURRENTLY IF NOT EXISTS approvals_executed_action_type_target_id_idx
    ON atlas_approval.approvals (action_type, target_id)
    WHERE scope = 'platform' AND status = 'executed';
```

```sql
-- atlas:no-transaction
-- file: db/migrations/NNNN_payout_contradiction_idx.sql
CREATE INDEX CONCURRENTLY IF NOT EXISTS attempts_contradiction_attempt_id_idx
    ON atlas_payout.attempts (attempt_id)
    WHERE failure_category = 'contradiction';
```

The checks need no other index. The third would otherwise read every attempt ever made, once a minute; its index holds next to nothing. The ledger's two queries read what is there: `journals_reversal_of_key`, whose entries above any given value are the reversals and nothing else, because `reversal_of` is `NULL` on every other journal; and `holds_purpose_expires_at_idx` (P4-1), which holds the active holds of a purpose by `(expires_at, hold_id)`. The payouts are read by their primary key. The worker's `SELECT` on the ledger's tables (P1-1, P4-1), on `payouts` (P4-4) and on `attempts` (P4-6) exists.

```go
// file: internal/ledger/integrity.go

// TransferReversal is a journal that undid a transfer's.
type TransferReversal struct {
	Journal  JournalID // the reversal
	Original JournalID
	Transfer [16]byte // the original's reference
}

const selectTransferReversals = `
	SELECT r.journal_id, r.reversal_of, o.reference_id
	FROM atlas_ledger.journals r
	JOIN atlas_ledger.journals o ON o.journal_id = r.reversal_of
	WHERE r.reversal_of > $1 AND o.journal_type = 'transfer'
	ORDER BY r.reversal_of
	LIMIT $2`

// TransferReversals returns the reversals of transfers in the order of the
// journals they undid, after the given one; the zero one starts. It does not
// authorize.
func TransferReversals(ctx context.Context, db pg.DB, after JournalID, limit int) ([]TransferReversal, error) {
	rows, err := db.Query(ctx, selectTransferReversals, after.Bytes(), limit)
	if err != nil {
		return nil, fmt.Errorf("list transfer reversals: %w", err)
	}
	found, err := pgx.CollectRows(rows, pgx.RowToStructByPos[TransferReversal])
	if err != nil {
		return nil, fmt.Errorf("list transfer reversals: %w", err)
	}
	return found, nil
}

// PayoutHoldRef is an active hold a payout is said to have made.
type PayoutHoldRef struct {
	Hold      HoldID
	Account   AccountID
	Payout    [16]byte
	ExpiresAt time.Time
	Committed bool // a request to pay it out may be on its way
}

const selectPayoutHolds = `
	SELECT hold_id, account_id, reference_id, expires_at, committed_at IS NOT NULL
	FROM atlas_ledger.holds
	WHERE purpose = $1 AND status = 'active' AND (expires_at, hold_id) > ($2, $3)
	ORDER BY expires_at, hold_id
	LIMIT $4`

// ActivePayoutHolds returns the active holds of payouts, soonest expiry first,
// after the given one; the zero one starts. It does not authorize.
func ActivePayoutHolds(ctx context.Context, db pg.DB, after PayoutHoldRef, limit int) ([]PayoutHoldRef, error) {
	rows, err := db.Query(ctx, selectPayoutHolds, payoutPurpose, after.ExpiresAt, after.Hold.Bytes(), limit)
	if err != nil {
		return nil, fmt.Errorf("list payout holds: %w", err)
	}
	found, err := pgx.CollectRows(rows, pgx.RowToStructByPos[PayoutHoldRef])
	if err != nil {
		return nil, fmt.Errorf("list payout holds: %w", err)
	}
	return found, nil
}
```

The cursors are given as bytes: a zero identifier passed as itself is written as `NULL` (R2-3), and nothing is greater than `NULL`.

```go
// file: internal/approval/platform.go, added

const executedTargets = `
	SELECT DISTINCT target_id
	FROM atlas_approval.approvals
	WHERE scope = 'platform' AND status = 'executed' AND action_type = $1 AND target_id = ANY($2)`

// ExecutedFor returns which of targets have an approval for action that was
// carried out. It does not authorize.
func ExecutedFor(ctx context.Context, db pg.DB, action Action, targets ...[16]byte) (map[[16]byte]bool, error) {
	if len(targets) == 0 {
		return nil, nil
	}
	rows, err := db.Query(ctx, executedTargets, string(action), targets)
	if err != nil {
		return nil, fmt.Errorf("select executed approvals: %w", err)
	}
	executed := make(map[[16]byte]bool)
	var target [16]byte
	if _, err := pgx.ForEachRow(rows, []any{&target}, func() error {
		executed[target] = true
		return nil
	}); err != nil {
		return nil, fmt.Errorf("select executed approvals: %w", err)
	}
	return executed, nil
}
```

For the second check `internal/payout` needs nothing new: `payout.Positions` (P5-4) leaves out a payout that does not exist, and `payout.IDOf` is P6-6's. For the third:

```go
// file: internal/payout/contradiction.go

// AttemptID identifies one request to the provider.
type AttemptID = id.ID[attemptKind]

// Contradiction is an answer that says the opposite of how its payout had
// ended when it came. The payout stayed as it was.
type Contradiction struct {
	Attempt AttemptID
	Payout  ID
	Status  Status // the payout's, now
	Answer  string // the provider's: accepted or declined
}

const selectContradictions = `
	SELECT a.attempt_id, a.payout_id, p.status, a.result
	FROM atlas_payout.attempts a
	JOIN atlas_payout.payouts p ON p.payout_id = a.payout_id
	WHERE a.failure_category = 'contradiction' AND a.attempt_id > $1
	ORDER BY a.attempt_id
	LIMIT $2`

// Contradictions returns the contradicting answers in the order of their
// attempts, after the given one; the zero one starts. It does not authorize.
func Contradictions(ctx context.Context, db pg.DB, after AttemptID, limit int) ([]Contradiction, error) {
	rows, err := db.Query(ctx, selectContradictions, after.Bytes(), limit)
	if err != nil {
		return nil, fmt.Errorf("list contradicting answers: %w", err)
	}
	found, err := pgx.CollectRows(rows, pgx.RowToStructByPos[Contradiction])
	if err != nil {
		return nil, fmt.Errorf("list contradicting answers: %w", err)
	}
	return found, nil
}
```

`attemptKind` is P4-6's. Payout and attempt are read by one query, so they fit together.

```go
// file: cmd/worker/integrity.go

// checkedAtOnce is how many rows one query of a check reads.
const checkedAtOnce = 1000

type integrityMetrics struct {
	reversals metric.Int64Gauge   // atlas.ledger.unapproved_reversals
	holds     metric.Int64Gauge   // atlas.payout.orphan_holds
	answers   metric.Int64Counter // atlas.payout.contradictions
}

// checkIntegrity looks for three things that leave the books in balance and
// need a person all the same, and opens one case for each it finds. It repairs
// nothing. One check that fails does not stop the others.
func checkIntegrity(ctx context.Context, pool *pgxpool.Pool, service *cases.Service, m integrityMetrics) error {
	reversals, err1 := unapprovedReversals(ctx, pool)
	if err1 == nil {
		m.reversals.Record(ctx, int64(len(reversals)))
		_, err1 = openIncidents(ctx, pool, service, reversals)
	}
	holds, err2 := orphanHolds(ctx, pool)
	if err2 == nil {
		m.holds.Record(ctx, int64(len(holds)))
		_, err2 = openIncidents(ctx, pool, service, holds)
	}
	answers, err3 := contradictions(ctx, pool)
	if err3 == nil {
		var opened int
		opened, err3 = openIncidents(ctx, pool, service, answers)
		m.answers.Add(ctx, int64(opened))
	}
	return errors.Join(err1, err2, err3)
}

// unapprovedReversals describes the reversals of transfers that no executed
// approval names. The journals are read before the approvals: the two commit
// together, so the approval of a journal that is seen is there to be found.
func unapprovedReversals(ctx context.Context, db pg.DB) ([]cases.Opening, error) {
	var (
		found []cases.Opening
		after ledger.JournalID
	)
	for {
		page, err := ledger.TransferReversals(ctx, db, after, checkedAtOnce)
		if err != nil || len(page) == 0 {
			return found, err
		}
		transfers := make([][16]byte, len(page))
		for i, r := range page {
			transfers[i] = r.Transfer
		}
		agreed, err := approval.ExecutedFor(ctx, db, approval.TransferReverse, transfers...)
		if err != nil {
			return nil, err
		}
		for _, r := range page {
			if agreed[r.Transfer] {
				continue
			}
			found = append(found, cases.Opening{
				Type: cases.LedgerIntegrityIncident, Priority: cases.Critical,
				Reason: "Journal " + r.Journal.String() + " reversed this transfer, and no approval that was " +
					"carried out names the transfer.",
				Subjects: []cases.Subject{{Type: "transfer", ID: r.Transfer}},
				Source:   r.Journal.String(),
			})
		}
		after = page[len(page)-1].Original
	}
}

// orphanHolds describes the active holds of payouts that do not exist. The
// holds are read before the payouts, for the same reason.
func orphanHolds(ctx context.Context, db pg.DB) ([]cases.Opening, error) {
	var (
		found []cases.Opening
		after ledger.PayoutHoldRef
	)
	for {
		page, err := ledger.ActivePayoutHolds(ctx, db, after, checkedAtOnce)
		if err != nil || len(page) == 0 {
			return found, err
		}
		named := make([]payout.ID, len(page))
		for i, h := range page {
			named[i] = payout.IDOf(h.Payout)
		}
		positions, err := payout.Positions(ctx, db, named...)
		if err != nil {
			return nil, err
		}
		exists := make(map[payout.ID]bool, len(positions))
		for _, p := range positions {
			exists[p.ID] = true
		}
		for i, h := range page {
			if exists[named[i]] {
				continue
			}
			reason := "Hold " + h.Hold.String() + " on account " + h.Account.String() +
				" sets money aside for this payout, and there is no such payout."
			if h.Committed {
				reason += " The hold is committed: the provider may have been asked to pay."
			}
			found = append(found, cases.Opening{
				Type: cases.LedgerIntegrityIncident, Priority: cases.Critical,
				Reason:   reason,
				Subjects: []cases.Subject{{Type: "external_transfer", ID: h.Payout}},
				Source:   h.Hold.String(),
			})
		}
		after = page[len(page)-1]
	}
}

// contradictions describes the answers that say the opposite of how their
// payouts had ended.
func contradictions(ctx context.Context, db pg.DB) ([]cases.Opening, error) {
	var (
		found []cases.Opening
		after payout.AttemptID
	)
	for {
		page, err := payout.Contradictions(ctx, db, after, checkedAtOnce)
		if err != nil || len(page) == 0 {
			return found, err
		}
		for _, c := range page {
			found = append(found, cases.Opening{
				Type: cases.AmbiguousProviderOutcome, Priority: cases.Critical,
				Reason: "In attempt " + c.Attempt.String() + " the provider answered " + c.Answer +
					" about this payout after Atlas had ended it otherwise. The payout is " + string(c.Status) +
					" and was not changed. Find out from the provider whether the money was paid.",
				Subjects: []cases.Subject{{Type: "external_transfer", ID: c.Payout.Bytes()}},
				Source:   c.Attempt.String(),
			})
		}
		after = page[len(page)-1].Attempt
	}
}

// openIncidents opens the cases that are not there yet, each in a transaction
// of its own, and returns how many. It stops after casesPerTick new ones: the
// next pass opens the rest.
func openIncidents(ctx context.Context, pool *pgxpool.Pool, service *cases.Service, incidents []cases.Opening) (int, error) {
	opened := 0
	for _, o := range incidents {
		first := false
		err := pg.InTx(ctx, pool, func(tx pgx.Tx) error {
			var err error
			_, first, err = service.OpenSystem(ctx, tx, o)
			return err
		})
		if err != nil {
			return opened, fmt.Errorf("open an integrity case: %w", err)
		}
		if first {
			opened++
		}
		if opened == casesPerTick {
			break
		}
	}
	return opened, nil
}
```

A finding that stays is found again every minute. `UNIQUE (case_type, source_key)` keeps it to one case and one audit entry, also after somebody has resolved the case, and the gauge of the first two stays above zero until the cause is gone. The resolved case and the gauge then say two different things, and both are true.

**What the first check does not see.** The API's role writes approvals too. A process that is compromised could write a row that looks executed beside the reversal. It would have to name two principals, and the audit trail would have no decision by either. The check catches the direct call, which is the simpler attack and the likelier mistake.

**A bet: every pass reads every reversal and every contradicting answer.** A cursor kept from pass to pass would be cheaper, and could be passed by: the caller of the ledger's function chooses the journal's identifier and its time, and an attempt gets its category when the answer comes, which can be after a younger one's. Each reversal of a transfer needs two people, so there are hundreds and not millions, and a page of 1,000 is two index reads. If a pass takes more than a second (the worker's span says so), run the first and the third check every fifteenth tick.

**Modify**

- `cmd/worker/config.go`: `ATLAS_PAYOUT_UNKNOWN_CASE_AFTER`, a duration, default `30m`, minimum `5m`, read with the method that P3-4 added for `ATLAS_LEDGER_VERIFY_INTERVAL`. P3-4 does not name that method, and `env.Reader` of R2-4 has none for a duration: use the one that is in the code, and do not add a second. `deploy/local/dev.env`: `5m`.
- `cmd/worker/main.go`: a loop that once a minute calls `watchPayouts` and then `checkIntegrity`, whether or not the first failed, and logs each error. An `Int64Gauge` `atlas.payout.unresolved` with `age` = `under_5m`, `5m_to_30m`, `30m_to_4h`, `4h_to_24h`, `over_24h`, recorded from `payout.Unresolved` on the same tick, and the two gauges and the counter of `integrityMetrics`. P4-6's three gauges stay as they are; the table below says which signal means what. `UNKNOWN_PAYOUT.md` names three conditions: `4h_to_24h` above zero, `over_24h` above zero, and any increase of `atlas.payout.contradictions`. It says what the first two ask for. In `4h_to_24h` the provider has been asked some thirty times: find out what is wrong there while Atlas may still send the payout again. In `over_24h` Atlas does not send it any more: get the provider's record of the payment. `LEDGER_INTEGRITY.md` names the other two: either gauge above zero.
- `docs/runbooks/PAYOUTS.md` (P4-6): "nobody may end one by hand before P6" becomes "nobody may end one by hand", with a link to `UNKNOWN_PAYOUT.md`. Of its five conditions two go, because a case and `UNKNOWN_PAYOUT.md` now stand for them: `atlas.payout.unknown.oldest_age` above 3,600, and any attempt with `contradiction`. Three stay: `atlas.payout.overdue` above zero, `atlas.payout.unsealable` above zero, and `atlas.payout.paused` at 1, which means that no organization can create a payout until two people have ended the pause (P6-10). The part about a restore gains a sentence: `dbctl recheck-payouts` counts a payout as sent when it was created, so one that is older than the limit has a case at the worker's first tick, unless its outcome came first.
- `internal/approval/platform.go` (P6-0): `ExecutedFor`, above.
- `internal/identity/permissions.go`: `PayoutProviderQuery: {kinds: []Kind{KindWorkforce}, purposes: []string{PurposeOperationsInvestigation}, scope: scopeAny}`.
- `errors.go`: `payout.ErrAskedRecently` → 429 `RATE_LIMITED`, retryable. `Retry-After` and the minute the answer is kept are P6-6's. `payout.ErrStateConflict` → 409 `TRANSFER_STATE_CONFLICT`: P4-4 has the line.
- `routes.go`: one line, `a.session`.
- `internal/layout_test.go`: nothing changes. `cases: {identity}` and `payout: {identity, ledger, wallet, payout/provider}` stay, and `cmd/worker` composes them, from here on with `approval` too.
- `db/roles.sql`: nothing. The role `atlas_payout_owner` is there since P6-10.
- `db/db_test.go`: P6-10's test of what `atlas_payout_owner` holds gains this slice's part. The role owns `atlas_payout.request_inquiry` too, and holds in addition `SELECT` on `payout_id`, `status` and `next_inquiry_at` and `UPDATE` on `next_inquiry_at` and `last_query_at` of `payouts`, and nothing more. After `SET ROLE atlas_payout_owner` an `UPDATE` of `payouts.status` fails with `42501`.
- `db/db_test.go` `TestRolePrivileges`: `UPDATE` on `case_opened_at` and `case_noted_at` of `payouts` for `atlas_worker`; `EXECUTE` on `atlas_payout.request_inquiry` for `atlas_api` and no other login role; as `atlas_api`, an `UPDATE` of `next_inquiry_at`, of `last_query_at` or of either `case_` column fails with `42501`; `SELECT` on four columns of `approvals` for `atlas_worker` and nothing else there.

**Which signal means what.** None of them repeats another.

| Signal | Counts | Says |
|---|---|---|
| `atlas.payout.unknown`, `atlas.payout.unknown.oldest_age` (P4-6, every 5 s) | `submitted` and `outcome_unknown` | how many payouts wait for an outcome now, and for how long the oldest has: the first sign that the provider is slow or gone |
| `atlas.payout.unresolved` by `age` (here, once a minute) | the same payouts; its five bands add up to `atlas.payout.unknown` | how the waiting is spread: one old payout, or an outage. From `30m_to_4h` on each has a case. `4h_to_24h` above zero: a person is needed today, while a payout the provider has nothing of is still sent again. `over_24h` above zero: Atlas sends it no more and only asks; an answer or a settlement file ends it, or it stays |
| the case (here, after `ATLAS_PAYOUT_UNKNOWN_CASE_AFTER`) | one of those payouts | who works on this one |
| `atlas.payout.overdue` (P4-6, every 5 s) | `funds_reserved` for longer than sixteen minutes | a payout that was never sent and whose money the sweep did not give back. The fault is in Atlas and there is nothing to ask the provider: no case is opened, `createProviderQuery` answers 409, and it stays one of the conditions in `PAYOUTS.md` that need a person |
| `atlas.payout.paused` (P4-6) | 1 while payouts are paused after a restore | no payout can be created. Those that exist are asked about as ever, so the rows above keep their meaning. Two people end it (P6-10) |

**Tests first**

`cmd/worker` (real database, the clock in the test's hand):

1. `TestAnAgedPayoutOpensOneCase` — submitted at 09:00, unknown; at 09:29:59 nothing; at 09:30:00 one case `ambiguous_provider_outcome`, `high`, `open`, whose only subject is the payout and whose reason names 30 minutes; one entry of the system for `cases.open`. A hundred more passes: still one. The payout's status, version, hold and next inquiry have not changed.
2. `TestOnlyPayoutsWithoutAnOutcomeOpenCases` — one of each status, all submitted (or created) two hours ago: `submitted` and `outcome_unknown` have cases; `funds_reserved`, `completed`, `failed` and `cancelled` have none. The `funds_reserved` one is what `atlas.payout.overdue` counts, and `atlas.payout.unknown` is the sum of the five bands of `atlas.payout.unresolved`.
3. `TestTwoWatchersOpenOneCaseForEach` — 60 aged payouts, two workers at a barrier: 60 cases. A transaction that fails after `TakeAged` leaves neither mark nor case. A lock held on one payout delays that one only.
4. `TestAgesAreCounted` — submitted 1, 5, 29, 30, 239, 240, 1439 and 1440 minutes ago: `under_5m` 1, `5m_to_30m` 2, `30m_to_4h` 2, `4h_to_24h` 2, `over_24h` 1.
5. `TestTheOutcomeIsReportedOnce` — table: completed by an inquiry, failed by an inquiry, completed by a settlement file. One note of the system for each, which names the status; the case is still `open`; 20 more passes add nothing. With the case `resolved`, and with it `closed`, before the outcome: the note is there and the state is unchanged. PRD phase 10 test 10. The journal is one, and `ledgertest.AssertConsistent` holds.

`internal/payout`, `cmd/api/internal/server`:

6. `TestAskingAgainBringsTheInquiryForward` — `next_inquiry_at` in ten minutes; after the request the loop's next pass asks the simulator once, and the payout ends with its answer. The API process made no request to the simulator. The case has a note, and there is one `allowed` entry with the payout and the purpose. With `next_inquiry_at` a minute in the past, the request leaves it there. After an attempt that ended `not_found`, the next pass sends the payout once more under the same key, and the simulator has one payment. With the clock 24 hours after the first submission the same request makes the provider be asked and nothing be sent. `TestTheAPICannotMoveASentPayout` — as `atlas_api`, for a `submitted` and an `outcome_unknown` payout: `UPDATE` of `next_inquiry_at` alone, and of `status` and `next_inquiry_at` together, fail with `42501`; of `status` alone to `cancelled` or `funds_reserved` with `23514`; `request_inquiry` with a time in an hour leaves `next_inquiry_at` as it is. For a payout in each other status, and one that does not exist, `request_inquiry` answers false, and every column of the row is what it was.
7. `TestTheProviderIsAskedOnceAMinute` — two people at a barrier: one 202, one 429 with `Retry-After: 60`; at 59 seconds 429; at 60 seconds 202. The 429's own key, sent again after 61 seconds, is 202.
8. `TestAskingAgainNeedsAnOpenCaseAboutThePayout` — a case about another payout, a resolved one, one that does not exist: 422 `/case_id`, the same bytes but for the request identifier, and `next_inquiry_at` is unchanged. Each status with an outcome, and `funds_reserved`: 409 `TRANSFER_STATE_CONFLICT`. `TestADatabaseFailureInTheCaseIsNotARefusal` — a lock timeout inside `about`: 503, and nothing is stored under the key.
9. `TestAskingAgainFollowsTheRole` — `operations` with `operations_investigation` passes; every other role and purpose is refused with a `denied` entry; a payout that does not exist is 404. The conformance suite gains the operation.

`cmd/worker` again, the integrity checks:

10. `TestAReversalWithoutAnApprovalOpensACase` — A sent B `250000`; the test calls `ledger.Reverse` itself on a connection of `atlas_api`. That is the corruption and also the attack. (A superuser cannot plant it with the function: `reverse_journal` compares `session_user` with `reversed_by`.) One pass: one case `ledger_integrity_incident`, `critical`, whose only subject is the transfer and whose reason names the reversal's journal; its `source_key` is that journal's identifier; one entry of the system for `cases.open`; `atlas.ledger.unapproved_reversals` is 1. Table, each still a case: an approval for the transfer that is `pending`, `approved`, `rejected`, `execution_failed`; an `executed` approval for another transfer. `TestAnApprovedReversalOpensNoCase` — the way of P6-3 from the request to the execution, and the reversal of a deposit by `atlas_worker`: no case, and the gauge is 0.
11. `TestAHoldWithoutAPayoutOpensACase` — as the superuser, `atlas_ledger.place_hold` with purpose `payout` and a reference no payout has: one case with the hold as `source_key`, the missing payout as its subject and the account in its reason; `atlas.payout.orphan_holds` is 1. A second orphan is committed by the worker's `atlas_ledger.commit_hold`: its case says that the provider may have been asked, and the first one's does not. A payout in each status that keeps its hold opens none: `funds_reserved` with a hold that is not committed, `submitted` and `outcome_unknown` with one that is. The orphan is released by hand: the gauge is 0, and the case stays `open`. PRD phase 04 test 13, second half.
12. `TestIntegrityChecksChangeNothing` — with both corruptions in place, 100 passes, and two workers at a barrier for the first of them: one case each, one entry each. One case is resolved and 20 more passes run: it stays resolved, there is no second, the gauge is still 1. Every row of `accounts`, `balances`, `holds`, `journals`, `postings`, `payouts` and `approvals` is what it was before the first pass, and `ledgertest.AssertConsistent` holds: the books balance, which is why these checks exist. A transaction that fails after `OpenSystem` leaves no case. One check whose first query fails does not stop the others.
13. `TestIntegrityChecksBesideCorrectWork` — eight goroutines create and cancel payouts, and two pairs of people ask for, decide and execute 50 reversals, while the checks run without a pause and with `checkedAtOnce` lowered to 3: no case. `TestIntegrityQueriesUseTheirIndexes` — `EXPLAIN` over 100,000 journals of which 100 are reversals, 100,000 holds of which 100 are active, and 100,000 attempts of which 5 contradict: `attempts_contradiction_attempt_id_idx`, `journals_reversal_of_key`, `holds_purpose_expires_at_idx`, `approvals_executed_action_type_target_id_idx`.
14. `TestAContradictingAnswerOpensACase` — through P4-6's `record`: `declined` for a completed payout, and `accepted` for a failed one. One pass: one case for each, `ambiguous_provider_outcome`, `critical`, `open`, whose only subject is the payout, whose `source_key` is the attempt and whose reason has the attempt, the answer and the payout's status; one entry of the system for each; `atlas.payout.contradictions` is 2. A hundred more passes, and two workers at once: still two cases, and the counter is still 2. One is resolved and 20 more passes run: it stays resolved. A second contradicting answer about the same payout opens a third case, and a payout with a case for its age gets its own beside it. An answer that agrees with the payout's end opens none. The payouts, their versions, the attempts, the balances and the journals are what they were. PRD phase 07 test 7, second half.

**Steps**

1. Migrations. `unresolved.go`; test 4.
2. The worker: tests 1, 2, 3, 5.
3. Contract, permission, the edge: tests 6 to 9.
4. The three checks: their migrations, `integrity.go` in `internal/ledger` and in `cmd/worker`, `ExecutedFor`, `contradiction.go`; tests 10 to 14.
5. `task test:db:repeat PKG=./cmd/worker RUN='TestTwoWatchersOpenOneCaseForEach|TestIntegrityChecksBesideCorrectWork' COUNT=20`.

**Accept** `task check`; `task test:db`; the repeat of step 5; `task db:drill`; by hand on the local stack: a payout of an amount for which the simulator never answers has a case after five minutes.

**Do not** let age end a payout, release its hold, or resend it. Do not call the provider from the API. Do not resolve a case by itself. Do not add an operation that sets an outcome, an escalation chain, a notification, or a second case when the first is resolved. Do not let an integrity check freeze, reverse, release or repair anything, and do not put its query in a module that does not own the tables.

**Commit** `payout: a case for each aged unknown outcome, contradiction, unapproved reversal and orphan hold`

---

## P6-9 · Operations screens

**Goal** The workforce does everything of P6 on screens: it finds an object, works a case, freezes a wallet, asks for a reversal, decides what a colleague asked for, ends a pause of payouts, reads the audit trail and verifies a day. A customer disputes a transfer, closes a wallet and downloads a statement. No screen decides anything the server does not decide again.

**Needs** P6-0 to P6-8, P6-10, R5-3, R5-4, P2-2, P3-5, P5-5.

**Read first** `frontend.md` in full; [R5](../remediation/R5.md) R5-3 (the move rules, step-up, `Dialog`) and R5-4 (journeys); `apps/web/src/routes/workforce/page.tsx`; `apps/web/src/features/approvals/`; [P3-5](P3-transfers.md) for how a table of refusals is written; the YAML of P6-0 to P6-8 and P6-10.

**Create**

| File in `apps/web/src/features/` | What it is |
|---|---|
| `operations/purpose.tsx` | the purpose selector, and the banner of the workforce mode |
| `operations/queries.ts` | the queries and mutations of search, audit trail, freeze, unfreeze, reversal request, provider query, manifests |
| `operations/search.tsx` | the search form and its results |
| `operations/audit-trail.tsx` | filters and pages of the trail |
| `operations/manifests.tsx` | the list of days, and **Verify this day** |
| `operations/freeze-wallet.tsx` | freeze, and ask to unfreeze |
| `operations/request-reversal.tsx` | the form, opened from a case |
| `operations/ask-provider.tsx` | the button on a case about a payout |
| `operations/payout-pause.tsx` | the notice that payouts are paused, and the form that asks for the end of the pause |
| `operations/platform-approvals.tsx`, `operations/approval-effect.tsx` | the inbox, and what an approval will do |
| `cases/queries.ts`, `cases/list.tsx`, `cases/detail.tsx`, `cases/notes.tsx`, `cases/change.tsx` | cases; `change.tsx` is assign, transition, priority and due date |
| `statements/queries.ts`, `statements/panel.tsx`, `statements/request.tsx`, `statements/save.ts` | statements |
| `transfers/dispute.tsx`, `wallets/close-wallet.tsx` | in the features that exist |
| `ui/kept-text.tsx`, `ui/conflict.tsx` | below: each is used by more than one feature |

Every component is a function with a test beside it. A file past about 200 lines is split (F-11). `src/api/operations.ts` gains one function for each operation of P6, written as the others are. A workforce function takes the purpose as an argument that is not optional, so that a call without one does not compile.

```ts
// src/api/keys.ts, added

// A workforce key holds the purpose: an answer given for one purpose is not
// shown under another.
export const operationsKeys = {
  all: ["operations"] as const,
  search: (purpose: Purpose, q: string, type: string) => ["operations", purpose, "search", type, q] as const,
  trail: (purpose: Purpose, filter: TrailFilter) => ["operations", purpose, "trail", filter] as const,
  manifests: ["operations", "security_review", "manifests"] as const,
  approvals: ["operations", "approvals"] as const,
  payoutPause: (purpose: Purpose) => ["operations", purpose, "payout-pause"] as const,
};
export const caseKeys = {
  all: ["cases"] as const,
  list: (purpose: Purpose, filter: CaseFilter) => ["cases", purpose, "list", filter] as const,
  detail: (purpose: Purpose, id: string) => ["cases", purpose, id] as const,
  notes: (purpose: Purpose, id: string) => ["cases", purpose, id, "notes"] as const,
};
export const statementKeys = {
  all: ["statements"] as const,
  detail: (id: string) => ["statements", id] as const,
};
```

`Purpose`, `TrailFilter` and `CaseFilter` are taken from the generated types (F-3).

```ts
// src/api/client.ts, added

/**
 * Asks for a file. A refusal is the same ApiError that api() throws. The file
 * is read to its end here: one that breaks off is RESPONSE_LOST, and none of
 * it is returned.
 */
export async function download(path: string, body: unknown): Promise<Blob> {
  if (csrfToken === "") throw apiError(0, "CSRF_TOKEN_UNAVAILABLE", "", false);
  const headers = new Headers({
    Accept: "application/pdf, text/csv, application/json, application/problem+json",
    "Content-Type": "application/json",
    "X-Atlas-CSRF-Token": csrfToken,
  });
  let response: Response;
  let file: Blob | undefined;
  let refusal: unknown;
  try {
    response = await fetch(apiOrigin + path, {
      method: "POST",
      headers,
      credentials: "include",
      cache: "no-store",
      // The API gives a file 60 seconds; its own end normally comes first.
      signal: AbortSignal.timeout(Math.max(patience, 75_000)),
      body: JSON.stringify(body),
    });
    if (response.status === 401) csrfToken = "";
    if (response.ok) file = await response.blob();
    else refusal = await content(response);
  } catch {
    throw apiError(0, "RESPONSE_LOST", "", true);
  }
  if (file !== undefined) return file;
  throw refused(response, refusal);
}
```

`refused(response, body)` is the end of `api()`, from `const problem =` on, taken out of it so that both share it; it returns the error and `api()` throws it.

```ts
// src/features/statements/save.ts
import { apiError } from "../../api/error";
import { createStatementDownload } from "../../api/operations";
import type { components } from "../../generated/openapi";

type Statement = components["schemas"]["Statement"];
type Artifact = NonNullable<Statement["artifacts"]>[number];

/**
 * Downloads one file of a statement and hands it to the browser to save, but
 * only if its SHA-256 is the one the API recorded when the file was made.
 */
export async function saveStatement(statement: Statement, artifact: Artifact): Promise<void> {
  const file = await createStatementDownload(statement.id, { format: artifact.format });
  const digest = await crypto.subtle.digest("SHA-256", await file.arrayBuffer());
  if (hex(digest) !== artifact.sha256) throw apiError(0, "CHECKSUM_MISMATCH", "", true);

  const address = URL.createObjectURL(file);
  try {
    const link = document.createElement("a");
    link.href = address;
    link.download = `${statement.id}.${artifact.format}`;
    link.click();
  } finally {
    // The browser has taken the file by the next task.
    setTimeout(() => URL.revokeObjectURL(address), 0);
  }
}

function hex(bytes: ArrayBuffer): string {
  return Array.from(new Uint8Array(bytes), (byte) => byte.toString(16).padStart(2, "0")).join("");
}
```

`CHECKSUM_MISMATCH` is the client's own code, as `RESPONSE_LOST` is. `crypto.subtle` exists on `https` and on `localhost` alone. The local stack uses `localhost`.

```tsx
// src/ui/kept-text.tsx
import type { ComponentProps } from "react";

type Props = ComponentProps<"textarea"> & { label: string; id: string };

/** A field for text that is kept for ever and that others will read. It says so where the person types. */
export function KeptText({ label, id, ...rest }: Props) {
  return (
    <p>
      <label htmlFor={id}>{label}</label>
      <textarea id={id} aria-describedby={`${id}-kept`} {...rest} />
      <small id={`${id}-kept`}>
        This text cannot be changed or removed later. Do not write a password, a card number or a full account number.
      </small>
    </p>
  );
}
```

```tsx
// src/features/operations/purpose.tsx
import type { components } from "../../generated/openapi";

export type Purpose = components["schemas"]["Purpose"];

/** What a workforce member can be here to do, in words. */
const purposes: ReadonlyArray<{ value: Purpose; label: string }> = [
  { value: "operations_investigation", label: "Investigate a problem" },
  { value: "financial_correction", label: "Correct a mistake with money" },
  { value: "security_review", label: "Review security" },
];

type Props = { purpose: Purpose | undefined; onChange: (purpose: Purpose | undefined) => void };

/**
 * Asks why the person is here. Nothing is read before they have said: the
 * answer goes with every request and into the audit trail.
 */
export function PurposeSelector({ purpose, onChange }: Props) {
  return (
    <p>
      <label htmlFor="purpose">Why are you here?</label>
      <select
        id="purpose"
        value={purpose ?? ""}
        onChange={(event) => onChange(purposes.find((p) => p.value === event.target.value)?.value)}
      >
        <option value="">Choose a purpose</option>
        {purposes.map((p) => (
          <option key={p.value} value={p.value}>
            {p.label}
          </option>
        ))}
      </select>
    </p>
  );
}

/** Says on every workforce page that this is the workforce's view, and whose. */
export function WorkforceBanner({ name }: { name: string }) {
  return (
    <p role="note" className="workforce-banner">
      <strong>Workforce mode.</strong> You are {name}. You see customers' objects as staff and never act as a customer.
      Everything you open is recorded. Synthetic data only.
    </p>
  );
}
```

**Modify**

- `routes/workforce/page.tsx`: the banner, the selector, then the sections. The chosen purpose is `useState` in the page: a reload asks again. Settlement (P5-5) keeps its own purpose and stays below.
- `routes/customer/page.tsx`, `routes/merchant/page.tsx`: the statements panel under the history. A row of the history of type `transfer` gets **Dispute**, which sends its `transfer_id` (P6-3), for the sender and for the receiver, and the wallet card **Close wallet**.
- `features/approvals/queries.ts`: the approvals operations now answer with one of two shapes. An approval is an organization's when `"organization_id" in approval`, a page is the platform's when `"scope" in page`. The merchant's panel does not change.
- `public/styles.css`: `.workforce-banner`. The mode is said in words; its colour is an addition.
- `deploy/local/keycloak` and `db/seeds/dev.sql`: three more workforce personas in the series R5-4 began, with the roles `operations`, `risk_analyst` and `security_auditor`.

**What is offered, and when.** A control is on the screen only when `GET /v1/me` lists its permission. When the permission is there and the object's state forbids the action, the control is there, does nothing (`aria-disabled`), and the reason stands beside it (OPS-012).

| Action | Permission | Offered in words | When it cannot be done |
|---|---|---|---|
| Search | `operations.search` | one field, an optional kind, **Search** | no purpose, or `security_review`: "Choose “Investigate” or “Correct” to search." |
| Read the trail | `audit.events.read` | person, action, correlation | |
| Verify a day | `audit.manifests.verify` | **Verify this day** | another purpose: "Choose “Review security”." |
| Assign, move, set priority | `cases.assign`, `cases.transition`, `cases.update` | on the case | only the transitions that the table of P6-2 allows from this state are listed; a closed case says "This case is closed." |
| Note | `cases.note` | on the case | closed: the same |
| Freeze | `wallet.freeze` | on a wallet found or named by a case | |
| Ask to unfreeze | `wallet.unfreeze.request` | on a case that names a wallet | resolved or closed: "Needs an open case." |
| Ask for a reversal | `transfer.reversal.request` | on a case that names a transfer | resolved or closed: "Needs an open case." |
| Ask the provider again | `payout.provider.query` | on a case that names a payout | resolved or closed: the same |
| See that payouts are paused | `payouts.pause.read` | above the sections, while there is a pause | |
| Ask for payouts to start again | `payouts.resume.request` | **Ask to end the pause** in the notice | files are missing: "The provider's files for this time are not complete." Another purpose than "Investigate": "Choose “Investigate a problem”." |
| Decide | `approvals.decide_financial` | **Approve**, **Reject** on a pending approval | own request: "You asked for this. Another person must decide." |
| Execute | `approvals.execute_financial` | **Carry out** on an approved one | expired, or ended: its status in words |
| Dispute | `transfer.dispute` | on a transfer in the history | |
| Close a wallet | `wallet.close` | on the wallet card | balance or held not zero: "Move the money out first." |
| Statement | `statement.create`, `statement.read` | the panel | |

**Behaviour**

- *Purpose first.* Until one is chosen the page makes no request but `GET /v1/me`. Changing it empties `operationsKeys.all` and `caseKeys.all` and closes what was open: what was read for one purpose does not stay on the screen under another.
- *Search.* It runs when the person presses **Search**, never while they type: each search is audited and counts against 60 a minute. A result shows its kind, its two labels and its identifier. No result: "Nothing has exactly this identifier or reference." 429: "You have searched very often. Wait a minute." A payout found by the provider's reference is shown as a payout.
- *The audit trail.* The three filters, then 25 entries and **Load more**. `decision` in words: allowed, denied, refused, with the reason beside it. The target's and the person's identifiers are text to copy. A value that this page does not know is shown as sent (F-8).
- *Manifests.* Day, number of entries, when it was sealed, the digest. **Verify this day** says "Comparing…" and then either "Intact: 3,000 entries are as they were sealed." or, in an alert, "Altered", the total and the first hundred findings in words, with the entries' identifiers. 422 `AUDIT_MANIFEST_TOO_LARGE`: "This day is too large for this page. Run `dbctl audit verify --day …`."
- *Cases.* The list has the filters state and "Mine". The detail shows the reason, the subjects, the owner, the due date and the notes, oldest first. Every text that a person wrote is rendered as text in an element that keeps its line breaks (`white-space: pre-wrap`), inside `<bdi>`; an address in it is not a link.
  - Every change sends `If-Match` with the `ETag` of the case as it is on the screen. Answered 412, the case is read again and the page says "Somebody else changed this case. This is how it is now." What the person typed stays in its field, and nothing is sent again by itself.
  - To `resolved` the form asks for the resolution code. The reason field is a `KeptText`, and so is a note.
  - **Take this case** assigns it to the person who is signed in. A person's identifier can be typed for somebody else; there is no list of colleagues, because no operation gives one.
- *Freeze.* A dialog: what it does ("Nothing leaves or enters this wallet, except the end of a payout already sent. Two people are needed to undo it."), the reason, an optional case, **Freeze now**. 403 `STEP_UP_REQUIRED`: the panel with **Verify** of R5-3, and beforehand the words that the person will have to enter the reason again. On 200 the page shows the wallet as frozen, its version, and a link to its case. Freezing it again while an unfreeze is asked for ends that request. For a wallet that verification froze, freezing it is how a case with its version comes to be.
- *Ask to unfreeze.* From a case about a wallet: the wallet, its version, the reason. The version is a field, because `createApproval` needs it and the page cannot keep it: the answer of the freeze has it, but asking for the unfreeze needs a verification of its own, and that loads the page anew. A session holds one step-up at a time, so freezing again to learn the version would ask for the other verification and lose this one, without end. So the freeze writes the version into its case (P6-4), and the field's help says "The newest note about this wallet in the case states it." 412: "The wallet has changed since. Read the newest note in the case." 409 `APPROVAL_STATE_CONFLICT` or `WALLET_UNDER_VERIFICATION`: the reason in words.
- *Payouts are paused.* Once a purpose is chosen, `getPayoutPause` is read, for whoever holds the permission, and again every 30 seconds while the page is visible. While `paused` is true a notice (`role="status"`) stands above the sections: "Payouts are paused. The system was restored, and payments between {restored_to} and {lost_until} may have been lost. Nobody can create a payout." Both times are in UTC, with the zone written. Then either "The provider's files for this time are not complete. Import the missing ones under Settlement." or "The provider's files for this time are complete. Read the exceptions of their runs before you go on." The form asks for the case and the reason, a `KeptText`. The pause and its version are the ones on the screen and not fields: this answer can be read again after the step-up, as a wallet's version cannot. 412: "The system was restored once more. Read the notice again." and the pause is read again. 409 `PAYOUT_EVIDENCE_INCOMPLETE`: the words of the table. 409 `APPROVAL_STATE_CONFLICT`: "Somebody has asked for this already." The effect of the approval, for all who see it: "Payouts can be created again, in every organization.", the case and the reason. After the execution the notice is gone, because the pause is read again.
- *Ask for a reversal.* The form has the transfer, the case, the reason, and these words: "The whole amount goes back from the receiver to the sender. If the receiver no longer has it, nothing moves and the request ends." **Ask for the reversal**. The answer is the approval, and `approval-effect.tsx` shows its economic effect: the amount through `formatMoney`, "from" the destination wallet "to" the source wallet, the case and the reason. The same component is what the second person reads before deciding.
- *Approvals.* Pending first. A decision is sent with the purpose `approval_review`, the only one its permission accepts, whatever was chosen above; everything else with the chosen one. Each shows its effect, who asked, when it expires, and what the person may do. **Approve** and **Reject** open a dialog that repeats the effect and asks for the reason. **Carry out** repeats it once more, with what happens now: "This moves the money now.", "This lets the wallet go now." or "This starts payouts again now." After `execution_failed` the failure is in words: `recipient_funds_unavailable` "The receiver no longer has the whole amount. Nothing moved."; `account_closed` "One of the wallets is closed."; `variance_open` "The books do not agree for this wallet yet."; `evidence_missing` "The provider's files are not complete. Payouts stay paused."; `target_state_changed` "It changed after the approval. Ask again."
- *Ask the provider again.* On 202: "The provider is being asked. The answer appears in this case as a note." The notes are read again after 5, 15 and 45 seconds, and then no more. 429: "The provider was asked less than a minute ago." 409: "This payout already has an outcome." The page never says "retry the payout".
- *Dispute.* A dialog on the transfer: the category in words, the description (`KeptText`), and "Atlas looks into it. No money moves now." After 201: "We received this." with the reference. A second dispute of the same transfer shows the first one's reference.
- *Close a wallet.* A dialog: "This is for good. You will not have another NGN wallet." with the currency's code; the person types that code to enable **Close wallet**. The refusals of P6-5 by code: `WALLET_NOT_EMPTY` "There is still money in this wallet.", `WALLET_HAS_PENDING_ACTIVITY` "Something is still on its way from this wallet, or a decision about it is open.", `WALLET_FROZEN` "This wallet is frozen."
- *Statements.* The form: wallet, first day, last day, the zone (the browser's own, from `Intl.DateTimeFormat().resolvedOptions().timeZone`, and it can be changed), formats, all three ticked. The dates are native date fields. After 202 the statement is read again after 1, 2, 4 and then every 5 seconds while it is `queued` or `generating` and the page is visible. Ready: the period, the opening and closing balance, the held amount as "Held when this was made", and one button for each file with its size. `inconsistent`: "The figures did not agree, so nothing was issued. We are looking into it." `too_long`: "Ask for a shorter period." Expired: "Its files have been removed. Ask for it again."
- *A download* saves only a file whose digest matches. Otherwise: "The file did not arrive whole. Download it again." and nothing is saved.
- *After a step-up* the browser is back on `/workforce`, `/customer` or `/merchant` with an empty form. Nothing repeats by itself. No reason, note, identifier or purpose is put in storage or in the address (F-2).
- *Keys.* Every command has one idempotency key for one press of its button, reused on a repeat after `RESPONSE_LOST` (F-5). A second press while the first is unanswered sends nothing (F-9).
- The four states of F-9 on every list.

**Tests first** (beside each component; `fetch` replaced as in P3-5)

1. `says that this is workforce mode and whose` — the banner is on the page for each of the seven roles, before and after a purpose is chosen. OPS-005.
2. `reads nothing before a purpose is chosen` — one request, `GET /v1/me`. Then every request of the page carries `X-Atlas-Purpose` with the chosen value, except a decision on an approval, which carries `approval_review`. After a change of purpose the earlier results are gone before the first new answer.
3. `searches when asked and not while typing` — `INV-7` typed: no request; **Search**: one, with `q=INV-7` encoded. Two presses in one tick: one. A 429 shows its words. The page shows no count.
4. `shows decisions and unknown values as they are` — `refused` with `WALLET_FROZEN`; an actor of type `robot` and a target of type `thing` appear as sent. **Load more** sends the cursor.
5. `renders what people wrote as text` — a note, a case's reason and a dispute's description, each `<img src=x onerror=alert(1)>`, `[x](javascript:alert(1))`, `=HYPERLINK("http://x","y")` and a line with U+202E: each is the text content of its element, there is no new link or image, the line breaks are kept, and what follows it is not reordered. PRD phase 10 test 6. Each `KeptText` is described by its warning (`aria-describedby`).
6. `offers only the transitions of the state` — for each of the five states the options equal P6-2's table; `resolved` asks for a code and is not sent without one.
7. `says when somebody else changed the case` — 412: the case is read again, the notice is shown, the typed reason is still in its field, no second command is sent; the next press carries the new `If-Match`.
8. `shows an action's reason when it cannot be done` — one case for each row of the table above with an entry in its last column: the control has `aria-disabled`, the words are beside it, a click sends nothing. Without the permission the control is not in the document.
9. `does not let a person decide what they asked for` — the requester's own approval has the words and no **Approve**. For another person **Approve** opens a dialog that names `NGN 1,000.00`, both wallets and the case. An `execution_failed` approval shows its failure in words, and an unknown category as sent.
10. `asks for verification and repeats nothing` — freeze, reversal, unfreeze, the end of a pause, decide, execute and close, each answered 403 `STEP_UP_REQUIRED`: **Verify** posts a challenge for the action P6 names, the command was sent once, and nothing of the form is in `localStorage`, `sessionStorage` or the address.
11. `asks for an unfreeze with the version the person gives` — version `2` typed: one `createApproval` with `expected_wallet_version` 2 and no request to freeze. `0`, `x` and an empty field show their message and send nothing. A 412 shows its words and keeps the reason. That a freeze states the version in its case is P6-4 test 3.
12. `saves a file only when its digest matches` — the right bytes: one object URL, revoked, and the name `stm_….pdf`. One byte changed: the words, and no object URL. A body cut off: `RESPONSE_LOST`, the same words. A 410: "Its files have been removed." A 401 ends the session as any other.
13. `follows a statement until it ends` — `queued`, `generating`, `ready` with fake timers: three reads and no fourth in a minute; none while the page is hidden. `9007199254740993` is shown as `NGN 90,071,992,547,409.93`.
14. `TestWhatAScreenHidesTheServerRefuses` (Go, `cmd/api/internal/server`) — for every row of the table above and every workforce, merchant and customer role without the permission: the request, sent directly with a valid session and CSRF token, is refused with the documented status, one `denied` entry is written, and nothing changed. PRD phase 10 test 11.
15. End to end, three journeys after those of P5-5. Each reads the balances first and asserts the change it caused, and each persona has a browser context of its own.
    - *A transfer is put back.* The customer sends `1,000.00` NGN to the merchant and disputes it as "wrong recipient". The operator chooses "Correct a mistake with money", finds the case, takes it, moves it to `investigating`, asks for the reversal (step-up) and moves the case to `pending_approval`. The operator's own view offers no **Approve**. The risk analyst, who is another person, reads the effect and approves (step-up). The operator carries it out (step-up). Both balances are what they were before the transfer, the customer's history has two lines, and the operator resolves the case as `reversed`.
    - *A wallet is stopped and let go.* The operator freezes the customer's NGN wallet (step-up). The customer's next transfer is refused with "This wallet is frozen and cannot send money." The operator reads the version in the case and asks for the unfreeze, the risk analyst approves, the operator carries it out, and the same transfer succeeds.
    - *A statement.* The customer asks for this month in all three formats, waits for "ready" and downloads each. The SHA-256 of each file on disk equals the one that `GET /v1/statements/{id}` gives; the closing balance in the JSON equals the wallet card's when the customer has sent nothing since. Then the security auditor opens the manifests page: it says either that a day is intact or that none has been sealed yet.

    A time-based code works once: between two step-ups of one person the helper waits for the next code (R5-4).
16. `says that payouts are paused and asks for the end` — `{"paused":false}`: no notice. A pause with `evidence_complete` false: both times in UTC, the words about the files, and **Ask to end the pause** with `aria-disabled`, which sends nothing. With true: one `createApproval` with the pause's identifier, `expected_pause_version` 2 as the pause says, the case and the reason. A 412 shows its words, reads the pause again and keeps the reason. Without `payouts.pause.read` there is no request for the pause; without `payouts.resume.request` there is the notice and no form.

**Steps**

1. Personas; `operations.ts`, `keys.ts`; `purpose.tsx`, `kept-text.tsx`, `conflict.tsx`, with tests 1, 2.
2. Search, trail, manifests: tests 3, 4.
3. Cases: tests 5, 6, 7. **Ask the provider again**.
4. Freeze, unfreeze, reversal, the pause, approvals: tests 8 to 11 and 16.
5. `download`, statements, dispute, closing: tests 12, 13.
6. Test 14, then the journeys.

This is a large slice. If the pull request passes 2,000 changed lines, split it after step 3 into two with the same order.

**Accept** `task check:web`; `task check`; `task test:db`; `task e2e` three times in a row; every page can be used with the keyboard alone.

**Do not** add a router, a table library, a form library, a chart, an export or copy-all button, a picture of a customer, a search while typing, a "log in as" control, an automatic repeat after a step-up, or a control that will one day do something. Do not store a purpose. Do not show an amount the API did not send. Do not work out in the browser whether an action is allowed.

**Commit** `web: operations screens, disputes, closing and statements`

---

## P6-10 · Lift a payout pause with a second person

**Goal** After a restore, payouts are created again when one member of the workforce has asked for it and another one has agreed, both signed in, and not before the provider's files for the lost interval are settled. The command that took two names from whoever ran it is gone.

**Needs** P4-6 (the pause), P5-4 (`settlement.Covers`), P6-0 (platform approvals), P6-2 (cases, `subjects.go`), P6-4 (the form of `createApproval`'s answer). It is built directly after P6-4. P6-8 finds the role `atlas_payout_owner` that this slice makes.

**Read first** `DECISIONS.md` 9.10 (D-43); `sql.md` S-16, S-17, §5; [P4-6](P4-payouts.md), the part about `pause.go` and what follows a restore; [P5-4](P5-settlement.md), *The files that cover a lost interval*; P6-0 and P6-4 above.

| The pause | A request to end it | Its approval, decided or executed |
|---|---|---|
| open, the files cover the interval, the version is the one named | accepted | payouts are created again |
| open, a file is missing or not settled | refused, 409 `PAYOUT_EVIDENCE_INCOMPLETE` | a yes is refused and the request stays `pending`; an execution ends it as `evidence_missing` |
| widened by a second restore since | refused, 412 `PRECONDITION_FAILED` | a yes is refused; an execution ends it as `target_state_changed` |
| over, or another one | refused, 404 | the same as widened |
| open, and the case is resolved | refused, 422 | the same as widened |

**Contract first** One operation is added, and `createApproval` accepts a fourth request.

- `OperationsApproval.action_type` gains `payouts.resume`, its `failure_category` gains `evidence_missing`, and `OperationsApprovalPayload.target_type` gains `payout_pause`. Each is a value more in an enumeration, inside an alternative of a response, which the check allows (§2). `payload` needs no new member: `target_id` is the pause.
- `StepUpChallengeRequest.action` gains `payouts.resume.request`.
- `Problem.code` gains `PAYOUT_EVIDENCE_INCOMPLETE` (409, not retryable), with its row in `ERROR_CATALOG.md`: *The provider's settlement files do not cover the whole time that was lost; import and settle the missing ones*.

```yaml
  /v1/operations/payout-pause:
    get:
      operationId: getPayoutPause
      tags: [Operations]
      summary: Whether payouts are paused after a restore
      description: |
        For the workforce, with `X-Atlas-Purpose`. While payouts are paused no organization can
        create one, and is answered `PAYOUTS_PAUSED`. Ending the pause needs an approval:
        `createApproval` with the action `payouts.resume`.
      parameters:
        - $ref: '#/components/parameters/XAtlasPurpose'
      responses:
        '200':
          description: The pause, or that there is none
          headers:
            Cache-Control: {$ref: '#/components/headers/CacheControl'}
          content:
            application/json:
              schema: {$ref: '#/components/schemas/PayoutPauseState'}
        '400': {$ref: '#/components/responses/RequestMalformed'}
        '401': {$ref: '#/components/responses/AuthenticationRequired'}
        '403': {$ref: '#/components/responses/Forbidden'}
        '503': {$ref: '#/components/responses/ServiceUnavailable'}
```

```yaml
    # under components.schemas
    PayoutPauseState:
      type: object
      additionalProperties: false
      required: [paused]
      properties:
        paused: {type: boolean}
        pause:
          description: Present while `paused` is true.
          allOf: [{$ref: '#/components/schemas/PayoutPause'}]
    PayoutPause:
      type: object
      additionalProperties: false
      required: [id, restored_to, lost_until, evidence_complete, version, created_at]
      properties:
        id: {$ref: '#/components/schemas/OpaqueId'}
        restored_to:
          description: The last moment the restored data is known to hold.
          type: string
          format: date-time
        lost_until:
          description: The lost system had paid nothing after this.
          type: string
          format: date-time
        evidence_complete:
          description: |
            The provider's settlement files cover the time between the two in every currency, and
            each is settled. The pause does not end by itself when this is true.
          type: boolean
        version:
          description: Increases when a second restore widens the pause.
          type: integer
          minimum: 1
        created_at: {type: string, format: date-time}

    # in place of the present CreateApprovalRequest
    CreateApprovalRequest:
      oneOf:
        - $ref: '#/components/schemas/CreateRoleChangeApprovalRequest'
        - $ref: '#/components/schemas/CreateRemovalApprovalRequest'
        - $ref: '#/components/schemas/CreateUnfreezeApprovalRequest'
        - $ref: '#/components/schemas/CreateResumePayoutsApprovalRequest'
    CreateResumePayoutsApprovalRequest:
      description: For the workforce, with a fresh step-up.
      type: object
      additionalProperties: false
      required: [action_type, payload]
      properties:
        action_type:
          type: string
          const: payouts.resume
        payload:
          type: object
          additionalProperties: false
          required: [pause_id, expected_pause_version, case_id, reason, purpose]
          properties:
            pause_id: {$ref: '#/components/schemas/OpaqueId'}
            expected_pause_version:
              description: The version of the pause you looked at. A second restore since then refuses this.
              type: integer
              minimum: 1
            case_id:
              description: A case that is not resolved. The lost payments are written down in it.
              allOf: [{$ref: '#/components/schemas/CaseId'}]
            reason: {type: string, minLength: 3, maxLength: 2000}
            purpose: {type: string, const: operations_investigation}
```

**Create**

| File | Content |
|---|---|
| `db/migrations/NNNN_approval_resume_payouts.sql`, `NNNN_payout_pause_approval.sql` | below |
| `db/migrations/NNNN_identity_payouts_resume_permissions.sql` | `payouts.pause.read` and `payouts.resume.request` with the grants of §2; the row `payout.resume` of P4-6 is deleted from the catalogue: no role ever held it |
| `internal/settlement/resume.go` | below |
| `cmd/api/internal/server/payout_pause.go` | below |
| tests | below |

```sql
-- file: db/migrations/NNNN_approval_resume_payouts.sql

-- A third action for two people of the workforce: ending the pause of payouts
-- after a restore. It changes no wallet, so its row names none.
ALTER TABLE atlas_approval.approvals
    DROP CONSTRAINT approvals_scope_action_type_target_type_purpose_check,
    DROP CONSTRAINT approvals_scope_wallet_ids_check,
    DROP CONSTRAINT approvals_failure_category_check,
    ADD CONSTRAINT approvals_scope_action_type_target_type_purpose_check CHECK (
        (scope = 'organization' AND target_type = 'membership' AND purpose = 'organization_administration'
            AND action_type IN ('identity.organization.membership.change_admin',
                                'identity.organization.membership.remove_admin'))
        OR (scope = 'platform' AND target_type = 'transfer' AND purpose = 'financial_correction'
            AND action_type = 'transfer.reverse')
        OR (scope = 'platform' AND target_type = 'wallet' AND purpose = 'operations_investigation'
            AND action_type = 'wallet.unfreeze')
        OR (scope = 'platform' AND target_type = 'payout_pause' AND purpose = 'operations_investigation'
            AND action_type = 'payouts.resume')
    ),
    ADD CONSTRAINT approvals_scope_wallet_ids_check
        CHECK (cardinality(wallet_ids) BETWEEN 0 AND 2
            AND (scope = 'platform' AND action_type <> 'payouts.resume') = (cardinality(wallet_ids) > 0)),
    ADD CONSTRAINT approvals_failure_category_check CHECK (failure_category IN (
        'recipient_funds_unavailable', 'account_closed', 'variance_open', 'target_state_changed',
        'evidence_missing'));
```

```sql
-- file: db/migrations/NNNN_payout_pause_approval.sql

-- From here on a pause is lifted by an approval (D-43). A pause that dbctl
-- lifted before keeps the evidence that was written for it.
ALTER TABLE atlas_payout.pauses
    ADD COLUMN version     bigint NOT NULL DEFAULT 1,  -- rises when a second restore widens the pause
    ADD COLUMN approval_id uuid,                       -- what two people agreed on; lifted_by asked for it
    DROP CONSTRAINT pauses_lifted_at_check,
    ADD CONSTRAINT pauses_version_check CHECK (version >= 1),
    ADD CONSTRAINT pauses_approval_id_key UNIQUE (approval_id),
    ADD CONSTRAINT pauses_approval_id_fkey FOREIGN KEY (approval_id) REFERENCES atlas_approval.approvals (approval_id),
    ADD CONSTRAINT pauses_lifted_at_check CHECK (CASE
        WHEN lifted_at IS NULL THEN num_nonnulls(lifted_by, approved_by, evidence, approval_id) = 0
        ELSE num_nulls(lifted_by, approved_by) = 0 AND num_nonnulls(evidence, approval_id) = 1
    END);

-- The worker begins a pause and widens it, and no longer ends one.
REVOKE UPDATE (lifted_at, lifted_by, approved_by, evidence) ON atlas_payout.pauses FROM atlas_worker;
GRANT UPDATE (version) ON atlas_payout.pauses TO atlas_worker;

-- What atlas_payout_owner may do: read what the function looks at, write what
-- it changes. The role itself is in db/roles.sql.
GRANT USAGE ON SCHEMA atlas_payout TO atlas_payout_owner;
GRANT SELECT (pause_id, version, lifted_at), UPDATE (lifted_at, lifted_by, approved_by, approval_id)
    ON atlas_payout.pauses TO atlas_payout_owner;

-- Ends the pause two people agreed to end, if it is open and still what they
-- saw. It answers false, and has changed nothing, when it is not.
CREATE FUNCTION atlas_payout.lift_pause(
    p_pause_id    uuid,
    p_version     bigint,
    p_lifted_by   uuid,
    p_approved_by uuid,
    p_approval_id uuid,
    p_at          timestamptz,
    OUT o_lifted  boolean
)
LANGUAGE sql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
    WITH lifted AS (
        UPDATE atlas_payout.pauses p
           SET lifted_at = p_at, lifted_by = p_lifted_by, approved_by = p_approved_by, approval_id = p_approval_id
         WHERE p.pause_id = p_pause_id AND p.version = p_version AND p.lifted_at IS NULL
           AND num_nulls(p_lifted_by, p_approved_by, p_approval_id, p_at) = 0
        RETURNING p.pause_id)
    SELECT EXISTS (SELECT FROM lifted);
$$;

REVOKE ALL ON FUNCTION atlas_payout.lift_pause FROM PUBLIC;
GRANT EXECUTE ON FUNCTION atlas_payout.lift_pause TO atlas_api;

-- PostgreSQL gives an object only to a role that may create in its schema. The
-- right lasts for this one statement.
GRANT CREATE ON SCHEMA atlas_payout TO atlas_payout_owner;
ALTER FUNCTION atlas_payout.lift_pause OWNER TO atlas_payout_owner;
REVOKE CREATE ON SCHEMA atlas_payout FROM atlas_payout_owner;
```

Both tables are small: an approval is a decision of two people, and there is one pause for each restore.

**The API gets a function and no column,** for the reason P6-8 gives for its own. With `UPDATE` on `pauses` one statement of a compromised API process could move the version, narrow the interval or clear the end of an old pause. `lift_pause` is declared and owned as S-17 asks, and it can do one thing: end a pause that is open, at the version the caller names, with two different people and an approval that exists. The foreign key checks the last, and `UNIQUE` lets one approval end one pause. It does not look at the approval's status or at the settlement files: those are other modules' tables, and `Resume` below checks both in the same transaction. A later migration that replaces or drops the function says `SET LOCAL ROLE atlas_payout_owner` first.

**Who is `lifted_by`.** It is the person who asked, and `approved_by` the person who agreed. Who carried it out is in the approval's audit entry. The database refuses a pause whose two people are one, and the one who carries it out may well be the one who agreed.

```go
// file: internal/payout/pause.go, what changes

const (
	selectPause = `
		SELECT pause_id, restored_to, lost_until, version, created_at
		FROM atlas_payout.pauses
		WHERE lifted_at IS NULL`
	widenPause = `
		UPDATE atlas_payout.pauses
		SET restored_to = LEAST(restored_to, $2), lost_until = GREATEST(lost_until, $3), version = version + 1
		WHERE pause_id = $1`
	liftPause = `SELECT o_lifted FROM atlas_payout.lift_pause($1, $2, $3, $4, $5, $6)`
)

// Pause is the time after a restore in which no payout is created.
type Pause struct {
	ID         PauseID
	RestoredTo time.Time // the last moment the restored data is known to hold
	LostUntil  time.Time // the lost system had paid nothing after this
	Version    int64     // rises when a second restore widens the pause
	CreatedAt  time.Time
}

// Resource names the pause to the authorizer and the audit trail.
func (p Pause) Resource() identity.Resource {
	return identity.Resource{Type: "payout_pause", ID: p.ID.Bytes()}
}

// OpenPause returns the pause that payouts are under, or ErrNotPaused. It does
// not authorize.
func OpenPause(ctx context.Context, db pg.DB) (Pause, error) {
	var p Pause
	err := db.QueryRow(ctx, selectPause).Scan(&p.ID, &p.RestoredTo, &p.LostUntil, &p.Version, &p.CreatedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return Pause{}, ErrNotPaused
	}
	if err != nil {
		return Pause{}, fmt.Errorf("load payout pause: %w", err)
	}
	return p, nil
}

// LockPause is OpenPause for a caller that changes the pause: until tx ends
// nobody else begins, widens or ends one, and no payout is created. It does not
// authorize.
func LockPause(ctx context.Context, tx pgx.Tx) (Pause, error) {
	if _, err := tx.Exec(ctx, takePause, pauseLock); err != nil {
		return Pause{}, fmt.Errorf("lock payout pause: %w", err)
	}
	return OpenPause(ctx, tx)
}

// Lift says on whose word a pause ends.
type Lift struct {
	By       identity.PrincipalID // who asked for it
	Approver identity.PrincipalID // who agreed
	Approval [16]byte
}

// EndPause ends the pause LockPause returned, so that payouts can be created
// again. It does not authorize and does not audit: the use case that two people
// agreed on does both.
func EndPause(ctx context.Context, tx pgx.Tx, p Pause, l Lift, at time.Time) error {
	var lifted bool
	err := tx.QueryRow(ctx, liftPause, p.ID, p.Version, l.By, l.Approver, l.Approval, at).Scan(&lifted)
	if err != nil {
		return fmt.Errorf("lift payout pause: %w", err)
	}
	if !lifted {
		return fmt.Errorf("lift payout pause: %s was not open at version %d", p.ID, p.Version)
	}
	return nil
}
```

`LockPause` is P4-6's `lockOpenPause` under a name other modules can use, `OpenPause` is its second half, and `Resource` its `resource`. `PauseAfterRestore` calls them by their new names and is otherwise what it was.

```go
// file: internal/settlement/resume.go

var (
	// ErrPauseVersion reports a request made against a pause that has been
	// widened since.
	ErrPauseVersion = errors.New("settlement: the pause of payouts has changed")
	// ErrCase reports a case that cannot carry the end of a pause: none, or one
	// that is resolved.
	ErrCase = errors.New("settlement: no work goes on with this case")
)

// PauseState is what the workforce is told about the pause of payouts.
type PauseState struct {
	Pause   payout.Pause // zero when payouts are not paused
	Covered bool         // the provider's files for the lost interval are here and settled
}

// PayoutPause returns the pause payouts are under, if there is one.
func (s *Service) PayoutPause(ctx context.Context, db pg.DB, actor identity.Actor) (PauseState, error) {
	if _, err := s.authz.Require(ctx, db, actor, identity.PayoutsPauseRead, identity.Resource{}); err != nil {
		return PauseState{}, err
	}
	p, err := payout.OpenPause(ctx, db)
	if errors.Is(err, payout.ErrNotPaused) {
		return PauseState{}, nil
	}
	if err != nil {
		return PauseState{}, err
	}
	covered, err := Covers(ctx, db, p.RestoredTo, p.LostUntil)
	return PauseState{Pause: p, Covered: covered}, err
}

// RequestResume is the input to Service.RequestResume.
type RequestResume struct {
	Pause   payout.PauseID
	Version int64
	Case    cases.ID
	Reason  string
}

// RequestResume asks for payouts to be created again and leaves the decision to
// a second person. A pause that is over is answered as one that never was.
func (s *Service) RequestResume(ctx context.Context, tx pgx.Tx, actor identity.Actor, cmd RequestResume) (approval.Approval, error) {
	p, err := payout.OpenPause(ctx, tx)
	if errors.Is(err, payout.ErrNotPaused) || err == nil && p.ID != cmd.Pause {
		return approval.Approval{}, s.authz.Missing(ctx, tx, actor, identity.PayoutsResumeRequest, payout.Pause{ID: cmd.Pause}.Resource())
	}
	if err != nil {
		return approval.Approval{}, err
	}
	allowed, err := s.authz.Require(ctx, tx, actor, identity.PayoutsResumeRequest, p.Resource())
	if err != nil {
		return approval.Approval{}, err
	}
	if p.Version != cmd.Version {
		return approval.Approval{}, allowed.Refuse(ErrPauseVersion)
	}
	if _, err := cases.Unsettled(ctx, tx, cmd.Case); errors.Is(err, cases.ErrSettled) {
		return approval.Approval{}, allowed.Refuse(ErrCase)
	} else if err != nil {
		return approval.Approval{}, err
	}
	covered, err := Covers(ctx, tx, p.RestoredTo, p.LostUntil)
	if err != nil {
		return approval.Approval{}, err
	}
	if !covered {
		return approval.Approval{}, allowed.Refuse(approval.EvidenceMissing)
	}
	at := s.now()
	a, err := approval.Submit(ctx, tx, actor, approval.Request{
		Action: approval.PayoutsResume, Target: p.ID.Any(), Version: p.Version,
		Wallets: [][16]byte{}, // none, and not nil: the column takes no NULL
		Case:    cmd.Case.Any(), Reason: cmd.Reason,
	}, at)
	if errors.Is(err, approval.ErrStateConflict) {
		return approval.Approval{}, allowed.Refuse(err)
	}
	if err != nil {
		return approval.Approval{}, err
	}
	if err := cases.Report(ctx, tx, cmd.Case, "End of the pause of payouts "+p.ID.String()+" requested: "+a.ID.String()+".", at); err != nil {
		return approval.Approval{}, err
	}
	return a, allowed.Audit(ctx, tx, at)
}

// Resumable says whether a pause two people agree to end could still be ended.
func (s *Service) Resumable(ctx context.Context, tx pgx.Tx, what approval.Agreed) error {
	named, err := agreed(what)
	if err != nil {
		return err
	}
	p, err := payout.OpenPause(ctx, tx)
	if errors.Is(err, payout.ErrNotPaused) {
		return approval.TargetChanged
	}
	if err != nil {
		return err
	}
	return stillDue(ctx, tx, p, named)
}

// Resume ends a pause two people agreed to end, in the transaction that marks
// their approval executed. It returns an approval.Failure, having changed
// nothing, when that is not possible.
func (s *Service) Resume(ctx context.Context, tx pgx.Tx, actor identity.Actor, what approval.Agreed) error {
	named, err := agreed(what)
	if err != nil {
		return err
	}
	p, err := payout.LockPause(ctx, tx)
	if errors.Is(err, payout.ErrNotPaused) {
		return approval.TargetChanged
	}
	if err != nil {
		return err
	}
	allowed, err := s.authz.Require(ctx, tx, actor, identity.ApprovalsExecuteFinancial, p.Resource())
	if err != nil {
		return err
	}
	if err := stillDue(ctx, tx, p, named); err != nil {
		return err
	}
	at := s.now()
	if err := payout.EndPause(ctx, tx, p, payout.Lift{By: what.Requester, Approver: what.Decider, Approval: what.ID.Bytes()}, at); err != nil {
		return err
	}
	if err := cases.Report(ctx, tx, named.about, "The pause of payouts "+p.ID.String()+" is over.", at); err != nil {
		return err
	}
	return allowed.Audit(ctx, tx, at)
}

// agreement is an approved end of a pause with its identifiers read as what
// they are.
type agreement struct {
	approval.Agreed
	pause payout.PauseID
	about cases.ID
}

func agreed(what approval.Agreed) (agreement, error) {
	named := agreement{Agreed: what}
	err := errors.Join(
		named.pause.UnmarshalText([]byte(what.Target.String())),
		named.about.UnmarshalText([]byte(what.Case.String())),
	)
	if err != nil {
		return agreement{}, fmt.Errorf("approval %s: %w", what.ID, err)
	}
	return named, nil
}

// stillDue compares what was agreed with what is there now.
func stillDue(ctx context.Context, tx pgx.Tx, p payout.Pause, what agreement) error {
	if p.ID != what.pause || p.Version != what.ExpectedVersion {
		return approval.TargetChanged
	}
	if _, err := cases.Unsettled(ctx, tx, what.about); errors.Is(err, cases.ErrSettled) {
		return approval.TargetChanged
	} else if err != nil {
		return err
	}
	covered, err := Covers(ctx, tx, p.RestoredTo, p.LostUntil)
	if err != nil {
		return err
	}
	if !covered {
		return approval.EvidenceMissing
	}
	return nil
}
```

**Why this is in the settlement module.** The question "may payouts be created again" is answered by the provider's files, and `settlement` imports `payout` already. `payout` may import neither `settlement` nor `cases` (`internal/layout_test.go`).

**Locks**, in order: the approval, the actor's grant, the pause (advisory, exclusive), the case (shared), the pause's row. `RequestResume` and `Resumable` lock no pause: what they read is checked again when the pause ends. A payout that is being created holds the pause's lock shared and waits for none of the others, so nothing can wait in a circle.

```go
// file: cmd/api/internal/server/payout_pause.go

type payoutPauseBody struct {
	ID               payout.PauseID `json:"id"`
	RestoredTo       time.Time      `json:"restored_to"`
	LostUntil        time.Time      `json:"lost_until"`
	EvidenceComplete bool           `json:"evidence_complete"`
	Version          int64          `json:"version"`
	CreatedAt        time.Time      `json:"created_at"`
}

type payoutPauseResponse struct {
	Paused bool             `json:"paused"`
	Pause  *payoutPauseBody `json:"pause,omitzero"`
}

func toPayoutPauseResponse(s settlement.PauseState) payoutPauseResponse {
	p := s.Pause
	if p.ID.IsZero() {
		return payoutPauseResponse{}
	}
	return payoutPauseResponse{Paused: true, Pause: &payoutPauseBody{
		ID: p.ID, RestoredTo: p.RestoredTo, LostUntil: p.LostUntil,
		EvidenceComplete: s.Covered, Version: p.Version, CreatedAt: p.CreatedAt,
	}}
}
```

**Modify**

- `internal/approval/platform.go` (P6-0):
  - `PayoutsResume Action = "payouts.resume"`, and in `platformActions` its line `PayoutsResume: {target: "payout_pause", purpose: identity.PurposeOperationsInvestigation, asks: identity.PayoutsResumeRequest}`.
  - `EvidenceMissing Failure = "evidence_missing"`.
  - `Agreed` gains `Requester identity.PrincipalID` and `Decider identity.PrincipalID`, with the comment *zero while the decision is being made*. `approved` returns both from the approval. They are not part of the payload and are not digested: the row holds them, and P6-0 checks at the execution that both still hold their permissions.
  - The comment on `Request.Wallets` becomes *one or two: whose money or state the action changes; empty and not nil when it changes none*.
- `cmd/api/internal/server`: `getPayoutPause` reads `statedPurpose` and calls `PayoutPause` of the settlement service. `createApproval` gains `payouts.resume`: it decodes that request, sets `actor.Purpose` from the body, checks `prose(reason, 3, 2000)`, calls `RequestResume` and answers 201 with `toOperationsApprovalResponse`. `apply` gains `case approval.PayoutsResume`, which returns `Resume(ctx, tx, actor, what)`, and `possible` the same with `Resumable(ctx, tx, what)`.
- `errors.go`: `approval.EvidenceMissing` → 409 `PAYOUT_EVIDENCE_INCOMPLETE`; `settlement.ErrPauseVersion` → 412 `PRECONDITION_FAILED`; `settlement.ErrCase` → 422 `VALIDATION_FAILED`, with `invalidField("payload/case_id")` joined by the handler. None is retryable.
- `routes.go`: one line, `a.session`.
- `internal/identity/permissions.go`: `PayoutsPauseRead` and `PayoutsResumeRequest`, as §2 says, each `kinds: []Kind{KindWorkforce}, scope: scopeAny`; `StepUpRequestResume` (`payouts.resume.request`), which `Known()` accepts. `PayoutResume` goes, and with it its line in the three matrix tests.
- `internal/layout_test.go`: `settlement: {identity, ledger, wallet, payout, approval, cases}`.
- `db/roles.sql`: the role `atlas_payout_owner`, as P1-1 added `atlas_ledger_owner`: `CREATE ROLE atlas_payout_owner NOLOGIN;` inside a `DO` block of its own, and `GRANT atlas_payout_owner TO atlas_migration WITH INHERIT FALSE, SET TRUE;`. It is there and not in the migration because the migration role may not create roles (R2-2 test 23). `dbctl bootstrap` runs that file, so it is run once before this migration on a database that exists already. The role gets no password, no line in `db/database.sql` and no setting.
- `db/db_test.go`, beside `TestRolePrivileges`: `TestThePayoutOwnerHoldsOnlyWhatItsFunctionsUse` — `atlas_payout_owner` cannot log in, is no superuser, may create no role and no database and bypasses no row security; it is a member of no role; its only member is `atlas_migration`, with `inherit_option = false` and `set_option = true`; it owns `atlas_payout.lift_pause` and nothing else; by the catalogue it holds, in all `atlas_%` schemas, `USAGE` on `atlas_payout`, `SELECT` on `pause_id`, `version` and `lifted_at` and `UPDATE` on `lifted_at`, `lifted_by`, `approved_by` and `approval_id` of `pauses`, and nothing more, `CREATE` included. After `SET ROLE atlas_payout_owner` an `UPDATE` of `lost_until` fails with `42501`.
- `db/db_test.go` `TestRolePrivileges`: `UPDATE` on `restored_to`, `lost_until` and `version` of `pauses` for `atlas_worker`, and on nothing else there; `EXECUTE` on `atlas_payout.lift_pause` for `atlas_api` and no other login role; `atlas_api` still has `SELECT` alone on `pauses`.
- [PLAN-PRODUCT](../PLAN-PRODUCT.md) §8: one row. PRD: nothing about a pause of payouts. Contract: no operation shows one. `getPayoutPause` is added at a path chosen by the plan; the owner may decide otherwise.
- `docs/runbooks/PAYOUTS.md`, what to do after a restore. Step 6 becomes:

  6. Open a case, or use one that an exception of the run has opened (P6-2), and note in it which lost payments were found and whose they were. `getPayoutPause` says that the evidence is complete and gives the version. One person asks for the end of the pause with that version and the case. Another one, who may decide, reads the exceptions and approves. A member of `operations` carries it out. `atlas.payout.paused` falls to 0 at the worker's next measure.

  The condition `atlas.payout.paused` at 1 stays among those that need a person.
- `docs/runbooks/SETTLEMENT.md`: "`PAYOUTS.md`, step 6" stays true as it stands.

**What this slice removes.** Search for each name afterwards; none may be left.

| Gone | From |
|---|---|
| the command `dbctl resume-payouts` with its three flags, and its call of `settlement.Covers` | P4-6, P5-4 |
| the task `payout:resume` | P4-6 |
| the permission `payout.resume`: `identity.PayoutResume`, its catalogue row, its lines in the matrix tests | P4-6 |
| `payout.Resume`, the fields `Lift.Evidence` and the regular expression `evidence`, `ErrTwoPeople`, `ErrEvidence` | P4-6 |
| `identity.ActiveStaff`, which had no other caller; the grant on `atlas_identity.principals` stays, because P4-8 reads it | P4-6 |
| `settlement.ErrNotCovered`, which only the command returned | P5-4 |
| the tests `TestResumePayoutsCommand` and `TestResumePayoutsNeedsTheFiles` | P4-6 test 38, P5-4 test 32 |
| `TestAPauseIsLiftedByTwoMembersOfStaff`: tests 1 and 3 below stand for it | P4-6 test 36 |

`TestPausingTwiceLeavesOnePause` stays and also expects version 2. `TestTheAPICannotEndAPause` stays, with the two new columns: `INSERT`, `UPDATE` of each column and `DELETE` are `42501` still. The tests of P4-6 that lift a pause on their way to something else (34 and 37) do so through a test helper beside each: as `atlas_api`, in one transaction, a row in `approvals`, then `payout.LockPause` and `payout.EndPause`. The column `pauses.evidence` stays for the rows the command wrote.

**Tests first**

`internal/settlement` (real database; a pause from `2027-01-14T10:05:00Z` until `2027-01-14T12:00:00Z`, and settled batches that cover it in both currencies unless the test says otherwise; O is `operations`, F1 and F2 are `finance_operator`, R is `risk_analyst`):

1. `TestTwoPeopleEndAPause` — O asks, R approves, O executes: the pause has `lifted_at` from the clock, `lifted_by` O, `approved_by` R, the approval, and no `evidence`; the approval reads `executed`; the case has two notes of the system and is still open; there is one `allowed` entry on the pause for the request and one for the execution, and one on the approval for each step after the request. Before the execution `payout.Create` is `ErrPaused`; after it the same call makes a payout, and `atlas.payout.paused` is 0.
2. `TestAskingToResumeFollowsTheRole` — `operations` and `finance_operator` with the purpose and the step-up; each of the other five workforce roles, each missing piece, a customer and a merchant administrator: refused, no approval is stored.
3. `TestWhoAskedForPayoutsCannotAgreeToThem` — F1 asks and decides, which that role may do for others: denied, `maker_checker_same_principal`, the approval is `pending` and the pause open. F2 decides it. O and R as the maker and the checker of the same request: R cannot ask, O cannot decide.
4. `TestMissingEvidenceKeepsThePause` — table: no USD batch; a gap of a minute in the NGN ones; a batch that is not settled. The request is refused with `EvidenceMissing` and nothing is stored. Then, with full cover, a request is stored, and as the migration role a batch's `settled_at` and `journal_id` are set to `NULL`: a yes is refused with `EvidenceMissing` and the request stays `pending`. The batch is set back, the yes is recorded, the batch is unsettled again: the execution ends the approval as `execution_failed`, `evidence_missing`. The pause is open, at version 1, after each.
5. `TestAWiderPauseNeedsANewRequest` — asked and approved at version 1; `PauseAfterRestore` with a restore point an hour earlier; version 2: the execution ends `execution_failed`, `target_state_changed`. Before the decision instead: a yes is refused with `TargetChanged`. A request that says 1 is `ErrPauseVersion`; one that says 2 is `EvidenceMissing` until a file for the new hour is settled, and then accepted.
6. `TestAWiderPauseRacesItsEnd` — an execution and `PauseAfterRestore` at a barrier, 50 rounds: payouts are paused when both have ended. Either the first pause was lifted and a second is open, or the first is open at version 2 and the approval reads `target_state_changed`.
7. `TestTwoExecutionsEndAPauseOnce` — two people decide at a barrier: one yes is recorded, the other is `ErrVersionMismatch` or `ErrStateConflict`. Eight executions under eight keys: one `executed`, one `allowed` entry on the pause, `lifted_at` is written once.
8. `TestResumeRequestIsRefused` — table: no pause, and another pause's identifier (the concealed `*identity.DeniedError`); a resolved case and an unknown one (`ErrCase`); a request that is open already (`approval.ErrStateConflict`). The case is resolved after the approval: the execution ends as `target_state_changed`.

`internal/payout`:

9. `TestLiftPauseRefusesWhatItMust` — as `atlas_api`, `lift_pause` with another version, for a pause that is over, for one that does not exist, and with each argument `NULL`: false, and the row is what it was. With one person twice `23514`; with an approval that does not exist `23503`; with an approval that ended another pause `23505`. As `atlas_worker` it is `42501`, and so is an `UPDATE` of `lifted_at`, `lifted_by`, `approved_by`, `evidence` or `approval_id`. A row lifted by `dbctl` before this slice, with evidence and no approval, is still valid; one with both, and one with neither, is `23514`.

`cmd/api/internal/server`:

10. `TestThePauseIsShownToTheWorkforce` — without a pause `{"paused":false}` and nothing else; with one the literal body, `evidence_complete` false and, once the files are settled, true. The four roles of §2 are answered; the other three, a customer and a merchant administrator are refused; without `X-Atlas-Purpose` refused.
11. `TestResumePayoutsOverHTTP` — from `POST /v1/external-transfers` answered `PAYOUTS_PAUSED`, through the request, the decision and the execution, to 202 for the same payout under a new key. The answer of the request validates against `OperationsApproval` and not against `Approval`, and its payload has no amount and no wallet. `payload` with `wallet_id`, and without `case_id`: 422. A merchant who sends `payouts.resume` is refused. An uncovered interval is 409 `PAYOUT_EVIDENCE_INCOMPLETE`, a stale version 412.
12. The conformance suite gains `getPayoutPause` and the fourth request of `createApproval`.

**Steps**

1. Contract; `task contracts` reports no error.
2. `db/roles.sql`; the three migrations; test 9 and the two of `db/db_test.go`.
3. `pause.go`, `platform.go`, `resume.go`; tests 1 to 8.
4. The edge, tests 10 to 12.
5. Remove what the table above names. The runbooks.
6. `task test:db:repeat PKG=./internal/settlement RUN='TestAWiderPauseRacesItsEnd|TestTwoExecutionsEndAPauseOnce' COUNT=20`.

**Accept** `task check`; `task test:db`; the repeat of step 6; `task db:drill`; `git grep -n -e 'resume-payouts' -e 'payout:resume' -e 'payout\.resume' -e 'ActiveStaff'` finds nothing outside `docs/engineering/audit/` and the migration that deletes the permission.

**Do not** add a pause a person can begin, a pause of transfers or of one organization, an end that comes by itself when the files are there, a command that ends one, a grant of `UPDATE` on `pauses` to the API, or a list of old pauses. Do not check the evidence in the browser.

**Commit** `payout: end the pause after a restore by two people`

---

## 3. Risks, named

- **One person can stop any wallet.** That is what D-29 asks for. What bounds it: two roles hold the permission, each freeze needs a step-up made for it, each leaves a case and an audit entry with the person's name, and nothing is lost: holds and balances stay. A compromised operator can still stop many wallets one by one. No limit on freezes is built; if one is wanted, it is `perPrincipal` in front of one route.
- **Two people who agree can move a customer's money back.** The checks are two principals, two roles, the exact payload, a case and the ledger's refusal to go below zero. They do not stop collusion. The audit trail and the case show it afterwards.
- **The edge decides what an approved action does.** `apply` and `possible` are two `switch` statements in `cmd/api/internal/server/approvals.go`. A new action needs a case in both and gets an error, not silence, if one is missing. This keeps `internal/approval` from importing every module. It also means that a second program that executes approvals would need the same two functions.
- **`Submit`, `Open`, `cases.Open`, `cases.Unsettled` and the finders do not authorize.** They serve other modules' use cases. A handler that called one directly would skip authorization; `http.md` H-3 and review prevent that.
- **The API's database role can now reverse a transfer.** A compromised API process could already post transfers; it can now also undo them without an approval. It cannot reverse a deposit or a payout (`reversed_by`). `ledger.Verify` would find nothing wrong, because the books would balance. P6-8 looks for such a reversal once a minute and opens a case. That finds it and does not prevent it, and the same process can write approvals: one that also forges an executed approval is not found by that check.
- **A hold that belongs to no payout stays.** P6-8 reports it, and says whether it is committed, which means that the money may have left. Nothing releases it: the money of that wallet is set aside until a person has corrected it by a reviewed migration.
- **A verification run that finds nothing is what ends a variance.** `unfreeze_account` trusts the newest run. If verification stopped running, an old clean run would still count for an account a person froze. P3-4's `last_run` gauge shows that; nobody is alerted. The holds are verified in a second transaction of the run (P4-1): in the instant between the two an account whose only variance is in its holds can be let go, and the second half freezes it again.
- **What a customer or an operator writes is kept for ever.** Notes, reasons and descriptions cannot be edited, and nothing looks for a password or a card number in them. The screens must say so where people type (P6-9). If one has to go, that is a migration somebody writes and two people review.
- **A bad settlement file can open thousands of cases.** One for each exception is what CAS-001 asks for. The counter shows it. Grouping them needs a rule that nobody has given.
- **Search tells who looked, not whether they should have.** A member of the workforce with the permission may look up any object they hold a reference for. The purpose is what they say it is. The entry, the limit of 60 a minute and the absence of names and amounts in the result are what there is.
- **Three indexes more on the audit table.** Each command writes to it. The bet and its remedy are in P6-1.
- **A closed wallet takes its currency with it.** An organization has one wallet for each currency, and closing is final, so it cannot hold that currency again. The PRD allows a new wallet "if policy permits"; no policy does yet. The contract tells the owner before they close.
- **A statement adds up the whole history of an account.** One account with a million postings was fast enough on a laptop with everything in memory. A cold cache was not measured. The bet in P6-6 names the number and the remedy.
- **Two statements of one period can differ, and both are right.** A posting that arrives late with an earlier `effective_at` is in the later one only. Each prints its cutoff. A reader who does not look at it will think that one is wrong.
- **A statement can fail on its first or last instant.** Money that came and left at once, with its times the wrong way round, can have the end of the period between them. The balance at that end is then below zero, and the statement is refused as `inconsistent`, each time. It takes two clocks that differ and a midnight. The ledger is right; a period that ends a day earlier or later has its statement.
- **The PDF library is one person's project on a small host.** It is pinned, its module is in the proxy and in `go.sum`, and the code that uses it is one file. The fallback is named. A fault in it can spoil a PDF; the CSV and the JSON do not depend on it.
- **The CSV guard changes text.** A description that begins with `=` has an apostrophe in front of it in the CSV and none in the JSON. A program should read the JSON.
- **The worker's key to the object store opens both buckets.** It makes statements and removes them, and it stores and reads settlement files. A compromised worker could change a statement's file; the download would break off, because the digest is in the database, but the worker may write that too. The API can only read statements, and the simulator can only write settlement files.
- **Statement files are not in the database backup.** After a restore a statement can be `ready` while its files are gone or were made after the restore point. A download then answers 503, or the digest does not match and the download breaks off. The person asks for a new one.
- **An audit manifest proves nothing against its own signer.** Whoever holds the signing key and the database can write another history. The digest in the worker's log is the only copy outside. Sending it somewhere nobody here can change would be the next step; no decision asks for it.
- **The newest day is the weakest.** Until a day is sealed nothing protects its entries but the database's grants, and the newest manifest can be deleted by the owner and made again. That shows in `sealed_at` and in the log, and in nothing that `VerifyAll` checks.
- **An entry with a wrong clock lands in a sealed day.** A server whose clock is behind by more than ten minutes writes entries that verification reports as `unexpected`. That is a true finding about the server, and it looks like an attack until somebody has read the entries.
- **An outage at the provider opens a case for every payout in it.** 500 a minute, each with its own case. One case for an outage would be kinder to the person and would lose the rule "one case for one source". `atlas.cases.opened` and the gauge of ages show it first.
- **The API's role can bring any inquiry forward.** It does so through `atlas_payout.request_inquiry` and in no other way. A compromised API process could call it for many payouts at once and as often as it likes, because the minute between two requests is the API's own rule. It cannot postpone an inquiry, change a status or an outcome, or touch a hold that is committed. The loop takes 16 at a time, so the provider sees no more than the loop's own rate.
- **Functions with more rights than their caller are new outside the ledger.** `request_inquiry` and `lift_pause` run as `atlas_payout_owner`, which may read three columns of `payouts` and write two, and read three columns of `pauses` and write four. So the most a mistake in the first could do is move the time of an inquiry, or clear it, and `payouts_open_check` refuses to clear it for a payout without an outcome. The most a mistake in the second could do is end a pause, which is what it is for, or rewrite how an old one ended. A right granted to that role later widens both functions: the test of the role's rights is what notices.
- **A compromised API process can end a pause alone.** `lift_pause` believes its caller about the two people, and the foreign key asks only that the approval exists. The same process can write approvals. What it gains is what D-43 is there to prevent: a customer who repeats a lost payout is paid twice. The pause then names an approval without a decision in the audit trail. No check looks for that, as P6-8 does for reversals: there is one pause for each restore, and the people who restored the system are looking.
- **Two people can end a pause without having read the exceptions.** Atlas checks that the files are settled. It does not check that a run was started, or that anybody told the customers. The runbook and the case are where that is written down.
- **The pause waits for the provider.** A provider that writes one file a day keeps payouts paused until the next one arrives, for every organization. That is D-43's choice: not to pay is an annoyance, and to pay twice is a loss.
- **The person who asks for a reversal does not see the amount first.** No operation shows the workforce a transfer's amount or the masked names of its two owners. The effect is on the screen as soon as the request exists, and both the second person and the one who carries it out see it before anything moves.
- **The operations screens are many, and most of their rules are the server's.** A screen that offers what the server refuses is an annoyance. A server that allows what the screen hides is a breach: P6-9 test 14 is the one that matters.
