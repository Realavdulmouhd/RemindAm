# ADR-0005: Export and restore by whole-book replacement

**Status:** Accepted, 2026-12-01

## Context

Before cloud sync exists, an owner who loses or replaces a phone loses the book. Export must work offline, with no account. Restore must never mix two books or double a financial effect, and must survive a failure part way.

## Decision

- **Book file** (`*.remindam.json`): versioned JSON (`format: remindam-book`, `version: 1`) holding the shop, customers and entries with their IDs, timestamps, versions and correction links. A SHA-256 over the canonical content rejects truncated or edited files. Files over 40 MB are refused before parsing.
- **Validation before any change**: the same rules the database enforces (amount range, effect matches type, reversals mirror their original, an entry cancelled at most once, links point at real records, sane timestamps).
- **Replacement, not merge**: restore builds the file's book in a separate database file, checks record counts and every customer's balance against the file, then swaps files. The previous database file is kept whole under `backups/pre-restore-<time>.sqlite`. Settings offers "Undo last restore".
- **Confirmation**: replacing an existing book needs an explicit checkbox. The review shows when the file is a different book and how many entries on the phone are missing from the file. Restoring a file identical to the current book does nothing.
- **Sync readiness**: every restored record gets an outbox row. Entry IDs stay the same, so the server ignores entries it already holds; customer versions let the server keep the newer copy.
- **CSV** (entries and customers): for spreadsheets only. UTF-8 with a byte order mark, RFC 4180 quoting, and a leading apostrophe on any text cell that starts with `= + - @`, tab or carriage return. Amounts are exact decimals from integer kobo.
- **No encryption** in version 1. The export sheet says so.

## Alternatives

- **Merge** a file into the current book: needs per-record conflict rules and risks double entries. Rejected for version 1.
- **Delete and re-insert inside the current database**: needs the immutability triggers turned off during restore. Rejected; a file swap keeps them on.
- **Password-encrypted export**: worthwhile, but key handling and recovery need their own design. Later.

## Consequences

A restore discards, from the active book, entries made after the export. They stay in the pre-restore copy until the next restore replaces that copy. Only the latest pre-restore copy can be undone from the app.

## Revisit when

Sync ships (restore must then reconcile with the server), or owners ask to combine books.
