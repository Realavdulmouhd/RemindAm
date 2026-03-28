# Handoff

## Current state

- **Published:** `main` at `e55cf660d4d11a916d3b23cdc7ca009d60e20c25` (M2). Signed by the maintainer's key `SHA256:fZRJBDUkP/D0QSvLvPGOfVCb0NzegopjKBQ80Xzss3c`.
- **Pending:** batch package `remindam-batch-2026-12-02` (four ordered patches). It replaces the unapplied `remindam-batch-2026-12-01` package and the never-applied `remindam-m2-3.patch` and `remindam-m2-4.patch`.
- **Device evidence:** RemindAm Test 1.0.0 (3) runs on the maintainer's Android phone; restart persistence reported by the maintainer. Nothing in the pending batch has run on a device.
- **Website:** https://remindam.pages.dev (Cloudflare Pages, deploys `main`).

## What the batch adds

1. Brand A (Tally close) everywhere, design polish, export and restore.
2. WhatsApp reminders (schema 2).
3. Supabase schema, RLS, functions, statement page (tested on local PostgreSQL and jsdom).
4. Google sign-in, sync engine (schema 3), sync status, statement links.

## Decisions

ADR-0001 stack · 0002 navigation · 0003 local ledger · 0004 Android backup (proposed, awaiting decision) · 0005 export and restore · 0006 server authorization and sync · 0007 owner sign-in.

## Blocked on the maintainer

1. Review and publish the batch with its runbook.
2. Cloud setup (`docs/cloud-setup.md`): Supabase project, migration, Google OAuth clients, repository variables, `web/public/config.js`.
3. Device checks (end of `docs/platform-checklist.md`).
4. Decisions: Android backup policy (ADR-0004), licence, iOS route (no Mac assumed).

## Known gaps

- Nothing tested against hosted Supabase or Google yet.
- iOS sign-in needs an iOS OAuth client ID and URL scheme.
- Exports are not encrypted; no independent cloud backup; no app lock.
- No account deletion flow in the app yet (privacy page says to contact support).
- No rate limit on the statement function beyond Supabase's own.

## Working arrangement (permanent)

Agents do not commit. They deliver one versioned ZIP per batch with ordered patches, checksums, trees, proposed messages and timestamps, test results and a PowerShell runbook. The maintainer applies, signs with their own SSH key and pushes. No force-pushes or history rewrites.
