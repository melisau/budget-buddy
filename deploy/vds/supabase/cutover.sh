#!/bin/sh
# Moves production from hosted Supabase to the self-hosted services, and back.
# See docs/vds-supabase.md ("Cutover"). Only the owner runs this.
#
#   cutover.sh prepare   builds the new image and settings; production untouched
#   cutover.sh switch --yes-production-will-be-down
#   cutover.sh rollback --yes-lose-data-entered-after-the-switch
#   cutover.sh status
#
# switch goes back to the old setup by itself if anything fails before the new
# app is healthy. Hosted Supabase is only ever read.
set -eu
umask 077

APP_DIR="${CUTOVER_APP_DIR:-/opt/budgetbuddy}"
STACK="${CUTOVER_STACK_DIR:-/opt/budgetbuddy-data/deploy/vds/supabase}"
STATE="${CUTOVER_STATE_DIR:-/opt/budgetbuddy-data/cutover}"
AUTH_URL="${CUTOVER_AUTH_URL:-https://auth.melisauyar.com}"
SITE="${CUTOVER_SITE_URL:-https://budgetbuddy.melisauyar.com}"
APP="${CUTOVER_CONTAINER:-budgetbuddy}"
IMAGE="${CUTOVER_IMAGE:-budgetbuddy}"
PROJECT="${CUTOVER_PROJECT:-budgetbuddy-supabase}"
EDGE="${CUTOVER_EDGE_NETWORK:-budgetbuddy-supabase}"
DATA_NET="${CUTOVER_DATA_NETWORK:-budgetbuddy-supabase-data}"
BACKUP_CRON="${CUTOVER_BACKUP_CRON:-/etc/cron.d/budgetbuddy-backup}"
CHECK_CRON="${CUTOVER_CHECK_CRON:-/etc/cron.d/budgetbuddy-check}"
CHECK_ENV="${CUTOVER_CHECK_ENV:-/opt/budgetbuddy/check.env}"
PG_IMAGE="${BACKUP_PG_IMAGE:-postgres:17-alpine}"

say() { echo "$(date -u +%T) cutover: $*"; }
die() { say "FAILED: $*" >&2; exit 1; }
value() { grep "^$2=" "$1" | tail -n 1 | cut -d= -f2- | sed "s/^'\(.*\)'\$/\1/; s/^\"\(.*\)\"\$/\1/" | tr -d '\r'; }
# set_value <file> <name> <value>: replaces or adds one line
set_value() {
  { grep -v "^$2=" "$1" || true; printf '%s=%s\n' "$2" "$3"; } > "$1.tmp"
  cat "$1.tmp" > "$1"; rm -f "$1.tmp"
}
app_compose() { docker compose --project-directory "$APP_DIR" -f "$APP_DIR/compose.vds.yaml" "$@"; }
stack() { ( cd "$STACK" && docker compose "$@" ); }
new_db_url() { echo "postgresql://postgres:$(value "$STACK/.env" POSTGRES_PASSWORD)@db:5432/postgres"; }

wait_app() {
  i=0
  while [ "$i" -lt 40 ]; do
    if docker exec "$APP" wget -q -T 5 -O- http://127.0.0.1:3000/api/health 2>/dev/null | grep -q '"database":"up"'; then return 0; fi
    i=$((i + 1)); sleep 2
  done
  return 1
}

COUNT_SQL="select c.relname || ' ' || (xpath('/row/c/text()', query_to_xml(format('select count(*) as c from public.%I', c.relname), false, true, '')))[1]::text
  from pg_class c join pg_namespace s on s.oid = c.relnamespace where s.nspname = 'public' and c.relkind = 'r'
  union all select 'auth.users ' || count(*) from auth.users
  union all select 'auth.identities ' || count(*) from auth.identities
  union all select 'auth.mfa_factors ' || count(*) from auth.mfa_factors order by 1"
# counts <url> <network>; read-only
counts() {
  docker run --rm --network "$2" -e DB_URL="$1" -e SQL="$COUNT_SQL" -e PGOPTIONS="-c default_transaction_read_only=on" \
    "$PG_IMAGE" sh -c 'psql "$DB_URL" -v ON_ERROR_STOP=1 -tA -c "$SQL"'
}

