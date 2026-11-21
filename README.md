# Desk notes

Small internal notes board for the SSB Digital junior DevOps / web operations take-home. It lists rows from MySQL and can add a note or update the body and status. The stack is Apache, PHP, and MariaDB. phpMyAdmin is used for the import and export.

Database settings live in `.env`. That file is gitignored. `.env.example` has the keys and a placeholder password.

`docs/step-by-step.md` is the same setup in picture order: services, the notes page, the database user, phpMyAdmin import and export, the rsync dry-run, backup and restore, permissions, and the wrong-password incident.

## Environment

Tested on Ubuntu 24.04.5 with Apache 2.4.58, PHP 8.3.6 (`apache2handler`), MariaDB 10.11.14, rsync 3.2.7, and phpMyAdmin 5.2.2.

This container does not run systemd. `/usr/sbin/policy-rc.d` exits 101, so package installs do not start services. The commands below give `systemctl` for a normal Ubuntu host, then the `apachectl` and `mysqld_safe` commands used here.

On this machine Apache listens on `127.0.0.1:80` only, so phpMyAdmin is not on a public interface. The vhost file in the repo is `<VirtualHost *:80>`, which is what you want on a private VM. MariaDB listens on `127.0.0.1:3306`.

## Layout

| Path | What it is |
| --- | --- |
| `app/public/` | Document root. `index.php` and `health.php`. |
| `app/src/` | Config loader, queries, release string. |
| `database/schema.sql` | `notes` table. No accounts and no passwords. |
| `database/sample-data.sql` | Three sample notes for phpMyAdmin import. |
| `database/queries.sql` | `SELECT`, `INSERT`, `UPDATE`, `DELETE`, with comments. |
| `scripts/deploy.sh` | Checks, then rsync. |
| `scripts/backup.sh` | mysqldump and a tar of `app/`. |
| `scripts/restore.sh` | Loads a dump into another database and prints the rows. |
| `scripts/setup-db.sh` | Creates the database and `desknotes_app`. |
| `scripts/health-check.sh` | MySQL ping plus the health page. Exits non-zero on failure. |
| `scripts/apache/` | Virtual host and the phpMyAdmin alias. |
| `scripts/cron/desknotes-backup.cron` | Daily backup example, 7-day retention is inside `backup.sh`. |
| `docs/incident-note.md` | Wrong-password incident. |
| `docs/evidence/` | Command output from this run. |
| `screenshots/` | Health page, notes list, phpMyAdmin login, notes table. |

## Prerequisites

Apache 2.4, MariaDB 10.11 or MySQL 8, PHP 8.3 with `mysqli`, `pdo_mysql`, and `mbstring`, plus `rsync` and `curl`. phpMyAdmin 5.2.x if you want the import and export screens. Root access for the database admin login and for `/var/www`.

```bash
sudo apt-get update
sudo apt-get install -y apache2 mariadb-server php php-mysql php-mbstring php-xml php-zip libapache2-mod-php rsync curl
```

## Install phpMyAdmin

The package is not in this repo. This machine uses the 5.2.2 all-languages tarball.

```bash
curl -fsSL -o /tmp/phpMyAdmin-5.2.2-all-languages.tar.gz \
  https://files.phpmyadmin.net/phpMyAdmin/5.2.2/phpMyAdmin-5.2.2-all-languages.tar.gz
sudo tar -xzf /tmp/phpMyAdmin-5.2.2-all-languages.tar.gz -C /usr/share
sudo rm -rf /usr/share/phpmyadmin
sudo mv /usr/share/phpMyAdmin-5.2.2-all-languages /usr/share/phpmyadmin
sudo mkdir -p /var/lib/phpmyadmin/tmp /var/lib/phpmyadmin/upload /var/lib/phpmyadmin/save
sudo chown -R www-data:www-data /var/lib/phpmyadmin
sudo chmod 750 /var/lib/phpmyadmin /var/lib/phpmyadmin/tmp /var/lib/phpmyadmin/upload /var/lib/phpmyadmin/save
```

Write `/usr/share/phpmyadmin/config.inc.php` owned by `root:www-data`, mode 640. Set `blowfish_secret` to a random 32-character string. Auth type is `cookie`, host `127.0.0.1`, port `3306`, `AllowNoPassword` false. Point `TempDir`, `UploadDir`, and `SaveDir` at the directories above. Do not commit that file.

