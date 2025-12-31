# Platform checklist

Levels: **Impl** = implemented · **Build** = compiled in CI · **Sim** = simulator or emulator test · **Device** = tested on a physical phone.
Mark each cell with the evidence (CI run link, date, phone model and OS). Blank means not done.

## Milestone 0

| Item | Android Impl | Android Build | Android Device | iOS Impl | iOS Build | iOS Sim | iOS Device |
|---|---|---|---|---|---|---|---|
| App launches, shows RemindAm | yes | | | yes | | | |
| Three tabs keep their state | yes | | | yes | | | |
| Back behavior (Android system back, iOS back swipe) | yes | | | yes | | | |
| Add Entry sheet: amount validation | yes | | | yes | | | |
| Bottom bar: Material (Android), glass approximation (iOS) | yes | | | yes | | | |
| iOS solid bar under Reduce Transparency | n/a | n/a | n/a | yes | | | |
| Reduce Motion removes slide | yes | | | yes | | | |
| Light and dark appearance | yes | | | yes | | | |
| Bundled SQLite opens, writes, survives relaunch (Settings → Storage check) | yes | | | yes | | | |
| App version shown in Settings | yes | | | yes | | | |

Shared Dart tests (run on Linux, apply to both platforms' Dart code but are not device evidence): 43 passed in the assistant's container on 2026-11-30.

## Android phone checklist (about 3 minutes)

1. Install the APK. Open RemindAm.
2. Home shows "Demo data · not saved", ₦50,140.50 total, Yusuf Abdullahi first.
3. Tap Amina Bello. Tap Settings tab, then Home tab. Amina's page is still open.
4. Press system back. Home list shows. Go to Customers tab, press back: Home shows.
5. Tap Record. Type `1.234`: an error shows. Type `1250.5`: ₦1,250.50 shows. Save is disabled.
6. Settings → Storage check shows "SQLite 3.x · 1 write". Close the app fully, reopen: it shows "2 writes".
7. Switch the phone to dark mode. Text stays readable.
8. Report: phone model, Android version, pass or fail per step, and the "App version" line.
