# Notes for coding agents

Read `HANDOFF.md` first, then `docs/product.md`.

- Money is integer kobo. Never use `double` for money.
- Ledger entries are append-only. Corrections are linked reversal entries.
- A save commits locally in one SQLite transaction before any network call.
- Every feature targets Android and iOS. Record results per platform in `docs/platform-checklist.md`. Android results are not iOS evidence.
- Never commit secrets, signing keys, real customer data or exports.
- Do not add assistant credits or signatures to commits, code or docs.
- Report only results you observed. Link CI runs as evidence.
- Commands: `cd app && flutter analyze --fatal-infos && flutter test`.
