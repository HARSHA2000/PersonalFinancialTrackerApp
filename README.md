# Finance tracker app

A personal finance tracker for someone juggling multiple incomes, multiple
loans/EMIs, recurring investments (SIP, PLI, RD), and daily expenses —
with a single dashboard for spending, savings, and loan payoff progress.

**Stack**
- **Backend:** Go (chi router, pgx driver) — plain REST/JSON API
- **Database:** PostgreSQL
- **Frontend:** Flutter (Android-first, Material 3)

**Why PostgreSQL over MongoDB:** this app is fundamentally relational —
loans have many payments, investments have many contributions, expenses
reference categories, and the dashboard aggregates across all of them with
sums and date-range filters. That's exactly what SQL joins and aggregate
queries are built for. It also matters more here than in a typical CRUD
app because money math needs transactional integrity: marking an EMI paid
has to insert a payment row *and* decrement the loan balance as a single
atomic operation, or a crash mid-write could leave your outstanding balance
wrong. Postgres transactions guarantee that; MongoDB's multi-document
transactions exist but are a bolt-on for a use case Postgres was built for
natively. There's no schema-flexibility need here either — every loan,
expense, and investment row has the same fixed shape — so Mongo's main
advantage (flexible/nested documents) doesn't buy anything, while Postgres's
constraints (`CHECK`, foreign keys, enums) actively catch bugs like a
negative EMI amount or a payment against a loan that doesn't exist.

---

## Repository layout

```
finance-tracker-app/
├── backend/              Go REST API
│   ├── cmd/server/       main.go — entry point
│   ├── internal/
│   │   ├── config/       env var loading
│   │   ├── db/           Postgres connection pool
│   │   ├── models/       request/response structs
│   │   ├── repository/   SQL queries, one file per domain
│   │   ├── handlers/     HTTP handlers, one file per domain
│   │   └── router/       route table (chi)
│   ├── Dockerfile
│   └── go.mod
├── database/
│   ├── init/
│   │   ├── 001_schema.sql   full schema: tables, enums, indexes, triggers
│   │   └── 002_seed.sql     default expense categories + sample data
│   ├── create_db.sh         bare-metal bootstrap: creates role + database, then runs init_db.sh
│   └── init_db.sh           applies schema/seed to an existing database (see below)
├── frontend/             Flutter app
│   └── lib/
│       ├── main.dart         app entry + bottom nav shell
│       ├── theme/            Material 3 theme + semantic colors
│       ├── models/           data classes matching the API's JSON
│       ├── services/         API client + typed FinanceApi wrapper
│       ├── widgets/           reusable cards (loan, investment, metric)
│       └── screens/           dashboard, loans, investments, add entry
├── docker-compose.yml    spins up Postgres + backend together
├── .env.example          copy to .env and adjust
└── README.md             you are here
```

---

## Quick start (fastest path — Docker)

This brings up Postgres (with schema + seed data already applied) and the
Go backend together. You only need Docker installed.

```bash
cd finance-tracker-app
cp .env.example .env
docker compose up --build
```

What happens:
1. Postgres starts, and since this is a **fresh volume**, it automatically
   runs every `.sql` file in `database/init/` in filename order —
   `001_schema.sql` then `002_seed.sql`. This is Postgres's own
   `docker-entrypoint-initdb.d` mechanism, not custom scripting.
2. The backend waits for Postgres to report healthy (via the healthcheck in
   `docker-compose.yml`), then starts and connects.
3. The API is now live at `http://localhost:8080`.

Verify it's working:
```bash
curl http://localhost:8080/healthz
# ok

curl http://localhost:8080/api/loans
# JSON array of the 3 seeded sample loans
```

To stop: `docker compose down` (add `-v` to also wipe the database volume
and start completely fresh next time).

---

## Running fully bare-metal (no Docker)

This is the "real servers" path: Postgres installed and running directly on
your machine, the Go binary running directly (not in a container), talking
to each other over `localhost` via plain env vars — nothing containerized
at any layer.

### 1. Install Postgres

