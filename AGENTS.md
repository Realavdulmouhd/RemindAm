# Notes for coding agents

Read `HANDOFF.md` first, then `docs/product.md` and `docs/data-model.md`.

## Engineering rules

- Money is integer kobo. Never use `double` for money.
- Ledger entries are append-only. Corrections are linked reversal entries (see `docs/data-model.md`).
- A save commits locally, in one SQLite transaction with its outbox row, before any network call.
- Every schema change bumps `schemaVersion`, adds an `onUpgrade` step, and commits the new snapshot from `dart run drift_dev make-migrations`. Never edit a released migration step.
- Every feature targets Android and iOS. Record results per platform in `docs/platform-checklist.md`. Android results are not iOS evidence. A compile is not a device test.
- Do not claim sync, backup, export or encryption exist until they are built and tested.
- Test data lives under `test/` only. Never ship sample customers in the app.
- Never commit secrets, signing keys, real customer data or exports.
- Report only results you observed. Link CI runs as evidence.

## Commands

```bash
cd app
dart run build_runner build      # after changing Drift tables
dart run drift_dev make-migrations
flutter analyze --fatal-infos
flutter test
```

## Commits and signing

- Agents do not commit. They leave changes uncommitted and hand over a binary patch, its SHA-256, the base commit, and a proposed commit message.
- The maintainer (Abdulrahman Suleiman) applies the patch and signs the commit locally with the maintainer's own SSH key. Agents never generate, request, copy or substitute a signing key, and never disable signing.
- Check author, committer and signing key separately. A Verified badge from another key does not count.
- Never force-push, rewrite published history or reset branches without the maintainer's explicit instruction.
- Git signing keys, Android app-signing and upload keys, and Apple certificates are separate things.
- No assistant credits, generated-by footers or signatures in commits, code or docs.

## Writing

Plain words, active voice, no filler, no em dashes, no slogans. Docs describe concrete behavior and tradeoffs. First person only for decisions the maintainer has reviewed and adopted.
