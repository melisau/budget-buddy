#!/bin/sh
# Applies supabase/migrations to the self-hosted database, each file once and in
# one transaction (unless the file has its own), recorded in the table the Supabase CLI also uses.
# Usage: migrate.sh [migrations folder]
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
DIR="${1:-$HERE/../../../supabase/migrations}"
[ -d "$DIR" ] || { echo "migrate: no folder $DIR" >&2; exit 2; }

psql_db() { docker compose -f "$HERE/compose.yml" exec -T db psql -h 127.0.0.1 -U postgres -d postgres -v ON_ERROR_STOP=1 -q "$@"; }

[ "$(psql_db -tAc "select to_regclass('auth.mfa_factors') is not null")" = t ] \
  || { echo "migrate: Auth has not finished its own setup; wait until it is healthy" >&2; exit 1; }
psql_db <<'SQL'
set client_min_messages = warning;
create schema if not exists supabase_migrations;
create table if not exists supabase_migrations.schema_migrations (version text primary key, statements text[], name text);
SQL

count=0
for file in "$DIR"/*.sql; do
  base="$(basename "$file" .sql)"
  version="${base%%_*}"
  case "$version" in ''|*[!0-9]*) echo "migrate: bad file name $file" >&2; exit 1 ;; esac
  case "$base" in *[!A-Za-z0-9_-]*) echo "migrate: bad file name $file" >&2; exit 1 ;; esac
  [ "$(psql_db -tAc "select 1 from supabase_migrations.schema_migrations where version = '$version'" </dev/null)" = 1 ] && continue
  echo "migrate: applying $base"
  { cat "$file"; printf "\n;insert into supabase_migrations.schema_migrations (version, name) values ('%s', '%s');\nnotify pgrst, 'reload schema';\n" "$version" "${base#*_}"; } | psql_db -1 -o /dev/null
  count=$((count + 1))
done
echo "migrate: done, $count applied"
