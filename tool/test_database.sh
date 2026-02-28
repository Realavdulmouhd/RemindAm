#!/usr/bin/env bash
# Runs the cloud schema tests on a throwaway local PostgreSQL 16 cluster.
# This is a local check with a stand-in for Supabase's auth schema
# (supabase/tests/00_local_supabase_shim.sql). It does not test the hosted
# Supabase project, PostgREST or Supabase Auth.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
bin="${PG_BIN:-/usr/lib/postgresql/16/bin}"
work="$(mktemp -d)"
port="${PG_PORT:-54329}"
run_as=()
if [ "$(id -u)" = "0" ]; then
  chown postgres "$work"
  run_as=(runuser -u postgres --)
fi
cleanup() { "${run_as[@]}" "$bin/pg_ctl" -D "$work/data" stop -m immediate >/dev/null 2>&1 || true; rm -rf "$work"; }
trap cleanup EXIT
"${run_as[@]}" "$bin/initdb" -D "$work/data" -U postgres --auth=trust >/dev/null
"${run_as[@]}" "$bin/pg_ctl" -D "$work/data" -o "-p $port -k $work -c listen_addresses=''" -l "$work/log" start >/dev/null
psql() { "${run_as[@]}" /usr/bin/psql -h "$work" -p "$port" -U postgres -d postgres -v ON_ERROR_STOP=1 -q "$@"; }
psql -f "$here/supabase/tests/00_local_supabase_shim.sql"
for m in "$here"/supabase/migrations/*.sql; do psql -f "$m"; done
for t in "$here"/supabase/tests/[1-9]*_test.sql; do psql -f "$t"; done
