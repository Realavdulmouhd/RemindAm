#!/usr/bin/env bash
# Runs the cloud schema tests on a throwaway local PostgreSQL cluster.
# This is a local check with a stand-in for Supabase's auth schema
# (supabase/tests/00_local_supabase_shim.sql). It does not test the hosted
# Supabase project, PostgREST or Supabase Auth.
set -euo pipefail
# --explain also prints the plans used inside get_statement.
explain=0
[ "${1:-}" = "--explain" ] && explain=1
here="$(cd "$(dirname "$0")/.." && pwd)"
# Uses PG_BIN if set, otherwise the newest PostgreSQL installed under
# /usr/lib/postgresql (Debian and Ubuntu layout, including GitHub's runners).
# Supabase runs PostgreSQL 15 or later, so older servers are refused.
if [ -n "${PG_BIN:-}" ]; then
  bin="$PG_BIN"
else
  bin="$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -t/ -k4,4n | tail -n 1)"
fi
if [ -z "$bin" ] || [ ! -x "$bin/initdb" ] || [ ! -x "$bin/psql" ]; then
  echo "No PostgreSQL server found. Install one, or set PG_BIN to its bin folder." >&2
  exit 1
fi
major="$("$bin/initdb" --version | sed -E 's/^[^0-9]*([0-9]+).*/\1/')"
if ! [[ "$major" =~ ^[0-9]+$ ]] || [ "$major" -lt 15 ]; then
  echo "PostgreSQL $major at $bin is too old; Supabase uses 15 or later." >&2
  exit 1
fi
echo "Using $("$bin/initdb" --version) from $bin"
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
psql() { "${run_as[@]}" "$bin/psql" -h "$work" -p "$port" -U postgres -d postgres -v ON_ERROR_STOP=1 -q "$@"; }
psql -f "$here/supabase/tests/00_local_supabase_shim.sql"
for m in "$here"/supabase/migrations/*.sql; do psql -f "$m"; done
for t in "$here"/supabase/tests/[1-9]*_test.sql; do psql -f "$t"; done
if [ "$explain" = 1 ]; then psql -f "$here/supabase/explain/statement_plan.sql"; fi
