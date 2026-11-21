<?php
declare(strict_types=1);

require __DIR__ . '/../src/bootstrap.php';
require __DIR__ . '/../src/release.php';

$checks = [
    'release' => DESKNOTES_RELEASE,
    'php' => PHP_VERSION,
    'sapi' => PHP_SAPI,
    'mysqli' => extension_loaded('mysqli') ? 'yes' : 'no',
    'pdo_mysql' => extension_loaded('pdo_mysql') ? 'yes' : 'no',
];

try {
    $db = desknotes_connect();
    $db->query('SELECT 1');
    $db->close();
    $checks['db'] = 'ok';
} catch (Throwable $e) {
    error_log('desknotes health db check failed: ' . $e->getMessage());
    $checks['db'] = 'fail';
}

if ($checks['db'] !== 'ok' || $checks['mysqli'] !== 'yes') {
    http_response_code(500);
}

header('Content-Type: text/html; charset=utf-8');
?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Desk notes health</title>
    <link rel="stylesheet" href="style.css">
</head>
<body>
    <main>
        <header class="top">
            <div>
                <h1>Desk notes health</h1>
                <p class="sub">PHP is running. The database line is the check that matters for the app.</p>
            </div>
            <a href="index.php">Notes</a>
        </header>
        <ul class="checks">
            <?php foreach ($checks as $name => $value): ?>
                <li><?= h($name) ?>: <?= h($value) ?></li>
            <?php endforeach; ?>
        </ul>
    </main>
</body>
</html>
