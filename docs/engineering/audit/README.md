# Atlas audit and plan — start here

| | |
|---|---|
| Date | 2026-12-24 |
| Revision audited | `ab82bcb` on `codex/phase-01-plan` |
| State of this folder | The audit is as written on that date. The decisions are settled ([DECISIONS.md](../DECISIONS.md)) and the plan follows them. R0 and R1 are done or overtaken; [PLAN-REMEDIATION.md](PLAN-REMEDIATION.md) §2 says which, with the commits. Work starts at R2-1 |

## The verdict in five lines

1. Atlas today is a well-documented identity service with no money in it. There is no ledger, wallet or transfer.
2. "Phase 01 complete, thirty requirements Verified" rests on database tests that skip unless variables are set that no workflow sets.
3. The security-first claim is contradicted by an end-of-life Go toolchain, a JavaScript runtime fourteen months behind, 31 reachable vulnerabilities, alerts switched off, a login CSRF hole and 14 operations that write no access log.
4. The process costs more than the product: 6,810 lines of PowerShell gates, some that cannot fail and some that cannot pass.
5. A real engineer is visible underneath. The session, CSRF, concealment, one-time-secret and database-role designs are right and are kept.

**The nightly job was not flaky.** It was failing because the code was vulnerable. It is replaced by a weekly job that opens an issue, plus Dependabot alerts, which is what it was standing in for ([TESTING-AND-CI.md](TESTING-AND-CI.md) §1).

## What is here

| Read | For |
|---|---|
| [AUDIT.md](AUDIT.md) | every finding, with severity, how sure we are, and the work package that fixes it |
| this file | how far to trust the plan, the smaller choices it made, and how to run it |
| [../DECISIONS.md](../DECISIONS.md) | what the owner decided, and what is still undecided |
| [PLAN-REMEDIATION.md](PLAN-REMEDIATION.md) → [R1](remediation/R1.md) (the record of what is done) … [R5](remediation/R5.md) | 39 work packages, 11 of them done, that turn the repository into a small, conforming base |
| [TESTING-AND-CI.md](TESTING-AND-CI.md) | the test harness, the task runner, the CI workflows, and what replaces every script |
| [PLAN-PRODUCT.md](PLAN-PRODUCT.md) → [P1](product/P1-ledger.md), [P2](product/P2-wallets.md), [P3](product/P3-transfers.md), [P4](product/P4-payouts.md), [P5](product/P5-settlement.md), [P6](product/P6-operations.md), [P7](product/P7-proof.md) | the product, to the line: ledger, wallets, transfers, payouts, settlement, operations, proof |
| [product/ledger_draft.sql](product/ledger_draft.sql) | the ledger's tables and functions, until P1 and P4-1 have turned both parts into migrations; P4-1 deletes it |
| `.agents/skills/atlas-house-rules/` | the house rules every agent loads: Go, SQL, HTTP, tests, React, workflow, with code templates |

## How far to trust it

