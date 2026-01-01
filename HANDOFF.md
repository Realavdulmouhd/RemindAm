# Handoff

## Current state

- **Milestone:** M1 published and green in CI. M1 runs on the maintainer's Android phone (screenshots only; behavior checks pending). M2 in an unapplied patch.
- **Repository:** `Realavdulmouhd/RemindAm` (public), branch `main`.
- **Published head:** `f3a84a0c2caafb8e2d1c00937465f589e4757825`, tree `382f422b997eab64259203fadb0078dd2666d0ed`, parent `4e58731`. Signed with the maintainer's key `SHA256:fZRJBDUkP/D0QSvLvPGOfVCb0NzegopjKBQ80Xzss3c`; GitHub reports it valid.
- **CI evidence:** run 46398967018 on `f3a84a0`: checks (108 tests), Android debug APK, iOS simulator and unsigned device builds all passed. Artifact `remindam-debug-apk-2` expires 2026-12-03 10:24 UTC.
- **Website:** https://remindam.pages.dev, Cloudflare Pages under the maintainer's account, deploys `main` automatically. `f3a84a0` deployed. Headers checked; results in `docs/deployment.md`. The statement service is a stub.
- **Cloud environment:** personal environment "RemindAm" allows `remindam.pages.dev` and `ba24be38.remindam.pages.dev` so sessions can check the site.

## Decisions

- ADR-0001: Flutter 3.50.1, sqlite3 3.x, Drift, Riverpod, Supabase (later), Cloudflare Pages.
- ADR-0002: tabs Home, Customers, Settings, plus an Add button. The iOS bar is a labelled blur approximation, not Liquid Glass.
- ADR-0003 (proposed, awaiting the maintainer's review): append-only entries with stored signed effects, linked corrections, outbox written in the same transaction.
- App ID `io.github.realavdulmouhd.remindam` stays provisional until the first signed pilot build.

## Pending patch (on top of f3a84a0)

`remindam-m2-2.patch` replaces the unapplied `remindam-m2-1.patch`. It adds: the 404 page and deployment evidence; the launcher icon; a Home total that keeps the system text size and wraps at commas (no cap); simplified Settings with Diagnostics; stable test signing with the `.test` app ID; ADR-0004 (backup policy, proposed); `docs/android-signing.md`.

## Known gaps

- Android: M1 seen running in screenshots; no behavior check reported yet. iOS: no device or simulator run.
- The installed M1 app was signed with a throwaway CI key and cannot be updated in place. Test builds install beside it as RemindAm Test (`docs/android-signing.md`).
- Unknown website paths return 200 until the 404 page deploys.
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

1. Report phone model, Android version, free storage, and the M1 checklist results.
2. Review `remindam-m2-2.patch`. Say which timestamp, if any, the next commit should carry; none is assumed.
3. Create the Android test key and add the two GitHub secrets (`docs/android-signing.md`).
4. Decide the Android backup policy (ADR-0004).
5. iOS route: no Mac is assumed. Say if one becomes available, and the iPhone model and iOS version.
6. Licence: pending. No open-source licence is added until the maintainer decides.

## Next task

Continue M2: the design slice on both platforms (Home, Customer ledger, Add Entry, navigation, light and dark, local-only and pending states), keep Home search on screen at large text, and the Android Auto Backup decision.