## Virtual host

```bash
sudo cp scripts/apache/desknotes.conf /etc/apache2/sites-available/desknotes.conf
sudo cp scripts/apache/phpmyadmin.conf /etc/apache2/conf-available/phpmyadmin.conf
echo 'ServerName localhost' | sudo tee /etc/apache2/conf-available/servername.conf
sudo a2dissite 000-default
sudo a2ensite desknotes
sudo a2enconf phpmyadmin servername
sudo apachectl configtest
```

`desknotes.conf` sets the document root to `/var/www/desknotes/public`, turns indexes off, turns `display_errors` off, and turns `log_errors` on. `ServerAlias localhost` answers on `http://127.0.0.1/`. The error log is `/var/log/apache2/desknotes-error.log`. The access log is `/var/log/apache2/desknotes-access.log`.

Deploy the app once, below, before reloading Apache. Until `public/` exists, `apachectl configtest` warns that the document root is missing. The warning goes away after the first deploy.

## Start and stop

Normal Ubuntu host:

```bash
sudo systemctl enable --now apache2 mariadb
sudo systemctl stop apache2
sudo systemctl start apache2
sudo systemctl stop mariadb
sudo systemctl start mariadb
```

This container:

```bash
sudo apachectl start
sudo apachectl stop
sudo mkdir -p /run/mysqld
sudo chown mysql:mysql /run/mysqld
sudo mysqld_safe --datadir=/var/lib/mysql --user=mysql &
sudo mysqladmin --socket=/run/mysqld/mysqld.sock shutdown
```

`docs/evidence/service-control.txt` is a stop and a start of both. After Apache stopped, curl to port 80 failed. After MariaDB stopped, nothing listened on 3306. Both came back, and `/health.php` returned HTTP 200.

## Ports and logs

```bash
ss -lnt | awk 'NR==1 || /:80|:3306/'
sudo apachectl -S
```

| Service | Port on this machine | Log |
| --- | --- | --- |
| Apache | 127.0.0.1:80 | `/var/log/apache2/desknotes-error.log`, `/var/log/apache2/desknotes-access.log`, and `/var/log/apache2/error.log` |
| PHP | served by Apache | `display_errors = Off` and `log_errors = On` in `/etc/php/8.3/apache2/php.ini`. PHP notices from this app are written to the vhost error log. |
| MariaDB | 127.0.0.1:3306, socket `/run/mysqld/mysqld.sock` | On a normal package install, `/var/log/mysql/error.log`. Here `mysqld_safe` logs to syslog and `log_error` is empty. `/var/log/syslog` is not present. The client error and the Apache log were enough for the incident. |

`docs/evidence/log-locations.txt` has `apachectl -S`, the log directory listing, and `SHOW VARIABLES` for `log_error`, `bind_address`, `port`, and `socket`.

## Application setup

```bash
cp .env.example .env
chmod 600 .env
```

Edit `.env`. No quotes around the values.

```
DB_HOST=127.0.0.1
DB_PORT=3306
DB_NAME=desknotes
DB_USER=desknotes_app
DB_PASSWORD=choose-a-password
```

`127.0.0.1` makes PHP open a TCP connection, so the process shows up on port 3306. `setup-db.sh` creates the account for both `localhost` and `127.0.0.1`.

```bash
./scripts/setup-db.sh
```

