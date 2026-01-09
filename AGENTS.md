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

## Delivery

- Work in complete feature batches. Deliver one versioned ZIP per batch: ordered patches with SHA-256, start and end trees, proposed commit messages and timestamps in a separate manifest, test results, account setup, limitations, a device checklist and a PowerShell runbook. Include an aggregate review diff marked review-only.
- Do not send a new download for each small fix. Keep internal checkpoints so an interrupted session loses nothing.
- Group account setup questions into one checklist. Continue independent work while waiting.
- Requested Git timestamps are metadata. The journal keeps the real dates of work, tests and deployments.

## Code quality

- Clear names, small cohesive functions, explicit invariants, strong types, predictable errors, minimal dependencies.
- No broad catches that hide defects, no silent failures, no layers without a purpose, no comments that repeat the code.
- Keep money, ledger rules, storage, sync and presentation separate. Record consequential decisions as short ADRs.
- Never log names, phone numbers, notes, balances, tokens or credentials.
- Label unfinished integrations. A screen that exists is not a finished feature.

## Writing

Apply Orwell's rules first, then remove filler, stock phrases, repetition, inflated claims and corporate language. This covers replies, docs, UI text, comments, commit messages and store copy. No em dashes. First person only for decisions the maintainer has adopted. Never invent experiences, checks, feedback or credentials.
