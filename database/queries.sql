-- Four queries against desknotes.notes, and what each one does.
-- Run them after database/sample-data.sql has been imported.
-- The last statement removes the row the first three created, so the
-- sample notes are left as they were.

-- SELECT reads rows. It does not change the table.
-- This is the same list the PHP page shows, without the body text.
SELECT id, title, status
FROM notes
ORDER BY id;

-- INSERT adds one row. The new note starts out open.
INSERT INTO notes (title, body, status)
VALUES (
    'SQL exercise row',
    'Temporary note created while demonstrating INSERT. The DELETE below removes it.',
    'open'
);

-- UPDATE changes existing rows that match the WHERE clause.
-- Here it marks only the exercise row as done.
UPDATE notes
SET status = 'done'
WHERE title = 'SQL exercise row';

-- DELETE removes rows that match the WHERE clause.
-- Limiting it to the exercise title leaves the sample notes in place.
DELETE FROM notes
WHERE title = 'SQL exercise row';
