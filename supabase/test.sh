#!/bin/bash
# Checks the migration and its RLS rules on a temporary local Postgres.
# Then checks the delete-account function against a fake Supabase.
# Needs Postgres (brew install postgresql@16) and Node. Touches no Supabase project.
set -euo pipefail
cd "$(dirname "$0")"
dir=$(mktemp -d /tmp/visits-db.XXXXXX)
trap 'pg_ctl -D "$dir/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$dir"' EXIT
export LC_ALL=en_US.UTF-8
initdb -D "$dir/data" -U postgres -A trust -E UTF8 --locale=en_US.UTF-8 >/dev/null
pg_ctl -D "$dir/data" -o "-k $dir -c listen_addresses=''" -l "$dir/log" -w start >/dev/null
psql -X -h "$dir" -U postgres -f tests/rls.sql 2>&1 | sed -E 's/^.*(NOTICE|ERROR): +//'
echo "Database tests passed."
# Node 22.18 or later runs TypeScript as it is.
node --test tests/delete_account.test.ts
