# Backup and restore

Four separate things, often confused:

| Capability | Status | What it protects against |
|---|---|---|
| Local save | Built | App closed or phone restarted |
| Export (book file, CSV) | Built | Lost or replaced phone, if the owner saved the file somewhere else |
| Cloud sync | Not built yet | Lost phone, once the owner signs in and sync has run |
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

## Platform backup (Android)

Still the platform default. ADR-0004 proposes a policy and awaits a decision. Phone-to-phone transfer has not been tested and is not promised.

## Evidence

Automated tests (assistant's container, 2026-12-01): round trip into a fresh database with matching checksum and balances; refusal of empty, non-JSON, truncated, edited, other-format, newer-version, oversized and incomplete files; rule violations; a failure part way leaving the database empty; CSV formula and Unicode handling; restore and undo through the real file store; the screens with a fake file picker and share sheet. Not yet tried on a phone.
