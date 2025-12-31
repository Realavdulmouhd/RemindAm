# Handoff

**Milestone:** M0, environment proof. Code and docs written; nothing built in CI or tested on a device yet.

**Repository:** `Realavdulmouhd/RemindAm` (public). Working branch: `claude/focused-dirac-sp3cnc`.

**Decisions:** ADR-0001 (Flutter 3.50.1, sqlite3 3.x, Drift next, Riverpod, Supabase, Cloudflare Pages). ADR-0002 (tabs Home, Customers, Settings plus an Add button; iOS glass is a labelled approximation). App ID `io.github.realavdulmouhd.remindam` is provisional.

**Checks passed (assistant container, 2026-11-30):** `flutter analyze --fatal-infos` clean; `flutter test` 43 passed.

**Known gaps:** no CI run yet; Swift method channel never compiled; website not deployed; drift not added yet; database not encrypted.

**Commits:** the developer chose patch-only. The assistant leaves work uncommitted and writes a patch; the developer applies it and makes a commit signed with their own SSH key.

**Waiting on the developer:**
1. Apply the M0 patch, commit with your signing key, push.
2. Create the Cloudflare Pages project.
3. Install the APK and run docs/platform-checklist.md.
4. Mac: macOS version and free disk space. iPhone: model and iOS version. Android phone: model, Android version, free storage.

**Next task:** push, get CI green on all three jobs, then M1 (Drift ledger schema).