prepare() {
  [ ! -e "$STATE/switched" ] || die "already switched"
  for file in "$APP_DIR/.env.vds" "$APP_DIR/compose.vds.yaml" "$APP_DIR/backup.env" "$APP_DIR/rclone.conf" "$STACK/.env" "$BACKUP_CRON"; do
    [ -r "$file" ] || die "$file not found"
  done
  for script in backup-run.sh check.sh migrate.sh; do [ -r "$STACK/$script" ] || die "$STACK/$script not found"; done
  mkdir -p "$STATE"
  say "saving the current setup in $STATE/old"
  rm -rf "$STATE/old"; mkdir "$STATE/old"
  cp -p "$APP_DIR/.env.vds" "$APP_DIR/compose.vds.yaml" "$APP_DIR/backup.env" "$APP_DIR/rclone.conf" "$STATE/old/"
  cp -p "$BACKUP_CRON" "$STATE/old/backup.cron"
  docker tag "$IMAGE:local" "$IMAGE:before-cutover"

  say "writing the new settings"
  cp "$APP_DIR/.env.vds" "$STATE/env.vds"
  set_value "$STATE/env.vds" NEXT_PUBLIC_SUPABASE_URL "$AUTH_URL"
  set_value "$STATE/env.vds" NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY "$(value "$STACK/.env" ANON_KEY)"
  set_value "$STATE/env.vds" SUPABASE_URL "http://budgetbuddy-supabase-gateway:8000"
  set_value "$STATE/env.vds" SUPABASE_SECRET_KEY "$(value "$STACK/.env" SERVICE_ROLE_KEY)"
  cat > "$STATE/compose.vds.yaml" <<YAML
# Written by cutover.sh: the app also joins the private Supabase network.
name: ${CUTOVER_APP_PROJECT:-budgetbuddy}
services:
  web:
    image: $IMAGE:local
    container_name: $APP
    restart: unless-stopped
    env_file: .env.vds
    expose:
      - "3000"
    read_only: true
    tmpfs:
      - /tmp
      - /app/.next/cache:uid=1000,gid=1000
    security_opt:
      - no-new-privileges:true
    mem_limit: 768m
    networks:
      - berkdev-proxy
      - supabase
networks:
  berkdev-proxy:
    external: true
  supabase:
    external: true
    name: $EDGE
YAML

  if [ "${CUTOVER_SKIP_BUILD:-}" != 1 ]; then
    say "building the app with the new public address"
    git -C "$APP_DIR" fetch -q https://github.com/melisau/budget-buddy.git main:refs/remotes/origin/main
    rm -rf "$STATE/src"; mkdir "$STATE/src"
    git -C "$APP_DIR" archive origin/main | tar -x -C "$STATE/src"
    cp "$APP_DIR/deploy/vds/Dockerfile" "$STATE/src/Dockerfile.vds"
    printf 'node_modules\n.next\n.git\n.env*\n' > "$STATE/src/.dockerignore"
    ( set -a; . "$STATE/env.vds"; set +a
      docker build -q -f "$STATE/src/Dockerfile.vds" -t "$IMAGE:next" \
        --build-arg NEXT_PUBLIC_SUPABASE_URL --build-arg NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY \
        --build-arg NEXT_PUBLIC_AUTH_GOOGLE_ENABLED --build-arg NEXT_PUBLIC_SITE_URL \
        --build-arg NEXT_PUBLIC_BILLING_ENABLED --build-arg NEXT_PUBLIC_GOOGLE_CLIENT_ID "$STATE/src" >/dev/null )
    rm -rf "$STATE/src"
  fi
  # The new code and the new database must have the same migrations.
  sh "$STACK/migrate.sh"
  touch "$STATE/prepared"
  say "prepared; production was not changed"
}

