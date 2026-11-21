#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=lib/load-env.sh
source "$SCRIPT_DIR/lib/load-env.sh"

ENV_FILE="${ENV_FILE:-$ROOT/.env}"
BACKUP_DIR="${BACKUP_DIR:-$ROOT/backups}"
APP_DIR="${APP_DIR:-$ROOT/app}"
RETENTION_DAYS="${RETENTION_DAYS:-7}"

load_env_file "$ENV_FILE"
require_db_env

if [[ ! "$RETENTION_DAYS" =~ ^[0-9]+$ ]]; then
    echo "RETENTION_DAYS must be a number." >&2
    exit 1
fi
if [[ ! -d "$APP_DIR" ]]; then
    echo "Application directory not found: $APP_DIR" >&2
    exit 1
fi

DUMP_BIN=""
if command -v mysqldump >/dev/null 2>&1; then
    DUMP_BIN="$(command -v mysqldump)"
elif command -v mariadb-dump >/dev/null 2>&1; then
    DUMP_BIN="$(command -v mariadb-dump)"
else
    echo "mysqldump is not installed." >&2
    exit 1
fi

mkdir -p "$BACKUP_DIR/db" "$BACKUP_DIR/files"
chmod 700 "$BACKUP_DIR" "$BACKUP_DIR/db" "$BACKUP_DIR/files"

stamp="$(date +%Y%m%d-%H%M%S-%N)"
db_out="$BACKUP_DIR/db/${DB_NAME}-${stamp}.sql"
file_out="$BACKUP_DIR/files/app-${stamp}.tar.gz"
cnf="$(mysql_client_cnf)"
trap 'rm -f "$cnf"' EXIT

"$DUMP_BIN" --defaults-extra-file="$cnf" --single-transaction --skip-lock-tables "$DB_NAME" > "$db_out"
chmod 600 "$db_out"

app_parent="$(cd "$(dirname "$APP_DIR")" && pwd)"
app_base="$(basename "$APP_DIR")"
tar \
    --exclude '.git' \
    --exclude '.env' \
    --exclude 'logs' \
    --exclude 'backups' \
    --exclude '*.log' \
    -czf "$file_out" \
    -C "$app_parent" \
    "$app_base"
chmod 600 "$file_out"

if [[ "$RETENTION_DAYS" -gt 0 ]]; then
    find "$BACKUP_DIR/db" -type f -name '*.sql' -mtime "+${RETENTION_DAYS}" -print -delete
    find "$BACKUP_DIR/files" -type f -name '*.tar.gz' -mtime "+${RETENTION_DAYS}" -print -delete
fi

echo "Database backup: $db_out"
echo "File backup: $file_out"
echo "Retention: delete backups older than ${RETENTION_DAYS} days."
