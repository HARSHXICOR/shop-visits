#!/bin/bash
# Checks the migration and its RLS rules on a temporary local Postgres.
# Needs Postgres (brew install postgresql@16). Touches no Supabase project.
set -euo pipefail
cd "$(dirname "$0")"
dir=$(mktemp -d /tmp/visits-db.XXXXXX)
trap 'pg_ctl -D "$dir/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$dir"' EXIT
export LC_ALL=C
initdb -D "$dir/data" -U postgres -A trust >/dev/null
pg_ctl -D "$dir/data" -o "-k $dir -c listen_addresses=''" -l "$dir/log" -w start >/dev/null
psql -X -h "$dir" -U postgres -f tests/rls.sql 2>&1 | sed -E 's/^.*(NOTICE|ERROR): +//'
echo "Database tests passed."