**Ubuntu / Debian:**
```bash
sudo apt update
sudo apt install -y postgresql postgresql-contrib
sudo systemctl enable --now postgresql
```

**macOS (Homebrew):**
```bash
brew install postgresql@16
brew services start postgresql@16
```

**Windows:** install from https://www.postgresql.org/download/windows/ —
the installer starts the service automatically.

Confirm it's running:
```bash
pg_isready
# should print: /tmp:5432 - accepting connections   (or similar)
```

### 2. Create the role and database

```bash
cd finance-tracker-app
cp .env.example .env
./database/create_db.sh
```

What this does, in order:
1. Connects as the Postgres superuser (`sudo -u postgres` on Linux — see
   the `PG_SUPERUSER_CMD` note below if that's not right for your setup)
   and creates the `finance_user` role and `finance_tracker` database, if
   they don't already exist.
2. Immediately calls `database/init_db.sh`, which runs
   `database/init/001_schema.sql` then `database/init/002_seed.sql` against
   the new database using `psql -f` — creating every table, enum, index,
   and trigger, then inserting the default expense categories and sample
   loans/investments/income sources.

You'll see output like:
```
Creating role 'finance_user' (if it doesn't already exist)...
Creating database 'finance_tracker' (if it doesn't already exist)...
Granting privileges...

Role and database ready. Applying schema and seed data...
Applying schema to finance_tracker on localhost:5432 as finance_user...
  -> running 001_schema.sql
  -> running 002_seed.sql
Done. Schema and seed data applied.

Done. Database 'finance_tracker' is fully set up and ready for the backend to connect.
```

**If `sudo -u postgres` isn't right for your setup** (e.g. macOS Homebrew,
where your own user is usually already a superuser and there's no
`postgres` OS user), run instead:
```bash
PG_SUPERUSER_CMD="" ./database/create_db.sh
```

**Verify the tables actually exist:**
```bash
psql -h localhost -U finance_user -d finance_tracker -c '\dt'
```
You should see `loans`, `investments`, `expenses`, `income_sources`,
`monthly_summary`, and the rest listed.

**To wipe and start over later:**
```bash
sudo -u postgres psql -c "DROP DATABASE finance_tracker;"
sudo -u postgres psql -c "DROP USER finance_user;"
./database/create_db.sh
```

### 3. Install Go and run the server

**Install Go 1.22+:** https://go.dev/doc/install (or `sudo apt install golang-go` /
`brew install go`, though the official installer usually gives a newer
version than distro packages).

