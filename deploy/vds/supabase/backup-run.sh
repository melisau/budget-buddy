#!/bin/sh
# Runs backup.sh against the self-hosted services. The database is on a network
# without internet access, so db and gateway join a separate network only while
# the backup runs. backup.env must have BACKUP_DOCKER_NETWORK=budgetbuddy-backup.
set -eu
PROJECT="${BACKUP_PROJECT:-budgetbuddy-supabase}"
NETWORK="${BACKUP_DOCKER_NETWORK:-budgetbuddy-backup}"
SCRIPT="${BACKUP_SCRIPT:-/opt/budgetbuddy/deploy/vds/backup.sh}"
ENV_FILE="${BACKUP_ENV_FILE:-/opt/budgetbuddy/backup.env}"

exec 9>"${BACKUP_LOCK:-/run/budgetbuddy-backup.lock}"
flock -n 9 || { echo "backup-run: another run is in progress" >&2; exit 1; }

container() { docker ps -q --filter "label=com.docker.compose.project=$PROJECT" --filter "label=com.docker.compose.service=$1"; }
detach() {
  for service in db gateway; do
    id="$(container "$service")"
    [ -z "$id" ] || docker network disconnect "$NETWORK" "$id" 2>/dev/null || true
  done
}
trap detach EXIT
trap 'exit 1' INT TERM

docker network inspect "$NETWORK" >/dev/null 2>&1 || docker network create "$NETWORK" >/dev/null
detach # left over from a run that was killed
for service in db gateway; do
  id="$(container "$service")"
  [ -n "$id" ] || { echo "backup-run: FAILED: $service is not running" >&2; exit 1; }
  docker network connect --alias "$service" "$NETWORK" "$id"
done
"$SCRIPT" "$ENV_FILE"
