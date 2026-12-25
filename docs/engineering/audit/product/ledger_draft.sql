-- ledger_draft.sql
--
-- EXECUTED, unchanged, on PostgreSQL 18.4 (2026-12-25): each part applied as
-- atlas_migration in one transaction, in a database prepared as
-- db/database.sql prepares one, and then called as atlas_api, atlas_worker
-- and the owner role. P1-ledger.md section 5 says what was checked. Nothing
-- here is a migration yet: package P1 turns Part A into migration files, and
-- slice P4-1 does the same for Part B, with payouts, the first flow that
-- holds money. Every statement is covered by a named test in its package
-- before anything relies on it.
--
-- Part A becomes three migration files, one per slice of P1:
--
--   P1-1  everything in Part A except the items listed for P1-2 and P1-3
--   P1-2  the 'reversal' row of journal_types, and reverse_journal
--   P1-3  verification_runs, verification_variances, and verify
--
-- Part B is one migration file, in P4-1. Every file says SET LOCAL ROLE
-- atlas_ledger_owner before it creates anything inside the schema (the first
-- file creates the schema before that line), carries the REVOKE and GRANT
-- lines for what it creates, and ends with RESET ROLE.
--
-- Prerequisites, added by P1. To db/roles.sql, which holds what belongs to
-- the cluster:
--
--   CREATE ROLE atlas_ledger_owner NOLOGIN;        (inside the role DO block)
--   GRANT atlas_ledger_owner TO atlas_migration WITH INHERIT FALSE, SET TRUE;
--
-- To db/database.sql, which runs in every database before its migrations:
--
--   ALTER DEFAULT PRIVILEGES FOR ROLE atlas_ledger_owner
--       REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;
--
-- INHERIT FALSE: the migration role holds no ledger privilege until it says
-- SET ROLE. Default privileges are kept per database, hence the second file.
-- The line must not say IN SCHEMA: PostgreSQL adds per-schema defaults to the
-- global ones and cannot subtract from them.
--
-- Names inside functions: parameters are p_*, locals v_*, outputs o_*. No
-- table column starts with those prefixes, so no reference is ambiguous.
--
-- SQLSTATE class AL means "the caller has a bug":
--
--   AL001 malformed request          AL004 debits do not equal credits
--   AL002 unknown account/type/hold  AL005 attempt to change an immutable row
--   AL003 leg not allowed by type    AL006 currency differs from the account
--   AL007 a reference used again for something different
--
-- An expected refusal is never an exception. It comes back in o_outcome, and
-- when it does, the function has changed nothing.

-- =====================================================================
-- Part A (P1): accounts, journals, postings, balances, verification
-- =====================================================================

CREATE SCHEMA atlas_ledger AUTHORIZATION atlas_ledger_owner;

-- Everything below is created by, and so owned by, the ledger owner. The
-- runner records this file as atlas_migration, so the role is reset at the end.
SET LOCAL ROLE atlas_ledger_owner;

REVOKE ALL ON SCHEMA atlas_ledger FROM PUBLIC;
-- atlas_migration owns the other modules' tables, and some of them reference a
-- ledger row, so it must be able to name ledger objects. USAGE lets it name
-- them and nothing more: every table and function privilege is granted apart.
GRANT USAGE ON SCHEMA atlas_ledger TO atlas_api, atlas_worker, atlas_reporting_read, atlas_migration;

-- ---------------------------------------------------------------------
-- Reference data: the kinds of account and journal that exist
-- ---------------------------------------------------------------------

CREATE TABLE atlas_ledger.account_templates (
    code           text    NOT NULL,
    account_class  text    NOT NULL,
    normal_side    text    NOT NULL,
    allow_negative boolean NOT NULL,
    owned          boolean NOT NULL,  -- true: one account per owner; false: one per currency
    CONSTRAINT account_templates_pkey PRIMARY KEY (code),
    CONSTRAINT account_templates_code_check CHECK (code ~ '^[a-z][a-z0-9_]{2,40}$'),
    CONSTRAINT account_templates_account_class_check
        CHECK (account_class IN ('asset', 'liability', 'equity', 'revenue', 'expense')),
    CONSTRAINT account_templates_normal_side_check CHECK (
        (account_class IN ('asset', 'expense') AND normal_side = 'debit')
        OR (account_class IN ('liability', 'equity', 'revenue') AND normal_side = 'credit')
    )
);

CREATE TABLE atlas_ledger.journal_types (
    journal_type    text    NOT NULL,
    posts_to_frozen boolean NOT NULL,  -- a correction may post to a frozen account
    posted_by       text[]  NOT NULL,  -- the login roles that may post this type
    CONSTRAINT journal_types_pkey PRIMARY KEY (journal_type),
    CONSTRAINT journal_types_journal_type_check CHECK (journal_type ~ '^[a-z][a-z0-9_]{2,40}$')
);

-- A journal of a given type may debit or credit only accounts of these codes.
CREATE TABLE atlas_ledger.journal_legs (
    journal_type text NOT NULL,
    side         text NOT NULL,
    account_code text NOT NULL,
    CONSTRAINT journal_legs_pkey PRIMARY KEY (journal_type, side, account_code),
    CONSTRAINT journal_legs_journal_type_fkey
        FOREIGN KEY (journal_type) REFERENCES atlas_ledger.journal_types (journal_type),
    CONSTRAINT journal_legs_account_code_fkey
        FOREIGN KEY (account_code) REFERENCES atlas_ledger.account_templates (code),
    CONSTRAINT journal_legs_side_check CHECK (side IN ('debit', 'credit'))
);
CREATE INDEX journal_legs_account_code_idx ON atlas_ledger.journal_legs (account_code);

INSERT INTO atlas_ledger.account_templates (code, account_class, normal_side, allow_negative, owned) VALUES
    ('wallet',              'liability', 'credit', false, true),   -- what Atlas owes a wallet owner
    ('provider_receivable', 'asset',     'debit',  false, false);  -- what the provider owes Atlas for deposits it took in

-- Only the worker records money arriving from outside. A compromised API
-- process can move money between wallets, which is its job, but cannot create
-- it, and cannot take a deposit back: reversal stays with the worker until an
-- API use case needs it (P6), which then adds atlas_api to that row.
INSERT INTO atlas_ledger.journal_types (journal_type, posts_to_frozen, posted_by) VALUES
    ('deposit',  false, '{atlas_worker}'),            -- the provider took money in for a wallet
    ('transfer', false, '{atlas_api,atlas_worker}'),  -- wallet to wallet
    ('reversal', true,  '{atlas_worker}');            -- posted only by reverse_journal

INSERT INTO atlas_ledger.journal_legs (journal_type, side, account_code) VALUES
    ('deposit',  'debit',  'provider_receivable'),
    ('deposit',  'credit', 'wallet'),
    ('transfer', 'debit',  'wallet'),
    ('transfer', 'credit', 'wallet');

-- ---------------------------------------------------------------------
-- Accounts and their balances
-- ---------------------------------------------------------------------