Confirm your `.env` matches what you just created (the defaults already do,
if you didn't customize anything):
```
APP_PORT=8080
DB_HOST=localhost
DB_PORT=5432
DB_USER=finance_user
DB_PASSWORD=finance_pass
DB_NAME=finance_tracker
DB_SSLMODE=disable
```

Then:
```bash
cd backend
go mod tidy    # first time only — resolves and locks dependency versions
go run ./cmd/server
```

You should see:
```
connected to database
finance-tracker-backend listening on :8080
```

That's it — Postgres is a real local service, the Go binary is a real local
process, and they're linked purely through the `.env` values, exactly like
they would be on a bare server in production (minus systemd/process
management, which is the only thing Docker was giving you here).

**Verify end to end:**
```bash
curl http://localhost:8080/healthz
# ok
curl http://localhost:8080/api/loans
# JSON array of the 3 seeded sample loans
```

**Running the Go server as a background service** (optional, closer to a
real bare-metal deployment): once you're happy with it, you'd normally wrap
`go run ./cmd/server` in a systemd unit that runs the *built* binary instead:
```bash
cd backend
go build -o finance-tracker-backend ./cmd/server
```
then point a systemd `ExecStart=` at that binary with an `EnvironmentFile=`
pointing at your `.env`. Not required for local development — `go run` is
fine day to day.

**Environment variables** (all have sane local defaults, override via `.env`
or real env vars — see `backend/internal/config/config.go`):

| Variable      | Default          | Purpose                          |
|---------------|------------------|-----------------------------------|
| `APP_PORT`    | `8080`           | Port the API listens on           |
| `DB_HOST`     | `localhost`      | Postgres host                     |
| `DB_PORT`     | `5432`           | Postgres port                     |
| `DB_USER`     | `finance_user`   | Postgres user                     |
| `DB_PASSWORD` | `finance_pass`   | Postgres password                 |
| `DB_NAME`     | `finance_tracker`| Database name                     |
| `DB_SSLMODE`  | `disable`        | Set to `require` in production    |

---

## Running the Flutter frontend

The `frontend/` folder ships `lib/` (all the app's Dart code) and
`pubspec.yaml`, but **not** the platform scaffolding (`android/`, `ios/`,
etc.) — that's machine-generated boilerplate Flutter creates for you, and
committing it pre-built tends to go stale against your installed Flutter
version. Generate it once:

**1. Install Flutter** (3.22+) — see https://docs.flutter.dev/get-started/install

**2. Generate the platform folders inside `frontend/`:**
```bash
cd frontend
flutter create . --org com.yourname --project-name finance_tracker_app
```
This adds `android/`, `ios/`, `web/`, etc. around the existing `lib/` and
`pubspec.yaml` without overwriting them (Flutter detects the existing
project and merges in the missing platform folders).

**3. Get packages:**
```bash
flutter pub get
```

**4. Point the app at your backend.**
By default the app guesses a sensible local address (`10.0.2.2:8080` for
the Android emulator, `localhost:8080` otherwise — see
`lib/services/api_client.dart`). To override, e.g. for a physical device
on your Wi-Fi:
```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.42:8080
```
Find your machine's LAN IP with `ipconfig` (Windows) or `ifconfig` /
`ip addr` (Mac/Linux).

**5. Run it:**
```bash
flutter run
```
Pick your target device when prompted (emulator, connected phone, or
Chrome for a quick web preview).

**Building an installable Android APK:**
```bash
flutter build apk --dart-define=API_BASE_URL=http://your-server:8080
# output: build/app/outputs/flutter-apk/app-release.apk
```

---

## What's implemented vs. what's a stub

**Fully working end to end:**
- Dashboard: income/expenses/EMI/net-savings metrics, loans overview with
  progress bars, EMI ring chart (tap the ring to open the pending-EMIs
  sheet), pull-to-refresh.
- Loans: list with progress bars and status badges, mark EMI paid
  (atomically updates outstanding balance + EMI count server-side),
  foreclose flow, per-loan payment history.
- Investments: list with monthly commitment tracking, mark contribution
  paid, view contribution history.
- Add entry: manual expense entry, category picker (from real seeded
  categories), date picker, payment mode.

**Stubbed — wired up but needs a real implementation:**
- **Receipt scanning** (`POST /api/expenses/scan` in
  `backend/internal/handlers/receipt_scan_handler.go`): the endpoint
  accepts an uploaded image and the Flutter side is fully wired to call
  it, review the returned fields, and let the user edit before saving —
  but the backend currently returns a fixed placeholder instead of running
  real OCR. The handler's doc comment explains exactly what to swap in
  (Google Cloud Vision, AWS Textract, or a local Tesseract call) and what
  shape the response needs to keep for the client to keep working
  unchanged.
- **"Add loan" / "Add investment" forms**: the list screens have an add
  button wired to a placeholder snackbar. The backend already has
  `POST /api/loans` and `POST /api/investments` ready — only the Flutter
  form UI (a near-copy of `add_entry_screen.dart`) is missing.
- **Recurring income automation**: `income_sources` supports a
  `day_of_month` for recurring entries (salary, etc.), but nothing
  currently auto-generates the monthly `income_entries` row — you'd add a
  small scheduled job (cron, or a Postgres `pg_cron` extension) that
  inserts a `pending` entry on each source's `day_of_month`, which the user
  then marks `received`.

None of these are placeholders that silently do nothing — each one is
either clearly logged as a stub in its own code comment or surfaces a
visible snackbar in the UI, so nothing pretends to work when it doesn't.

---

## API reference

Base URL: `http://localhost:8080` (or wherever you deploy it). All
request/response bodies are JSON.

| Method | Path | Purpose |
|---|---|---|
| GET | `/healthz` | liveness check |
| GET | `/api/dashboard/summary` | current month's aggregated numbers |
| GET | `/api/loans` | list all loans |
| POST | `/api/loans` | create a loan |
| GET | `/api/loans/{id}` | get one loan |
| POST | `/api/loans/{id}/mark-paid` | record this cycle's EMI payment |
| POST | `/api/loans/{id}/foreclose` | close a loan early |
| GET | `/api/loans/{id}/payments` | payment history for a loan |
| GET | `/api/investments` | list all investments |
| POST | `/api/investments` | create an investment |
| GET | `/api/investments/{id}` | get one investment |
| POST | `/api/investments/{id}/mark-paid` | record this month's contribution |
| GET | `/api/investments/{id}/payments` | contribution history |
| GET | `/api/expenses` | list expenses (`?from=YYYY-MM-DD&to=YYYY-MM-DD`) |
| POST | `/api/expenses` | create an expense |
| DELETE | `/api/expenses/{id}` | delete an expense |
| GET | `/api/expenses/categories` | list expense categories |
| POST | `/api/expenses/scan` | upload a receipt image (multipart, field name `receipt`) — stubbed OCR |
| GET | `/api/income/sources` | list income sources |
| POST | `/api/income/sources` | create an income source |
| POST | `/api/income/entries` | log an income payment received |

Example — mark an EMI paid:
```bash
curl -X POST http://localhost:8080/api/loans/<loan-id>/mark-paid \
  -H "Content-Type: application/json" \
  -d '{"note": "paid via UPI"}'
# amount defaults to the loan's emi_amount, payment_date defaults to today
```

---

## Database schema notes

See `database/init/001_schema.sql` for the authoritative definitions.
Summary of the main tables:

- `income_sources` / `income_entries` — a source is either `recurring`
  (fixed amount, fixed day of month) or `adhoc` (logged manually each
  time); entries reference a source and carry their own amount/date/status.
- `loans` / `loan_payments` — a loan tracks `outstanding` and
  `emis_remaining`, both updated atomically by the mark-paid and foreclose
  operations; every payment (EMI or foreclose) gets its own row for full
  history.
- `investments` / `investment_payments` — mirrors the loans shape:
  `total_invested` grows with each contribution, contributions have their
  own history table.
- `expense_categories` / `expenses` — expenses optionally reference a
  category and optionally a `receipt_url` for scanned entries.
- `monthly_summary` — a precomputed table for dashboard performance if you
  ever need it; the current dashboard endpoint aggregates live instead
  (simpler, always correct, and fast enough at personal-finance data
  volumes). `SummaryRepository.RefreshMonthlySummary` is ready to call from
  a background job if you outgrow live aggregation.

All money columns are `NUMERIC(14,2)` — never `FLOAT`/`DOUBLE` — so
rounding errors can't creep into balances over time.

---

## Troubleshooting

- **Backend can't connect to Postgres ("pinging database" error):** check
  `.env` matches what Postgres is actually running with, and that Postgres
  is fully started (via Docker, wait for the healthcheck; standalone, check
  `pg_isready`).
- **Flutter app shows "could not reach the server":** almost always the
  `API_BASE_URL`. Android emulator ≠ localhost — use `10.0.2.2` (the
  default already handles this). Physical device needs your machine's real
  LAN IP, and your machine's firewall must allow inbound on port 8080.
- **`go mod tidy` fails / can't resolve dependencies:** you need network
  access to `proxy.golang.org` (the default Go module proxy). If you're
  behind a restrictive network, set `GOPROXY=direct` or point it at an
  internal proxy.
- **`flutter create .` complains the directory isn't empty:** that's
  expected and fine — it merges platform folders around your existing
  `lib/`/`pubspec.yaml` rather than overwriting them. If it still
  complains, make sure you're running it from inside `frontend/`, not the
  repo root.
