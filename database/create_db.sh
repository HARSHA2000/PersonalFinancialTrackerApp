#!/usr/bin/env bash
# ============================================================================
# database/create_db.sh
#
# Bare-metal bootstrap: creates the Postgres role + database, then applies
# the schema and seed scripts. Use this the FIRST time you set up Postgres
# locally (not via Docker). After this has run once, use init_db.sh alone
# to re-apply schema/seed against the existing database.
#
# Requires: a running local Postgres server, and a system user that can
# connect as the Postgres superuser (usually `postgres` on Linux, or your
# own macOS user if you installed via Homebrew).
#
# Usage:
#   ./database/create_db.sh
#
# Reads DB_USER / DB_PASSWORD / DB_NAME from .env (falls back to the same
# defaults as the rest of the repo if .env doesn't exist yet).
# ============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"

if [ -f "$ROOT_DIR/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  source "$ROOT_DIR/.env"
  set +a
fi

DB_USER="${DB_USER:-finance_user}"
DB_PASSWORD="${DB_PASSWORD:-finance_pass}"
DB_NAME="${DB_NAME:-finance_tracker}"

# On most Linux installs, the `postgres` OS user maps to the Postgres
# superuser with peer auth — so we run createuser/createdb/psql as that
# user via sudo. On macOS (Homebrew), your own user is usually already a
# superuser, so PG_SUPERUSER_CMD can just be empty.
PG_SUPERUSER_CMD="${PG_SUPERUSER_CMD:-sudo -u postgres}"

echo "Creating role '$DB_USER' (if it doesn't already exist)..."
$PG_SUPERUSER_CMD psql -v ON_ERROR_STOP=1 -tc \
  "SELECT 1 FROM pg_roles WHERE rolname = '$DB_USER'" | grep -q 1 || \
  $PG_SUPERUSER_CMD psql -v ON_ERROR_STOP=1 -c \
  "CREATE USER $DB_USER WITH PASSWORD '$DB_PASSWORD';"

echo "Creating database '$DB_NAME' (if it doesn't already exist)..."
$PG_SUPERUSER_CMD psql -v ON_ERROR_STOP=1 -tc \
  "SELECT 1 FROM pg_database WHERE datname = '$DB_NAME'" | grep -q 1 || \
  $PG_SUPERUSER_CMD psql -v ON_ERROR_STOP=1 -c \
  "CREATE DATABASE $DB_NAME OWNER $DB_USER;"

echo "Granting privileges..."
$PG_SUPERUSER_CMD psql -v ON_ERROR_STOP=1 -c \
  "GRANT ALL PRIVILEGES ON DATABASE $DB_NAME TO $DB_USER;"

echo ""
echo "Role and database ready. Applying schema and seed data..."
"$SCRIPT_DIR/init_db.sh"

echo ""
echo "Done. Database '$DB_NAME' is fully set up and ready for the backend to connect."
