# Supabase

Schema, policies and functions for RemindAm's cloud copy. Migrations are plain SQL in `migrations/`, applied in file-name order.

## Applying to a project

Use your own free Supabase project. In the dashboard: SQL Editor → New query → paste `migrations/20261201000100_core.sql` → Run. It needs the `auth` schema Supabase creates, so run it on Supabase, not on a plain database.

Never paste `tests/00_local_supabase_shim.sql` into a Supabase project. It is a local stand-in for testing only.

## Testing locally

`tool/test_database.sh` starts a throwaway PostgreSQL cluster, loads the local stand-in, applies the migrations and runs `tests/*_test.sql`. It uses the newest PostgreSQL under `/usr/lib/postgresql` (or `PG_BIN`), needs version 15 or later, and does not touch any Supabase project. CI runs the same script.

## Keys

The project URL and the publishable (anon) key are public: the app and the statement page use them. The service-role key bypasses every policy. It must never appear in the app, the website, this repository or chat.
