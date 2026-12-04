#!/bin/sh
# Copies the database's AUDIT records (see audit.sql) from the container log,
# which rotates after 30 MB, into monthly files kept for 90 days.
# Runs from cron every 5 minutes; each run picks up where the last one stopped.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
DIR="${AUDIT_DIR:-/var/log/budgetbuddy-db-audit}"
STATE="$DIR/.since"
mkdir -p "$DIR"; chmod 700 "$DIR"
id="$(docker compose -f "$HERE/compose.yml" ps -q db)"
[ -n "$id" ] || { echo "audit-collect: db is not running" >&2; exit 1; }
now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
since="$(cat "$STATE" 2>/dev/null || echo "$now")"
out="$DIR/$(date -u +%Y-%m).log"
docker logs --timestamps --since "$since" --until "$now" "$id" 2>&1 | grep -F 'AUDIT:' >> "$out" || true
chmod 600 "$out"
echo "$now" > "$STATE"
find "$DIR" -name '*.log' -mtime +90 -delete
