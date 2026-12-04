# Self-hosted Supabase parts on the VDS

Status: **rehearsal running on the VDS** (2026-12-01) with a copy of the data. Production still uses the hosted Supabase project until `cutover.sh switch` is run.

The files are in [`deploy/vds/supabase/`](../deploy/vds/supabase/). They run the same open-source parts the hosted project runs, so the application code stays almost the same.

| Service | Image | Memory limit |
| --- | --- | --- |
| `db` | Supabase Postgres 17 (with `pg_cron`) | 768 MB |
| `auth` | GoTrue: password, Google, TOTP, e-mail | 128 MB |
| `rest` | PostgREST | 128 MB |
| `storage` | Storage API, files on local disk | 256 MB |
| `gateway` | Caddy, private routes | 96 MB |
| `budgetbuddy-supabase-public` | Caddy, public routes | 96 MB |

The limits add up to about 1.5 GB. An idle stack used about 290 MB in the local test.

## Network

- No service publishes a host port. Postgres, PostgREST and Storage have no internet access; only Auth does (e-mail and Google).
- `budgetbuddy-supabase-public:8080` joins the shared `berkdev-proxy` network, so the shared Caddy container itself is never changed. It serves Auth without its admin routes, signed file links, and the single database function `sync_authenticated_user`. Everything else answers 403.
- `gateway:8000` is private, for the app and the backup scripts. It must never join `berkdev-proxy`, which other projects share.
- The app uses the public address in `NEXT_PUBLIC_SUPABASE_URL` and the private one in `SUPABASE_URL`. `publicStorageUrl()` gives signed links the public address.

Access tokens are signed with ES256, so the app checks them locally, as it does today. The anonymous and service keys are JWTs signed with the same key.

## Rehearsal on the VDS (production untouched)

Each step needs the owner's approval. Use a test address, for example `auth-test.melisauyar.com`.

1. Check free resources with `free -m` and `df -h /`. Stop if less than 2 GB memory is available or less than 10 GB disk is free.
2. Export the branch's `deploy/vds/supabase`, `deploy/vds/backup.sh`, `deploy/vds/restore.sh` and `supabase` folders, keeping their layout, into `/opt/budgetbuddy-data`.
3. Create the settings. The command refuses to overwrite an existing `.env`:

   ```bash
   cd /opt/budgetbuddy-data/deploy/vds/supabase
   docker run --rm -v "$PWD:/w" -w /w node:22-alpine node generate-env.mjs https://auth-test.melisauyar.com https://budgetbuddy.melisauyar.com
   chmod 600 .env
   ```

   Add SMTP and Google values by hand. `GOOGLE_CLIENT_ID` is the web client ID. Save a copy of `.env` in the password manager: **without it, a restored server cannot accept the existing sessions and keys**.
4. Start the services and create the schema:

   ```bash
   docker compose up -d --wait
   sh migrate.sh
   ```

5. In the shared Caddyfile (back it up, validate, then reload; never restart the container), add a block that routes the test address to `budgetbuddy-supabase-public:8080`. Other containers on that network could send a false client address, which only affects rate limits.
6. Copy the updated `backup.sh` to the server. It now also saves two-step factors; run it once by hand and check that it ends with `backup: done`. If the hosted database refuses to export `auth.mfa_factors`, keep the old script and decide how to move those accounts first.
7. Restore that backup into the new database with `restore.sh`. Set `BACKUP_DOCKER_NETWORK=budgetbuddy-supabase-data` and use `db:5432` as the host. Check that row counts match.
8. Test with a separate copy of the app: password, Google, TOTP, password reset e-mail, avatar, receipt, account deletion, response times.

Hosted Auth may store TOTP secrets or passwords in a form only the hosted project can read. Step 8 decides whether they move; an account that fails needs a password reset or its factor removed.

## Cutover

[`cutover.sh`](../deploy/vds/supabase/cutover.sh) does the server side. It only ever reads hosted Supabase. Copy the current `deploy/vds/supabase` files to the server first, keeping `.env`.

