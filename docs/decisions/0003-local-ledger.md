# ADR-0003: Append-only local ledger with stored effects

**Status:** Proposed, 2026-11-30 (awaiting review)

## Context

Money records must be exact, survive crashes, never be silently edited, and later sync without duplicates.

## Decision

- Drift over `sqlite3` 3.x, with a typed schema and a committed schema snapshot.
- Entries are immutable. Corrections are linked reversal entries plus an optional replacement, written in one transaction.
- Each entry stores a signed `effect_kobo`. Triggers check it against the type and, for reversals, against the original.
- Balances are computed with `SUM(effect_kobo)`. No cached balance column.
- Each write also writes an outbox row in the same transaction.
- Entry IDs are created when the form opens, so a double save is a no-op.
- One shop book per phone.

Details: [data-model.md](../data-model.md).

## Alternatives

- **A cached balance column on customers:** faster on huge books, but it is a second source of truth that can disagree. Revisit if a real book gets slow.
- **Computing the effect from type at read time:** reversals would then need a join to their original on every balance query. Storing the effect, with trigger checks, keeps the queries simple.
- **Editing entries in place:** rejected. It hides history and breaks sync.

## Consequences

Correcting anything adds rows. History grows, and the UI must show cancelled entries clearly.

## Revisit when

Balance queries exceed about 100 ms on a pilot phone, or multi-device editing is planned.
