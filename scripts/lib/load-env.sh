#!/usr/bin/env bash
# Shared helpers for the desk notes scripts. Source this file; do not execute it.

load_env_file() {
    local file="$1"
    local line key val

    if [[ ! -f "$file" ]]; then
        echo "Missing env file: $file" >&2
        exit 1
    fi

    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%$'\r'}"
        line="${line#"${line%%[![:space:]]*}"}"
        line="${line%"${line##*[![:space:]]}"}"
        [[ -z "$line" || "$line" == \#* ]] && continue
        if [[ "$line" != *=* ]]; then
            echo "Invalid line in $file" >&2
            exit 1
        fi
        key="${line%%=*}"
        val="${line#*=}"
        if [[ ! "$key" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
            echo "Invalid key in $file: $key" >&2
            exit 1
        fi
        printf -v "$key" '%s' "$val"
        export "$key"
    done < "$file"
}

require_db_env() {
    local key
    for key in DB_HOST DB_PORT DB_NAME DB_USER DB_PASSWORD; do
        if [[ -z "${!key:-}" ]]; then
            echo "Missing $key. Set it in the env file." >&2
            exit 1
        fi
    done
    if [[ ! "$DB_PORT" =~ ^[0-9]+$ ]]; then
        echo "DB_PORT must be a number." >&2
        exit 1
    fi
    if [[ ! "$DB_NAME" =~ ^[A-Za-z0-9_]+$ || ! "$DB_USER" =~ ^[A-Za-z0-9_]+$ ]]; then
        echo "DB_NAME and DB_USER must use only letters, numbers, and underscore." >&2
        exit 1
    fi
}

mysql_client_cnf() {
    local path
    path="$(mktemp)"
    chmod 600 "$path"
    {
        printf '[client]\n'
        printf 'host=%s\n' "$DB_HOST"
        printf 'port=%s\n' "$DB_PORT"
        printf 'user=%s\n' "$DB_USER"
        printf 'password=%s\n' "$DB_PASSWORD"
    } > "$path"
    printf '%s\n' "$path"
}
