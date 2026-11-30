# Self-hosted Supabase parts on the VDS

Status: **prepared, not installed**. Production still uses the hosted Supabase project. Nothing here runs until the owner follows the steps below.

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

## Cutover outline

1. Release a mobile version with the new address and anonymous key. Older versions stop working: the address is inside the package.
2. In Google Cloud, add `https://auth.<domain>/auth/v1/callback` as a redirect URI. Keep the old one.
3. Maintenance mode, final backup, restore, row count check.
4. Put the new `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` (= `ANON_KEY`), `SUPABASE_URL` (`http://budgetbuddy-supabase-gateway:8000`) and `SUPABASE_SECRET_KEY` (= `SERVICE_ROLE_KEY`) in `.env.vds`; connect the app container to `budgetbuddy-supabase` in the server's `deploy.sh`; redeploy.
5. Point `backup.env` and `rclone.conf` at the new services (below). Everyone signs in once again.
6. Keep the hosted project for two weeks. **Data entered after the cutover is lost if you go back to it.**

## Backup

`backup.sh` and `restore.sh` work unchanged. After the cutover:

- `backup.env`: `BACKUP_DATABASE_URL=postgresql://postgres:PASSWORD@db:5432/postgres`, with the off-site copy **required**: the data and the local backups are then on the same disk.
- The database is not on `budgetbuddy-supabase`, and the internal network cannot reach the off-site store. Create one extra network and attach `db` and `gateway` to it only while the backup runs, as the wrapper below does.
- `rclone.conf`, remote `[supabase]`: endpoint `http://gateway:8000/storage/v1/s3`, region `local`, the two `S3_` values from `.env`.
- Run it every 6 hours instead of daily: up to one interval of data is lost with the server.

```bash
#!/bin/sh
# /opt/budgetbuddy/backup-run.sh (mode 700). BACKUP_DOCKER_NETWORK=budgetbuddy-backup
set -eu
docker network inspect budgetbuddy-backup >/dev/null 2>&1 || docker network create budgetbuddy-backup >/dev/null
id() { docker ps -q --filter label=com.docker.compose.project=budgetbuddy-supabase --filter "label=com.docker.compose.service=$1"; }
done_() { for s in db gateway; do docker network disconnect budgetbuddy-backup "$(id $s)" 2>/dev/null || true; done; }
trap done_ EXIT
for s in db gateway; do docker network connect --alias "$s" budgetbuddy-backup "$(id $s)"; done
/opt/budgetbuddy/deploy/vds/backup.sh
```

With the wrapper, set `BACKUP_DOCKER_NETWORK=budgetbuddy-backup` in `backup.env`.

A restored bucket is private but has no size or type limits of its own; the app checks both before uploading, and Storage refuses files over 5 MB.

## Monitoring

`check.sh` looks at the services, Auth and the data API through the gateway, the public address, disk, memory and the age of the last backup. It prints only problems.

`/opt/budgetbuddy/check.env` (mode 600):

```
CHECK_PUBLIC_URL=https://auth.melisauyar.com
CHECK_BACKUP_MAX_HOURS=8
CHECK_PING_URL=
```

`/etc/cron.d/budgetbuddy-check`:

```
*/5 * * * * root sh /opt/budgetbuddy-data/deploy/vds/supabase/check.sh >> /var/log/budgetbuddy-check.log 2>&1
```

Set `CHECK_PING_URL` to a healthchecks.io check with a 5-minute period. Without it nobody is alerted when the whole server is down.

## Updates

Image versions are pinned. To update: back up, change one version in `compose.yml` in a pull request, test locally, then `docker compose pull && docker compose up -d --wait`. A new Postgres major version needs a dump and restore, never only a new image. New database migrations are applied with `sh migrate.sh` before the web deploy, instead of `supabase db push`.

Never run `docker compose down -v` on the server: `-v` deletes the database and the files.
