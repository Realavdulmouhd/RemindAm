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
- [ ] Same checks pass in CI
- [ ] Android debug APK builds in CI
- [ ] iOS simulator build and unsigned device compile pass on macOS CI
- [x] Build types and signing requirements documented (environment.md)
- [ ] Android install tested on the developer's phone
- [x] Route to physical iPhone testing identified (Xcode free Personal Team on the developer's Mac)
- [ ] Statement site deployed on a free address and headers verified
- [ ] Navigation prototype checked on devices (glass approximation on iOS, Material on Android)
- [ ] Evidence links recorded in the journal and handoff