| Part | Checked how |
|---|---|
| Audit findings | each is marked verified, reproduced, reported or derived. Derived findings say "write the failing test first" |
| Kernel code in the house rules (`pg`, `id`, `idempotency`, `outbox`, `logx`, router, credentials, commands, decoding, field errors, pages, test harness) | compiled and vetted on Go 1.27.5 against the modules `go.mod` pins. Behaviour tests pass for the router, logging, strict decoding, panic recovery, identifier round trips, field errors, page cursors and the free-text check |
| Ledger SQL | **executed, unchanged, on PostgreSQL 18.4** (2026-12-25), both parts, as the real roles, with the Go of P1 run against it. All thirteen assumptions of the draft held; [P1-ledger.md](product/P1-ledger.md) §5 lists what was run. The same run applied the wallet and transfer migrations and found two statements of P3 that asked for a row lock their role may not take; both are corrected |
| Go in the product packages (P1–P3) | every Go block in the three documents **compiles and passes `go vet`** together with the kernel, on Go 1.27.5, against the repository's money package with the three additions R2-9 and P2-1 specify, and a stand-in for identity as R4-3 specifies it. The functions the documents describe in prose (the balance reader, the wallet and transfer loaders, the two list queries) were written from that prose for the check and compile too. **Not run against a database:** none of the SQL inside those strings has been executed, and none of the named tests exists yet |
| P4 to P7 | written before P1 to P3 exist as code (D-31), so nothing in them ran against Atlas. Their authors ran the migrations on PostgreSQL 18.7 and ran or compiled much of the Go against stand-ins for the packages underneath; each document's last section says what ran and what did not. Each was then read by a second reviewer looking for ways to lose money, leak data or stall the executor, and corrected. Trust the SQL and the state machines most, the handlers and screens least, and expect the first slice of each package to find names that drifted |
| Frontend templates (R5, `frontend.md`) | type-checked offline under the strict compiler flags; their 80 unit tests pass, among them a response cut off after its headers, a request that never gets an answer, a server failure that is not in the API's form, a refusal that is, or is not, the recorded answer to its idempotency key, and the rules of the transfer form's state module (which answers end a transfer's standing; that no second key is sent while the first has no end; that a repeat carries the key and the CSRF token of the first request; that a refusal is kept until the person has seen it; that the browser is asked before the page is left exactly while an outcome is unknown; that a person who is signed in again on the same page is still told of a transfer that went unconfirmed, and another person is not), and the rules of the module that decides who is signed in (a refusal ends a session only when one was known, and only the second time; the end is asked about once and reported once; a page is not taken down for a refusal within a second of an answer that named the person, so an API that refused a session it had just named could not make it ask without pause; a sign-out is shown only when `GET /v1/me` then names nobody). That module was run against the query library's own core, version 5.100.5, found in Bun's local cache on this machine: the library is not yet a dependency of the repository, and nothing was downloaded. Twenty-three deliberate breakages of that module, and six of the state module's new rules, were each caught by a test. None of it has run under React, which needs a DOM for its tests, and none is installed here. Bun's HTML bundling was run and behaves as R5-1 describes. All of this was on Bun 1.3.0, the version the repository pins: R1-8 moves to a current Bun and lists what that release changes. The DOM setup for component tests (`test/dom.ts`) was **not run**: happy-dom is not installed here |
| Tools | Task, golangci-lint, govulncheck, oasdiff (reading `origin/main` from git, with its severity file and its ignore file) and the type generator **run in this repository** now: `task check`, `task test:db`, `task db:drill` and `task vuln` pass on the developer's machine and, since 2026-12-25, on GitHub: `ci` with the race detector, and the weekly workflow with its image scans, restore drill and fuzz targets ([R1](remediation/R1.md)). **Not run:** Playwright and Biome, which R5 adds. Each was checked against the tool's own documentation. Playwright supports Bun from its version 1.65 and runs its own tests on Bun 1.4; it documents no minimum. R5-4 therefore begins with a spike that decides, after D-23's upgrade where that is agreed, and names chromedp as the fallback. Biome's configuration is written out for version 2 and has an acceptance step that proves the money rule fires. The source of Playwright 1.63, also found in Bun's local cache, shows that its request client does not send a `Secure` cookie to `127.0.0.1` over plain `http`, which is the address the stack runs on; the spike therefore tests that too, and R5-4 names the helper to use if it is still so |
| Identity provider | the three realm files were imported into an empty Keycloak 26.8.4 by the session that did R1-5, which reports: all three realms imported, all six seeded users signed in through the login form with the authorization-code flow and PKCE, and a step-up request returned `acr` 2. Not repeated by a second person, and not through the Atlas app. What R4-1 adds (one-time codes, level 2 as a real second factor) is written and not run |
| The plan as a whole | read by two independent reviewers (Opus, high effort), each told to find where a package would fail as written. They returned 76 findings, 33 of them blocking. Each was checked against the repository and the real ones are corrected in these documents: packages ordered before something they needed, scripts deleted while a later step still called them, seed checksums pinned in places the plan had not named, a restore check that counted migrations with a literal, a race in approval execution once `SERIALIZABLE` is gone. A second round of four reviewers then read the corrected plan package by package and returned 111 findings, 48 of them blocking, each again checked against the repository before anything was changed. The ones that mattered most: a ledger reference repeated with a different amount was reported as success; a response lost after its headers led the person to send a transfer twice; the workforce minimum and the old step-up checks asked the identity provider for a level its realms do not define; a router pattern that makes Go 1.25's `ServeMux` panic at start; two browser journeys for which the app has no screen; and ten error codes the API answers that the ratified catalogue does not list. A third round of three reviewers then read the plan by area (the foundation and CI; identity and the HTTP edge; the ledger, the product packages and the frontend) and returned 61 findings, 21 of them blocking. Each was checked against the repository: 60 stood and are corrected, and one had already been resolved by another correction. The ones that mattered most: the transfer form could still send twice, by an edit or by a CSRF refusal after a lost answer; an administrator could not ask for the role change the approval flow exists for, because delegation was checked first; `Bootstrap` took a lock that does not hold across the databases of one server; the migration role's five-second statement limit would have ended any index built `CONCURRENTLY`; one slow outbox handler could spend the attempts of every message behind it; a transfer refused after authorization left an audit entry that did not say which wallet; and a ledger test that the first transfer migration would have broken. A fourth round of three reviewers read those corrections and returned 26 findings, 6 of them blocking. All 26 stood and are corrected. The ones that mattered most: the transfer form's rule for an unknown outcome broke when the organization or the session changed under it, so that a repeat answered under another organization would have been taken for the transfer's outcome, and its warning sent the person to a history read before the transfer; a form on any other site could still sign a person out, because a logout without the cookie told the browser to drop it; the browser journeys gave one one-time code twice inside thirty seconds, which the identity provider refuses; and nothing said how long an idempotency key is kept. Writing those corrections turned up two more that no reviewer had named: a request that never got an answer left the form waiting for ever, and a command made offline was held back and sent later. A fifth round of two reviewers read the fourth round's corrections and returned 24 findings, 6 of them blocking. All 24 stood. Twenty-three are corrected as proposed or more simply. One is solved another way: against a sign-in that completes with nobody at the keyboard, every sign-in now asks the provider to authenticate the person, where the reviewer proposed refusing requests by the site they came from. The ones that mattered most: the app showed a sign-out that the API had refused; a sign-in could complete without a password while the provider still remembered the person; an acceptance-only session would have been reported as lasting eight hours when it ends after fifteen minutes; a transfer of unknown outcome was dropped without a word when the person left the page, signed out or lost the session; the warning before a second transfer could show another organization's empty list as its evidence; and the browser journey for a hostile form passed on the old code too, because another port of the same address is the same site to a browser. Three of the 24 are defects of today's code and not of the plan: they are in the audit as S30, S31 and F09. A sixth round of two reviewers read the fifth round's corrections and returned 16 findings, 6 of them blocking. All 16 stood and are corrected. The ones that mattered most: the rule for ending a session in the web app, as it was written, would have asked the API who is signed in on every render, for ever, and would have told a visitor who had never signed in that they were signed out; a person who signed in again in another tab got an empty form and no word about the transfer that went unconfirmed with the old session; a secret on the screen and the text in a form survived a change of person inside one organization; a logout that crossed a step-up in another tab was shown as a sign-out while the new session was still in the browser; and the browser journeys' request client does not send the session cookie to the address the stack runs on. Two of these came from running and reading the libraries themselves and not from reading the plan. The sixth round's corrections were checked by the author and by the harness only. No reviewer has read them, and the module that decides who is signed in, now given whole in R5-3, is the part a further reader should start with. What the checks cover is unchanged: nothing here was run against PostgreSQL, a browser or the identity provider |

---

## Decisions

The audit asked the owner 24 questions, D-01 to D-24. All are answered, and [DECISIONS.md](../DECISIONS.md) is where the answers are: it is the highest authority in the repository (`AGENTS.md`). A package that cites `D-nn` means the line of that page that carries the same mark.

Three answers differ from what the audit recommended, and the plan was changed to them:

| | Asked | Decided |
|---|---|---|
| **D-12** | allow two classes in the web app | no class anywhere under `apps/web/src`; the API error is a plain `Error` with a `name`, made by a function and told by `isApiError` |
| **D-21** | ship transfers without a recipient check or a description | both are added in P3: an operation that confirms the recipient, and `description` on the transfer |
| PRD | which parts of the PRD to cut | only the content system; requirement and phase documents stay as written |

Where a decision left a detail open and the plan had to choose, the page says so in a passage that starts **Chosen by the plan** (3.2 on what counts as measured, 3.4 on the recipient check, 3.5 on who may ask for and decide an administrator's removal). Those are the owner's to overrule like the table below.

Section 11 of that page lists what nobody has decided yet. A package that reaches one of those stops and asks.

## Smaller choices the plan made

To be complete, the plan had to settle policy that nobody had ratified. None of these changes the repository's direction, so none is in the table above. Each is yours to overrule: say so, and the package named is changed before it runs.

| Choice | Where |
|---|---|
| A session that exists only to accept an invitation ends fifteen minutes after it starts, however busy | R4-1 |
| Authorization rules are one table in Go: who may ever use a permission, the purposes it accepts, the step-up it needs, and one of five scopes | R4-3 |
| Pending invitations are revoked once, by the migration that makes the email digest keyed, and have to be sent again | R4-4 |
| A request to make someone an administrator always becomes an approval, also when the person asking could not give that role alone | R4-4, R4-5 |
| Executing an approval reports three integrity failures where the old code names six. The other three are states that constraints of the table make impossible, and a test proves the constraints | R4-5 |
| Columns that a constraint fixes to one constant are dropped: four of approvals, three of API credentials | R4-5, R4-6 |
| `identity-access-policy.json` is deleted. What it listed is held by the tests that check it | R4-7 |
| The backup drill proves the restore itself (recovery ended, every migration present, a marker row, and from P1-3 a clean ledger verification) and no longer asserts rows of the product | R2-2 |
| `Bootstrap` holds a lock on the server's role catalogue while it runs, so two of them on one server take turns | R2-2 |
| The outbox worker runs the handlers of a batch at the same time, ends each shortly before its lease does, and lets a late success stand | R2-8 |
| A release run from a branch builds, pushes and scans the images and signs nothing. Only a version tag signs and attests | R1-4 |
| Where the ratified error catalogue and the API disagree, the catalogue is changed to say what the API answers (nine codes added, one replaced). From then on a code is taken from the catalogue first | R3-1 |
| Session routes have no rate limit, so `createTransfer` loses its `429` until a load test shows a need | P3-1 |
| Transfer limits are constants in code: NGN 5,000,000 a transfer, NGN 20,000,000 a day and a second factor from NGN 500,000; USD 5,000, 20,000 and 500 | P3-1 |
| Only the worker can post a reversal. The API gets it in P6, with the approval that guards it | P1-2 |
| No event is published until a package adds something that reads it | PLAN-PRODUCT §2 |
| The transfer form keeps a transfer outside the form until the person has seen its end, a refusal included, and locks its fields while the outcome is unknown. A repeat is sent with the CSRF token of the session that sent the transfer, so the API refuses it once that session has changed (a new sign-in, a step-up, a switch of organization): the transfer can then only be looked up, not repeated. A new transfer needs the person to ask for one, after a warning and after the API has been asked, at that click, for the transfers that carry the same reference. While an outcome is unknown the browser asks before the page is left and **Sign out** asks first; if the session ends, the signed-out page says that a transfer was not confirmed, and if the same person is then signed in again on that page, the form says it again and sends nothing until they answer **I have checked**. After a reload there is no lock and no warning, and the organization's transfers and the wallet's history are the record | P3-5 |
| A repeated request gets its first answer for 24 hours; after that the same key is a new request. No session lasts that long (12 hours at most) | R2-7 |
| A logout that arrives without the session cookie is answered 204 and removes nothing, so a form on another site cannot sign a person out. The old handler removed the cookie | R4-2 |
| The sign-in callback removes the login cookie only after a completed sign-in. A refused callback and a completed step-up leave it, and it ends by itself after five minutes | R4-1 |
| Every sign-in asks the provider to authenticate the person (`prompt=login`, `max_age=0`), as a step-up already does. The provider's own session therefore never signs anyone in, and signing in again always costs a password | R4-1 |
| Signing out ends the Atlas session and not the provider's. With the row above that session can no longer sign anyone in to Atlas, but it lives on at the provider until it ends by itself. Ending it at sign-out needs the logout to hand the browser to the provider's end-session address, which the contract does not describe. That is yours to decide; nothing waits on it. One consequence shows meanwhile: while the provider remembers somebody, its form is fixed to them, and another person signs in from that browser through the form's own link to start again | R4-1 |
| How old an authentication a sign-in or a step-up accepts: one minute, for every kind of person. It is not a setting of the kind | R4-1 |
| A session's absolute limit counts from the earlier of the provider's `auth_time` and the API's own clock, so a provider whose clock runs ahead never lengthens a session (`DECISIONS.md` 6.6) | R4-1 |
| A browser has one sign-in under way at a time. Beginning a second one replaces the first, whose callback is then refused | R4-1 |
| A refused session keeps its cookie. Only the request that ended a session, and a logout, tell the browser to drop it. For the web app only `GET /v1/me` decides that a session has ended, and only for a page that knew one: a 401 from anything else makes the page ask again who is signed in, a refusal of `GET /v1/me` itself is asked about once more a second later, and a visitor without a session is shown the sign-in link, not the signed-out page | R3-3, R4-2, R5-3 |
| The web app builds a page from nothing for another person and for another organization, so nothing typed or shown for one is left for the other. Until `GET /v1/me` has answered, a page can still draw one answer that another session read; it cannot send a command in that time | R5-3 |
| From `session.ts` three things go that nothing uses: the stand-in for a query cache, the signed-out marker in session storage that the app writes and never reads, and the `logout` message between tabs. A sign-out is reported to the other tabs as the end of a session | R5-3 |
| The web app shows a sign-out only when `GET /v1/me` then names nobody. A 204 alone is no proof: a logout that crosses a step-up in another tab is answered 204 for the session that was replaced. When the person is still signed in, the app sends the logout once more by itself. It repeats no other command | R4-2, R5-3 |
| A logout that crosses a step-up in another tab can leave the new session live on the server with no cookie that names it. Nobody can use it, and it ends at its idle limit. The logout does not follow the chain of replaced sessions to end it | R4-2 |
| The development users' one-time-code credential is written into the realm file by hand, as a base32 secret. Only the sign-in flow is taken from the provider's export | R4-1 |
| A one-time code works once. When one person needs two in a row, the browser journeys wait for the next code; the realm's policy is not loosened | R4-1, R5-4 |
| The web client gives every request 30 seconds and then treats it as a lost answer. A command made while the browser is offline fails at once and is never sent later | R5-2 |
| `dbctl seed` refuses every environment but `local` | R2-4 |

## Only you can do these

| When | Action |
|---|---|
| Now | push the tag `archive/process-v1`, and close or decide Dependabot's pull request for PostgreSQL 19 ([R1](remediation/R1.md), "Repository settings"). Everything else there is done |
| Throughout | allow the downloads a package names when its session asks: container images (R2-1), new packages (R5-1), a browser for the journeys (R5-4) |
| When a session has done the release fix (R1-4) | start the release workflow once by hand on its branch, as its acceptance says (it builds, pushes and scans, and signs nothing) |
| When Dependabot raises the Bun image | change `packageManager` in `apps/web/package.json` in the same pull request: Dependabot cannot, and a test fails until the two agree |
| When Dependabot raises the Go image | change `toolchain` in `go.mod` in the same pull request, for the same reason |
| After R4-7 | tag `v0.1.0` |

## Running the plan

1. Everything so far is on `main`, and CI is green there. The decisions are answered; [DECISIONS.md](../DECISIONS.md) §11 lists what is not, and a package that reaches one of those stops and asks.
2. One work package per session, in the order of [PLAN-REMEDIATION.md](PLAN-REMEDIATION.md) §2, then [PLAN-PRODUCT.md](PLAN-PRODUCT.md) §3. Start each session with the brief in PLAN-REMEDIATION §5; for a product package it names the product document instead.
3. A session stops when its acceptance commands pass and shows their output. It commits, pushes its branch, opens the pull request with the commands and their output in the description, and merges when `check` and `test` are green and the diff touches only what the package lists (`DECISIONS.md` 2.3).
4. Review harder at four points: R2-7 (idempotency), R4-3 (authorization), P1-1 (the ledger) and P3-1 (the first transfer). A second model reading the diff against the work package is worth its cost there.
5. When a house rule turns out wrong, it changes in its own pull request with the reason (`workflow.md` §9). The rules are a living part of the repository, not a monument.

## What the plan does not do

- It does not make Atlas a bank. It handles no real money, cards or identity documents, and claims no compliance.
- It does not claim a throughput or availability number. P7 measures; until then there are none.
- It does not keep the 136 evidence files in the working tree. They remain reachable under the archive tag.
- It does not finish customer onboarding, KYC, merchant payments or exchange. They stay planned.