CREATE TABLE atlas_ledger.accounts (
    account_id     uuid        NOT NULL,
    code           text        NOT NULL,
    account_class  text        NOT NULL,
    normal_side    text        NOT NULL,
    currency       text        NOT NULL,
    owner_id       uuid,                  -- whose account it is; NULL for a platform account
    allow_negative boolean     NOT NULL,
    status         text        NOT NULL,
    created_at     timestamptz NOT NULL,
    closed_at      timestamptz,
    CONSTRAINT accounts_pkey PRIMARY KEY (account_id),
    CONSTRAINT accounts_code_currency_owner_id_key UNIQUE NULLS NOT DISTINCT (code, currency, owner_id),
    -- The next two exist only as targets for composite foreign keys, so that a
    -- posting's currency and a balance row's rules are provably the account's.
    CONSTRAINT accounts_account_id_currency_key UNIQUE (account_id, currency),
    CONSTRAINT accounts_account_id_normal_side_allow_negative_key
        UNIQUE (account_id, normal_side, allow_negative),
    CONSTRAINT accounts_code_fkey FOREIGN KEY (code) REFERENCES atlas_ledger.account_templates (code),
    CONSTRAINT accounts_currency_check CHECK (currency ~ '^[A-Z]{3}$'),
    CONSTRAINT accounts_normal_side_check CHECK (normal_side IN ('debit', 'credit')),
    CONSTRAINT accounts_status_check CHECK (status IN ('active', 'frozen', 'closed')),
    CONSTRAINT accounts_closed_at_check CHECK ((status = 'closed') = (closed_at IS NOT NULL))
);

-- One row per account. It is the account's mutex: every function that changes
-- anything about an account locks this row first.
CREATE TABLE atlas_ledger.balances (
    account_id          uuid        NOT NULL,
    normal_side         text        NOT NULL,
    allow_negative      boolean     NOT NULL,
    posted_debit_minor  bigint      NOT NULL,
    posted_credit_minor bigint      NOT NULL,
    balance_minor       bigint      NOT NULL,  -- in the account's normal direction
    held_minor          bigint      NOT NULL,  -- reserved by active holds (Part B)
    posting_seq         bigint      NOT NULL,  -- number of postings applied
    version             bigint      NOT NULL,  -- increases whenever balance or held changes
    updated_at          timestamptz NOT NULL,
    CONSTRAINT balances_pkey PRIMARY KEY (account_id),
    CONSTRAINT balances_account_id_normal_side_allow_negative_fkey
        FOREIGN KEY (account_id, normal_side, allow_negative)
        REFERENCES atlas_ledger.accounts (account_id, normal_side, allow_negative),
    CONSTRAINT balances_posted_debit_minor_check CHECK (posted_debit_minor >= 0),
    CONSTRAINT balances_posted_credit_minor_check CHECK (posted_credit_minor >= 0),
    CONSTRAINT balances_held_minor_check CHECK (held_minor >= 0),
    CONSTRAINT balances_posting_seq_check CHECK (posting_seq >= 0),
    CONSTRAINT balances_version_check CHECK (version >= 1),
    CONSTRAINT balances_balance_minor_check CHECK (
        balance_minor = CASE normal_side
            WHEN 'credit' THEN posted_credit_minor - posted_debit_minor
            ELSE posted_debit_minor - posted_credit_minor
        END
    ),
    -- The overdraft rule. Whatever a function does, this cannot be violated.
    CONSTRAINT balances_available_check CHECK (allow_negative OR balance_minor - held_minor >= 0)
);

-- ---------------------------------------------------------------------
-- Journals and postings: append-only
-- ---------------------------------------------------------------------

CREATE TABLE atlas_ledger.journals (
    journal_id     uuid        NOT NULL,
    journal_type   text        NOT NULL,
    reference_type text        NOT NULL,  -- the business object that caused it
    reference_id   uuid        NOT NULL,
    reversal_of    uuid,
    currency       text        NOT NULL,
    effective_at   timestamptz NOT NULL,
    posted_at      timestamptz NOT NULL,
    actor_id       uuid,                  -- NULL when the system acted
    correlation_id text,
    CONSTRAINT journals_pkey PRIMARY KEY (journal_id),
    -- One business event posts one journal of each type. This is what turns a
    -- repeated posting into a duplicate instead of a second movement of money.
    CONSTRAINT journals_journal_type_reference_type_reference_id_key
        UNIQUE (journal_type, reference_type, reference_id),
    CONSTRAINT journals_reversal_of_key UNIQUE (reversal_of),
    CONSTRAINT journals_journal_type_fkey
        FOREIGN KEY (journal_type) REFERENCES atlas_ledger.journal_types (journal_type),
    CONSTRAINT journals_reversal_of_fkey
        FOREIGN KEY (reversal_of) REFERENCES atlas_ledger.journals (journal_id),
    CONSTRAINT journals_currency_check CHECK (currency ~ '^[A-Z]{3}$'),
    CONSTRAINT journals_reference_type_check CHECK (reference_type ~ '^[a-z][a-z0-9_]{2,40}$'),
    CONSTRAINT journals_reversal_of_check CHECK ((journal_type = 'reversal') = (reversal_of IS NOT NULL)),
    CONSTRAINT journals_effective_at_check CHECK (effective_at <= posted_at),
    CONSTRAINT journals_correlation_id_check CHECK (char_length(correlation_id) <= 64)
);

CREATE TABLE atlas_ledger.postings (
    journal_id          uuid    NOT NULL,
    line_no             integer NOT NULL,
    account_id          uuid    NOT NULL,
    side                text    NOT NULL,
    amount_minor        bigint  NOT NULL,
    currency            text    NOT NULL,
    account_seq         bigint  NOT NULL,  -- nth posting on this account, without gaps
    balance_after_minor bigint  NOT NULL,  -- the account's balance once this line is applied
    CONSTRAINT postings_pkey PRIMARY KEY (journal_id, line_no),
    CONSTRAINT postings_account_id_account_seq_key UNIQUE (account_id, account_seq),
    -- One line per account in a journal.
    CONSTRAINT postings_journal_id_account_id_key UNIQUE (journal_id, account_id),
    CONSTRAINT postings_journal_id_fkey FOREIGN KEY (journal_id) REFERENCES atlas_ledger.journals (journal_id),
    -- A posting's currency is its account's currency, by constraint.
    CONSTRAINT postings_account_id_currency_fkey
        FOREIGN KEY (account_id, currency) REFERENCES atlas_ledger.accounts (account_id, currency),
    CONSTRAINT postings_side_check CHECK (side IN ('debit', 'credit')),
    -- One line moves at most 10^15 minor units. PostgreSQL raises, and never
    -- wraps, if a running total could not fit in bigint.
    CONSTRAINT postings_amount_minor_check CHECK (amount_minor BETWEEN 1 AND 1000000000000000),
    CONSTRAINT postings_line_no_check CHECK (line_no BETWEEN 1 AND 64),
    CONSTRAINT postings_account_seq_check CHECK (account_seq >= 1)
);

CREATE TABLE atlas_ledger.verification_runs (
    run_id           uuid        NOT NULL,
    started_at       timestamptz NOT NULL,
    accounts_checked bigint      NOT NULL,
    variances        bigint      NOT NULL,
    CONSTRAINT verification_runs_pkey PRIMARY KEY (run_id)
);