1. Beforehand: DNS for the auth address, its block in the shared Caddyfile (to `budgetbuddy-supabase-public:8080`), the Google redirect URI, and a copy of `.env` outside the server.
2. `sh cutover.sh prepare` saves the current setup, writes the new settings and builds the app with the new public address. Production is not touched. Run it again after any change to `main` or `.env.vds`.
3. Build the mobile version with the new address and `ANON_KEY` (public by design; the workflow refuses any other role).
4. `sh cutover.sh switch --yes-production-will-be-down` stops the app, takes a final backup, replaces the rehearsal data with it, compares every row count, and starts the new image. If anything fails before the new app is healthy, it goes back to hosted Supabase by itself. Then it switches backups (every 6 hours) and monitoring (every 5 minutes) and takes a first backup.
5. Check by hand: Google, password, two-step, adding and deleting a transaction, receipt scan, the AI assistant, a new account. Then publish the mobile version; older versions stop working, and everyone signs in once again.
6. `sh cutover.sh rollback --yes-lose-data-entered-after-the-switch` returns to hosted Supabase. What was entered on the VDS is saved in a file but is **not** merged back. The mobile version must be rolled back too.
7. Keep the hosted project for two weeks. Nothing is synced to it.

## Backup

`backup-run.sh` runs `backup.sh` against the new services: the database is on a network without internet access, so `db` and `gateway` join a separate network only while it runs. `cutover.sh backups` sets up `backup.env`, the `[supabase]` remote of `rclone.conf` and the cron entry, and can be run again. The off-site copy is **required**: the data and the local backups are on the same disk, and the server itself has no full backup. Up to 6 hours of data is lost with the server.

A restored bucket is private but has no size or type limits of its own; the app checks both before uploading, and Storage refuses files over 5 MB.

## Access records

Every statement run as `postgres` or `supabase_admin` (by hand with psql,
`migrate.sh`, backups) is recorded with pgaudit; the app's own requests are not.
Records are copied every 5 minutes to `/var/log/budgetbuddy-db-audit/YYYY-MM.log`
(root only) and kept 90 days, as the privacy policy says for system logs. A record names the database role and time; match it to a person
with the SSH sign-ins in `/var/log/auth.log` (one key per person).

Set up once, and again after the database volume is recreated:

```sh
cd /opt/budgetbuddy-data/deploy/vds/supabase
# pgaudit settings need a superuser: supabase_admin, not postgres.
docker compose exec -T db psql -h 127.0.0.1 -U supabase_admin -d postgres -v ON_ERROR_STOP=1 < audit.sql
cp budgetbuddy-db-audit.cron /etc/cron.d/budgetbuddy-db-audit
```

Check: run `select 1 from public.users limit 1` by hand, wait 5 minutes, then
`grep -c AUDIT /var/log/budgetbuddy-db-audit/$(date -u +%Y-%m).log`.

Rules for looking at user data (see the privacy policy, section 6): only for a
support request, with the user's permission, read-only (`begin read only;`),
and only the rows the request needs. Someone with root on the server can turn
the records off; they make access visible, they do not prevent it.

## Monitoring

`check.sh` looks at the services, Auth and the data API through the gateway, the public address, disk, memory and the age of the last backup. It prints only problems.

`cutover.sh backups` writes `/opt/budgetbuddy/check.env` (mode 600):

```
CHECK_PUBLIC_URL=https://auth.melisauyar.com
CHECK_BACKUP_MAX_HOURS=8
CHECK_PING_URL=
```

and `/etc/cron.d/budgetbuddy-check`:

```
*/5 * * * * root sh /opt/budgetbuddy-data/deploy/vds/supabase/check.sh >> /var/log/budgetbuddy-check.log 2>&1
```

Set `CHECK_PING_URL` to a healthchecks.io check with a 5-minute period. Without it nobody is alerted when the whole server is down.

## Updates

Image versions are pinned. To update: back up, change one version in `compose.yml` in a pull request, test locally, then `docker compose pull && docker compose up -d --wait`. A new Postgres major version needs a dump and restore, never only a new image. New database migrations are applied with `sh migrate.sh` before the web deploy, instead of `supabase db push`.

Never run `docker compose down -v` on the server: `-v` deletes the database and the files.
