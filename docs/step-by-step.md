# Desk notes, one step at a time

These pictures are from the Ubuntu 24.04.5 host where Apache, PHP, and MariaDB are already running. Each one is a capture of that host: a terminal after the command, or the page Apache actually returned. The password hash in the grants listing is replaced with `[redacted]`. Nothing else in the shots is altered.

The longer command transcripts sit in `docs/evidence/`. The incident write-up is `docs/incident-note.md`.

## Services

PHP 8.3.6, Apache 2.4.58, and MariaDB 10.11.14. Apache listens on 127.0.0.1:80 and MariaDB on 127.0.0.1:3306. A HEAD request to `/health.php` returns HTTP 200. `apachectl -S` shows the desknotes virtual host from `scripts/apache/desknotes.conf`, with the error log at `/var/log/apache2/error.log` and the vhost log at `/var/log/apache2/desknotes-error.log`.

![PHP, Apache, and MariaDB versions, the listening ports, and the desknotes vhost](../screenshots/services.png)

On a normal Ubuntu machine you would start the pair with `systemctl`. This container has no systemd, so Apache was started with `apachectl` and MariaDB with `mysqld_safe`. The stop and start transcript is `docs/evidence/service-control.txt`.

## Health page

`http://127.0.0.1/health.php` is the check I use before anything else. Release 1.0.1, PHP 8.3.6, SAPI `apache2handler`, `mysqli` and `pdo_mysql` loaded, and `db: ok`.

![Health page with db: ok](../screenshots/health.png)

## Notes page

`http://127.0.0.1/index.php` lists the `notes` table. The form at the top inserts a row. Each existing row posts an update of the body and the status. The fourth row, "Lobby plant needs water", was added through that form. The printer note and the holiday banner are marked done.

![Desk notes list with the add form and the four rows](../screenshots/notes.png)

## Database user

The PHP app connects as `desknotes_app`, not as the MariaDB root account. The account exists for `127.0.0.1` and for `localhost`. Both grants are `SELECT`, `INSERT`, `UPDATE`, and `DELETE` on `desknotes`. `SHOW GRANTS` also prints the password hash, so the shot below has that hash replaced with `[redacted]`.

![desknotes_app hosts and grants, password hash redacted](../screenshots/db-user.png)

`scripts/setup-db.sh` is what creates that user from the password in `.env`.

## Import in phpMyAdmin

phpMyAdmin 5.2.2 is on this host at `/phpmyadmin`. The login screen is the cookie form. I signed in as `desknotes_app` and imported `database/sample-data.sql` from the server upload directory.

![phpMyAdmin login form](../screenshots/phpmyadmin-login.png)

The green banner reads "Import has been successfully finished, 1 query executed. (sample-data.sql)". The statement on the page is the `INSERT` from that file.

![phpMyAdmin import result for sample-data.sql](../screenshots/phpmyadmin-import.png)

After the app had added the fourth note, the table view showed all four rows.

![phpMyAdmin browse of the notes table, four rows](../screenshots/phpmyadmin-notes.png)

## Export in phpMyAdmin

From the same login I opened Export, chose to view the SQL on the page, and submitted. The result is a phpMyAdmin 5.2.2 dump of database `desknotes` on 127.0.0.1:3306, including `CREATE TABLE notes`. A copy of an earlier download is `docs/evidence/phpmyadmin-desknotes.sql`.

![phpMyAdmin SQL export of desknotes](../screenshots/phpmyadmin-export.png)

The app user cannot `DROP` or `CREATE`. Importing `sample-data.sql` works because it is one `INSERT`. A full dump is loaded with `scripts/restore.sh`, which uses the admin login.

## Rsync dry-run

`scripts/deploy.sh --dry-run` checks `.env` and runs `php -l`, then runs rsync with `--dry-run`. Excludes are `.git/`, `.env`, `logs/`, `backups/`, and `*.log`.

With the tree already deployed, the first dry-run names no files. I appended a blank line to `app/src/release.php` and ran it again. The only transfer line was `src/release.php`. I put that file back afterwards, so the checkout matches the deployed copy.

![rsync dry-run with no changes, then a dry-run of one file](../screenshots/rsync-dry-run.png)

The first full copy, when the target was empty, is `docs/evidence/rsync-dry-run-1.txt`.

## Backup and restore

`scripts/backup.sh` writes a mysqldump and a tar of `app/`. The names include a nanosecond stamp. Retention deletes files older than 7 days. `scripts/restore.sh` loaded that dump into `desknotes_restore` and printed the four notes, including "Lobby plant needs water".

![backup.sh output and the rows restored into desknotes_restore](../screenshots/backup-restore.png)

The dump does not contain the database password. The tar does not contain `.env`. Both land under `backups/`, which git ignores. A sample dump is `docs/evidence/mysqldump-desknotes.sql`.

## Permissions

After deploy, directories are mode 750 and files are mode 640, owner `ubuntu`, group `www-data`. `.env` is 640 as well. `find /var/www/desknotes -perm -0002` printed nothing, so the tree is not world-writable. Apache runs as `www-data` and can read the files through the group.

![Modes and owners under /var/www/desknotes](../screenshots/permissions.png)

## Wrong password

I pointed the deployed `.env` at a password `desknotes_app` does not have. `/health.php` still loaded PHP and reported `db: fail`.

![Health page while the database password was wrong](../screenshots/incident-health.png)

`curl` got HTTP 500. The vhost error log said `Access denied for user 'desknotes_app'@'localhost' (using password: YES)`. MariaDB was still listening. I copied the checkout `.env` back, set mode 640, and the next request returned HTTP 200 with `db: ok`.

![HTTP 500, the Apache error log, and HTTP 200 after the password file was restored](../screenshots/incident.png)

`deploy.sh` leaves an existing target `.env` in place, so a later rsync does not copy a bad password back over a good one. The short write-up is `docs/incident-note.md`.

## Where this ran

These shots are from the Ubuntu 24.04.5 host that is serving the app on 127.0.0.1. They are not from an EC2 instance. `aws sts get-caller-identity` still has no credentials, and the CLI sign-in window on this desktop is waiting for the account login. No instance was launched.
