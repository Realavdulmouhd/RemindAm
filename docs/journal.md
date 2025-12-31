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
