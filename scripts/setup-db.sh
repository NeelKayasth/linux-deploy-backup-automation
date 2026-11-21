#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=lib/load-env.sh
source "$SCRIPT_DIR/lib/load-env.sh"

ENV_FILE="${ENV_FILE:-$ROOT/.env}"
SCHEMA="$ROOT/database/schema.sql"

load_env_file "$ENV_FILE"
require_db_env

if [[ ! -f "$SCHEMA" ]]; then
    echo "Missing schema: $SCHEMA" >&2
    exit 1
fi

if [[ "$DB_PASSWORD" == *\'* || "$DB_PASSWORD" == *$'\n'* ]]; then
    echo "DB_PASSWORD cannot contain a single quote or a newline." >&2
    exit 1
fi

if ! sudo -n mysql -e "SELECT 1" >/dev/null; then
    echo "Could not run sudo mysql. On Ubuntu this needs root's unix_socket login." >&2
    exit 1
fi

sudo mysql <<SQL
CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASSWORD}';
CREATE USER IF NOT EXISTS '${DB_USER}'@'127.0.0.1' IDENTIFIED BY '${DB_PASSWORD}';
ALTER USER '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASSWORD}';
ALTER USER '${DB_USER}'@'127.0.0.1' IDENTIFIED BY '${DB_PASSWORD}';
GRANT SELECT, INSERT, UPDATE, DELETE ON \`${DB_NAME}\`.* TO '${DB_USER}'@'localhost';
GRANT SELECT, INSERT, UPDATE, DELETE ON \`${DB_NAME}\`.* TO '${DB_USER}'@'127.0.0.1';
FLUSH PRIVILEGES;
SQL

sudo mysql "$DB_NAME" < "$SCHEMA"
echo "Database ${DB_NAME} and user ${DB_USER} are ready."
echo "Import database/sample-data.sql next, either in phpMyAdmin or with:"
echo "  mysql --protocol=tcp -h ${DB_HOST} -P ${DB_PORT} -u ${DB_USER} -p ${DB_NAME} < database/sample-data.sql"
