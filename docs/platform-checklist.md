# Platform checklist

Levels: **Impl** = implemented · **Build** = compiled in CI · **Sim** = simulator or emulator test · **Device** = tested on a physical phone.
Each filled cell names its evidence. Blank means not done.

CI evidence so far: [run 46367219640](https://github.com/Realavdulmouhd/RemindAm/actions/runs/46367219640), on commit `922923c` (tree `c586fba`). The published commit `4e58731` has the same tree but no CI run of its own.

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

## Milestone 1 (uncommitted patch, not yet built in CI)

| Item | Android Impl | Android Build | Android Device | iOS Impl | iOS Build | iOS Sim | iOS Device |
|---|---|---|---|---|---|---|---|
| First launch asks for shop name | yes | | | yes | | | |
| Create and edit customer, optional phone | yes | | | yes | | | |
| Credit and Paid entries in kobo | yes | | | yes | | | |
| Balance, negative balance, Home total from positive balances | yes | | | yes | | | |
| Search and ordering | yes | | | yes | | | |
| Persistent history after closing the app | yes | | | yes | | | |
| Correction: change amount or cancel | yes | | | yes | | | |
| Double tap on Save records once | yes | | | yes | | | |
| "This phone only" status | yes | | | yes | | | |
| Failed save shows a safe message, keeps the input, allows retry | yes | | | yes | | | |
| Forms usable with keyboard open, small screen, large text | yes | | | yes | | | |

Shared Dart tests run on Linux and cover both platforms' Dart code, but they are not device evidence.

## Android phone checklist (about 5 minutes)

Use a fresh install. If the M0 app is installed, uninstall it first; M1 uses a new database file and the M0 demo screens are gone.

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
