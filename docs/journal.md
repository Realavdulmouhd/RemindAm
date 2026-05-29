# Journal

Only observed facts. Dates are UTC.

## 2026-11-30

- Confirmed the target repository is `Realavdulmouhd/RemindAm`. It is public, has no commits, branches, issues, pull requests, releases, workflows or licence. Nothing to preserve or migrate. No content, so no secrets to find.
- The assistant's cloud container reached the Flutter release feed and pub.dev. The Android SDK host `dl.google.com` was blocked, so APKs must be built in CI.
- Installed Flutter 3.50.1 stable (Dart 3.14.0) in the container after checking the archive's SHA-256 against the release feed.
- Created `app/` with Android and iOS targets. Android application ID and iOS bundle ID: `io.github.realavdulmouhd.remindam` (provisional until the first signed pilot build).
- Checked package support on pub.dev (see ADR-0001). `sqlite3_flutter_libs` is end-of-life; `sqlite3` 3.x bundles SQLite itself.
- Checked Liquid Glass status: not in Flutter stable (flutter/flutter#170310 open). Built a labelled custom approximation behind `NavStyle` (ADR-0002).
- `flutter analyze --fatal-infos`: no issues. `flutter test`: 43 passed (35 money parsing and formatting, 8 shell widget tests).
- A widget test found a 62-pixel overflow in the Credit and Paid buttons at 360 dp width. Fixed.
- Not yet done: any CI run, any APK or iOS build, any device test, website deployment.

## 2026-11-30 (later)

- The maintainer published commit `4e58731` (tree `c586fba`), signed with SSH key `SHA256:fZRJBDUkP/D0QSvLvPGOfVCb0NzegopjKBQ80Xzss3c`. GitHub reports the signature as valid. It replaced `922923c`, which has the same tree.
- CI [run 46367219640](https://github.com/Realavdulmouhd/RemindAm/actions/runs/46367219640) ran on `922923c` and passed all three jobs: checks (43 tests), Android debug APK (170,628,612 bytes; artifact `remindam-debug-apk-1`, 89,126,190 bytes zipped, expires 2026-12-03 06:39 UTC), and iOS simulator build plus unsigned device build (Runner.app 18.0 MB, Xcode 26.6). No run exists for `4e58731`.
- The debug APK's size says nothing about a release APK's size. It has not been measured.
- `remindam.pages.dev` does not resolve. The website is not deployed.
- The assistant's uncommitted files matched tree `c586fba` exactly. The working branch now points at `4e58731`.
- Built the M1 local ledger: Drift schema 1 (shops, customers, entries, outbox) with immutability and correction triggers, a repository with atomic writes, onboarding, customer create and edit, Credit and Paid entry, history, corrections, and an honest "This phone only" status. Demo fixtures are removed from the app.
- Added drift 2.35.4, drift_dev 2.35.3, build_runner 2.17.1, flutter_riverpod 3.5.0, uuid 4.6.0.
- In the assistant's container: `flutter analyze --fatal-infos` clean; `flutter test` 80 passed. Not yet built in CI or run on any device.
- A widget test hang turned out to be the test harness closing Drift from real time while queries ran in fake time. Fixed in the harness.

## 2026-11-30 (M1 review fixes)

- The maintainer reviewed the first M1 patch (`bd003bfb…`), confirmed its checksum and resulting tree, and asked for three fixes before applying it. That patch was not applied.
- Every save flow (onboarding, shop, customer, entry, correction) now catches any failure, not only rule errors. Storage and SQLite errors show one safe message, keep the typed values, re-enable Save, and never show success. Only the error type is logged.
- Failure tests use a temporary SQLite trigger that aborts the outbox insert, so the real transaction rolls back. Tests confirm no partial entry or outbox rows and that retry succeeds.
- Bottom-sheet forms share one layout: fields scroll, Save stays pinned above the keyboard. Tests cover a 320 x 568 dp screen with a 260 dp keyboard at 1x, 1.5x and 2x text.
- Layout tests found real overflows at large text: the Home header, the status chip, and list rows whose amounts pushed names off screen. Rows now stack the amount under the name at large text sizes. Lists got end padding so the Android Record button no longer covers the last row.
- In the assistant's container: format check clean, `flutter analyze --fatal-infos` clean, `flutter test` 108 passed. Not yet built in CI or run on any device.

## 2026-11-30 (M1 published)

- The maintainer applied `remindam-m1-r2.patch`, signed locally and pushed `f3a84a0` (tree `382f422`, parent `4e58731`). The signature's key is `SHA256:fZRJ…3c`; GitHub reports it valid. Author and committer are the maintainer. Both dates read 2026-01-02T00:00:00+08:00, as the maintainer requested for that commit; the work and the run happened on 2026-11-30.
- [CI run 46398967018](https://github.com/Realavdulmouhd/RemindAm/actions/runs/46398967018) ran on `f3a84a0`. Checks passed (format, generated code current, analysis, 108 tests). Android debug APK built: 173,715,856 bytes, artifact `remindam-debug-apk-2` (92,219,735 bytes zipped, expires 2026-12-03 10:24 UTC). iOS simulator build and unsigned device build passed (Runner.app 19.0 MB, Xcode 26.6).
- Cloudflare Pages deployed `f3a84a0` (check "Deploy successful", preview `ba24be38.remindam.pages.dev`). The container could not reach `pages.dev` at first; the maintainer approved a personal environment "RemindAm" that allows `remindam.pages.dev` and `ba24be38.remindam.pages.dev`.
- Header check results are in `docs/deployment.md`. `/s` and `/s/` return `private, no-store` and `noindex, nofollow`. Unknown paths return 200 with the landing page; a 404 page is in the follow-up patch.
- No device test yet on any platform.

## 2026-11-30 (first device run, M2 work)

- The maintainer sent screenshots of M1 running on a physical Android phone: onboarding, a shop "Testing", customer "Tester1" with ₦189,100 shown, Home, Customers, Settings, the customer picker and the New customer form above the keyboard. Settings showed version 1.0.0 (2). Phone model and Android version were not reported. Nothing else about device behavior is confirmed.
- The maintainer asked to drop the 1.4x cap from `remindam-m2-1.patch` before applying it. That patch was not applied; `remindam-m2-2.patch` replaces it.
- Found that CI signed each debug APK with a key generated fresh on that run's runner. The installed M1 app can therefore never be updated in place. Test builds now get the `.test` app ID so they install beside M1, and CI signs them with a stable key from repository secrets once the maintainer creates it. A recipe for creating the key with Git for Windows' OpenSSL was checked here with a throwaway key; Java keytool read it.
- Drew a launcher icon (ledger page with a tick badge) with a script, generated Android adaptive, monochrome and legacy icons and all iOS sizes. The adaptive foreground stays inside the 66 dp safe zone (measured radius 0.294 of the canvas, limit 0.306).
- Home's total now keeps the system text size and wraps after thousands commas. Settings copy simplified; details moved into Diagnostics. Shared filled input style.
- Rendered screenshots in the test environment at 1x and 2x text (Roboto loaded from the Flutter SDK). Flutter's test renderer draws shadows as solid outlines, so the Record button's black outline in those images is not real.
- Proposed an Android backup policy (ADR-0004). Not implemented.

## 2026-11-30 (M2 published)

- The maintainer created the Android test key, added both repository secrets, applied `remindam-m2-2.patch`, signed locally and pushed `e55cf66` (tree `3081312`, parent `f3a84a0`). Signature key `SHA256:fZRJ…3c`, GitHub reports it valid. Both dates read 2026-01-02T01:00:00+08:00 as the maintainer chose; the work and the run happened on 2026-11-30.
- [CI run 46513178561](https://github.com/Realavdulmouhd/RemindAm/actions/runs/46513178561) on `e55cf66` passed all three jobs. Checks: 119 tests. Android: `Signing: stable`, certificate SHA-256 `ee07bdc8…5c5d`, equal to the fingerprint the maintainer gave; APK 173,782,901 bytes; artifact `remindam-test-apk-stable-3` (92,278,816 bytes zipped, expires 2026-12-03 21:13 UTC). iOS: simulator build and unsigned device build passed (Runner.app 19.1 MB, Xcode 26.6), so the new icon set compiles.
- The `.test` app ID is confirmed from the build configuration in `e55cf66`, not from the APK: the artifact download host is blocked from the assistant's container. The follow-up patch makes CI print the package name, version and label from the APK and fail on a wrong package or a changed key.
- Cloudflare deployed `e55cf66` (preview `9519646e.remindam.pages.dev`). `/nonexistent` now returns 404; `/s` and `/s/` still return `private, no-store` and `noindex, nofollow`.

## 2026-11-30 (RemindAm Test on device, brand exploration)

- The maintainer installed RemindAm Test 1.0.0 (3), package `…remindam.test`, created "Abdul SHOP" with customer "Muhammad" and a ₦5,000 credit, and reported that the records stayed after closing and reopening the app. Screenshots show Home, Customer, Customers and Settings. Nothing else about device behaviour is confirmed.
- `remindam-m2-3.patch` is still unapplied; the next patch stacks on its tree (`647ab137`).
- Explored three logo directions (Tally close, Folded R, Round trip) as SVG masters with outlined wordmarks in Fraunces, Bricolage Grotesque and Manrope (all SIL OFL 1.1). Dropped a folded-corner idea (Evernote, stock document icons) and a string-on-finger idea (Google Keep) after searching. No trademark search done.
- Design fixes from the screenshots: Record hidden on Android Settings, Diagnostics no longer repeats the version, balance words "owes you", "has credit", "settled" with clearer screen-reader labels, row amounts bounded and wrapping. A new test found a 3.8 px overflow on a 320 dp screen when a customer owed ₦98,765,432.10; fixed by bounding the amount column.
- In the assistant's container: format clean, analysis clean, 126 tests passed. Not yet built in CI or run on a device.

## 2026-12-01 (batch: brand, export, reminders, server, sync)

- The maintainer chose brand direction A (Tally close) and asked for larger batches with one package and one publishing run.
- Remote `main` unchanged at `e55cf66`. `remindam-m2-3.patch` and `remindam-m2-4.patch` were never applied; their changes are included in this batch.
- Brand: refined the mark (heavier strokes, a real cut-out gap round the diagonal, no slivers; the build checks this). Generated Android legacy, adaptive and themed icons, iOS icons, favicon, touch icons and a social card from `design/brand/build_brand.py`.
- Export and restore: versioned JSON book file with checksum, CSV for spreadsheets, restore by whole-book replacement with a kept pre-restore copy and undo.
- WhatsApp reminders: Nigerian number normalisation, polite draft from the real balance, wa.me link, local "WhatsApp last opened" log (schema 2).
- Server: Supabase schema, RLS, write functions, pull cursor, statement links with hashed tokens; tested on a local PostgreSQL 16 with a stand-in auth schema. Statement page rewritten; tested with Node 22 and jsdom.
- Sync and account: sync engine (schema 3), Google sign-in through Supabase (off until configured), secure session storage, sync status, statement link creation, links in reminders only when synced.
- Bugs found by tests and fixed during the batch: pull `hasMore` was always true when a page had rows; a weak correction test used an invalid UUID; the engine linked a book to an account before the server accepted it; a 3.8 px overflow with very large amounts; a generated migration test with empty placeholder data.
- In the assistant's container: Flutter analysis clean; Flutter tests, database tests and statement page tests all passed (counts in the package manifest). Not yet built in CI, not run against hosted Supabase, not run on a phone.

## 2026-12-02 (batch revision before publishing)

- The maintainer checked the 2026-12-01 package against its checksums and did not apply it. This revision replaces it.
- Statement paging: `get_statement` sorted by recorded time, creation time and ID but paged by recorded time alone, so entries sharing a recorded time could be skipped. On a local PostgreSQL, the old function showed 51 of 132 entries when 130 shared one time. It now pages with a cursor holding the full sort key, and the page sends it back unchanged. New database and page tests cover that case.
- `STATEMENT_BASE_URL` was read by the app but never passed by CI. CI now passes it, an empty value means the default page, and a new CI step reports whether each cloud setting is set without printing it.
- `docs/cloud-setup.md` rewritten from the code: no OAuth redirect URIs or Supabase redirect URLs are needed for the ID-token sign-in; iOS needs its own client and a URL scheme in Info.plist, and CI refuses `GOOGLE_IOS_CLIENT_ID` until that scheme is present. The Supabase documentation could not be reached from the container, so dashboard labels are unconfirmed.
- `publish-batch.ps1` rewritten: Git and ssh-keygen resolved as applications by absolute path, full package validation, fetch and push URLs checked separately, commits made in a disposable worktree, each signature verified against the maintainer's public key and fingerprint, messages compared with the package. Requested commit times changed to 01:17, 17:42, 08:26 and 20:13 Perth time on the same four dates.
- In the assistant's container: results are in the package's TEST-RESULTS.md. Not yet built in CI, not run against hosted Supabase, not run on a phone.

## 2026-12-05 (2026-12-02 batch published; next batch)

- The maintainer ran Validate and `-Publish` in Windows PowerShell 5.1.26100 and pushed `main` at `d7f1ce0` (tree `dc2d792`).
- [App run 47532660439](https://github.com/Realavdulmouhd/RemindAm/actions/runs/47532660439) on `d7f1ce0` passed: 220 tests; Android test APK package `io.github.realavdulmouhd.remindam.test`, version 1.0.0 (4), label "RemindAm Test", `Signing: stable`, certificate SHA-256 `ee07bdc8…5c5d`; iOS simulator and unsigned device compile. Cloudflare Pages deployed it.
- [Server run 47532660444](https://github.com/Realavdulmouhd/RemindAm/actions/runs/47532660444) failed in "Database authorization tests": `tool/test_database.sh: line 18: /usr/lib/postgresql/16/bin/initdb: No such file or directory`, exit 127. The statement page tests passed. The script now uses the newest installed PostgreSQL, refuses anything below 15, and prints the version. It passed locally on PostgreSQL 16.15 and in Docker on 17.12 and 18.7.
- Recovery on a new phone: the welcome screen offers "Sign in to restore my book". A new server function `my_shop` returns the owner's shop. `pull_changes` now sends, with each page, the customers that page's entries refer to. Before this, a fresh phone could receive an entry before its customer (the customer having a later change number after an edit) and fail on the foreign key. A test that syncs an edit separately showed this failure with the old server behaviour, and passes with the new one.
- Google sign-in sends a nonce: SHA-256 to `GoogleSignIn.initialize`, raw value to `signInWithIdToken`. Unit tests only; no real sign-in on either platform yet.
- `config.js` is written at the Cloudflare Pages build by `web/build-config.mjs` from Pages variables. It refuses secret and service-role keys and URLs outside `*.supabase.co`. Not yet run on Cloudflare: the build command and variables are maintainer steps.
- Statement index on `(customer_id, recorded_at desc, created_at desc, id desc)`. On PostgreSQL 16, `auto_explain` showed both statement pages using it with no sort.
- Proposed ADR-0008 (archived customers' links pause and return on unarchive) and ADR-0009 (production ID `io.github.realavdulmouhd.remindam.app`, upload key plus Play App Signing). Removed a committed Python cache file.
- In the assistant's container: results in the package's TEST-RESULTS.md. Nothing in this batch has run on a phone or against the hosted Supabase project.
