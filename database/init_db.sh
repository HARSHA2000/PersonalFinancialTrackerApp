#!/usr/bin/env bash
# ============================================================================
# database/init_db.sh
#
# Applies the schema and seed scripts to a running Postgres instance.
# Docker Compose already does this automatically on first container start
# (via docker-entrypoint-initdb.d), so you normally do NOT need this script.
#
# Use this when:
#   - You're running Postgres yourself (not via the provided docker-compose.yml)
#   - You want to re-apply the schema/seed against an already-running container
#     (e.g. after wiping tables, or on a fresh DB that wasn't auto-initialized)
#
# Usage:
#   ./database/init_db.sh
#
# Reads connection settings from the same .env file the backend uses.
# ============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"

# Load .env if present
if [ -f "$ROOT_DIR/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  source "$ROOT_DIR/.env"
  set +a
fi

DB_HOST="${DB_HOST:-localhost}"
DB_PORT="${DB_PORT:-5432}"
DB_USER="${DB_USER:-finance_user}"
DB_PASSWORD="${DB_PASSWORD:-finance_pass}"
DB_NAME="${DB_NAME:-finance_tracker}"

export PGPASSWORD="$DB_PASSWORD"

echo "Applying schema to $DB_NAME on $DB_HOST:$DB_PORT as $DB_USER..."

for f in "$SCRIPT_DIR"/init/*.sql; do
  echo "  -> running $(basename "$f")"
  psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" -v ON_ERROR_STOP=1 -f "$f"
done

echo "Done. Schema and seed data applied."
