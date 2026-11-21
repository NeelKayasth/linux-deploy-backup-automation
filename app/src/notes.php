<?php
declare(strict_types=1);

function notes_list(mysqli $db): array
{
    $result = $db->query(
        'SELECT id, title, body, status, updated_at FROM notes ORDER BY id'
    );
    $rows = $result->fetch_all(MYSQLI_ASSOC);
    $result->free();

    return $rows;
}

function notes_normalize_title(string $title): string
{
    $title = trim($title);
    if ($title === '') {
        throw new InvalidArgumentException('Title is required.');
    }
    if (mb_strlen($title) > 120) {
        throw new InvalidArgumentException('Title must be 120 characters or fewer.');
    }

    return $title;
}

function notes_normalize_body(string $body): string
{
    $body = trim($body);
    if ($body === '') {
        throw new InvalidArgumentException('Body is required.');
    }
    if (mb_strlen($body) > 4000) {
        throw new InvalidArgumentException('Body must be 4000 characters or fewer.');
    }

    return $body;
}

function notes_normalize_status(string $status): string
{
    if ($status !== 'open' && $status !== 'done') {
        throw new InvalidArgumentException('Status must be open or done.');
    }

    return $status;
}

function notes_create(mysqli $db, string $title, string $body): void
{
    $title = notes_normalize_title($title);
    $body = notes_normalize_body($body);
    $status = 'open';

    $stmt = $db->prepare('INSERT INTO notes (title, body, status) VALUES (?, ?, ?)');
    $stmt->bind_param('sss', $title, $body, $status);
    $stmt->execute();
    $stmt->close();
}

function notes_update(mysqli $db, int $id, string $body, string $status): void
{
    if ($id < 1) {
        throw new InvalidArgumentException('Missing note id.');
    }

    $body = notes_normalize_body($body);
    $status = notes_normalize_status($status);

    $stmt = $db->prepare('UPDATE notes SET body = ?, status = ? WHERE id = ?');
    $stmt->bind_param('ssi', $body, $status, $id);
    $stmt->execute();
    $changed = $stmt->affected_rows;
    $stmt->close();

    if ($changed > 0) {
        return;
    }

    $check = $db->prepare('SELECT id FROM notes WHERE id = ?');
    $check->bind_param('i', $id);
    $check->execute();
    $found = $check->get_result()->fetch_row();
    $check->close();

    if ($found === null) {
        throw new InvalidArgumentException('That note does not exist.');
    }
}
