# SQL and migration house rules

Target: PostgreSQL 18. PostgreSQL is the only authority for money, authorization, idempotency, workflow state and the outbox. Redis holds nothing that cannot be lost.

## 1. Schema

- **S-1 One schema per module:** `atlas_<module>`. Platform tables live in `atlas_platform`. Every name in every query is schema-qualified; nothing depends on `search_path`.
- **S-2 Tables are plural `snake_case`.** The primary key is `<entity>_id uuid`. There are no surrogate integer keys and no `text` identifiers. Two exceptions: a reference table that only migrations fill is keyed by its code (`journal_types.journal_type`), and a row that exists only as part of its parent is keyed by the parent and a line number (`postings (journal_id, line_no)`).
- **S-3 Types:**

  | Meaning | Type |
  |---|---|
  | identifier | `uuid` |
  | money | `<name>_minor bigint` beside `currency text CHECK (currency ~ '^[A-Z]{3}$')` |
  | instant | `timestamptz`, supplied by the application, never `DEFAULT now()` |
  | state | `text` with a named `CHECK (… IN (…))`; never a PostgreSQL `ENUM` |
  | optimistic lock | `version bigint NOT NULL` starting at 1 |
  | digest | `bytea` with `CHECK (octet_length(x) = 32)` |
  | free text from users | `text` with a `char_length` bound |

- **S-4 Every constraint and index is named:** `<table>_<columns>_<pkey|key|fkey|check|idx>`. Go maps violations by these names.
- **S-5 `NOT NULL` unless absence is a state the code handles.** A column that is always one constant is deleted.
- **S-6 Every foreign key has an index on the referencing columns.** Every `WHERE` and `ORDER BY` in application code is served by an index; a new query on a table expected to pass 10,000 rows ships with its `EXPLAIN (ANALYZE, BUFFERS)` output in the pull request.
- **S-7 Grants are explicit, per table, per role, in the migration that creates the table.** Default is no access. `atlas_api` and `atlas_worker` never receive `DELETE` or `TRUNCATE` on audit or ledger tables, and never receive any write privilege on ledger tables (see S-16).
- **S-8 No row-level security, partitioning, materialised views or triggers without a line in `DECISIONS.md` (4.10).** The only triggers are the ledger's six immutability guards (ADR 0019); `TestSchemaConventions` lists them by name.

## 2. Migrations

- **S-9 Files are `db/migrations/NNNN_<snake_name>.sql`,** four digits, forward only, applied in order by `dbctl migrate`. No sidecar metadata, no manifest, no counters elsewhere in the repository. The runner records each file's name and SHA-256 in `atlas_platform.schema_migrations` and refuses to continue if an applied file has changed.
- **S-10 One transaction per file,** opened by the runner. A file that must run outside a transaction (`CREATE INDEX CONCURRENTLY`) starts with the line `-- atlas:no-transaction` and contains exactly one statement, written so that it can run twice (`CREATE INDEX CONCURRENTLY IF NOT EXISTS …`): the runner records such a file in a second step, and a run that died in between repeats the file. The runner lifts the migration role's `lock_timeout` and `statement_timeout` for it, and refuses to record it while the database holds an invalid index, which is what a failed concurrent build leaves behind: drop that index (`DROP INDEX CONCURRENTLY`) and migrate again.
- **S-11 Until tag `v0.1.0`, migrations may be destructive,** because no environment holds data worth keeping. From `v0.1.0` onward: expand, backfill, contract, in separate releases; no `DROP`, no rewrite of a table under lock, new indexes built `CONCURRENTLY`, new `NOT NULL` columns added with a default.
- **S-12 `TestSchemaConventions` checks what a human forgets,** by reading the catalogue of a migrated database and never the text of a migration: `PUBLIC` holds nothing in an `atlas_%` schema; every `SECURITY DEFINER` function sets `search_path`; every foreign key is indexed (S-6); no default calls `now()`; there is no enum type, row-security policy or partitioned table; the only triggers and the only PL/pgSQL are the ledger's.

Template:

