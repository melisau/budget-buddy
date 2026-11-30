#!/bin/sh
# Health check for cron (every 5 minutes). Prints problems and exits 1; quiet when
# all is well. With CHECK_PING_URL set (e.g. healthchecks.io), a missing or failed
# ping sends the alert, so a server that is down alerts too.
# Optional settings: /opt/budgetbuddy/check.env
set -u
CHECK_ENV="${CHECK_ENV:-/opt/budgetbuddy/check.env}"
[ -r "$CHECK_ENV" ] && . "$CHECK_ENV"
PROJECT="${CHECK_PROJECT:-budgetbuddy-supabase}"
BACKUP_DIR="${CHECK_BACKUP_DIR:-/var/backups/budgetbuddy}"
BACKUP_MAX_HOURS="${CHECK_BACKUP_MAX_HOURS:-26}"
DISK_MAX="${CHECK_DISK_MAX_PERCENT:-85}"
MEM_MIN_MB="${CHECK_MEM_MIN_MB:-400}"
PUBLIC_URL="${CHECK_PUBLIC_URL:-}"
PING="${CHECK_PING_URL:-}"
problems=""
add() { problems="$problems$1
"; }

for service in db auth rest storage gateway budgetbuddy-supabase-public; do
  id="$(docker ps -q --filter "label=com.docker.compose.project=$PROJECT" --filter "label=com.docker.compose.service=$service")"
  [ -n "$id" ] || { add "$service is not running"; continue; }
  state="$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$id")"
  case "$state" in healthy|none|starting) ;; *) add "$service is $state" ;; esac
done

gateway="$(docker ps -q --filter "label=com.docker.compose.project=$PROJECT" --filter "label=com.docker.compose.service=gateway")"
if [ -n "$gateway" ]; then
  docker exec "$gateway" wget -q -T 5 -O /dev/null http://127.0.0.1:8000/auth/v1/health || add "Auth does not answer through the gateway"
  # PostgREST answers 401/403/200 when alive; a 5xx means it lost the database.
  answer="$(docker exec "$gateway" wget -S -T 5 -O /dev/null http://127.0.0.1:8000/rest/v1/users 2>&1 | grep -oE 'HTTP/1\.[01] [0-9]+' | tail -n 1 | cut -d' ' -f2)"
  case "$answer" in ''|5*) add "the data API does not answer (${answer:-no reply})" ;; esac
fi
[ -z "$PUBLIC_URL" ] || curl -fsS -m 10 -o /dev/null "$PUBLIC_URL/auth/v1/health" || add "$PUBLIC_URL is not reachable"

disk="$(df -P / | awk 'NR==2 { sub("%", "", $5); print $5 }')"
[ "$disk" -lt "$DISK_MAX" ] || add "disk is $disk% full"
mem="$(awk '/MemAvailable/ { print int($2 / 1024) }' /proc/meminfo)"
[ "$mem" -ge "$MEM_MIN_MB" ] || add "only $mem MB memory available"
if [ -z "$(find "$BACKUP_DIR/db" -name SHA256SUMS -mmin "-$((BACKUP_MAX_HOURS * 60))" 2>/dev/null | head -n 1)" ]; then
  add "no finished backup in the last $BACKUP_MAX_HOURS hours"
fi

if [ -n "$problems" ]; then
  printf '%s' "$problems" | sed "s/^/$(date -u +%FT%TZ) check: /"
  [ -z "$PING" ] || curl -fsS -m 10 --retry 2 --data-raw "$problems" "$PING/fail" >/dev/null 2>&1
  exit 1
fi
[ -z "$PING" ] || curl -fsS -m 10 --retry 2 "$PING" >/dev/null 2>&1
exit 0
