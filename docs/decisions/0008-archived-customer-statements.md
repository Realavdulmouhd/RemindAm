# ADR-0008: Statement links for archived customers

**Status:** Proposed, 2026-12-05. Built into the server migration `20261205000100`; it takes effect when that migration is applied.

## Context

Customers have an `archived_at` field in the app, the book file, sync and the server. The app has no archive action yet, but archived customers already drop out of Home and the customer list. A statement link is a bearer link: anyone who holds it sees the customer's name, balance and history. Owners archive customers they no longer deal with, often ones who have settled or moved away, and are unlikely to remember a link they sent months earlier.

## Options

1. **Links keep working.** Nothing to build. A forgotten link keeps showing a customer the owner has put away, and the owner sees no sign of it in the app.
2. **Archiving revokes links for good.** Simple to reason about, but unarchiving by mistake, or to correct something, means sending a new link, and the customer's old one never comes back.
3. **Links pause while archived.** The server answers an archived customer's link like a revoked one. Unarchiving brings the same link back. The owner can still turn the link off for good.

## Decision

Option 3. Archiving is reversible in the data model, so its effect on links is reversible too, and the safe state applies while the customer is archived.

- `get_statement` returns the same empty answer for an archived customer as for an unknown or revoked link, so the page shows "This link is not valid or the shop has turned it off".
- Unarchiving makes the link work again. Revoking stays permanent.
- When an archive action is added to the app, its confirmation must say that statement links stop working while the customer is archived.

## Evidence

`supabase/tests/20_recovery_and_statements_test.sql` on local PostgreSQL 16, 17 and 18: the link works, then answers empty after the customer is synced with `archivedAt`, then works again after the customer is synced without it.
