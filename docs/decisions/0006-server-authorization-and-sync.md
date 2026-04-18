# ADR-0006: Server authorization and sync protocol

**Status:** Accepted, 2026-12-01

## Context

The phone's book is the source of each record. The server must store copies per owner, never mix owners, never double a financial effect, and give the phone a reliable way to fetch changes. Supabase exposes tables and functions over PostgREST to anyone holding the publishable key, so authorization must live in PostgreSQL.

## Decision

- **Reads**: Row Level Security on every table. An owner can SELECT only rows of their own shop. Anonymous users can read nothing.
- **Writes**: no INSERT, UPDATE or DELETE grants. All writes go through `SECURITY DEFINER` functions with `search_path = ''` that take the owner from `auth.uid()`, never from the request: `push_shop`, `push_customer`, `push_entries`, `create_statement_link`, `revoke_statement_links`. Default `EXECUTE` is revoked from `PUBLIC`; each function is granted to one role.
- **Ownership cannot move**: a shop keeps its owner; a customer keeps its shop; an entry must name a customer of the caller's shop.
- **Append-only entries**: triggers refuse UPDATE and DELETE (except the cascade when an owner's account is deleted). Check constraints and a trigger enforce the same amount, effect and reversal rules as the phone.
- **Idempotency**: an entry already on the server is skipped if identical (a retry after a lost response) and refused if its ID was reused for different content.
- **Corrections**: the phone sends a reversal and its replacement in one `push_entries` call, which is one transaction. No reader sees half a correction.
- **Edits to shop and customer details**: the higher `version` wins. Equal or older versions are ignored and the server reports its version, so a restored old export cannot overwrite newer details.
- **Pull cursor**: one server sequence, `change_seq`, stamps every accepted row. Each shop's writes take an advisory lock, so within a shop the sequence order matches commit order. `pull_changes(shop, after, limit)` returns rows after the cursor in pages, and a cursor the phone can store and resume from. The phone clock never orders sync.
- **One shop per account** for now. Live editing from several phones is out of scope.

## Alternatives

- **Direct table writes guarded by RLS policies**: possible, but harder to keep entries append-only and to check cross-table ownership in one place.
- **Timestamps as the cursor**: transactions can commit out of timestamp order and phones can have wrong clocks.
- **Last write wins for everything**: would let a stale copy overwrite financial records. Rejected for entries; versions decide only shop and customer details.

## Evidence

`tool/test_database.sh` runs the migrations and `supabase/tests/10_authorization_test.sql` on a throwaway local PostgreSQL (15 or later; checked on 16, 17 and 18) with a local stand-in for Supabase's `auth` schema and roles. Checked on 2026-12-01: two owners cannot read or write each other's rows through IDs, direct table writes are refused, anonymous callers can only call `get_statement`, retries do not double entries, reused IDs are refused, invalid entries and reversals are refused, a correction applies whole or not at all, entries cannot be edited or deleted, older versions do not win, paged pulls deliver every row once and resume from a cursor, and every `SECURITY DEFINER` function has a fixed `search_path`. Not yet run on the hosted Supabase project.

## Revisit when

A second phone per shop is needed, or a shop outgrows one advisory lock.