That needs `sudo mysql` (Ubuntu's root unix-socket login). It creates the database, creates `desknotes_app`, grants `SELECT, INSERT, UPDATE, DELETE` on `desknotes.*`, and applies `database/schema.sql`. It does not grant `CREATE`, `DROP`, or global rights, and it does not use the MariaDB root account from PHP.

Open the app after deploy:

- `http://127.0.0.1/health.php` should show the PHP version and `db: ok`.
- `http://127.0.0.1/index.php` lists notes and has the add form. Each row can save a new body and status.

`screenshots/health.png` and `screenshots/notes.png` are from this run. Release `1.0.1` is defined in `app/src/release.php`.

## Database import and export

In phpMyAdmin, log in as `desknotes_app` and open the `desknotes` database. Import `database/sample-data.sql`. The file inserts three notes and updates those ids if you import it again. On this machine the result was:

```text
Import has been successfully finished, 1 query executed. (sample-data.sql)
```

The CLI equivalent, if you are not clicking the import screen:

```bash
mysql --protocol=tcp -h 127.0.0.1 -P 3306 -u desknotes_app -p desknotes < database/sample-data.sql
```

Export from the phpMyAdmin Export tab, custom method, SQL format, structure and data. The file saved here is `docs/evidence/phpmyadmin-desknotes.sql`. `screenshots/phpmyadmin-login.png` is the login form. `screenshots/phpmyadmin-notes.png` is the `notes` table after the app had added a fourth row.

The app user can import `sample-data.sql` because it is a single `INSERT`. A dump that contains `DROP TABLE` or `CREATE TABLE` has to be restored by an administrator. That is what `scripts/restore.sh` does.

## Queries

`database/queries.sql` is the set that was run. Output is `docs/evidence/sql-queries.txt`.

`SELECT` reads rows and does not change the table. The evidence lists the four notes.

`INSERT` adds one row. A follow-up `SELECT` showed `SQL exercise row` with status `open`.

`UPDATE` changes rows that match the `WHERE` clause. The exercise row's status became `done`.

`DELETE` removes rows that match the `WHERE` clause. The exercise row was removed. The four real notes were still there.

Run them yourself with the app user:

```bash
mysql --protocol=tcp -h 127.0.0.1 -P 3306 -u desknotes_app -p desknotes < database/queries.sql
```

The transcript in `docs/evidence/` runs each statement on its own so the `SELECT` results stay visible.

## Deploy

`deploy.sh` exits if `rsync` or `php` is missing, if `app/public` or `app/src` is missing, if a required PHP file is missing, if `.env` is missing, or if a `DB_*` value is empty. It also runs `php -l` on every PHP file under the source tree before rsync. A missing env file fails like this (`docs/evidence/deploy-missing-env.txt`):

```text
Missing /tmp/desknotes-no-such.env. Copy .env.example to .env and set the DB_* values before deploying.
```

Dry-run first, then deploy:

```bash
sudo ./scripts/deploy.sh --dry-run
sudo ./scripts/deploy.sh
```

Defaults are `APP_SOURCE` = `app/` in the checkout and `APP_TARGET` = `/var/www/desknotes`. Override either with `--source` and `--target`, or with those environment variables. The target has to be an absolute path, and the script refuses `/`, `/var/www`, `/etc`, and a target inside the source tree.

The rsync arguments are `-rlt --delete --itemize-changes --chmod=D750,F640`, excluding `.git/`, `.env`, `logs/`, `backups/`, and `*.log`. `.env` is copied separately, and only when the target does not already have one, with mode 640. A later deploy prints `Left existing .../.env in place` and does not delete that file, because the exclude is not paired with `--delete-excluded`.

The first dry-run on an empty target listed every new file (`docs/evidence/rsync-dry-run-1.txt`). After `app/src/release.php` changed, the dry-run listed one content transfer (`docs/evidence/rsync-dry-run-3.txt`):

```text
>f.sT...... src/release.php
```

A dry-run with no further edits printed only the header (`docs/evidence/rsync-dry-run-clean.txt`). The files on disk after deploy are in `docs/evidence/permissions.txt`.

## Backup and restore

`backup.sh` reads `.env`, writes a client defaults file with mode 600, and does not put the password on the `mysqldump` command line.

```bash
./scripts/backup.sh
```

That prints two paths:

```text
Database backup: backups/db/desknotes-YYYYMMDD-HHMMSS-NNNNNNNNN.sql
File backup: backups/files/app-YYYYMMDD-HHMMSS-NNNNNNNNN.tar.gz
```

The stamp includes nanoseconds so two runs in the same second do not overwrite each other. Both files are mode 600 under `backups/`, which is gitignored. The tar is the `app/` tree and excludes `.git`, `.env`, `logs`, `backups`, and `*.log`. The dump does not contain the database password. On a new host, recreate `.env` from `.env.example`, run `setup-db.sh`, then restore the SQL.

The same commands without the wrapper:

```bash
mysqldump --host=127.0.0.1 --port=3306 --user=desknotes_app -p --single-transaction --skip-lock-tables desknotes > desknotes.sql
tar --exclude .git --exclude .env --exclude logs --exclude backups --exclude '*.log' -czf app.tar.gz app
```

Retention is 7 days. `backup.sh` deletes `*.sql` and `*.tar.gz` under `backups/` whose mtime is older than `RETENTION_DAYS` (default 7). `docs/evidence/retention.txt` shows a dump dated 10 days ago disappearing on the next run.

Restore into a database that is not the live one. The script refuses if the name is `desknotes`.

```bash
./scripts/restore.sh backups/db/desknotes-YYYYMMDD-HHMMSS-NNNNNNNNN.sql desknotes_restore
```

That creates the database with `sudo mysql`, loads the dump, and runs:

```sql
SELECT id, title, status FROM desknotes_restore.notes ORDER BY id;
```

`docs/evidence/restore.txt` shows the four notes after the restore, including the row created in the PHP form. `docs/evidence/mysqldump-desknotes.sql` is a copy of that dump. `docs/evidence/backup.txt` and `backup-after-stamp.txt` show the script output and the tar listing.

Manual restore:

```bash
sudo mysql -e "CREATE DATABASE desknotes_restore CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
sudo mysql desknotes_restore < desknotes.sql
sudo mysql --batch --raw -e "SELECT id, title, status FROM desknotes_restore.notes ORDER BY id;"
```

## Permissions

`deploy.sh` as root sets the owner to the sudo user and the group to `www-data`. Directories are 750. Files are 640, including `.env`. Nothing is world-writable. `find /var/www/desknotes -perm -0002` printed nothing after the deploy. PHP runs as `www-data`, which can read the tree through the group and cannot write it.

The checkout `.env` stays mode 600. Do not commit it. `config` files with real passwords are not in git. `.env.example` is the template.

## Health check

```bash
./scripts/health-check.sh
```

It checks that `desknotes_app` can `SELECT 1`, then fetches `http://127.0.0.1/health.php` and looks for HTTP 200 and the text `db: ok`. Any other result exits non-zero. `docs/evidence/health-check-ok.txt` is a pass. `docs/evidence/health-check-fail.txt` is a pass against MySQL and a failure against `http://127.0.0.1/no-such-health` (HTTP 404, exit 1).

## Troubleshooting

The exercised failure is a wrong database password. The note is `docs/incident-note.md`. Short version: the health page and the notes page returned HTTP 500, the Apache error log and the `mysql` client both reported access denied for `desknotes_app`, MariaDB itself was up, and putting the real `.env` back fixed it.

Other checks when the page will not load:

```bash
ss -lnt | awk 'NR==1 || /:80|:3306/'
sudo tail -n 50 /var/log/apache2/desknotes-error.log
php -m | grep -E 'mysqli|pdo_mysql'
sudo apachectl configtest
```

A stopped MariaDB fails the health page with `db: fail` and a connection error in that log. A stopped Apache fails in curl before PHP runs. A missing `mysqli` module shows `mysqli: no` on the health page and HTTP 500.

## Cron

`scripts/cron/desknotes-backup.cron` is an example, not an installed crontab. It runs `backup.sh` at 02:15 every day. Change `/opt/desknotes` to the checkout path, then:

```bash
crontab scripts/cron/desknotes-backup.cron
```

Retention stays in `backup.sh`.

## Syntax check

`.github/workflows/php-syntax.yml` installs the PHP CLI on Ubuntu runners and runs `php -l` on every file under `app/`. Locally:

```bash
find app -name '*.php' -print0 | xargs -0 -n1 php -l
```

## What was completed

LAMPP install and service control, ports and logs, health page, PHP list/create/update with settings outside git, database and non-root user, phpMyAdmin import and export, the four SQL statements, rsync dry-run and a one-file update, the git history on this branch, backup and a verified restore, permissions, and the incident note. The vhost, the cron example, the health-check script, and the GitHub Actions syntax job are the optional items from the brief.

Limits are in `docs/submission-report.md`. The short version: no systemd on this container, phpMyAdmin is installed locally and not vendored, the data is sample data, and no AWS resources were created.
