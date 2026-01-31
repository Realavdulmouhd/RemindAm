# Local data model (schema 2)

Source: `app/lib/src/ledger/ledger_db.dart`. Snapshots: `app/drift_schemas/ledger/drift_schema_v1.json`, `drift_schema_v2.json`.

All IDs are client-generated UUID v4 strings, so a record keeps its identity when cloud sync arrives. All times are UTC milliseconds since the epoch and are shown in Africa/Lagos (UTC+1, no daylight saving).

## Business tables

**shops**: `id`, `owner_id` (empty until the owner links an account), `name`, `phone`, `created_at`, `updated_at`, `version`. One shop book per phone.

**customers**: `id`, `shop_id`, `name`, `phone` (optional), `created_at`, `updated_at`, `version`, `archived_at`. `version` increases on every edit; sync will use it to detect conflicting edits.

**entries**: `id`, `customer_id`, `type` (`credit`, `paid`, `reversal`), `amount_kobo` (1 to 10,000,000,000), `effect_kobo`, `note`, `recorded_at`, `created_at`, `reverses_entry_id`, `corrects_entry_id`.

- `effect_kobo` is the signed change to the balance: `+amount` for credit, `-amount` for paid, minus the original's effect for a reversal.
- A balance is `SUM(effect_kobo)` over a customer's entries. No cached balance is stored, so there is nothing to drift out of step.
- `recorded_at` is when the owner says it happened. `created_at` is when this phone wrote the row. Neither will decide sync order; the server will assign that.
- History order: `recorded_at`, then `created_at`, then `id`. Equal times always sort the same way.

## Local implementation table

**outbox**: one row per write that still needs to reach the cloud: `seq`, `op_id` (unique idempotency key), `kind` (`shop.upsert`, `customer.upsert`, `entry.insert`), `entity_id`, `created_at`, `attempts`. Rows are written in the same transaction as the record. Sync does not exist yet, so nothing removes them.

**reminder_events** (schema 2): `id`, `customer_id`, `opened_at`, `balance_kobo`. One row each time the owner opens WhatsApp with a reminder. It records only what the app knows: WhatsApp opened, for that balance. It is local only: not exported and not synced.

## Rules the database enforces

Triggers and constraints apply no matter which code path writes:

- Entries cannot be updated or deleted.
- `amount_kobo` must be in range, and `type` must be one of the three values.
- A credit's effect must equal `+amount` and a payment's must equal `-amount`.
- A reversal must point at an existing non-reversal entry for the same customer with the same amount and the opposite effect.
- `reverses_entry_id` is unique, so an entry can be reversed only once.
- Foreign keys are on.

## Corrections

A correction is one transaction holding:
1. a reversal that cancels the original's effect, and
2. optionally, a replacement entry with the right amount, the original's date and note, and `corrects_entry_id` set.

The original stays visible, marked as cancelled. A reversal cannot be reversed. To undo a wrong correction, the owner records a new entry. A replacement can be corrected again, because it is an ordinary entry.

## Duplicate saves

Each entry form creates its entry ID once, when it opens. Saving the same form twice finds the existing row and changes nothing. Two separate forms with the same amount create two entries, because both sales are real.

## Migrations

`schemaVersion` is 2. Upgrades use Drift's generated step-by-step helper (`ledger_db.steps.dart`); 1 → 2 creates `reminder_events`. Released steps are never edited. CI fails if a schema snapshot or generated code is out of date. A database from a newer app version is refused instead of guessed at.

Tested: a schema 1 book (shop, customer, credit, payment, correction, outbox row, immutability triggers) upgrades to schema 2 with every row intact and the triggers still active.

## Not built yet

Statement-sharing fields (Milestone 5), server cursors and sync state (Milestone 4), local encryption (assessment pending).
