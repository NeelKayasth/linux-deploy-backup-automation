# Incident: wrong database password

21 Nov 2026, 12:58 UTC. The deployed `/var/www/desknotes/.env` had a password that the `desknotes_app` account does not use.

`/health.php` returned HTTP 500 and printed `db: fail`. `/index.php` returned HTTP 500 and said it could not connect to the database. `tail /var/log/apache2/desknotes-error.log` showed `Access denied for user 'desknotes_app'@'localhost' (using password: YES)`. The same 1045 error came back from `mysql` when the client used that password. MariaDB was listening on 127.0.0.1:3306, and the account existed for `localhost` and `127.0.0.1`.

The password file was the mismatch. I copied the checkout `.env` back to `/var/www/desknotes/.env` and set mode 640. `/health.php` then returned HTTP 200 and `db: ok`.

`deploy.sh` does not replace a `.env` that is already on the target, so a later rsync will not put a bad password back. Change the MariaDB account and the deployed file in the same step, then run `scripts/health-check.sh`. The command output is in `docs/evidence/incident-health.txt`, `incident-index.txt`, `incident-mysql.txt`, `incident-error-log.txt`, and `incident-health-after.txt`.
