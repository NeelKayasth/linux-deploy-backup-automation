#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=lib/load-env.sh
source "$SCRIPT_DIR/lib/load-env.sh"

ENV_FILE="${ENV_FILE:-$ROOT/.env}"
URL="${HEALTH_URL:-http://127.0.0.1/health.php}"

load_env_file "$ENV_FILE"
require_db_env

if ! command -v mysql >/dev/null 2>&1; then
    echo "mysql client is not installed." >&2
    exit 1
fi
if ! command -v curl >/dev/null 2>&1; then
    echo "curl is not installed." >&2
    exit 1
fi

cnf="$(mysql_client_cnf)"
body="$(mktemp)"
trap 'rm -f "$cnf" "$body"' EXIT

echo "Checking MySQL as ${DB_USER} on ${DB_HOST}:${DB_PORT}..."
if ! mysql --defaults-extra-file="$cnf" --batch -e "SELECT 1" "$DB_NAME" >/dev/null; then
    echo "MySQL check failed." >&2
    exit 1
fi
echo "MySQL ok."

echo "Checking ${URL}..."
code="$(curl -sS --max-time 10 -o "$body" -w '%{http_code}' "$URL" || true)"
echo "HTTP ${code}"
cat "$body"
echo
if [[ "$code" != "200" ]] || ! grep -q 'db: ok' "$body"; then
    echo "Health check failed." >&2
    exit 1
fi
echo "Health check passed."
