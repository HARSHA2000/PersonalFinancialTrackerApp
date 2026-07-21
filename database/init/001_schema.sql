-- ============================================================================
-- Finance Tracker App — schema initialization
-- Run automatically by the postgres container on first startup (see
-- docker-compose.yml, which mounts this folder to
-- /docker-entrypoint-initdb.d). Safe to re-run manually against a fresh
-- database: every statement uses IF NOT EXISTS / CREATE TYPE guards.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Extensions
-- ----------------------------------------------------------------------------
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ----------------------------------------------------------------------------
-- Enum types
-- ----------------------------------------------------------------------------
DO $$ BEGIN
  CREATE TYPE income_source_type AS ENUM ('recurring', 'adhoc');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE income_entry_status AS ENUM ('received', 'pending');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE loan_status AS ENUM ('active', 'foreclose_imminent', 'cleared');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE loan_payment_type AS ENUM ('emi', 'foreclose');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE investment_type AS ENUM ('sip', 'pli', 'rd', 'other');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE investment_status AS ENUM ('active', 'paused', 'matured');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE payment_mode AS ENUM ('upi', 'card', 'cash', 'bank_transfer', 'other');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- ----------------------------------------------------------------------------
-- Income
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS income_sources (
  id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  name          TEXT NOT NULL,
  type          income_source_type NOT NULL,
  amount        NUMERIC(14, 2),           -- fixed amount for recurring sources; null for adhoc
  day_of_month  SMALLINT CHECK (day_of_month BETWEEN 1 AND 31), -- recurring only
  active        BOOLEAN NOT NULL DEFAULT TRUE,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS income_entries (
  id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  source_id     UUID NOT NULL REFERENCES income_sources(id) ON DELETE CASCADE,
  amount        NUMERIC(14, 2) NOT NULL CHECK (amount >= 0),
  entry_date    DATE NOT NULL,
  status        income_entry_status NOT NULL DEFAULT 'received',
  note          TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_income_entries_source_id ON income_entries(source_id);
CREATE INDEX IF NOT EXISTS idx_income_entries_entry_date ON income_entries(entry_date);

-- ----------------------------------------------------------------------------
-- Loans / EMIs
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS loans (
  id                UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  lender            TEXT NOT NULL,
  principal         NUMERIC(14, 2) NOT NULL CHECK (principal >= 0),
  outstanding       NUMERIC(14, 2) NOT NULL CHECK (outstanding >= 0),
  emi_amount        NUMERIC(14, 2) NOT NULL CHECK (emi_amount >= 0),
  emis_remaining    INTEGER NOT NULL CHECK (emis_remaining >= 0),
  interest_rate     NUMERIC(5, 2),                 -- annual %, optional
  foreclose_amount  NUMERIC(14, 2),                -- optional, if known upfront
  status            loan_status NOT NULL DEFAULT 'active',
  start_date        DATE NOT NULL,
  next_due_date     DATE,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS loan_payments (
  id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  loan_id       UUID NOT NULL REFERENCES loans(id) ON DELETE CASCADE,
  amount        NUMERIC(14, 2) NOT NULL CHECK (amount >= 0),
  payment_date  DATE NOT NULL,
  type          loan_payment_type NOT NULL DEFAULT 'emi',
  note          TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_loan_payments_loan_id ON loan_payments(loan_id);
CREATE INDEX IF NOT EXISTS idx_loan_payments_payment_date ON loan_payments(payment_date);
CREATE INDEX IF NOT EXISTS idx_loans_status ON loans(status);

-- ----------------------------------------------------------------------------
-- Investments (SIP, PLI, RD, etc.)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS investments (
  id                UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  name              TEXT NOT NULL,
  type              investment_type NOT NULL DEFAULT 'other',
  monthly_amount    NUMERIC(14, 2) NOT NULL CHECK (monthly_amount >= 0),
  day_of_month      SMALLINT CHECK (day_of_month BETWEEN 1 AND 31),
  start_date        DATE NOT NULL,
  total_invested    NUMERIC(14, 2) NOT NULL DEFAULT 0,
  current_value     NUMERIC(14, 2),        -- optional, user-updated mark-to-market
  status            investment_status NOT NULL DEFAULT 'active',
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS investment_payments (
  id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  investment_id   UUID NOT NULL REFERENCES investments(id) ON DELETE CASCADE,
  amount          NUMERIC(14, 2) NOT NULL CHECK (amount >= 0),
  payment_date    DATE NOT NULL,
  note            TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_investment_payments_investment_id ON investment_payments(investment_id);
CREATE INDEX IF NOT EXISTS idx_investments_status ON investments(status);

-- ----------------------------------------------------------------------------
-- Expenses
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS expense_categories (
  id      UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  name    TEXT NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS expenses (
  id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  category_id   UUID REFERENCES expense_categories(id) ON DELETE SET NULL,
  amount        NUMERIC(14, 2) NOT NULL CHECK (amount >= 0),
  expense_date  DATE NOT NULL,
  payment_mode  payment_mode NOT NULL DEFAULT 'other',
  note          TEXT,
  receipt_url   TEXT,             -- path/URL to uploaded receipt image, if scanned
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_expenses_category_id ON expenses(category_id);
CREATE INDEX IF NOT EXISTS idx_expenses_expense_date ON expenses(expense_date);

-- ----------------------------------------------------------------------------
-- Precomputed monthly summary (refreshed by the backend after each write that
-- affects it — see backend/internal/repository/summary_repo.go). Keeping this
-- as a real table rather than a view keeps dashboard reads fast on mobile.
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS monthly_summary (
  month                   DATE PRIMARY KEY,   -- always the 1st of the month
  total_income            NUMERIC(14, 2) NOT NULL DEFAULT 0,
  total_expenses          NUMERIC(14, 2) NOT NULL DEFAULT 0,
  total_emi_paid          NUMERIC(14, 2) NOT NULL DEFAULT 0,
  total_investment_paid   NUMERIC(14, 2) NOT NULL DEFAULT 0,
  net_savings             NUMERIC(14, 2) NOT NULL DEFAULT 0,
  total_outstanding_debt  NUMERIC(14, 2) NOT NULL DEFAULT 0,
  updated_at              TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- updated_at auto-touch trigger, applied to every table that has the column
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION touch_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DO $$
DECLARE
  t TEXT;
BEGIN
  FOREACH t IN ARRAY ARRAY['income_sources', 'loans', 'investments'] LOOP
    EXECUTE format(
      'DROP TRIGGER IF EXISTS trg_touch_updated_at ON %I; ' ||
      'CREATE TRIGGER trg_touch_updated_at BEFORE UPDATE ON %I ' ||
      'FOR EACH ROW EXECUTE FUNCTION touch_updated_at();',
      t, t
    );
  END LOOP;
END $$;
