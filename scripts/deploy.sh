#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=lib/load-env.sh
source "$SCRIPT_DIR/lib/load-env.sh"

SOURCE="${APP_SOURCE:-$ROOT/app}"
TARGET="${APP_TARGET:-/var/www/desknotes}"
ENV_FILE="${ENV_FILE:-$ROOT/.env}"
DRY_RUN=0

usage() {
    cat <<'EOF'
Usage: deploy.sh [--dry-run] [--source DIR] [--target DIR]

Checks the app folders, PHP syntax, and .env, then rsyncs the app.
The transfer excludes .git, .env, logs, and backups. On a real deploy,
.env is copied separately, and only when the target does not already
have one, with mode 640.
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run) DRY_RUN=1; shift ;;
        --source)
            [[ $# -ge 2 ]] || { echo "Missing value for --source" >&2; exit 1; }
            SOURCE="$2"; shift 2 ;;
        --target)
            [[ $# -ge 2 ]] || { echo "Missing value for --target" >&2; exit 1; }
            TARGET="$2"; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown argument: $1" >&2; usage >&2; exit 1 ;;
    esac
done

if ! command -v rsync >/dev/null 2>&1; then
    echo "rsync is not installed." >&2
    exit 1
fi
if ! command -v php >/dev/null 2>&1; then
    echo "php is not installed." >&2
    exit 1
fi

if [[ ! -d "$SOURCE" ]]; then
    echo "Source directory not found: $SOURCE" >&2
    exit 1
fi
SOURCE="$(cd "$SOURCE" && pwd)"

if [[ ! -d "$SOURCE/public" || ! -d "$SOURCE/src" ]]; then
    echo "Source is missing public/ or src/: $SOURCE" >&2
    exit 1
fi

for required in \
    "$SOURCE/public/index.php" \
    "$SOURCE/public/health.php" \
    "$SOURCE/src/bootstrap.php" \
    "$SOURCE/src/notes.php" \
    "$SOURCE/src/release.php"
do
    if [[ ! -f "$required" ]]; then
        echo "Missing required file: $required" >&2
        exit 1
    fi
done

if [[ ! -f "$ROOT/.env.example" ]]; then
    echo "Missing $ROOT/.env.example" >&2
    exit 1
fi
if [[ ! -f "$ENV_FILE" ]]; then
    echo "Missing $ENV_FILE. Copy .env.example to .env and set the DB_* values before deploying." >&2
    exit 1
fi

load_env_file "$ENV_FILE"
require_db_env

if [[ "$TARGET" != /* ]]; then
    echo "Target must be an absolute path: $TARGET" >&2
    exit 1
fi
case "$TARGET" in
    /|/usr|/usr/*|/etc|/etc/*|/var|/var/www|/home|/root|/bin|/sbin)
        echo "Refusing to deploy onto $TARGET" >&2
        exit 1
        ;;
esac
if [[ "$TARGET" == "$SOURCE" || "$TARGET" == "$SOURCE"/* ]]; then
    echo "Target must not be inside the source directory." >&2
    exit 1
fi

while IFS= read -r -d '' file; do
    php -l "$file" >/dev/null
done < <(find "$SOURCE" -name '*.php' -print0)

parent="$(dirname "$TARGET")"
if [[ ! -d "$parent" ]]; then
    echo "Target parent does not exist: $parent" >&2
    exit 1
fi

RSYNC=(
    rsync -rlt --delete --itemize-changes
    --chmod=D750,F640
    --exclude '.git/'
    --exclude '.env'
    --exclude 'logs/'
    --exclude 'backups/'
    --exclude '*.log'
)

if [[ "$DRY_RUN" -eq 1 ]]; then
    mkdir -p "$TARGET"
    echo "Dry run: $SOURCE/ -> $TARGET/"
    "${RSYNC[@]}" --dry-run "$SOURCE/" "$TARGET/"
    exit 0
fi

if [[ ! -w "$parent" && ! -w "$TARGET" ]]; then
    echo "No write access to $TARGET. Re-run with sudo if the target is under /var/www." >&2
    exit 1
fi

mkdir -p "$TARGET"
echo "Deploying $SOURCE/ -> $TARGET/"
"${RSYNC[@]}" "$SOURCE/" "$TARGET/"

if [[ ! -f "$TARGET/.env" ]]; then
    install -m 640 "$ENV_FILE" "$TARGET/.env"
    echo "Installed $TARGET/.env with mode 640."
else
    echo "Left existing $TARGET/.env in place."
fi

if [[ "$(id -u)" -eq 0 ]] && id www-data >/dev/null 2>&1; then
    owner="${SUDO_USER:-root}"
    chown -R "${owner}:www-data" "$TARGET"
fi

find "$TARGET" -type d -exec chmod 750 {} +
find "$TARGET" -type f ! -name '.env' -exec chmod 640 {} +
chmod 640 "$TARGET/.env"

echo "Deploy finished: $TARGET"
