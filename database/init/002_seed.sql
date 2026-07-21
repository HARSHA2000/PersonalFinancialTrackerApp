-- ============================================================================
-- Finance Tracker App — seed data
-- Runs after 001_schema.sql (docker-entrypoint-initdb.d executes files in
-- filename order). Default categories are needed for the app to be usable
-- immediately; the sample loan/investment/expense rows are optional
-- starter data so the dashboard isn't empty on first run — delete them
-- freely once you add your own.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Default expense categories
-- ----------------------------------------------------------------------------
INSERT INTO expense_categories (name) VALUES
  ('Food'),
  ('Transport'),
  ('Bike'),
  ('Rent'),
  ('Utilities'),
  ('Groceries'),
  ('Entertainment'),
  ('Health'),
  ('Other')
ON CONFLICT (name) DO NOTHING;

-- ----------------------------------------------------------------------------
-- Sample income sources
-- ----------------------------------------------------------------------------
INSERT INTO income_sources (name, type, amount, day_of_month, active)
VALUES
  ('Salary', 'recurring', 120000.00, 1, TRUE),
  ('Freelance — teaching', 'adhoc', NULL, NULL, TRUE)
ON CONFLICT DO NOTHING;

-- ----------------------------------------------------------------------------
-- Sample loans
-- ----------------------------------------------------------------------------
INSERT INTO loans (lender, principal, outstanding, emi_amount, emis_remaining, status, start_date, next_due_date)
VALUES
  ('HDFC credit card', 60000.00, 42000.00, 6000.00, 4, 'active', '2025-04-01', '2026-07-28'),
  ('Bajaj bike loan',  90000.00, 38000.00, 6200.00, 6, 'active', '2024-11-01', '2026-07-30'),
  ('Navi personal loan', 40000.00, 30500.00, 3100.00, 10, 'active', '2025-10-01', '2026-07-31')
ON CONFLICT DO NOTHING;

-- ----------------------------------------------------------------------------
-- Sample investments
-- ----------------------------------------------------------------------------
INSERT INTO investments (name, type, monthly_amount, day_of_month, start_date, total_invested, status)
VALUES
  ('Axis bluechip SIP', 'sip', 3000.00, 5, '2025-01-01', 42000.00, 'active'),
  ('PLI policy',        'pli', 2500.00, 25, '2023-03-01', 75000.00, 'active'),
  ('Recurring deposit', 'rd',  4000.00, 10, '2024-06-01', 69000.00, 'active')
ON CONFLICT DO NOTHING;
