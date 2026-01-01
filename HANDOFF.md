# Handoff

## Current state

- **Milestone:** M1, local ledger. Code complete in an uncommitted patch (second revision, after review). Not yet built in CI or run on a device.
- **Repository:** `Realavdulmouhd/RemindAm` (public), branch `main`.
- **Published base:** `4e5873104382947927da565c39004f093784289a`, tree `c586fba7a902247de66cf4b6b25f8644a50ea493`. Signed with the maintainer's key `SHA256:fZRJBDUkP/D0QSvLvPGOfVCb0NzegopjKBQ80Xzss3c`; GitHub reports the signature as valid.
- **CI evidence:** run 46367219640 passed all three jobs on `922923c`, which has the same tree as `4e58731`. No CI run exists for `4e58731` itself.

## Decisions

- ADR-0001: Flutter 3.50.1, sqlite3 3.x, Drift, Riverpod, Supabase (later), Cloudflare Pages.
- ADR-0002: tabs Home, Customers, Settings, plus an Add button. The iOS bar is a labelled blur approximation, not Liquid Glass.
- ADR-0003 (proposed, awaiting the maintainer's review): append-only entries with stored signed effects, linked corrections, outbox written in the same transaction.
- App ID `io.github.realavdulmouhd.remindam` stays provisional until the first signed pilot build.

## Checks passed (assistant container, 2026-11-30, on the M1 patch)

`dart format` check clean, `flutter analyze --fatal-infos` clean, `flutter test` 108 passed. Generated Drift code and the schema snapshot are stable on regeneration.

## Known gaps

- M1 not built in CI. The Android debug APK from run 46367219640 is the M0 demo, not M1.
- No device test on Android or iOS for any milestone.
- Website not deployed.
- No cloud sync, owner account, backup or export. Records live only on the phone.
- The local database is not encrypted.
- Android Auto Backup is on by default, so Android may copy the database to the user's Google account backup. Decide before the pilot whether to allow, exclude or encrypt it.
- No licence chosen.
- At 2x text on a 320 dp screen, Home's search row sits below the fold and needs a scroll. Revisit in the M2 design slice.

## Working arrangement (permanent)

Agents do not commit. They hand over a binary patch with its SHA-256, base commit, changed-file summary, test results and a proposed message. The maintainer applies it with Git only and signs locally. No force-pushes or history rewrites without explicit instruction.

## Accounts the maintainer owns or must create

| Service | Purpose | When | Cost |
|---|---|---|---|
| GitHub | Code, CI, issues | Exists | Free (public repo) |
| Cloudflare | Website on `*.pages.dev` | Now | Free plan |
| Supabase | Owner sign-in and cloud records | M3 | Free plan; check limits before relying on it |
| Support email | Pilot support and privacy contact | Before pilot | Free mailbox |
| Google Play Console | Clean Android installs and updates | Decide before pilot | One-time fee; confirm current amount first |
| Apple Developer Program | TestFlight, wider iOS installs | Optional | Annual fee; confirm first |

Create each under the maintainer's own account. Grant collaborators scoped access only.

## Waiting on the maintainer

1. Review and apply the M1 patch, sign and push. Temporary timestamp instructions for this one commit are below.
2. Create the Cloudflare Pages project and report the address it gives.
3. Android phone: model, Android version, free storage, and whether the M0 APK was installed. Then run the checklist in `docs/platform-checklist.md` on the M1 APK.
4. Mac: macOS version, free disk space, whether Xcode is installed. iPhone: model and iOS version.
5. Choose a licence, or say to keep the code all rights reserved for now.

## Next task

After the M1 push: read the CI run, fix failures, then start M2 (design slice polish on both platforms) and the Android Auto Backup decision.

---

## Temporary: requested timestamp for the next commit only

The maintainer asked that the next implementation commit (M1) record author and committer time **2026-01-02 00:00:00 +0800 (Australia/Perth)**. This is requested Git metadata, not the date the work happened. Do not reuse it for later commits; ask again.