```sql
-- NNNN_wallet.sql
-- Wallets: an organization's name for one ledger account.

SET LOCAL ROLE atlas_ledger_owner;
-- Accounts are never deleted, so another module's table may point at one.
GRANT REFERENCES (account_id) ON atlas_ledger.accounts TO atlas_migration;
RESET ROLE;

CREATE SCHEMA atlas_wallet AUTHORIZATION atlas_migration;
REVOKE ALL ON SCHEMA atlas_wallet FROM PUBLIC;
GRANT USAGE ON SCHEMA atlas_wallet TO atlas_api, atlas_worker, atlas_reporting_read;

CREATE TABLE atlas_wallet.wallets (
    wallet_id  uuid        NOT NULL,
    owner_id   uuid        NOT NULL,  -- the organization that owns it
    owner_type text        NOT NULL,
    currency   text        NOT NULL,
    account_id uuid        NOT NULL,  -- its account in the ledger
    created_at timestamptz NOT NULL,
    CONSTRAINT wallets_pkey PRIMARY KEY (wallet_id),
    CONSTRAINT wallets_owner_id_currency_key UNIQUE (owner_id, currency),
    CONSTRAINT wallets_account_id_key UNIQUE (account_id),
    CONSTRAINT wallets_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES atlas_identity.organizations (tenant_id),
    CONSTRAINT wallets_account_id_fkey FOREIGN KEY (account_id) REFERENCES atlas_ledger.accounts (account_id),
    CONSTRAINT wallets_owner_type_check CHECK (owner_type IN ('customer', 'merchant')),
    CONSTRAINT wallets_currency_check CHECK (currency ~ '^[A-Z]{3}$')
);

GRANT SELECT, INSERT ON atlas_wallet.wallets TO atlas_api, atlas_worker;
GRANT SELECT ON atlas_wallet.wallets TO atlas_reporting_read;
```

This is the migration of P2-1, as it is written there. It has no `status`, `version` or `updated_at` column and no `UPDATE` grant, because no operation changes a wallet yet: a column arrives in the migration of the first operation that writes it.

Foreign keys: always within a module. Across modules, only toward a table whose rows are never deleted (identity principals and organizations, ledger accounts and journals, wallets). The ledger's tables have their own owner, so the migration that adds such a reference first grants `REFERENCES` on that one column to `atlas_migration` (which already holds `USAGE` on the ledger's schema, so that it can name the table). Any other cross-module reference is a plain `uuid` column whose existence the owning module's function guarantees.

## 3. Queries in Go

- **S-13 SQL is a string constant next to the function that runs it.** Explicit column lists, never `SELECT *`. Parameters are `$n`; a query is never built with `fmt.Sprintf` or concatenation. A list filter uses `= ANY($1)`.
- **S-14 One scan function per row shape** (`scanWallet(row pgx.Row)`), shared by the single-row and multi-row readers. No reflection-based row mappers.
- **S-15 Lists page by key.** `WHERE id > $1 ORDER BY id LIMIT $2`, fetching one row more than the page to learn whether another page exists. UUIDv7 identifiers make `id` creation order. No `OFFSET`.

Locking:

```sql
-- One row you will update: the lock an UPDATE would take, so foreign-key
-- checks from other transactions are not blocked.
SELECT … FROM atlas_identity.memberships WHERE membership_id = $1 FOR NO KEY UPDATE;

-- Several rows of one table: always in key order, so two transactions that
-- need the same rows queue instead of deadlocking.
SELECT … FROM atlas_identity.memberships WHERE membership_id = ANY($1) ORDER BY membership_id FOR NO KEY UPDATE;

-- A queue: take what is free, skip what another worker holds.
SELECT … FROM atlas_platform.outbox WHERE … ORDER BY available_at LIMIT $1 FOR UPDATE SKIP LOCKED;
```

Use plain `FOR UPDATE` only when the row will be deleted, or with `SKIP LOCKED` to claim rows from a queue. Never `NOWAIT`: `lock_timeout` on the role bounds every wait, and a lock timeout reaches the client as a retryable 503.

**A row lock needs the `UPDATE` privilege.** PostgreSQL gives `FOR UPDATE`, `FOR NO KEY UPDATE`, `FOR SHARE` and `FOR KEY SHARE` only to a role that holds `UPDATE` on at least one column of the table. A role with `SELECT` and `DELETE` alone, or `SELECT` and `INSERT` alone, is refused with `42501` (seen on PostgreSQL 18.4). So before writing a locking clause, read the table's grants for the role that will run it, and never add a grant to make a lock possible. A role that only deletes writes the `DELETE` with no locking clause in its subquery (the purge of P3-0). A row that no role may update is not locked at all: the command is ordered so that what must not interleave comes after a lock it takes anyway. A transfer reads its wallet's daily total after the posting, which holds the balance row (P3-1).