CREATE TABLE atlas_ledger.verification_variances (
    run_id     uuid NOT NULL,
    kind       text NOT NULL,
    account_id uuid,
    journal_id uuid,
    CONSTRAINT verification_variances_run_id_kind_account_id_journal_id_key
        UNIQUE NULLS NOT DISTINCT (run_id, kind, account_id, journal_id),
    CONSTRAINT verification_variances_run_id_fkey
        FOREIGN KEY (run_id) REFERENCES atlas_ledger.verification_runs (run_id),
    CONSTRAINT verification_variances_kind_check CHECK (kind IN (
        'missing_balance', 'debit_total', 'credit_total', 'sequence', 'sequence_gap',
        'running_balance', 'journal', 'held_total'
    )),
    CONSTRAINT verification_variances_account_id_journal_id_check
        CHECK ((account_id IS NULL) <> (journal_id IS NULL))
);

GRANT SELECT ON
    atlas_ledger.account_templates, atlas_ledger.journal_types, atlas_ledger.journal_legs,
    atlas_ledger.accounts, atlas_ledger.balances, atlas_ledger.journals, atlas_ledger.postings,
    atlas_ledger.verification_runs, atlas_ledger.verification_variances
TO atlas_api, atlas_worker, atlas_reporting_read;
-- No INSERT, UPDATE or DELETE is granted to anyone. The functions below are the only way in.

-- ---------------------------------------------------------------------
-- Immutability
-- ---------------------------------------------------------------------

CREATE FUNCTION atlas_ledger.reject_change() RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN
    RAISE EXCEPTION 'ledger: % on %.% is not allowed', TG_OP, TG_TABLE_SCHEMA, TG_TABLE_NAME
        USING ERRCODE = 'AL005';
END;
$$;

CREATE TRIGGER journals_immutable BEFORE UPDATE OR DELETE ON atlas_ledger.journals
    FOR EACH ROW EXECUTE FUNCTION atlas_ledger.reject_change();
CREATE TRIGGER journals_no_truncate BEFORE TRUNCATE ON atlas_ledger.journals
    FOR EACH STATEMENT EXECUTE FUNCTION atlas_ledger.reject_change();
CREATE TRIGGER postings_immutable BEFORE UPDATE OR DELETE ON atlas_ledger.postings
    FOR EACH ROW EXECUTE FUNCTION atlas_ledger.reject_change();
CREATE TRIGGER postings_no_truncate BEFORE TRUNCATE ON atlas_ledger.postings
    FOR EACH STATEMENT EXECUTE FUNCTION atlas_ledger.reject_change();
CREATE TRIGGER accounts_no_delete BEFORE DELETE ON atlas_ledger.accounts
    FOR EACH ROW EXECUTE FUNCTION atlas_ledger.reject_change();

-- An account's identity never changes. Only status and closed_at may. This
-- fires on a status change, never on a posting: postings update balances.
CREATE FUNCTION atlas_ledger.reject_account_identity_change() RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN
    IF (NEW.account_id, NEW.code, NEW.account_class, NEW.normal_side, NEW.currency,
        NEW.owner_id, NEW.allow_negative, NEW.created_at)
       IS DISTINCT FROM
       (OLD.account_id, OLD.code, OLD.account_class, OLD.normal_side, OLD.currency,
        OLD.owner_id, OLD.allow_negative, OLD.created_at)
    THEN
        RAISE EXCEPTION 'ledger: an account''s identity cannot change' USING ERRCODE = 'AL005';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER accounts_identity_immutable BEFORE UPDATE ON atlas_ledger.accounts
    FOR EACH ROW EXECUTE FUNCTION atlas_ledger.reject_account_identity_change();

-- ---------------------------------------------------------------------
-- open_account
-- ---------------------------------------------------------------------