put_back() {
  cat "$STATE/old/.env.vds" > "$APP_DIR/.env.vds"
  cat "$STATE/old/compose.vds.yaml" > "$APP_DIR/compose.vds.yaml"
  cat "$STATE/old/backup.env" > "$APP_DIR/backup.env"
  cat "$STATE/old/rclone.conf" > "$APP_DIR/rclone.conf"
  cat "$STATE/old/backup.cron" > "$BACKUP_CRON"
  rm -f "$CHECK_CRON" "$STATE/switched"
  docker tag "$IMAGE:before-cutover" "$IMAGE:local"
  app_compose up -d --force-recreate
  wait_app || die "the old app did not become healthy; check: docker logs $APP"
}

undo_on_failure() {
  code=$?
  [ "$code" -ne 0 ] || return 0
  say "something failed; going back to hosted Supabase"
  trap - EXIT
  put_back
  say "production runs on hosted Supabase again; nothing was lost"
  exit 1
}

switch() {
  [ -e "$STATE/prepared" ] || die "run prepare first"
  [ ! -e "$STATE/switched" ] || die "already switched"
  docker image inspect "$IMAGE:next" >/dev/null || die "image $IMAGE:next is missing"
  cmp -s "$APP_DIR/.env.vds" "$STATE/old/.env.vds" || die ".env.vds changed since prepare; run prepare again"
  [ "${CUTOVER_SKIP_PUBLIC:-}" = 1 ] || curl -fsS -m 15 -o /dev/null "$AUTH_URL/auth/v1/health" || die "$AUTH_URL is not reachable"
  old_url="$(set -a; . "$APP_DIR/backup.env"; echo "$BACKUP_DATABASE_URL")"
  old_net="$(set -a; . "$APP_DIR/backup.env"; echo "${BACKUP_DOCKER_NETWORK:-host}")"

  trap undo_on_failure EXIT
  trap 'exit 1' INT TERM
  say "stopping the app; production is down from now"
  docker stop "$APP" >/dev/null

  say "final backup of hosted Supabase"
  "$APP_DIR/deploy/vds/backup.sh" "$APP_DIR/backup.env"
  dir="$(value "$APP_DIR/backup.env" BACKUP_DIR)"; dir="${dir:-/var/backups/budgetbuddy}"
  dump="$(ls -d "$dir"/db/*/ | sort | tail -n 1)"; dump="${dump%/}"
  say "backup: $dump"

  say "pointing the new services at their final address"
  if [ -e "$STACK/compose.override.yml" ]; then mv "$STACK/compose.override.yml" "$STATE/rehearsal-override.yml"; fi
  set_value "$STACK/.env" PUBLIC_URL "$AUTH_URL"
  set_value "$STACK/.env" SITE_URL "$SITE"
  set_value "$STACK/.env" REDIRECT_URLS "$SITE/auth/callback"
  stack up -d --wait --wait-timeout 180

  say "loading the backup"
  RESTORE_DATABASE_URL="$(new_db_url)" BACKUP_DOCKER_NETWORK="$DATA_NET" "$APP_DIR/deploy/vds/restore.sh" "$dump" --yes-replace-all-data
  counts "$old_url" "$old_net" > "$STATE/counts.old"
  counts "$(new_db_url)" "$DATA_NET" > "$STATE/counts.new"
  [ -s "$STATE/counts.old" ] || die "could not count rows"
  diff "$STATE/counts.old" "$STATE/counts.new" || die "row counts differ"
  say "all row counts match"

  say "starting the app on the new services"
  cat "$STATE/env.vds" > "$APP_DIR/.env.vds"
  cat "$STATE/compose.vds.yaml" > "$APP_DIR/compose.vds.yaml"
  docker tag "$IMAGE:next" "$IMAGE:local"
  app_compose up -d --force-recreate
  wait_app || die "the new app did not become healthy"
  docker exec "$APP" sh -c '[ "$SUPABASE_URL" = http://budgetbuddy-supabase-gateway:8000 ]' || die "the app does not use the new services"
  if [ "${CUTOVER_SKIP_PUBLIC:-}" != 1 ]; then
    curl -fsS -m 20 --retry 3 --retry-all-errors "$SITE/api/health" | grep -q '"database":"up"' || die "$SITE does not answer"
  fi
  touch "$STATE/switched"
  trap - EXIT INT TERM
  say "production runs on the VDS"
  backups || say "WARNING: production is up but backups are NOT set up; fix this now, then run: cutover.sh backups"
}