**A queue on a row and a queue on an advisory lock time out differently.** `lock_timeout` applies to each wait for a lock. A row lock is handed over at each commit, and every waiter starts a new wait then: twenty transactions queued on one balance row, each holding it 25 ms, waited up to a second under the API role's 250 ms and none timed out. An advisory lock is one wait from joining the queue to getting the lock: of the same twenty, ten ended in a lock timeout, and four did at 15 ms each (PostgreSQL 18.4). So an advisory lock is for what is rarely contended or is meant to give up, as the idempotency kernel is: a second request with the same key that waits past the limit is told the first is still in progress. It is never the queue that many commands on one resource stand in.

`FOR SHARE` is for a row that few transactions lock at once, such as the invitation a sign-in reads (R4-1). Never use it to hold a row still under a stream of readers. A share lock joins the share locks already on the row without queueing, so the stream starves the writer: on PostgreSQL 18.4 an `UPDATE` waited 1.5 s behind 8 overlapping share locks of 20 ms each, and behind 16 it never got in. What many transactions rely on and one must be able to change is guarded by an advisory lock, shared by those who rely on it and exclusive for the one who changes it, as the authorizer guards a grant (R4-3). The lock manager queues a later shared request behind a waiting exclusive one. Take the lock and read what it guards in two statements: one statement would read with the snapshot it took before it waited.

Conflict without aborting the transaction:

```sql
INSERT INTO atlas_wallet.wallets (…) VALUES (…)
ON CONFLICT ON CONSTRAINT wallets_owner_id_currency_key DO NOTHING;
-- RowsAffected() == 0 means it already exists: read it and return it.
```

## 4. The ledger is written only through functions

- **S-16 `atlas_api` and `atlas_worker` hold `SELECT` on ledger tables and `EXECUTE` on the ledger functions, and nothing else.** There is no `INSERT`, `UPDATE` or `DELETE` grant to any application role on `atlas_ledger.*`. The functions are the posting service; a module cannot bypass them because the database refuses. Which login role may post which journal type is a column of `journal_types`, checked against `session_user`: only the worker may post a deposit and, until P6 gives the API a use case for it, a reversal.
- **S-17 Every ledger function an application role may call is `SECURITY DEFINER`,** owned by the no-login role `atlas_ledger_owner`. The functions only other ledger functions call (`_post`, `_same_journal`, the trigger functions) are not: they run as their caller, are revoked from `PUBLIC`, and are granted to nobody. The same holds outside the ledger: when another module needs an application role to do one narrow thing its grants do not allow, that thing is one `SECURITY DEFINER` function owned by that module's own no-login role (`atlas_payout_owner`, P6-10), which holds exactly the column rights the function uses and nothing else. Never the migration role, and never a wider grant to the application role. A callable function is declared like this:

  ```sql
  CREATE FUNCTION atlas_ledger.post_journal(p_journal_id uuid, …, OUT o_outcome text, OUT o_journal_id uuid)
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path = pg_catalog, pg_temp
  AS $$ … $$;

  REVOKE ALL ON FUNCTION atlas_ledger.post_journal FROM PUBLIC;
  GRANT EXECUTE ON FUNCTION atlas_ledger.post_journal TO atlas_api, atlas_worker;
  ```

- **S-18 A ledger function reports an expected refusal in its `o_outcome` output,** not as an exception: `'posted'`, `'duplicate'`, `'insufficient_funds'`, `'account_not_active'` and so on, and when it refuses it has changed nothing. `RAISE EXCEPTION` (SQLSTATE class `AL`) is for corruption and misuse (unbalanced lines, an unknown account, a business reference used again for a different journal), which are bugs in the caller. Inside a function, parameters are `p_*`, locals `v_*`, outputs `o_*`.
- **S-19 PL/pgSQL exists only in the ledger.** Everything else is plain SQL sent from Go. The `DO` blocks in `db/roles.sql` and `db/database.sql`, which create a role only when it is missing and name the connected database, are the exception.

## 5. Platform tables

### Idempotency

