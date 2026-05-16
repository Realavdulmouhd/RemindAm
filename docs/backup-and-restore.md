# Backup and restore

Four separate things, often confused:

| Capability | Status | What it protects against |
|---|---|---|
| Local save | Built | App closed or phone restarted |
| Export (book file, CSV) | Built | Lost or replaced phone, if the owner saved the file somewhere else |
| Cloud sync and recovery | Built; tested with a fake server and local PostgreSQL, not yet on a phone or the hosted project | Lost phone, once the owner signed in and sync ran |
| Independent cloud backup | Not built; no budget yet | Mistakes or deletions that sync would copy everywhere |

Supabase's free plan does not include automatic backups and pauses inactive projects, so synced data in Supabase is not, by itself, a recoverable backup.

## Exporting

Settings → Export book. "Share book file" opens the system share sheet with `remindam-<date>.remindam.json`; "Share spreadsheet (CSV)" shares two CSV files. **Exports are not encrypted.** Anyone with the file can read customer names, phone numbers, notes and balances.

## Restoring

Settings → Restore from a book file, or "I have a RemindAm book file" on a new phone.

1. The app checks the whole file. A damaged, edited, oversized or newer-version file is refused and nothing changes.
2. It shows the file's shop, date, counts and total, and warns if the file is a different book or older than the phone's book.
3. Replacing an existing book needs a confirmation tick.
4. The book is rebuilt in a separate file and checked (counts and every balance) before it replaces the current one.
5. The previous book is kept. Settings → Undo last restore puts it back.

## Recovering from the cloud on a new phone

On the welcome screen of a phone with no book: "Sign in to restore my book". The button appears only in builds with cloud settings.

1. The owner signs in with the Google account used on the old phone.
2. The app asks the server for that account's shop (`my_shop`). If there is none, it says so and the phone stays empty.
3. It builds the book in a separate file: the shop, then every page of `pull_changes` until the cursor reaches the end. Each page carries the customers its entries need, so a customer always arrives before its entries.
4. The rebuilt book must have nothing waiting to upload. Only then does it replace the empty one. The empty book is kept as `pre-recovery-*` in the backups folder and is not offered as an undo.
5. Any failure, including a dropped connection part way, leaves the phone as it was. The owner can try again.

The recovered book stays linked to the same account and keeps syncing. Recovery restores what the cloud had at its last sync. Changes the old phone never synced are lost with it.

## Platform backup (Android)

Still the platform default. ADR-0004 proposes a policy and awaits a decision. Phone-to-phone transfer has not been tested and is not promised.

## Evidence

Automated tests (assistant's container, 2026-12-01): round trip into a fresh database with matching checksum and balances; refusal of empty, non-JSON, truncated, edited, other-format, newer-version, oversized and incomplete files; rule violations; a failure part way leaving the database empty; CSV formula and Unicode handling; restore and undo through the real file store; the screens with a fake file picker and share sheet. Not yet tried on a phone.

Recovery tests (assistant's container, 2026-12-05): a lost phone syncs, then edits a customer in a second sync; a new install recovers with pull pages of 500 and of 1 entry and matches the old book's content checksum and every balance, with an empty outbox and one server shop; sync continues afterwards; no cloud book; a dropped connection after three pages leaves the phone empty and a retry succeeds; signed out; a phone that already has a book is refused. The onboarding screen is tested with a fake account service. Removing the customers-for-entries change from the fake server makes the recovery tests fail with a foreign key error, as they should. Database tests check the same rule in `pull_changes` on PostgreSQL 16, 17 and 18.
