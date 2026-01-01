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
- [ ] Statement site deployed on a free address and headers verified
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
- [ ] CI green on the M1 patch (Linux, Android, macOS)
- [ ] Android device checklist passed
- [ ] iOS simulator or device run
