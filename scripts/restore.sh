#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=lib/load-env.sh
source "$SCRIPT_DIR/lib/load-env.sh"

ENV_FILE="${ENV_FILE:-$ROOT/.env}"

if [[ $# -lt 1 || $# -gt 2 ]]; then
    echo "Usage: restore.sh DUMP.sql [target_database]" >&2
    exit 1
fi

DUMP="$1"
TARGET_DB="${2:-desknotes_restore}"

if [[ ! -f "$DUMP" ]]; then
    echo "Dump not found: $DUMP" >&2
    exit 1
fi
if [[ ! "$TARGET_DB" =~ ^[A-Za-z0-9_]+$ ]]; then
    echo "Database name must use only letters, numbers, and underscore." >&2
    exit 1
fi

load_env_file "$ENV_FILE"
require_db_env

if [[ "$TARGET_DB" == "$DB_NAME" ]]; then
    echo "Refusing to restore over the live database ${DB_NAME}. Pass a different database name." >&2
    exit 1
fi

if ! sudo -n mysql -e "SELECT 1" >/dev/null; then
    echo "Could not run sudo mysql. Restore needs an administrator login to create ${TARGET_DB}." >&2
    exit 1
fi

sudo mysql -e "CREATE DATABASE IF NOT EXISTS \`${TARGET_DB}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
sudo mysql "$TARGET_DB" < "$DUMP"

echo "Restored ${DUMP} into ${TARGET_DB}."
echo "Rows now in ${TARGET_DB}.notes:"
sudo mysql --batch --raw -e "SELECT id, title, status FROM \`${TARGET_DB}\`.notes ORDER BY id;"
