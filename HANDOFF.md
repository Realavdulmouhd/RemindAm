# Handoff

## Current state

- **Milestone:** M2 published and green in CI. RemindAm Test runs on the maintainer's phone; restart persistence reported by the maintainer. Brand direction awaiting choice.
- **Repository:** `Realavdulmouhd/RemindAm` (public), branch `main`.
- **Published head:** `e55cf660d4d11a916d3b23cdc7ca009d60e20c25`, tree `308131225335c30e0cfdb66ffbd3fba26d1567a7`, parent `f3a84a0`. Signed with the maintainer's key `SHA256:fZRJBDUkP/D0QSvLvPGOfVCb0NzegopjKBQ80Xzss3c`; GitHub reports it valid.
- **CI evidence:** run 46513178561 on `e55cf66`: checks (119 tests), Android test APK signed with the stable test key (certificate `EE:07:…:5C:5D`), iOS simulator and unsigned device builds all passed. Artifact `remindam-test-apk-stable-3` expires 2026-12-03 21:13 UTC.
- **Website:** https://remindam.pages.dev, Cloudflare Pages under the maintainer's account, deploys `main` automatically. `e55cf66` deployed; unknown paths return 404. Results in `docs/deployment.md`. The statement service is a stub.
- **Cloud environment:** personal environment "RemindAm" allows `remindam.pages.dev` and `ba24be38.remindam.pages.dev` so sessions can check the site.

## Decisions

- ADR-0001: Flutter 3.50.1, sqlite3 3.x, Drift, Riverpod, Supabase (later), Cloudflare Pages.
- ADR-0002: tabs Home, Customers, Settings, plus an Add button. The iOS bar is a labelled blur approximation, not Liquid Glass.
- ADR-0003 (proposed, awaiting the maintainer's review): append-only entries with stored signed effects, linked corrections, outbox written in the same transaction.
- App ID `io.github.realavdulmouhd.remindam` stays provisional until the first signed pilot build.

## Pending patches (apply in order)

1. `remindam-m2-3.patch` on `e55cf66` (tree after: `647ab137`): CI checks the APK's package and test key; M2 evidence in docs.
2. `remindam-m2-4.patch` on top of 1: design fixes from the device screenshots, three logo directions with SVG masters (`design/brand/`, `docs/brand.md`), roadmap and backlog (`docs/roadmap.md`), design review (`docs/design-review.md`), device observations.

## Known gaps

- Android: M1 seen running in screenshots; no behavior check reported yet. iOS: no device or simulator run.
- The installed M1 app was signed with a throwaway CI key and cannot be updated in place. Test builds install beside it as RemindAm Test (`docs/android-signing.md`).
- No cloud sync, owner account, backup or export. Records live only on the phone.
- The local database is not encrypted.
- Android backup is still the platform default. ADR-0004 proposes a policy; awaiting decision.
- No licence chosen.
- At 1.5x and 2x text on a 320 dp screen, Home's search needs one scroll; tested as reachable.

## Working arrangement (permanent)

Agents do not commit. They hand over a binary patch with its SHA-256, base commit, changed-file summary, test results and a proposed message. The maintainer applies it with Git only and signs locally. No force-pushes or history rewrites without explicit instruction.

## Accounts the maintainer owns or must create

| Service | Purpose | When | Cost |
|---|---|---|---|
| GitHub | Code, CI, issues | Exists | Free (public repo) |
| Cloudflare | Website on `remindam.pages.dev` | Exists, deployed | Free plan |
| Supabase | Owner sign-in and cloud records | M3 | Free plan; check limits before relying on it |
| Support email | Pilot support and privacy contact | Before pilot | Free mailbox |
| Google Play Console | Clean Android installs and updates | Decide before pilot | One-time fee; confirm current amount first |
| Apple Developer Program | TestFlight, wider iOS installs | Optional | Annual fee; confirm first |

Create each under the maintainer's own account. Grant collaborators scoped access only.

## Waiting on the maintainer

1. Choose a brand direction (A, B or C in `docs/brand.md`), or ask for changes.
2. Apply `remindam-m2-3.patch`, then `remindam-m2-4.patch`. Say which timestamps, if any, the commits should carry; none is assumed.
3. Report phone model, Android version, and the remaining RemindAm Test checks (offline, payment, correction, update over a previous test build).
4. Decide the Android backup policy (ADR-0004).
5. iOS route: no Mac is assumed. Say if one becomes available, and the iPhone model and iOS version.
6. Licence: pending. No open-source licence is added until the maintainer decides.

## Next task

After the brand choice: apply it (launcher icons, favicon, in-app header). Then start feature 1 in `docs/roadmap.md`: portable export and tested restore.