```sql
CREATE TABLE atlas_platform.idempotency_keys (
    principal_id    uuid        NOT NULL,
    tenant_id       uuid        NOT NULL,  -- all zero when the principal acts outside a tenant
    operation       text        NOT NULL,  -- route pattern, e.g. 'POST /v1/transfers'
    key             text        NOT NULL,
    request_hash    bytea       NOT NULL,
    response_status integer     NOT NULL,
    response_header jsonb,                 -- NULL when no header must replay
    response_body   bytea       NOT NULL,  -- replayed byte for byte
    created_at      timestamptz NOT NULL,
    expires_at      timestamptz NOT NULL,
    CONSTRAINT idempotency_keys_pkey PRIMARY KEY (principal_id, tenant_id, operation, key),
    CONSTRAINT idempotency_keys_request_hash_check CHECK (octet_length(request_hash) = 32),
    CONSTRAINT idempotency_keys_key_check CHECK (char_length(key) BETWEEN 1 AND 255),
    CONSTRAINT idempotency_keys_response_status_check CHECK (response_status BETWEEN 200 AND 499)
);
CREATE INDEX idempotency_keys_expires_at_idx ON atlas_platform.idempotency_keys (expires_at);

GRANT SELECT, INSERT, UPDATE ON atlas_platform.idempotency_keys TO atlas_api; -- UPDATE replaces an expired key
GRANT SELECT, DELETE ON atlas_platform.idempotency_keys TO atlas_worker;      -- expiry purge
```

A key is good until `expires_at`: 24 hours after its response was stored (`idempotency.Retention`), or sooner when the command named a shorter time (`http.md` §5, `ttl`). After that the same value is a new request, whether or not the purge has removed the row: `Begin` does not see an expired row, and `Complete` writes over one. The purge only frees space. The API's role cannot delete a key, and its one statement that updates never touches a live one.

Lifecycle, as the PRD names it and as this table stores it:

| PRD state | Here |
|---|---|
| `processing` | the key's advisory lock is held by an open transaction; no row is visible |
| `completed` | a committed row with a 2xx status |
| `failed_final` | a committed row with a 4xx status: the request was refused and a repeat gets the same refusal |
| `failed_retryable` | no row: the transaction rolled back, the client may repeat the request |

A response that carries a one-time secret stores the redacted form; the secret is in the live response only.

### Outbox

```sql
CREATE TABLE atlas_platform.outbox (
    message_id     uuid        NOT NULL,
    topic          text        NOT NULL,
    payload        jsonb       NOT NULL,
    created_at     timestamptz NOT NULL,
    available_at   timestamptz NOT NULL,  -- also the lease: a claim pushes it forward
    attempts       integer     NOT NULL DEFAULT 0,
    last_error     text,
    processed_at   timestamptz,
    quarantined_at timestamptz,
    request_id     text,                  -- of the request that added the message; null when there was none
    correlation_id text,
    traceparent    text,                  -- that request's W3C trace context
    CONSTRAINT outbox_pkey PRIMARY KEY (message_id),
    CONSTRAINT outbox_attempts_check CHECK (attempts >= 0)
);
CREATE INDEX outbox_due_idx ON atlas_platform.outbox (available_at, message_id)
    WHERE processed_at IS NULL AND quarantined_at IS NULL;

GRANT INSERT ON atlas_platform.outbox TO atlas_api;
GRANT SELECT, INSERT, UPDATE, DELETE ON atlas_platform.outbox TO atlas_worker;
```

Delivery is at least once and unordered. A handler that needs order reads the current state of the aggregate instead of trusting the message.

The last three columns are what the worker gives back to the handler, so that its log lines and its span join the request that caused the message (`go.md` §11). They are plain nullable text, like the same identifiers of an audit record: they are for searching, and nothing is decided from them.

### Advisory locks

Advisory locks are local to a database, and their numbers are one space per database. These are taken:

| Number | Held by | For |
|---|---|---|
| `7238001` | `pgtest`, on the test server's own database | building one template at a time |
| `7238002` | `pg.Migrate` | one migration runner per database |
| `7238003` | the worker's verification loop (P3-4) | one scheduled ledger verification at a time |

A new one takes the next number and a row here. Three callers lock a 64-bit hash in the same space, each until its transaction ends: the idempotency kernel, of the key; sign-in, of the provider's subject (R4-1); and the authorizer, of a grant (R4-3), shared by the transaction the grant allows and exclusive by the one that changes it. A clash with one of these numbers, or between two of the three, is as unlikely as any other collision of that hash, and would cost one request a short wait. What must hold across the whole cluster cannot use an advisory lock: `pg.Bootstrap` locks the role catalogue instead.

## 6. What a database test must show

For every table a module adds, its integration tests show, as `atlas_api` (not as a superuser):

1. each constraint rejects the row it exists to reject;
2. a statement the role should not be able to run fails with `42501`;
3. two concurrent writers to the same row produce one of the allowed outcomes, never both.