# Safe to run again.
backups() {
  [ -e "$STATE/switched" ] || die "not switched"
  say "switching backups and monitoring"
  set_value "$APP_DIR/backup.env" BACKUP_DATABASE_URL "$(new_db_url)"
  set_value "$APP_DIR/backup.env" BACKUP_DOCKER_NETWORK budgetbuddy-backup
  # Only the [supabase] remote changes; the off-site remotes stay.
  key="$(value "$STACK/.env" S3_ACCESS_KEY_ID)"; secret="$(value "$STACK/.env" S3_SECRET_ACCESS_KEY)"
  awk -v key="$key" -v secret="$secret" '
    /^\[/ { inside = ($0 ~ /^\[supabase\]/) }
    inside && /^endpoint *=/ { print "endpoint = http://gateway:8000/storage/v1/s3"; next }
    inside && /^region *=/ { print "region = local"; next }
    inside && /^access_key_id *=/ { print "access_key_id = " key; next }
    inside && /^secret_access_key *=/ { print "secret_access_key = " secret; next }
    { print }' "$STATE/old/rclone.conf" > "$APP_DIR/rclone.conf.tmp"
  cat "$APP_DIR/rclone.conf.tmp" > "$APP_DIR/rclone.conf"; rm -f "$APP_DIR/rclone.conf.tmp"
  echo "30 3,9,15,21 * * * root sh $STACK/backup-run.sh >> /var/log/budgetbuddy-backup.log 2>&1" > "$BACKUP_CRON"
  [ -e "$CHECK_ENV" ] || printf 'CHECK_PUBLIC_URL=%s\nCHECK_BACKUP_MAX_HOURS=8\nCHECK_PING_URL=\n' "$AUTH_URL" > "$CHECK_ENV"
  echo "*/5 * * * * root sh $STACK/check.sh >> /var/log/budgetbuddy-check.log 2>&1" > "$CHECK_CRON"
  chmod 644 "$BACKUP_CRON" "$CHECK_CRON"
  BACKUP_SCRIPT="$APP_DIR/deploy/vds/backup.sh" BACKUP_ENV_FILE="$APP_DIR/backup.env" BACKUP_PROJECT="$PROJECT" sh "$STACK/backup-run.sh" || return 1
  say "backups and monitoring are set up"
}

rollback() {
  [ -e "$STATE/switched" ] || die "not switched; nothing to roll back"
  say "saving what was entered on the VDS since the switch"
  docker stop "$APP" >/dev/null || true
  keep="$STATE/after-switch-$(date -u +%Y%m%dT%H%M%SZ)"; mkdir -p "$keep"
  docker run --rm --network "$DATA_NET" -e DB_URL="$(new_db_url)" -v "$keep:/out" "$PG_IMAGE" sh -ec \
    'pg_dump "$DB_URL" --format=custom --no-owner --schema=public --file=/out/public.dump
     pg_dump "$DB_URL" --format=custom --no-owner --data-only --table=auth.users --table=auth.identities --table=auth.mfa_factors --file=/out/auth.dump' \
    || say "WARNING: could not save it; the database volume is still there"
  put_back
  say "production runs on hosted Supabase again; the VDS data is in $keep"
}

status() {
  [ -e "$STATE/prepared" ] && echo prepared || echo "not prepared"
  [ -e "$STATE/switched" ] && echo "switched (VDS)" || echo "not switched (hosted Supabase)"
  docker exec "$APP" wget -q -T 5 -O- http://127.0.0.1:3000/api/health || true
  echo
}

case "${1:-}" in
  prepare) prepare ;;
  switch) [ "${2:-}" = --yes-production-will-be-down ] || die "add --yes-production-will-be-down"; switch ;;
  rollback) [ "${2:-}" = --yes-lose-data-entered-after-the-switch ] || die "add --yes-lose-data-entered-after-the-switch"; rollback ;;
  backups) backups ;;
  status) status ;;
  *) echo "usage: $0 prepare | switch | rollback | backups | status" >&2; exit 2 ;;
esac
