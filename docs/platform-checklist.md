# Platform checklist

Levels: **Impl** = implemented · **Build** = compiled in CI · **Sim** = simulator or emulator test · **Device** = tested on a physical phone.
Each filled cell names its evidence. Blank means not done.

CI evidence:
- M0: [run 46367219640](https://github.com/Realavdulmouhd/RemindAm/actions/runs/46367219640) on `922923c` (tree `c586fba`). The published `4e58731` has the same tree but no run of its own.
- M1: [run 46398967018](https://github.com/Realavdulmouhd/RemindAm/actions/runs/46398967018) on the published `f3a84a0` (tree `382f422`). All three jobs passed.
- M2: [run 46513178561](https://github.com/Realavdulmouhd/RemindAm/actions/runs/46513178561) on the published `e55cf66` (tree `3081312`). See the M2 table for per-job results.

## Milestone 0 (tree c586fba)

| Item | Android Impl | Android Build | Android Device | iOS Impl | iOS Build | iOS Sim | iOS Device |
|---|---|---|---|---|---|---|---|
| App launches, shows RemindAm | yes | run 46367219640 | | yes | run 46367219640 | | |
| Three tabs keep their state | yes | run 46367219640 | | yes | run 46367219640 | | |
| Back behavior (Android system back, iOS back swipe) | yes | run 46367219640 | | yes | run 46367219640 | | |
| Bottom bar: Material (Android), glass approximation (iOS) | yes | run 46367219640 | | yes | run 46367219640 | | |
| iOS solid bar under Reduce Transparency (Swift channel) | n/a | n/a | n/a | yes | run 46367219640 (compiled) | | |
| Reduce Motion removes slide | yes | run 46367219640 | | yes | run 46367219640 | | |
| Light and dark appearance | yes | run 46367219640 | | yes | run 46367219640 | | |
| Bundled SQLite opens and writes | yes | run 46367219640 | | yes | run 46367219640 | | |

## Milestone 1 (commit f3a84a0)

| Item | Android Impl | Android Build | Android Device | iOS Impl | iOS Build | iOS Sim | iOS Device |
|---|---|---|---|---|---|---|---|
| First launch asks for shop name | yes | run 46398967018 | | yes | run 46398967018 | | |
| Create and edit customer, optional phone | yes | run 46398967018 | | yes | run 46398967018 | | |
| Credit and Paid entries in kobo | yes | run 46398967018 | | yes | run 46398967018 | | |
| Balance, negative balance, Home total from positive balances | yes | run 46398967018 | | yes | run 46398967018 | | |
| Search and ordering | yes | run 46398967018 | | yes | run 46398967018 | | |
| Persistent history after closing the app | yes | run 46398967018 | reported by maintainer on RemindAm Test 1.0.0 (3), 2026-11-30 | yes | run 46398967018 | | |
| Correction: change amount or cancel | yes | run 46398967018 | | yes | run 46398967018 | | |
| Double tap on Save records once | yes | run 46398967018 | | yes | run 46398967018 | | |
| "This phone only" status | yes | run 46398967018 | | yes | run 46398967018 | | |
| Failed save shows a safe message, keeps the input, allows retry | yes | run 46398967018 | | yes | run 46398967018 | | |
| Forms usable with keyboard open, small screen, large text | yes | run 46398967018 | | yes | run 46398967018 | | |

### Android device observations (maintainer's screenshots, 2026-11-30)

Phone model and Android version not yet reported. M1 APK installed and running, Settings shows "1.0.0 (2) · io.github.realavdulmouhd.remindam".

Seen in screenshots: onboarding screen; a shop "Testing" with customer "Tester1" and a displayed balance of ₦189,100; Home, Customers and Settings render; the customer picker and New customer form render with the keyboard open, and the New customer action shows above the keyboard.

Not yet confirmed: offline saving, balance arithmetic, corrections, data after a restart, large text, dark and light switching, device details. No M1 row is marked device-tested.

## Milestone 2 (commit e55cf66)

| Item | Android Impl | Android Build | Android Device | iOS Impl | iOS Build | iOS Sim | iOS Device |
|---|---|---|---|---|---|---|---|
| RemindAm launcher icon (Android adaptive with monochrome, iOS all sizes) | yes | run 46513178561 | | yes | run 46513178561 | | |
| Home total keeps system text size and wraps at commas | yes | run 46513178561 | | yes | run 46513178561 | | |
| Settings plain copy, Diagnostics section | yes | run 46513178561 | | yes | run 46513178561 | | |
| Shared input style, total card, Home section label | yes | run 46513178561 | | yes | run 46513178561 | | |
| Test builds: `.test` app ID, "RemindAm Test" label, stable key in CI | yes | run 46513178561 (stable key, expected certificate; app ID from build config) | | n/a | n/a | n/a | n/a |
| Website 404 page | n/a | live check: 404 on `e55cf66` | | n/a | | | |

Shared Dart tests run on Linux and cover both platforms' Dart code, but they are not device evidence.

## Android phone checklist (about 5 minutes)

Install `remindam-debug-apk-2` from run 46398967018 (app version line ends in `(2)`). If the M0 app is installed, uninstall it first; M1 uses a new database file and the M0 demo screens are gone.

1. Open RemindAm. Enter a shop name. Tap **Start my book**. Home shows ₦0 and "No customers yet."
2. Tap **Add your first customer**. Enter a name, leave phone empty. Tap **Add customer**.
3. Tap **Credit**, type `4500`, add a note, tap **Save credit**. A message says "Saved on this phone". Balance shows ₦4,500 owes.
4. Tap **Paid**, type `5000`, tap **Save paid**. Balance shows ₦500 with "has credit".
5. Go Home. Total owed shows ₦0, and a line says customers hold ₦500 credit.
6. Open the customer. Tap the ₦4,500 line, choose **Change the amount**, type `5000`, save. Balance shows ₦0, "settled". The old line is struck through.
7. Swipe the app away from recent apps. Reopen. Everything above is still there.
8. Turn on airplane mode and repeat step 3. It saves the same way.
9. Set the phone's font size to the largest setting. Open Record, tap the amount field: the Save button stays visible above the keyboard. Repeat for New customer and a correction. Reset the font size.
10. Report: phone model, Android version, the "App version" line from Settings, and pass or fail per step.

### RemindAm Test observations (maintainer's report and screenshots, 2026-11-30)

- Installed RemindAm Test 1.0.0 (3), package `io.github.realavdulmouhd.remindam.test`, next to the M1 app.
- Created shop "Abdul SHOP", customer "Muhammad", one credit of ₦5,000; Home, Customer, Customers and Settings render.
- **Reported by the maintainer:** after closing and reopening the app, the records were still there.
- Not yet confirmed: offline saving, payments and their arithmetic, corrections, update over an earlier test build, large text, light mode.

## RemindAm Test install checklist (about 5 minutes)

Keep the M1 **RemindAm** app installed. It holds the Testing book and cannot be updated in place.

1. Download `remindam-test-apk-stable-<run>` from the CI run and install the APK inside it.
2. The phone now shows two icons: **RemindAm** (old, Flutter icon) and **RemindAm Test** (new ledger icon). Open RemindAm once: the Testing book is still there.
3. Open RemindAm Test. It starts empty with the shop setup screen. Create a shop and one customer with a credit.
4. Settings → Details for support shows `1.0.0 (3) · io.github.realavdulmouhd.remindam.test`.
5. Check: Home total readable, search works, Settings copy reads "Saved on this phone. Cloud backup isn’t available yet."
6. Optional: set the largest font size and check Home and the Credit form.
7. When the next CI build arrives, install it over RemindAm Test. It must install as an update, and the data from step 3 must still be there.
8. Report: phone model, Android version, pass or fail per step, and anything that looked wrong.

## Batch 2026-12-02 (published as `d7f1ce0`)

"Build" means the CI build passed on `d7f1ce0` ([run 47532660439](https://github.com/Realavdulmouhd/RemindAm/actions/runs/47532660439)): Android test APK `Signing: stable`, certificate `ee07bdc8…5c5d`, package `io.github.realavdulmouhd.remindam.test`, version 1.0.0 (4); iOS simulator and unsigned device compile. A build is not a device test.

| Item | Android Impl | Android Build | Android Device | iOS Impl | iOS Build | iOS Sim | iOS Device |
|---|---|---|---|---|---|---|---|
| Tally close icons (adaptive, themed, iOS set) | yes | pass | | yes | pass | | |
| Onboarding with brand mark and restore option | yes | pass | | yes | pass | | |
| Export book file and CSV via share sheet | yes | pass | | yes | pass | | |
| Restore with review, confirmation, undo | yes | pass | | yes | pass | | |
| WhatsApp reminder (wa.me) | yes | pass | | yes | pass | | |
| Google sign-in and sync (needs cloud setup) | yes | pass | | blocked: iOS client ID and URL scheme | pass | | |
| Statement link create, share, turn off | yes | pass | | yes | pass | | |

Shared Dart tests cover the logic for both platforms; they are not device evidence.

## Batch device checklist (about 10 minutes, RemindAm Test)

1. Install the new test APK over RemindAm Test. It must install as an update and keep "Abdul SHOP". Do not uninstall anything.
2. The launcher shows the new Tally icon for RemindAm Test.
3. Settings → Export book → Share book file → save it to your Google Drive or email it to yourself.
4. Add one entry. Settings → Restore from a book file → pick the saved file. Read the warning, tick the box, Replace my book. The entry you just added is gone.
5. Settings → Undo last restore. The entry is back.
6. Give a customer your own WhatsApp number, open them, Remind on WhatsApp → Open WhatsApp. WhatsApp opens with the message; do not send it to anyone else.
7. Report pass or fail per step, with the phone model and Android version.

## Batch 2026-12-05 (unpublished package)

| Item | Android Impl | Android Build | Android Device | iOS Impl | iOS Build | iOS Sim | iOS Device |
|---|---|---|---|---|---|---|---|
| Restore a synced book on a new phone from onboarding | yes | | | yes, but iOS sign-in is off until its client ID and URL scheme exist | | | |
| Google sign-in nonce | yes | | | yes | | | |

Shared Dart tests cover both platforms' logic; they are not device evidence. The nonce reaches Google through the `google_sign_in` Android and iOS plugins, which no test here exercises.

## Recovery device checklist (about 15 minutes, needs cloud setup)

Use test data only. This needs two Android phones, or one phone and a second Google account that can be added to the OAuth testers.

1. On phone A, in RemindAm Test, sign in with Google (Settings) and wait for "Synced". Note the number of customers, the Home total and two customers' balances.
2. On phone B, install the same RemindAm Test APK. On the welcome screen tap **Sign in to restore my book** and pick the same Google account.
3. Expect "Restored <shop>: N customers and M entries." N, M, the Home total and both balances must match phone A.
4. On phone B, add a ₦100 payment. On phone A, tap Settings → Sync now. The payment appears on phone A.
5. On a phone with no book, sign in with a Google account that never synced. Expect "No book was found in the cloud for this Google account", and the welcome screen stays.
6. Report pass or fail per step, with the phone models and Android versions.

If only one phone is available: steps 2 and 3 need a phone with no RemindAm Test book. Do not uninstall RemindAm Test to get one; ask for another way first.
