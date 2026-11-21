-- Sample notes for a phpMyAdmin import (or the mysql client).
-- Safe to import again: the same ids are updated in place.
-- No passwords and no CREATE USER in this file.

INSERT INTO notes (id, title, body, status) VALUES
    (1, 'Renew the intranet TLS certificate', 'The office intranet certificate expires on Friday. Open a request with the hosting panel and paste the new chain into the Apache vhost.', 'open'),
    (2, 'Reception printer jam on tray 2', 'The printer on the front desk jams when someone prints double-sided. The tray 2 rollers look worn.', 'open'),
    (3, 'Holiday banner still says last year', 'The banner on the staff home page still mentions the 2025 shutdown dates. Swap in the 2026 dates.', 'done')
ON DUPLICATE KEY UPDATE
    title = VALUES(title),
    body = VALUES(body),
    status = VALUES(status);
