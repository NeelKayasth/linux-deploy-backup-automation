<?php
declare(strict_types=1);

function load_env_file(string $path): void
{
    $lines = file($path, FILE_IGNORE_NEW_LINES);
    if ($lines === false) {
        throw new RuntimeException('Could not read ' . $path);
    }

    foreach ($lines as $line) {
        $line = trim($line);
        if ($line === '' || str_starts_with($line, '#')) {
            continue;
        }

        $eq = strpos($line, '=');
        if ($eq === false) {
            throw new RuntimeException('Invalid line in ' . $path);
        }

        $key = trim(substr($line, 0, $eq));
        $value = trim(substr($line, $eq + 1));
        $value = rtrim($value, "\r");
        if ($key === '' || preg_match('/^[A-Z0-9_]+$/', $key) !== 1) {
            throw new RuntimeException('Invalid key in ' . $path);
        }

        putenv($key . '=' . $value);
        $_ENV[$key] = $value;
    }
}

function desknotes_load_config(): void
{
    static $loaded = false;
    if ($loaded) {
        return;
    }
    $loaded = true;

    $candidates = [
        dirname(__DIR__) . '/.env',
        dirname(__DIR__, 2) . '/.env',
    ];

    foreach ($candidates as $candidate) {
        if (is_readable($candidate)) {
            load_env_file($candidate);
            return;
        }
    }
}

function env_string(string $key): string
{
    desknotes_load_config();
    $value = getenv($key);
    if ($value === false || $value === '') {
        throw new RuntimeException('Missing required setting: ' . $key);
    }
    return $value;
}

function desknotes_connect(): mysqli
{
    mysqli_report(MYSQLI_REPORT_ERROR | MYSQLI_REPORT_STRICT);

    $db = new mysqli(
        env_string('DB_HOST'),
        env_string('DB_USER'),
        env_string('DB_PASSWORD'),
        env_string('DB_NAME'),
        (int) env_string('DB_PORT')
    );
    $db->set_charset('utf8mb4');

    return $db;
}

function h(string $value): string
{
    return htmlspecialchars($value, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
}
