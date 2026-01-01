# ADR-0004: Android backup policy

**Status:** Proposed, 2026-11-30. Not implemented. Awaiting the maintainer's decision.

## Context

The app does not set `android:allowBackup`, so Android's default applies: the app's private files, including `ledger.sqlite`, can be copied by

- **Cloud backup** to the user's Google account, if the user has it switched on, and restored on a new phone or reinstall.
- **Device-to-device transfer** when setting up a new phone (for example Samsung Smart Switch or Google's transfer), on Android 12 and later.

Neither path has been tested with RemindAm. Neither is a recovery feature the app can promise: the user controls both, the app cannot see whether a backup exists or when it last ran, and restores happen silently.

### Privacy

The database holds customer names, phone numbers, notes and debts. Cloud backup copies them into the shop owner's Google account. Google documents encryption for these backups when the phone has a screen lock; I have not verified the current details. The shop owner did not opt in inside RemindAm, and the privacy notice does not mention it yet.

### Restore behavior

A restore puts an older copy of the whole book on the phone with no warning. Entries recorded after that backup are missing, and the app cannot tell.

### Future sync

Once cloud sync exists, a restored old database brings its outbox and old cursor with it. Entry IDs make re-sending safe (one financial effect per ID), but a restored copy could also look like the current book while the server holds newer records. Sync must treat the server as the source after sign-in, and must never treat restored rows as new entries.

## Proposal

**Until cloud sync and backup exist (pilot phase):**
- Exclude the database from **cloud backup**: an unseen, untested copy of customer debts in a Google account is a privacy cost with no promise behind it.
- Allow **device-to-device transfer**: it moves the book to a replacement phone the owner sets up in person, which is the main recovery path a local-only app has. It stays labelled untested until it is tried on real phones.
- Say both in the privacy notice and onboarding copy.

Mechanism: `android:dataExtractionRules` for Android 12+ (separate `cloud-backup` and `device-transfer` sections), and `android:fullBackupContent` for Android 11 and older, which has no separate transfer rule and so would exclude the database entirely.

**After sync and backup ship:**
- Exclude the database from both paths. Recovery comes from signing in and syncing, which RemindAm can test and report on.
- Keep a "signed in on a new phone" flow that downloads the book instead of trusting a restored file.

## Alternatives

- **Leave the default:** gives free cloud copies but untested, invisible, and stale-on-restore. Rejected for customer data.
- **Exclude everything now:** simplest and most private, but losing a phone or switching phones then always loses the book before sync exists.
- **Encrypt the database and allow backup:** the key must live in Android Keystore, which does not travel in backups, so restored data would be unreadable. Needs the encryption design first.

## Revisit when

Cloud sync is built, local database encryption is decided, or pilot shops report phone replacement.
