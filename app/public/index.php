<?php
declare(strict_types=1);

require __DIR__ . '/../src/bootstrap.php';
require __DIR__ . '/../src/notes.php';
require __DIR__ . '/../src/release.php';

function render_page(?string $error, ?string $notice, array $notes, bool $dbDown): void
{
    header('Content-Type: text/html; charset=utf-8');
    $noticeText = match ($notice) {
        'created' => 'Note added.',
        'updated' => 'Note updated.',
        default => null,
    };
    ?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Desk notes</title>
    <link rel="stylesheet" href="style.css">
</head>
<body>
    <main>
        <header class="top">
            <div>
                <h1>Desk notes</h1>
                <p class="sub">Internal board for SSB Digital. Release <?= h(DESKNOTES_RELEASE) ?>.</p>
            </div>
            <a href="health.php">Health</a>
        </header>

        <?php if ($noticeText !== null): ?>
            <p class="banner ok"><?= h($noticeText) ?></p>
        <?php endif; ?>
        <?php if ($error !== null): ?>
            <p class="banner bad"><?= h($error) ?></p>
        <?php endif; ?>

        <?php if ($dbDown): ?>
            <p>The notes list is unavailable until the database connection works.</p>
        <?php else: ?>
            <section>
                <h2>Add a note</h2>
                <form method="post" action="index.php">
                    <input type="hidden" name="action" value="create">
                    <label>Title
                        <input type="text" name="title" maxlength="120" required>
                    </label>
                    <label>Body
                        <textarea name="body" rows="3" maxlength="4000" required></textarea>
                    </label>
                    <button type="submit">Add note</button>
                </form>
            </section>

            <section>
                <h2>Notes</h2>
                <?php if ($notes === []): ?>
                    <p>No notes yet. Import <code>database/sample-data.sql</code> or add one above.</p>
                <?php else: ?>
                    <table>
                        <thead>
                            <tr>
                                <th>ID</th>
                                <th>Title</th>
                                <th>Updated</th>
                                <th>Edit</th>
                            </tr>
                        </thead>
                        <tbody>
                            <?php foreach ($notes as $note): ?>
                                <tr>
                                    <td><?= h((string) $note['id']) ?></td>
                                    <td><?= h((string) $note['title']) ?></td>
                                    <td><?= h((string) $note['updated_at']) ?></td>
                                    <td>
                                        <form method="post" action="index.php" class="inline">
                                            <input type="hidden" name="action" value="update">
                                            <input type="hidden" name="id" value="<?= h((string) $note['id']) ?>">
                                            <textarea name="body" rows="3" maxlength="4000" required><?= h((string) $note['body']) ?></textarea>
                                            <label class="status">
                                                <span>Status</span>
                                                <select name="status">
                                                    <option value="open"<?= $note['status'] === 'open' ? ' selected' : '' ?>>open</option>
                                                    <option value="done"<?= $note['status'] === 'done' ? ' selected' : '' ?>>done</option>
                                                </select>
                                            </label>
                                            <button type="submit">Save</button>
                                        </form>
                                    </td>
                                </tr>
                            <?php endforeach; ?>
                        </tbody>
                    </table>
                <?php endif; ?>
            </section>
        <?php endif; ?>
    </main>
</body>
</html>
    <?php
}

$error = null;
$notice = isset($_GET['notice']) ? (string) $_GET['notice'] : null;
$notes = [];

try {
    $db = desknotes_connect();
} catch (Throwable $e) {
    error_log('desknotes connection failed: ' . $e->getMessage());
    http_response_code(500);
    render_page('Could not connect to the database. Check the Apache error log and .env.', null, [], true);
    exit;
}

if (($_SERVER['REQUEST_METHOD'] ?? 'GET') === 'POST') {
    try {
        $action = (string) ($_POST['action'] ?? '');
        if ($action === 'create') {
            notes_create($db, (string) ($_POST['title'] ?? ''), (string) ($_POST['body'] ?? ''));
            header('Location: index.php?notice=created');
            exit;
        }
        if ($action === 'update') {
            notes_update(
                $db,
                (int) ($_POST['id'] ?? 0),
                (string) ($_POST['body'] ?? ''),
                (string) ($_POST['status'] ?? '')
            );
            header('Location: index.php?notice=updated');
            exit;
        }
        $error = 'Unknown action.';
    } catch (InvalidArgumentException $e) {
        $error = $e->getMessage();
    } catch (Throwable $e) {
        error_log('desknotes write failed: ' . $e->getMessage());
        $error = 'Could not save the note. Check the Apache error log.';
    }
}

try {
    $notes = notes_list($db);
} catch (Throwable $e) {
    error_log('desknotes read failed: ' . $e->getMessage());
    http_response_code(500);
    render_page('Could not read notes from the database.', null, [], true);
    exit;
}

render_page($error, $notice, $notes, false);
