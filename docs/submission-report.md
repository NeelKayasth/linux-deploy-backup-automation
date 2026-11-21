# Submission note

I stood up Desk notes, a small PHP and MariaDB board, on Ubuntu 24.04.5 and ran the deploy, the backup, and one broken-password failure on this machine. Apache is 2.4.58, PHP is 8.3.6, MariaDB is 10.11.14, rsync is 3.2.7, and phpMyAdmin is 5.2.2 from the upstream tarball in `/usr/share/phpmyadmin`. The work was one sitting on 21 Nov 2026.

The brief asks for a local LAMPP-style stack, a Core PHP page that reads and updates MySQL, a database user that is not root, phpMyAdmin import and export, an rsync deploy with a dry-run and excludes, a few git commits, mysqldump plus a file backup with a tested restore, locked-down permissions, and a short incident note. Cloud, Kubernetes, and Terraform are out of scope. I did not create any AWS resources. At the end of the run, `aws sts get-caller-identity` still returned `NoCredentials`, and the earlier `aws login` attempt in the `aws-login` tmux session had expired. Monthly cost for cloud resources is $0.

## What is on this machine

Apache listens on 127.0.0.1:80. MariaDB listens on 127.0.0.1:3306. The live database is `desknotes`. The restore test left `desknotes_restore` in place with the same four notes. phpMyAdmin is served at `/phpmyadmin` on that same Apache vhost. Both daemons are bound to localhost on this machine, so they do not create an AWS bill.

The application user is `desknotes_app`, granted `SELECT`, `INSERT`, `UPDATE`, and `DELETE` on `desknotes` from `localhost` and from `127.0.0.1`. The password is only in `.env` (mode 600 in the checkout, mode 640 on the deploy target, group `www-data`). `.env` is gitignored.

## How the pieces fit

`app/public` is the document root after deploy. `index.php` lists `notes` and posts a create or an update. `health.php` prints the PHP version, the SAPI, whether `mysqli` and `pdo_mysql` are loaded, and `db: ok` or `db: fail`. Settings are read from `.env` next to the deployed app, or from the checkout root when the pages are still in the git tree.

`scripts/deploy.sh` checks the source tree, runs `php -l`, and refuses to run without `.env`. It then rsyncs `app/` to `/var/www/desknotes` with `--delete`, keeping `.git`, `.env`, `logs`, and `backups` out of the transfer. The first dry-run listed every new file. After `app/src/release.php` changed, the next dry-run listed only that file (`>f.sT...... src/release.php`). A dry-run with no edits printed no file names. `scripts/backup.sh` writes a mysqldump and a tar of `app/`, mode 600, and deletes backups older than 7 days. `scripts/restore.sh` loads a dump into a new database and prints the rows. I restored into `desknotes_restore` and the four notes were there, including "Lobby plant needs water", which was added through the PHP form.

phpMyAdmin, logged in as `desknotes_app`, imported `database/sample-data.sql`. The UI reported `Import has been successfully finished, 1 query executed. (sample-data.sql)`. A later custom SQL export downloaded `desknotes.sql` with `CREATE TABLE` and the four current rows. That file is `docs/evidence/phpmyadmin-desknotes.sql`.

## Verify

Clone the repo, copy `.env.example` to `.env`, set a password, and run `scripts/setup-db.sh`, then `sudo scripts/deploy.sh --dry-run` and `sudo scripts/deploy.sh`. Open `http://127.0.0.1/health.php` and `http://127.0.0.1/index.php`. Import `database/sample-data.sql`. The README has the exact commands. `docs/step-by-step.md` walks the same run with one picture per step: services, the health page, the notes list, the database user, phpMyAdmin import and export, the rsync dry-run, backup and restore, permissions, and the wrong-password health page. Transcripts are under `docs/evidence/`.

## Limits

This container has no systemd. `policy-rc.d` exits 101, so Apache was started with `apachectl` and MariaDB with `mysqld_safe`. A normal Ubuntu host should use `systemctl`. `log_error` is empty here because `mysqld_safe` was started with syslog logging, and `/var/log/syslog` does not exist. The access-denied failure was visible in the Apache vhost error log and from the `mysql` client. phpMyAdmin is installed on the machine and is not committed. The app user cannot `DROP` or `CREATE`, so the sample import works in phpMyAdmin and a full dump is restored with `restore.sh` through an admin login. The data is sample text only.
