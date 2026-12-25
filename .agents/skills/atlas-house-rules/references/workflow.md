# Workflow house rules

How any agent or person takes one work package from "not started" to "merged". The plans in `docs/engineering/audit/` are lists of work packages; this file is how to execute one.

## 1. Before writing anything

1. Read, in this order: `AGENTS.md`, `.agents/skills/atlas-house-rules/SKILL.md`, the work package, and the reference files the work package names.
2. Read every file the work package lists under **Modify** and **Delete**, in full. Read the tests that cover them.
3. Check the **Needs** line. Every work package it names must be merged to `main`, and every decision it names must be ratified in the decision register (`docs/engineering/audit/README.md`). If one is not, stop and say which.
4. Write down, in your first message, the seams you will test (the exported functions or HTTP operations) and the first failing test's name. Then start.

Do not read the whole repository, the whole PRD or the whole contract. Search by identifier, route or requirement ID.

## 2. The loop

One behaviour at a time:

1. **Red.** Write one test from the work package's test list. Run it. It must fail for the reason you expect; paste the failure. A test that passes before the code exists is testing nothing: fix the test.
2. **Green.** Write the least code that makes it pass, in the shape the house rules prescribe.
3. **Check.** `task check` (format, vet, lint, unit tests). Fix what it reports before the next test.
4. Repeat until the work package's test list is exhausted.
5. **Database and HTTP tests:** `task test:db`.
6. **Review your own diff** against section 5 before committing.

`task` means `go tool -modfile=tools/task/go.mod task`. Work package R1-3 adds it. In a package before that one, run the package's own **Accept** commands wherever this file says `task check` or `task test:db`.

## 3. Stop and ask

Stop, change nothing further, and report, when:

- the work package contradicts the code, the contract or another work package;
- finishing would need a file outside the work package's lists (other than a caller that no longer compiles);
- a behaviour on the audit's preserve list (`docs/engineering/audit/AUDIT.md` §2) would be lost;
- a test you wrote first cannot be made to fail;
- you are about to add a dependency, an interface with one implementation, a new package, a migration, an endpoint or an error code that the work package does not name;
- a finding marked **D** (derived) does not reproduce.

Never resolve these by guessing. Never "fix it properly while I'm here".

## 4. Never

- Never weaken, skip, delete or rewrite a failing test to make it pass. If the test is wrong, say why in the pull request.
- Never add `t.Skip`: a test never skips ([testing.md](testing.md) T-4).
- Never add `//nolint`, `any`, `interface{}` or a type assertion to get past a check without a comment that states the reason.
- Never leave commented-out code, `TODO` without an issue link, "deprecated" shims, or a compatibility path for code that has no other caller.
- Never touch `docs/atlas-prd/` except the contract files a work package names. Product semantics are not invented during implementation.
- Never commit generated output that was edited by hand, secrets, real personal data, or anything under a scratch directory.
- Never print `PASS`. Report what a command printed.
- Never merge a pull request whose checks `check` and `test` are not both green, and never push to `main` directly. A work-package session commits, pushes its own branch, opens the pull request and merges it when both are green (`DECISIONS.md` 2.3); anything else on GitHub (a tag, a release, a setting, another branch) waits for the owner's word.

## 5. Self-review

Answer each for your own diff. A "no" is fixed before the commit.

**Does it earn its place?**
- Every new type, function, parameter, field and file has a caller in this diff.
- No function only forwards to another. No interface has one implementation. No struct repeats another struct's fields.
- Nothing was added "for later".

**Is it the house shape?**
- Use cases take `(ctx, tx, actor, cmd)`; reads take `pg.DB`; only the edge calls `pg.InTx`.
- Errors are sentinels, wrapped with the failing action, mapped only in `errors.go`.
- SQL is schema-qualified, explicit columns, `$n` parameters, named constraints, grants in the migration.
- Handlers do the five steps and nothing else.

**Is it proven?**
- Each applicable line of the checklist in [testing.md](testing.md#3-checklist-for-a-use-case) names a test.
- Each test failed before its code existed.
- Database tests ran as `atlas_api` or `atlas_worker`, not as a superuser.

**Is it safe?**
- No secret, token, email address or PostgreSQL message can reach a log line or a response.
- Every new input is bounded (length, range, page size) at the edge.
- Authorization is inside the use case and a refusal is indistinguishable from "not found" where the contract says so.

## 6. Commit and pull request

One work package, one branch (`wp/<id>-<slug>`), one pull request. Split a work package only where it says it may be split.

```
ledger: post journals through a database function

Application roles lose INSERT on ledger tables. atlas_ledger.post_journal
locks balances in account order, checks funds and writes the journal,
postings and balances in one call.

Work-package: P1-1
Requirements: LED-010 LED-011 LED-012 LED-015
Findings: D06
```

- Subject: `<area>: <imperative, lower case, no full stop>`, at most 72 characters. Area is the module or package the change is about, or one of `build`, `ci`, `config`, `contract`, `db`, `deploy`, `docs`, `e2e`, `style`, `test`, `web`.
- Body: what changed and why, in prose. Not a list of files.
- Trailers carry the identifiers that code and test names must not.

The pull request description contains the acceptance commands from the work package and the tail of their output, the checklist lines that apply with the test name for each, and anything left undone and why.

## 7. Done

A work package is done when all of these are true:

1. Its acceptance commands pass and their output is in the pull request.
2. CI is green on the commit, with zero skipped database tests.
3. Every applicable checklist line names a test that failed first.
4. The contract, the generated types and the handlers agree (HTTP work).
5. Nothing outside the work package's file lists changed, or the pull request says what and why.
6. `docs/engineering/STATUS.md` has its one-line entry (from work package R1-6 on, which creates the file).
7. The self-review in section 5 is all "yes".

"Done" is never a claim about files existing. It is a claim that named commands passed on a named commit.

## 8. Deleting code

Remediation deletes a great deal. When a work package says delete:

- delete the code, its tests, its fixtures, its documentation and its mentions in scripts and workflows in the same commit;
- do not leave a stub, a re-export or a note saying where it went — the commit message says that;
- if something still calls it, the caller is in scope: change the caller, do not keep the callee;
- run `task check` and `git grep <name>` to prove nothing refers to it.

## 9. When a rule is wrong

If a house rule makes the code worse in a case the rule did not foresee, do not break it quietly and do not obey it badly. Stop and propose the change to the rule; the rule changes in its own pull request, with the reason, before the code that needs it.