-- Opens the account of kind p_code for p_owner_id in p_currency, or reports
-- the one that already exists. o_outcome: 'opened' | 'exists'.
CREATE FUNCTION atlas_ledger.open_account(
    p_account_id uuid,
    p_code       text,
    p_currency   text,
    p_owner_id   uuid,
    p_now        timestamptz,
    OUT o_outcome    text,
    OUT o_account_id uuid
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_template atlas_ledger.account_templates%ROWTYPE;
BEGIN
    SELECT t.* INTO v_template FROM atlas_ledger.account_templates t WHERE t.code = p_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'ledger: unknown account code' USING ERRCODE = 'AL002';
    END IF;
    IF p_account_id IS NULL OR p_currency IS NULL OR p_now IS NULL
       OR v_template.owned IS DISTINCT FROM (p_owner_id IS NOT NULL)
    THEN
        RAISE EXCEPTION 'ledger: malformed account request' USING ERRCODE = 'AL001';
    END IF;
    -- Platform accounts are created by migrations. An application role opens
    -- only accounts that have an owner. session_user is the role that logged
    -- in; only a role that may become the ledger owner passes.
    IF NOT v_template.owned AND NOT pg_has_role(session_user, 'atlas_ledger_owner', 'SET') THEN
        RAISE EXCEPTION 'ledger: this role may not open a platform account' USING ERRCODE = '42501';
    END IF;

    INSERT INTO atlas_ledger.accounts
        (account_id, code, account_class, normal_side, currency, owner_id, allow_negative, status, created_at)
    VALUES
        (p_account_id, p_code, v_template.account_class, v_template.normal_side, p_currency, p_owner_id,
         v_template.allow_negative, 'active', p_now)
    ON CONFLICT ON CONSTRAINT accounts_code_currency_owner_id_key DO NOTHING;

    IF NOT FOUND THEN
        SELECT a.account_id INTO o_account_id
          FROM atlas_ledger.accounts a
         WHERE a.code = p_code AND a.currency = p_currency AND a.owner_id IS NOT DISTINCT FROM p_owner_id;
        o_outcome := 'exists';
        RETURN;
    END IF;

    INSERT INTO atlas_ledger.balances
        (account_id, normal_side, allow_negative, posted_debit_minor, posted_credit_minor,
         balance_minor, held_minor, posting_seq, version, updated_at)
    VALUES
        (p_account_id, v_template.normal_side, v_template.allow_negative, 0, 0, 0, 0, 0, 1, p_now);

    o_outcome := 'opened';
    o_account_id := p_account_id;
END;
$$;

-- ---------------------------------------------------------------------
-- _same_journal: is a repeated reference the same journal?
-- ---------------------------------------------------------------------

-- Not callable by application roles. A journal has one line per account. So
-- when the lines given name each account once, are as many as the stored
-- lines, and each has a stored line equal to it, the two sets of lines are
-- the same. The first condition is checked here and not left to the caller:
-- capture_hold asks before _post has looked at the arrays.
CREATE FUNCTION atlas_ledger._same_journal(
    p_journal_id  uuid,
    p_currency    text,
    p_account_ids uuid[],
    p_sides       text[],
    p_amounts     bigint[]
)
RETURNS boolean
LANGUAGE sql
STABLE
SET search_path = pg_catalog, pg_temp
AS $$
    SELECT (SELECT count(*) FROM atlas_ledger.postings l WHERE l.journal_id = p_journal_id)
               = cardinality(p_account_ids)
       AND (SELECT count(DISTINCT a.account_id) FROM unnest(p_account_ids) AS a(account_id))
               = cardinality(p_account_ids)
       AND NOT EXISTS (
               SELECT 1
                 FROM unnest(p_account_ids, p_sides, p_amounts) AS i(account_id, side, amount)
                WHERE NOT EXISTS (
                          SELECT 1
                            FROM atlas_ledger.postings l
                           WHERE l.journal_id = p_journal_id
                             AND l.account_id = i.account_id
                             AND l.side = i.side
                             AND l.amount_minor = i.amount
                             AND l.currency = p_currency));
$$;

-- ---------------------------------------------------------------------
-- _post: the one place a journal is written
-- ---------------------------------------------------------------------

-- Not callable by application roles. post_journal, reverse_journal and (in
-- Part B) capture_hold call it.
--
-- p_release_account and p_release_minor let a hold capture give back the
-- reserved amount in the same statement that posts the journal. Every other
-- caller passes NULL and 0.
--
-- o_outcome: 'posted' | 'duplicate' | 'account_not_active' | 'insufficient_funds'.
CREATE FUNCTION atlas_ledger._post(
    p_journal_id      uuid,
    p_journal_type    text,
    p_reference_type  text,
    p_reference_id    uuid,
    p_reversal_of     uuid,
    p_currency        text,
    p_effective_at    timestamptz,
    p_now             timestamptz,
    p_actor_id        uuid,
    p_correlation_id  text,
    p_account_ids     uuid[],
    p_sides           text[],
    p_amounts         bigint[],
    p_release_account uuid,
    p_release_minor   bigint,
    OUT o_outcome     text,
    OUT o_journal_id  uuid
)
LANGUAGE plpgsql
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_lines        integer := coalesce(cardinality(p_account_ids), 0);
    v_frozen_ok    boolean;
    v_may_post     boolean;
    v_locked       integer;
    v_bad_currency integer;
    v_blocked      integer;
    v_bad_leg      integer;
    v_short        integer;
BEGIN
    -- 1. Shape. Anything wrong here is a bug in the caller, so it raises.
    IF p_journal_id IS NULL OR p_reference_type IS NULL OR p_reference_id IS NULL
       OR p_currency IS NULL OR p_now IS NULL OR p_effective_at IS NULL
       OR p_effective_at > p_now
       OR v_lines < 2 OR v_lines > 64
       OR array_ndims(p_account_ids) <> 1
       OR coalesce(cardinality(p_sides), 0) <> v_lines
       OR coalesce(cardinality(p_amounts), 0) <> v_lines
       OR array_position(p_account_ids, NULL) IS NOT NULL
       OR array_position(p_sides, NULL) IS NOT NULL
       OR array_position(p_amounts, NULL) IS NOT NULL
       OR EXISTS (SELECT 1 FROM unnest(p_amounts) AS a(amount)
                   WHERE a.amount <= 0 OR a.amount > 1000000000000000)
       OR EXISTS (SELECT 1 FROM unnest(p_sides) AS s(side) WHERE s.side NOT IN ('debit', 'credit'))
       OR (SELECT count(DISTINCT a.account_id) FROM unnest(p_account_ids) AS a(account_id)) <> v_lines
       OR p_release_minor IS NULL OR p_release_minor < 0
       OR (p_release_account IS NULL) <> (p_release_minor = 0)
       OR (p_release_account IS NOT NULL AND array_position(p_account_ids, p_release_account) IS NULL)
    THEN
        RAISE EXCEPTION 'ledger: malformed journal' USING ERRCODE = 'AL001';
    END IF;

    IF (SELECT coalesce(sum(i.amount) FILTER (WHERE i.side = 'debit'), 0)
               <> coalesce(sum(i.amount) FILTER (WHERE i.side = 'credit'), 0)
          FROM unnest(p_sides, p_amounts) AS i(side, amount))
    THEN
        RAISE EXCEPTION 'ledger: debits do not equal credits' USING ERRCODE = 'AL004';
    END IF;

    SELECT t.posts_to_frozen, session_user::text = ANY (t.posted_by) INTO v_frozen_ok, v_may_post
      FROM atlas_ledger.journal_types t
     WHERE t.journal_type = p_journal_type;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'ledger: unknown journal type' USING ERRCODE = 'AL002';
    END IF;
    IF NOT v_may_post THEN
        -- session_user is the role that logged in; current_user here is the ledger owner.
        RAISE EXCEPTION 'ledger: this role may not post this journal type' USING ERRCODE = '42501';
    END IF;

    -- 2. Lock every balance row, in identifier order. Two journals that share
    --    accounts therefore queue; they can never wait on each other in a cycle.
    PERFORM 1
       FROM atlas_ledger.balances b
      WHERE b.account_id = ANY (p_account_ids)
      ORDER BY b.account_id
        FOR NO KEY UPDATE;
    GET DIAGNOSTICS v_locked = ROW_COUNT;
    IF v_locked <> v_lines THEN
        RAISE EXCEPTION 'ledger: unknown account' USING ERRCODE = 'AL002';
    END IF;

    -- 3. One journal per business event. Read after the locks: a concurrent
    --    attempt at the same event has either committed, and is seen here, or
    --    is waiting behind this one. Should two attempts name different
    --    accounts and run at once, the unique constraint on journals refuses
    --    the second. A repeat must be the same journal, line for line: to
    --    answer 'duplicate' to another amount or account would report money
    --    as moved that never was.
    SELECT j.journal_id INTO o_journal_id
      FROM atlas_ledger.journals j
     WHERE j.journal_type = p_journal_type
       AND j.reference_type = p_reference_type
       AND j.reference_id = p_reference_id;
    IF FOUND THEN
        IF atlas_ledger._same_journal(o_journal_id, p_currency, p_account_ids, p_sides, p_amounts) IS NOT TRUE THEN
            RAISE EXCEPTION 'ledger: reference used again for a different journal' USING ERRCODE = 'AL007';
        END IF;
        o_outcome := 'duplicate';
        RETURN;
    END IF;

    -- 4. Each account: right currency, open for posting, and a leg this
    --    journal type may use. A reversal takes its legs from the journal it
    --    reverses, so the leg rule does not apply to it.
    SELECT count(*) FILTER (WHERE a.currency <> p_currency),
           count(*) FILTER (WHERE a.status = 'closed' OR (a.status = 'frozen' AND NOT v_frozen_ok)),
           count(*) FILTER (WHERE p_reversal_of IS NULL AND l.journal_type IS NULL)
      INTO v_bad_currency, v_blocked, v_bad_leg
      FROM unnest(p_account_ids, p_sides) AS i(account_id, side)
      JOIN atlas_ledger.accounts a ON a.account_id = i.account_id
      LEFT JOIN atlas_ledger.journal_legs l
        ON l.journal_type = p_journal_type AND l.side = i.side AND l.account_code = a.code;

    IF v_bad_currency > 0 THEN
        RAISE EXCEPTION 'ledger: line currency differs from the account' USING ERRCODE = 'AL006';
    END IF;
    IF v_bad_leg > 0 THEN
        RAISE EXCEPTION 'ledger: leg not allowed for this journal type' USING ERRCODE = 'AL003';
    END IF;
    IF v_blocked > 0 THEN
        o_outcome := 'account_not_active';
        RETURN;
    END IF;

    -- 5. Funds. The rows are locked, so what is read here is what is updated below.
    SELECT count(*) INTO v_short
      FROM unnest(p_account_ids, p_sides, p_amounts) AS i(account_id, side, amount)
      JOIN atlas_ledger.balances b ON b.account_id = i.account_id
     WHERE NOT b.allow_negative
       AND b.balance_minor
           + CASE WHEN i.side = b.normal_side THEN i.amount ELSE -i.amount END
           - (b.held_minor - CASE WHEN b.account_id = p_release_account THEN p_release_minor ELSE 0 END)
           < 0;
    IF v_short > 0 THEN
        o_outcome := 'insufficient_funds';
        RETURN;
    END IF;

    -- 6. Write. The journal, then balances and postings in one statement, so a
    --    posting row can only carry the sequence and balance its own update produced.
    INSERT INTO atlas_ledger.journals
        (journal_id, journal_type, reference_type, reference_id, reversal_of, currency,
         effective_at, posted_at, actor_id, correlation_id)
    VALUES
        (p_journal_id, p_journal_type, p_reference_type, p_reference_id, p_reversal_of, p_currency,
         p_effective_at, p_now, p_actor_id, p_correlation_id);

    WITH lines AS (
        SELECT i.line_no, i.account_id, i.side, i.amount
          FROM unnest(p_account_ids, p_sides, p_amounts) WITH ORDINALITY AS i(account_id, side, amount, line_no)
    ), applied AS (
        UPDATE atlas_ledger.balances b
           SET posted_debit_minor  = b.posted_debit_minor  + CASE WHEN l.side = 'debit'  THEN l.amount ELSE 0 END,
               posted_credit_minor = b.posted_credit_minor + CASE WHEN l.side = 'credit' THEN l.amount ELSE 0 END,
               balance_minor       = b.balance_minor + CASE WHEN l.side = b.normal_side THEN l.amount ELSE -l.amount END,
               held_minor          = b.held_minor - CASE WHEN b.account_id = p_release_account THEN p_release_minor ELSE 0 END,
               posting_seq         = b.posting_seq + 1,
               version             = b.version + 1,
               updated_at          = p_now
          FROM lines l
         WHERE b.account_id = l.account_id
        RETURNING b.account_id, b.posting_seq, b.balance_minor
    )
    INSERT INTO atlas_ledger.postings
        (journal_id, line_no, account_id, side, amount_minor, currency, account_seq, balance_after_minor)
    SELECT p_journal_id, l.line_no::integer, l.account_id, l.side, l.amount, p_currency,
           a.posting_seq, a.balance_minor
      FROM lines l
      JOIN applied a ON a.account_id = l.account_id;

    o_outcome := 'posted';
    o_journal_id := p_journal_id;
END;
$$;

-- ---------------------------------------------------------------------
-- post_journal and reverse_journal: what application roles may call
-- ---------------------------------------------------------------------

CREATE FUNCTION atlas_ledger.post_journal(
    p_journal_id     uuid,
    p_journal_type   text,
    p_reference_type text,
    p_reference_id   uuid,
    p_currency       text,
    p_effective_at   timestamptz,
    p_now            timestamptz,
    p_actor_id       uuid,
    p_correlation_id text,
    p_account_ids    uuid[],
    p_sides          text[],
    p_amounts        bigint[],
    OUT o_outcome    text,
    OUT o_journal_id uuid
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN
    IF p_journal_type = 'reversal' THEN
        RAISE EXCEPTION 'ledger: reversals are posted by reverse_journal' USING ERRCODE = 'AL001';
    END IF;
    SELECT r.o_outcome, r.o_journal_id INTO o_outcome, o_journal_id
      FROM atlas_ledger._post(
               p_journal_id, p_journal_type, p_reference_type, p_reference_id, NULL,
               p_currency, p_effective_at, p_now, p_actor_id, p_correlation_id,
               p_account_ids, p_sides, p_amounts, NULL, 0) AS r;
END;
$$;

-- Posts the mirror image of p_original_id. A journal is reversed at most once
-- and a reversal is never reversed. The reversal's business reference is the
-- journal it reverses, so asking twice returns 'duplicate' and the first reversal.
CREATE FUNCTION atlas_ledger.reverse_journal(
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

-- ---------------------------------------------------------------------
-- verify: recompute every balance from postings and compare
-- ---------------------------------------------------------------------

-- Each check is one statement, and one statement sees one snapshot, so a
-- journal that commits while this runs is either wholly counted or not at all.
-- An account with a variance is frozen: ordinary journals stop posting to it
-- until a person has looked. Only correction types still can.
CREATE FUNCTION atlas_ledger.verify(
    p_run_id uuid,
    p_now    timestamptz,
    OUT o_accounts  bigint,
    OUT o_variances bigint
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_affected uuid[];
BEGIN
    INSERT INTO atlas_ledger.verification_runs (run_id, started_at, accounts_checked, variances)
    VALUES (p_run_id, p_now, 0, 0);

    -- Totals and sequence: the projection against what the postings say.
    WITH derived AS (
        SELECT p.account_id,
               coalesce(sum(p.amount_minor) FILTER (WHERE p.side = 'debit'), 0)  AS debit_minor,
               coalesce(sum(p.amount_minor) FILTER (WHERE p.side = 'credit'), 0) AS credit_minor,
               count(*)           AS lines,
               max(p.account_seq) AS last_seq
          FROM atlas_ledger.postings p
         GROUP BY p.account_id
    ), compared AS (
        SELECT a.account_id,
               CASE
                   WHEN b.account_id IS NULL                                 THEN 'missing_balance'
                   WHEN b.posted_debit_minor  <> coalesce(d.debit_minor, 0)  THEN 'debit_total'
                   WHEN b.posted_credit_minor <> coalesce(d.credit_minor, 0) THEN 'credit_total'
                   WHEN b.posting_seq <> coalesce(d.last_seq, 0)             THEN 'sequence'
                   WHEN coalesce(d.lines, 0) <> coalesce(d.last_seq, 0)      THEN 'sequence_gap'
               END AS kind
          FROM atlas_ledger.accounts a
          LEFT JOIN atlas_ledger.balances b ON b.account_id = a.account_id
          LEFT JOIN derived d ON d.account_id = a.account_id
    )
    INSERT INTO atlas_ledger.verification_variances (run_id, kind, account_id)
    SELECT p_run_id, c.kind, c.account_id FROM compared c WHERE c.kind IS NOT NULL;

    -- Running balance: each posting's balance follows from the one before it.
    WITH chained AS (
        SELECT p.account_id,
               p.balance_after_minor,
               lag(p.balance_after_minor, 1, 0::bigint) OVER (PARTITION BY p.account_id ORDER BY p.account_seq)
                   + CASE WHEN p.side = a.normal_side THEN p.amount_minor ELSE -p.amount_minor END AS expected_minor
          FROM atlas_ledger.postings p
          JOIN atlas_ledger.accounts a ON a.account_id = p.account_id
    )
    INSERT INTO atlas_ledger.verification_variances (run_id, kind, account_id)
    SELECT DISTINCT p_run_id, 'running_balance', c.account_id
      FROM chained c
     WHERE c.balance_after_minor <> c.expected_minor;

    -- Every journal has at least two lines, balances, and is in one currency.
    INSERT INTO atlas_ledger.verification_variances (run_id, kind, journal_id)
    SELECT p_run_id, 'journal', j.journal_id
      FROM atlas_ledger.journals j
      LEFT JOIN atlas_ledger.postings p ON p.journal_id = j.journal_id
     GROUP BY j.journal_id, j.currency
    HAVING count(p.line_no) < 2
        OR coalesce(sum(p.amount_minor) FILTER (WHERE p.side = 'debit'), 0)
           <> coalesce(sum(p.amount_minor) FILTER (WHERE p.side = 'credit'), 0)
        OR bool_or(p.currency <> j.currency);

    -- Stop the affected accounts: those with a variance and those a bad journal
    -- touched. Take each mutex first, in the same order as every other writer.
    SELECT array_agg(DISTINCT x.account_id) INTO v_affected
      FROM (SELECT v.account_id
              FROM atlas_ledger.verification_variances v
             WHERE v.run_id = p_run_id AND v.account_id IS NOT NULL
            UNION ALL
            SELECT p.account_id
              FROM atlas_ledger.verification_variances v
              JOIN atlas_ledger.postings p ON p.journal_id = v.journal_id
             WHERE v.run_id = p_run_id) AS x;

    PERFORM 1
       FROM atlas_ledger.balances b
      WHERE b.account_id = ANY (v_affected)
      ORDER BY b.account_id
        FOR NO KEY UPDATE;

    UPDATE atlas_ledger.accounts a
       SET status = 'frozen'
     WHERE a.status = 'active' AND a.account_id = ANY (v_affected);

    SELECT count(*) INTO o_accounts FROM atlas_ledger.accounts;
    SELECT count(*) INTO o_variances FROM atlas_ledger.verification_variances v WHERE v.run_id = p_run_id;

    UPDATE atlas_ledger.verification_runs r
       SET accounts_checked = o_accounts, variances = o_variances
     WHERE r.run_id = p_run_id;
END;
$$;

-- ---------------------------------------------------------------------
-- Who may call what
-- ---------------------------------------------------------------------

REVOKE ALL ON FUNCTION
    atlas_ledger.reject_change, atlas_ledger.reject_account_identity_change,
    atlas_ledger.open_account, atlas_ledger._same_journal, atlas_ledger._post, atlas_ledger.post_journal,
    atlas_ledger.reverse_journal, atlas_ledger.verify
FROM PUBLIC;

GRANT EXECUTE ON FUNCTION atlas_ledger.open_account, atlas_ledger.post_journal TO atlas_api, atlas_worker;
GRANT EXECUTE ON FUNCTION atlas_ledger.reverse_journal, atlas_ledger.verify TO atlas_worker;

-- ---------------------------------------------------------------------
-- Platform accounts, one per supported currency
-- ---------------------------------------------------------------------

-- Fixed identifiers, so every environment has the same ones. A test compares
-- the currencies here with the list in internal/platform/money.
SELECT atlas_ledger.open_account('018f6b1c-0000-7000-8000-00000000a001', 'provider_receivable', 'NGN', NULL, '2026-01-01T00:00:00Z');
SELECT atlas_ledger.open_account('018f6b1c-0000-7000-8000-00000000a002', 'provider_receivable', 'USD', NULL, '2026-01-01T00:00:00Z');

RESET ROLE;


-- =====================================================================
-- Part B (P4-1): holds, in a later migration file
-- =====================================================================

SET LOCAL ROLE atlas_ledger_owner;

CREATE TABLE atlas_ledger.holds (
    hold_id        uuid        NOT NULL,
    account_id     uuid        NOT NULL,
    purpose        text        NOT NULL,  -- what it is for, e.g. 'payout'
    reference_id   uuid        NOT NULL,  -- the business object it is for
    currency       text        NOT NULL,
    amount_minor   bigint      NOT NULL,
    captured_minor bigint      NOT NULL,
    status         text        NOT NULL,
    expires_at     timestamptz NOT NULL,  -- from when a sweep may expire it
    created_at     timestamptz NOT NULL,
    resolved_at    timestamptz,
    actor_id       uuid,
    correlation_id text,
    CONSTRAINT holds_pkey PRIMARY KEY (hold_id),
    -- One hold per purpose and business object: a repeat cannot reserve twice.
    CONSTRAINT holds_purpose_reference_id_key UNIQUE (purpose, reference_id),
    CONSTRAINT holds_account_id_currency_fkey
        FOREIGN KEY (account_id, currency) REFERENCES atlas_ledger.accounts (account_id, currency),
    CONSTRAINT holds_purpose_check CHECK (purpose ~ '^[a-z][a-z0-9_]{2,40}$'),
    CONSTRAINT holds_amount_minor_check CHECK (amount_minor BETWEEN 1 AND 1000000000000000),
    CONSTRAINT holds_captured_minor_check CHECK (captured_minor BETWEEN 0 AND amount_minor),
    CONSTRAINT holds_status_check CHECK (status IN ('active', 'captured', 'released', 'expired')),
    CONSTRAINT holds_resolved_at_check CHECK ((status = 'active') = (resolved_at IS NULL)),
    CONSTRAINT holds_status_captured_minor_check CHECK (status <> 'captured' OR captured_minor = amount_minor),
    CONSTRAINT holds_expires_at_check CHECK (expires_at > created_at),
    CONSTRAINT holds_correlation_id_check CHECK (char_length(correlation_id) <= 64)
);
CREATE INDEX holds_account_id_idx ON atlas_ledger.holds (account_id);
CREATE INDEX holds_purpose_expires_at_idx ON atlas_ledger.holds (purpose, expires_at, hold_id) WHERE status = 'active';

-- One row per capture: which hold a capture's journal took from, and how
-- much. A hold captured in parts has several. P4-1's property test asserts
-- after every step that a hold's captured_minor is the sum of its rows here.
CREATE TABLE atlas_ledger.hold_captures (
    journal_id   uuid   NOT NULL,
    hold_id      uuid   NOT NULL,
    amount_minor bigint NOT NULL,
    CONSTRAINT hold_captures_pkey PRIMARY KEY (journal_id),
    CONSTRAINT hold_captures_journal_id_fkey FOREIGN KEY (journal_id) REFERENCES atlas_ledger.journals (journal_id),
    CONSTRAINT hold_captures_hold_id_fkey FOREIGN KEY (hold_id) REFERENCES atlas_ledger.holds (hold_id),
    CONSTRAINT hold_captures_amount_minor_check CHECK (amount_minor > 0)
);
CREATE INDEX hold_captures_hold_id_idx ON atlas_ledger.hold_captures (hold_id);

GRANT SELECT ON atlas_ledger.holds, atlas_ledger.hold_captures TO atlas_api, atlas_worker, atlas_reporting_read;

-- o_outcome: 'placed' | 'duplicate' | 'hold_not_active'
--            | 'account_not_active' | 'insufficient_funds'.
--
-- A repeat of a hold that is still active answers 'duplicate': the money is
-- reserved. A repeat of one that was captured, released or expired answers
-- 'hold_not_active' with its identifier: nothing is reserved, and the caller
-- must not go on as if it were.
CREATE FUNCTION atlas_ledger.place_hold(
    p_hold_id        uuid,
    p_account_id     uuid,
    p_purpose        text,
    p_reference_id   uuid,
    p_amount_minor   bigint,
    p_currency       text,
    p_expires_at     timestamptz,
    p_now            timestamptz,
    p_actor_id       uuid,
    p_correlation_id text,
    OUT o_outcome text,
    OUT o_hold_id uuid
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_balance  atlas_ledger.balances%ROWTYPE;
    v_status   text;
    v_currency text;
    v_same     boolean;
    v_earlier  text;  -- the status of a hold already placed under this reference
BEGIN
    IF p_hold_id IS NULL OR p_purpose IS NULL OR p_reference_id IS NULL OR p_now IS NULL
       OR p_amount_minor IS NULL OR p_amount_minor <= 0 OR p_amount_minor > 1000000000000000
       OR p_expires_at IS NULL OR p_expires_at <= p_now
    THEN
        RAISE EXCEPTION 'ledger: malformed hold' USING ERRCODE = 'AL001';
    END IF;

    SELECT b.* INTO v_balance FROM atlas_ledger.balances b WHERE b.account_id = p_account_id FOR NO KEY UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'ledger: unknown account' USING ERRCODE = 'AL002';
    END IF;

    -- A repeat must ask for the same hold: the same account, amount and currency.
    SELECT h.hold_id, h.status,
           h.account_id = p_account_id AND h.amount_minor = p_amount_minor AND h.currency = p_currency
      INTO o_hold_id, v_earlier, v_same
      FROM atlas_ledger.holds h
     WHERE h.purpose = p_purpose AND h.reference_id = p_reference_id;
    IF FOUND THEN
        IF v_same IS NOT TRUE THEN
            RAISE EXCEPTION 'ledger: reference used again for a different hold' USING ERRCODE = 'AL007';
        END IF;
        -- 'duplicate' promises that the money is reserved. A hold that was
        -- captured, released or expired reserves nothing.
        o_outcome := CASE WHEN v_earlier = 'active' THEN 'duplicate' ELSE 'hold_not_active' END;
        RETURN;
    END IF;

    SELECT a.status, a.currency INTO v_status, v_currency
      FROM atlas_ledger.accounts a
     WHERE a.account_id = p_account_id;
    IF v_currency IS DISTINCT FROM p_currency THEN
        RAISE EXCEPTION 'ledger: hold currency differs from the account' USING ERRCODE = 'AL006';
    END IF;
    IF v_status <> 'active' THEN
        o_outcome := 'account_not_active';
        RETURN;
    END IF;

    IF NOT v_balance.allow_negative AND v_balance.balance_minor - v_balance.held_minor - p_amount_minor < 0 THEN
        o_outcome := 'insufficient_funds';
        RETURN;
    END IF;

    INSERT INTO atlas_ledger.holds
        (hold_id, account_id, purpose, reference_id, currency, amount_minor, captured_minor, status,
         expires_at, created_at, actor_id, correlation_id)
    VALUES
        (p_hold_id, p_account_id, p_purpose, p_reference_id, p_currency, p_amount_minor, 0, 'active',
         p_expires_at, p_now, p_actor_id, p_correlation_id);

    UPDATE atlas_ledger.balances b
       SET held_minor = b.held_minor + p_amount_minor, version = b.version + 1, updated_at = p_now
     WHERE b.account_id = p_account_id;

    o_outcome := 'placed';
    o_hold_id := p_hold_id;
END;
$$;

-- Ends an active hold and returns what is left of it to the account.
-- p_status is 'released' or 'expired'; an expiry needs the hold to be due.
-- o_outcome: 'resolved' | 'already_resolved' | 'not_due'.
CREATE FUNCTION atlas_ledger.resolve_hold(
    p_hold_id      uuid,
    p_purpose      text,
    p_reference_id uuid,
    p_status       text,
    p_now          timestamptz,
    OUT o_outcome text
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_account uuid;
    v_hold    atlas_ledger.holds%ROWTYPE;
BEGIN
    IF p_status IS NULL OR p_status NOT IN ('released', 'expired') OR p_now IS NULL THEN
        RAISE EXCEPTION 'ledger: malformed hold resolution' USING ERRCODE = 'AL001';
    END IF;

    -- A hold's account never changes, so it can be read before any lock.
    SELECT h.account_id INTO v_account FROM atlas_ledger.holds h WHERE h.hold_id = p_hold_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'ledger: unknown hold' USING ERRCODE = 'AL002';
    END IF;

    -- Always the balance row first, then the hold row.
    PERFORM 1 FROM atlas_ledger.balances b WHERE b.account_id = v_account FOR NO KEY UPDATE;
    SELECT h.* INTO v_hold FROM atlas_ledger.holds h WHERE h.hold_id = p_hold_id FOR NO KEY UPDATE;

    IF v_hold.purpose IS DISTINCT FROM p_purpose OR v_hold.reference_id IS DISTINCT FROM p_reference_id THEN
        RAISE EXCEPTION 'ledger: this hold belongs to another purpose' USING ERRCODE = 'AL001';
    END IF;
    IF v_hold.status <> 'active' THEN
        o_outcome := 'already_resolved';
        RETURN;
    END IF;
    IF p_status = 'expired' AND v_hold.expires_at > p_now THEN
        o_outcome := 'not_due';
        RETURN;
    END IF;

    UPDATE atlas_ledger.holds h SET status = p_status, resolved_at = p_now WHERE h.hold_id = p_hold_id;

    UPDATE atlas_ledger.balances b
       SET held_minor = b.held_minor - (v_hold.amount_minor - v_hold.captured_minor),
           version = b.version + 1, updated_at = p_now
     WHERE b.account_id = v_account;

    o_outcome := 'resolved';
END;
$$;

-- Turns part or all of a hold into a posted journal, atomically. The journal's
-- line on the held account must take exactly p_capture_minor from it.
--
-- p_purpose and p_reference_id must be the hold's own: a flow cannot capture a
-- hold made for something else. p_capture_id is the journal's business
-- reference; it is p_reference_id when a hold is captured once, and one
-- identifier per capture when it is captured in parts. A capture identifier
-- belongs to one hold: used again on another hold it is refused with AL007,
-- even when the lines are the same.
--
-- A hold that is past expires_at but not yet swept can still be captured: the
-- flow that owns it decides, and whichever of capture and expiry takes the
-- locks first wins.
--
-- o_outcome: 'posted' | 'duplicate' | 'hold_not_active'
--            | 'account_not_active' | 'insufficient_funds'.
CREATE FUNCTION atlas_ledger.capture_hold(
    p_hold_id        uuid,
    p_purpose        text,
    p_reference_id   uuid,
    p_capture_id     uuid,
    p_capture_minor  bigint,
    p_journal_id     uuid,
    p_journal_type   text,
    p_now            timestamptz,
    p_actor_id       uuid,
    p_correlation_id text,
    p_account_ids    uuid[],
    p_sides          text[],
    p_amounts        bigint[],
    OUT o_outcome    text,
    OUT o_journal_id uuid
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_account uuid;
    v_hold    atlas_ledger.holds%ROWTYPE;
    v_takes   boolean;
BEGIN
    IF p_capture_id IS NULL OR p_now IS NULL OR p_journal_type IS NULL OR p_journal_type = 'reversal' THEN
        RAISE EXCEPTION 'ledger: malformed capture' USING ERRCODE = 'AL001';
    END IF;

    SELECT h.account_id INTO v_account FROM atlas_ledger.holds h WHERE h.hold_id = p_hold_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'ledger: unknown hold' USING ERRCODE = 'AL002';
    END IF;

    -- The same rows _post will lock, in the same order, then the hold row.
    PERFORM 1
       FROM atlas_ledger.balances b
      WHERE b.account_id = ANY (p_account_ids) OR b.account_id = v_account
      ORDER BY b.account_id
        FOR NO KEY UPDATE;
    SELECT h.* INTO v_hold FROM atlas_ledger.holds h WHERE h.hold_id = p_hold_id FOR NO KEY UPDATE;

    IF v_hold.purpose IS DISTINCT FROM p_purpose OR v_hold.reference_id IS DISTINCT FROM p_reference_id THEN
        RAISE EXCEPTION 'ledger: this hold belongs to another purpose' USING ERRCODE = 'AL001';
    END IF;

    -- A repeated capture answers with the journal the first one posted.
    SELECT j.journal_id INTO o_journal_id
      FROM atlas_ledger.journals j
     WHERE j.journal_type = p_journal_type AND j.reference_type = p_purpose AND j.reference_id = p_capture_id;
    IF FOUND THEN
        -- The same capture is one of this hold, of this amount, with these lines.
        PERFORM 1
           FROM atlas_ledger.hold_captures c
          WHERE c.journal_id = o_journal_id AND c.hold_id = p_hold_id AND c.amount_minor = p_capture_minor;
        IF NOT FOUND
           OR atlas_ledger._same_journal(o_journal_id, v_hold.currency, p_account_ids, p_sides, p_amounts) IS NOT TRUE
        THEN
            RAISE EXCEPTION 'ledger: reference used again for a different capture' USING ERRCODE = 'AL007';
        END IF;
        o_outcome := 'duplicate';
        RETURN;
    END IF;

    IF v_hold.status <> 'active' THEN
        o_outcome := 'hold_not_active';
        RETURN;
    END IF;
    IF p_capture_minor IS NULL OR p_capture_minor <= 0
       OR p_capture_minor > v_hold.amount_minor - v_hold.captured_minor
    THEN
        RAISE EXCEPTION 'ledger: capture exceeds what is left of the hold' USING ERRCODE = 'AL001';
    END IF;

    SELECT i.side <> b.normal_side AND i.amount = p_capture_minor INTO v_takes
      FROM unnest(p_account_ids, p_sides, p_amounts) AS i(account_id, side, amount)
      JOIN atlas_ledger.balances b ON b.account_id = i.account_id
     WHERE i.account_id = v_account;
    IF v_takes IS NOT TRUE THEN
        RAISE EXCEPTION 'ledger: the journal does not take the captured amount from the held account'
            USING ERRCODE = 'AL001';
    END IF;

    SELECT r.o_outcome, r.o_journal_id INTO o_outcome, o_journal_id
      FROM atlas_ledger._post(
               p_journal_id, p_journal_type, p_purpose, p_capture_id, NULL,
               v_hold.currency, p_now, p_now, p_actor_id, p_correlation_id,
               p_account_ids, p_sides, p_amounts, v_account, p_capture_minor) AS r;
    IF o_outcome <> 'posted' THEN
        RETURN;  -- _post changed nothing, so neither does this
    END IF;

    INSERT INTO atlas_ledger.hold_captures (journal_id, hold_id, amount_minor)
    VALUES (o_journal_id, p_hold_id, p_capture_minor);

    UPDATE atlas_ledger.holds h
       SET captured_minor = h.captured_minor + p_capture_minor,
           status      = CASE WHEN h.captured_minor + p_capture_minor = h.amount_minor THEN 'captured' ELSE h.status END,
           resolved_at = CASE WHEN h.captured_minor + p_capture_minor = h.amount_minor THEN p_now ELSE h.resolved_at END
     WHERE h.hold_id = p_hold_id;
END;
$$;

-- The hold check of a verification run: every account's held amount equals
-- what its active holds still reserve. Call it with the run that verify
-- created, in a transaction of its own, after the one that ran verify has
-- committed. Each of the two locks its own set of balance rows in ascending
-- order; inside one transaction the second set could start below the first
-- and deadlock with a posting (P1-ledger.md §2: a transaction makes one
-- ledger write call).
CREATE FUNCTION atlas_ledger.verify_holds(
    p_run_id uuid,
    OUT o_variances bigint
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_affected uuid[];
BEGIN
    WITH reserved AS (
        SELECT h.account_id, sum(h.amount_minor - h.captured_minor) AS held_minor
          FROM atlas_ledger.holds h
         WHERE h.status = 'active'
         GROUP BY h.account_id
    ), found AS (
        INSERT INTO atlas_ledger.verification_variances (run_id, kind, account_id)
        SELECT p_run_id, 'held_total', b.account_id
          FROM atlas_ledger.balances b
          LEFT JOIN reserved r ON r.account_id = b.account_id
         WHERE b.held_minor <> coalesce(r.held_minor, 0)
        RETURNING account_id
    )
    SELECT array_agg(f.account_id), count(*) INTO v_affected, o_variances FROM found f;

    PERFORM 1
       FROM atlas_ledger.balances b
      WHERE b.account_id = ANY (v_affected)
      ORDER BY b.account_id
        FOR NO KEY UPDATE;

    UPDATE atlas_ledger.accounts a
       SET status = 'frozen'
     WHERE a.status = 'active' AND a.account_id = ANY (v_affected);

    UPDATE atlas_ledger.verification_runs r
       SET variances = r.variances + o_variances
     WHERE r.run_id = p_run_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'ledger: unknown verification run' USING ERRCODE = 'AL002';
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION
    atlas_ledger.place_hold, atlas_ledger.resolve_hold, atlas_ledger.capture_hold, atlas_ledger.verify_holds
FROM PUBLIC;
GRANT EXECUTE ON FUNCTION atlas_ledger.place_hold, atlas_ledger.resolve_hold, atlas_ledger.capture_hold
    TO atlas_api, atlas_worker;
GRANT EXECUTE ON FUNCTION atlas_ledger.verify_holds TO atlas_worker;

RESET ROLE;
