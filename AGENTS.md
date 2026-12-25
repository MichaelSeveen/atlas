# Atlas

A multi-currency wallet and ledger, built to show secure, correct, fast financial engineering.
Synthetic data only: no real money, cards, identity documents or production providers.

## Before you change anything

Read `.agents/skills/atlas-house-rules/SKILL.md`. It is short, and it is the law here.
Current state: `docs/engineering/STATUS.md`. Plan: `docs/engineering/audit/`. Settled decisions: `docs/engineering/DECISIONS.md`.

## Stack

- Go (version in `go.mod`), one module, PostgreSQL 18 through pgx, Redis for rate limits only.
- React and TypeScript under Bun in `apps/web`. No Node.js, npm, pnpm or Yarn. Components are functions: no `class` under `apps/web/src`.
- HTTP contract: `docs/atlas-prd/03-contracts/openapi.yaml` describes what is implemented.

## Commands

    go tool -modfile=tools/task/go.mod task check      # before every commit
    go tool -modfile=tools/task/go.mod task test:db    # before every pull request

## Authority, highest first

1. Settled decisions: `docs/engineering/DECISIONS.md`.
2. Product meaning: `docs/atlas-prd/00-master`, `02-phases`. The order of work is the plan's, not the PRD's phase order.
3. The HTTP contract.
4. The house rules.
5. Existing code, which is evidence of the present and not an argument for it.

When two of these disagree, stop and say so. Do not pick one quietly.

## Invariants

- No balance changes without a balanced journal or a hold.
- Money is integer minor units with a currency; JSON amounts are strings. No floating point.
- Posted journals and postings are never updated or deleted; corrections are new journals.
- Every state change is idempotent, safe under concurrency, authorized on the server, and audited in the same transaction.
- A provider timeout means the outcome is unknown until evidence says otherwise.
- A change and its outbox message commit together; delivery is at least once.
- PostgreSQL is the authority. Redis holds nothing that cannot be lost.
- The browser enforces nothing.
- Nothing secret or personal reaches a log, an error, an event or browser storage.

## Never

- Invent product behaviour, endpoints, events or statuses. The PRD decides; ask when it is silent.
- Claim something works without the command that shows it.
- Add a framework, a broker, a service, a flag system or an abstraction the current work package does not name.
