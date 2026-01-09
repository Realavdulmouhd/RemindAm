# Milestones

Each milestone covers Android and iOS. "Done" needs evidence, not files.

| # | Result | Key acceptance |
|---|---|---|
| M0 | Both platforms build; Android installs; site live | See below |
| M1 | Local ledger: customers, credit, paid, corrections, Drift schema with migrations | Ledger tests; save survives app kill on both platforms |
| M2 | Design slice finished: Home, Customer ledger, Add Entry, light/dark, offline and pending states | Device check on Android; simulator plus device (if signing allows) on iOS |
| M3 | Owner sign-in and recovery; Supabase schema with RLS | Cross-shop access tests fail as they should |
| M4 | Sync: outbox, idempotent RPCs, server cursor | Duplicate send, lost response and interrupted pull tests |
| M5 | Statement links and WhatsApp reminders | Revoked link stops working; no private fields returned |
| M6 | Export, backup, restore | Restore into a clean environment and reconcile balances |
| M7 | Signed Android pilot build; iOS pilot route decided | Pre-release checklist passed |

The 7-day target applies to a cross-platform prototype. Pilot readiness is judged separately. Real shop records wait for M3, M4 and M6 checks.

## M0 acceptance

- [x] Read-only repository audit (empty repository; nothing to preserve)
- [x] Stack and package compatibility checked (ADR-0001)
- [x] Flutter app with Android and iOS targets
- [x] Shared analysis and starter tests pass in the assistant's container (43 tests)
- [x] Same checks pass in CI (run 46367219640, commit 922923c, same tree as 4e58731)
- [x] Android debug APK builds in CI (same run)
- [x] iOS simulator build and unsigned device compile pass on macOS CI (same run)
- [x] Build types and signing requirements documented (environment.md)
- [ ] Android install tested on the developer's phone
- [x] Route to physical iPhone testing identified (Xcode free Personal Team on the developer's Mac)
- [x] Site deployed on remindam.pages.dev and headers verified (docs/deployment.md). Statement service is a stub
- [ ] Navigation prototype checked on devices (glass approximation on iOS, Material on Android)
- [x] Evidence links recorded in the journal and handoff

## M1 acceptance

- [x] Versioned Drift schema with committed snapshot (schema 1)
- [x] Shop, customer create and edit, optional phone
- [x] Credit and Paid in integer kobo; atomic save with outbox row
- [x] Balances computed from entries; negative balances shown; Home total from positive balances
- [x] Search and ordering
- [x] Linked corrections (reverse, or reverse and replace)
- [x] Duplicate save protection
- [x] Storage failures in every save flow: safe message, input kept, retry works, no partial rows
- [x] Forms reachable with keyboard open on a 320 x 568 dp screen at 1x, 1.5x and 2x text
- [x] Tests: 108 passing in the assistant's container (ledger, schema, money, time, failures, layout, widget flows)
- [x] CI green on M1 (run 46398967018, commit f3a84a0)
- [ ] Android device checklist passed
- [ ] iOS simulator or device run

## M2 acceptance (in progress)

- [x] Launcher icon for Android (adaptive, monochrome, legacy) and iOS (all asset catalog sizes), drawn by `app/tool/icons/make_icons.py`
- [x] Home total respects system text size: no cap, wraps at thousands commas, tested at 1x, 1.5x and 2x on 320 dp
- [x] Settings copy simplified; implementation details in Diagnostics
- [x] Stable test signing in CI, test app ID beside M1 (needs the maintainer's key and secrets to take effect)
- [x] Android backup policy proposed (ADR-0004), not implemented
- [x] CI green on M2 (run 46513178561, commit e55cf66), Android signed with the stable test key
- [ ] Test APK installs next to M1 on the maintainer's phone; second test build updates the first and keeps data
- [ ] Design slice reviewed on a device: Customer ledger, Add Entry, light and dark, local-only state
- [ ] iOS: simulator or device run (no Mac assumed)
