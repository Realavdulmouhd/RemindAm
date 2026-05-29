# Handoff

## Current state

- **Published:** `main` at `d7f1ce0ef29946b90176b518fc586363d6bd4c73` (tree `dc2d792`), the 2026-12-02 batch in four commits. Signed by the maintainer's key `SHA256:fZRJBDUkP/D0QSvLvPGOfVCb0NzegopjKBQ80Xzss3c`.
- **CI on `d7f1ce0`:** App workflow passed (220 tests; stable-signed `.test` APK 1.0.0 (4); iOS compiles). Server workflow failed in the database job: `tool/test_database.sh` assumed PostgreSQL 16 and the runner has another version. The pending batch fixes it.
- **Pending:** batch package `remindam-batch-2026-12-05`.
- **Device evidence:** RemindAm Test 1.0.0 (3) runs on the maintainer's Android phone; restart persistence reported by the maintainer. Nothing from the 2026-12-02 or 2026-12-05 batches has run on a device.
- **Website:** https://remindam.pages.dev (Cloudflare Pages, deploys `main`).

## What the pending batch adds

1. CI fix: the database tests use the newest installed PostgreSQL (15 or later).
2. Restore a synced book on a new phone from the welcome screen; server migration `20261205000100` (`my_shop`, `pull_changes` sends the customers each page needs, statement index, archived links pause).
3. Google sign-in nonce on both platforms.
4. `config.js` written at the Cloudflare Pages build from environment variables.
5. Proposed ADR-0008 (archived customers' links) and ADR-0009 (production app ID and release signing). Python caches removed and ignored.

## Decisions

ADR-0001 stack · 0002 navigation · 0003 local ledger · 0004 Android backup (proposed, awaiting decision) · 0005 export and restore · 0006 server authorization and sync · 0007 owner sign-in · 0008 archived customers' statement links (proposed) · 0009 production app ID and release signing (proposed).

## Blocked on the maintainer

1. Review and publish the batch with its runbook.
2. Cloud setup (`docs/cloud-setup.md`): Supabase project, both migrations, Google OAuth clients, repository variables, Cloudflare Pages build command and variables.
3. Device checks (end of `docs/platform-checklist.md`), including the recovery checklist.
4. Decisions: ADR-0004, ADR-0008, ADR-0009 (including whether to pay for a Google Play developer account), licence, iOS route (no Mac assumed).

## Known gaps

- Nothing tested against hosted Supabase or Google yet; no real sign-in on either platform.
- iOS sign-in needs an iOS OAuth client ID and URL scheme.
- Recovery restores only what the cloud had at the last sync.
- Exports are not encrypted; no independent cloud backup; no app lock.
- No archive action in the app yet; ADR-0008 covers what happens to links when one arrives.
- No account deletion flow in the app yet (privacy page says to contact support).
- No rate limit on the statement function beyond Supabase's own.
- Release signing not set up; release builds still use the debug key and must not be shared.

## Working arrangement (permanent)

Agents do not commit. They deliver one versioned ZIP per batch with ordered patches, checksums, trees, proposed messages and timestamps, test results and a PowerShell runbook. The maintainer applies, signs with their own SSH key and pushes. No force-pushes or history rewrites.
