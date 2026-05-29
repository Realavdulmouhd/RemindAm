# Development environment and build types

## Loop

1. Change code. The assistant works in a cloud container that has Flutter 3.50.1, so it can run `flutter analyze` and `flutter test` there. It cannot build an APK there because the Android SDK download host is blocked. github.dev can be used for small edits; it has no terminal and cannot build.
2. Push. `.github/workflows/app.yml` runs for any change under `app/` or to the workflow itself:
   - Linux: format, analyze, tests
   - Linux: Android debug APK
   - macOS: iOS simulator build and unsigned device compile
   Documentation-only changes start no build.
3. Read failures in the Actions log.
4. Download the APK from the run's **Artifacts** section (`remindam-test-apk-stable-<run>`). It is kept for 3 days. See `docs/android-signing.md` for why the key matters.
5. Install it on the Android phone and run the checklist in [platform-checklist.md](platform-checklist.md).
6. Record the result in [journal.md](journal.md).

A browser preview proves nothing about Android or iOS storage, plugins, installation or background behavior.

## Cost

The repository is public, and GitHub documents standard hosted runners (Linux and macOS) as free for public repositories. Source being public never permits secrets or customer data in it. If the repo becomes private, macOS minutes count ten times against a small monthly allowance, and iOS CI would need to be cut back.

## Android build types

| Type | Signed with | Who may install it |
|---|---|---|
| Test (debug build, app ID `…remindam.test`, label RemindAm Test) | Stable test key from GitHub secrets; throwaway key if the secrets are missing | The developer's own phone only |
| Signed pilot | The RemindAm **app-signing key** | Pilot shops, by sideloading |
| Play release | Google's app-signing key under Play App Signing; the developer signs uploads with an **upload key** | Anyone, through Google Play |

Android installs an update only if it is signed by the same app-signing key as the installed app. For a sideloaded pilot, the key used for the first pilot build is the app's identity for good. Losing it means shops must uninstall, losing local data, to install a new build. Calling a key an "upload key" changes nothing for sideloaded installs. If the app later moves to Google Play, the same key can be given to Play App Signing so pilot installs can still update.

The pilot key is created once, by the developer, on a trusted machine, with two offline backups. Its base64 copy and passwords go into GitHub Actions secrets, used only by a release workflow that never runs on pull requests. This is set up before the first signed pilot build, not in Milestone 0.

## iOS build types

| Type | What it proves | Installable on an iPhone? |
|---|---|---|
| Simulator build (CI) | App and plugins compile for the simulator | No |
| Unsigned device compile (CI, `--no-codesign`) | arm64 release compile works | No |
| Signed development build (Xcode on a Mac) | Runs on a registered iPhone | Yes, on that iPhone |
| TestFlight build | Beta testers can install | Yes, needs paid membership |
| App Store release | Public distribution | Yes, needs paid membership and review |

### Route to a physical iPhone

The developer has a Mac and no paid Apple Developer Program membership.

- **Free route, now:** Xcode on the Mac with a free Apple Account and a "Personal Team". Apple documents limits for free accounts: provisioning profiles expire after 7 days, and at most 3 test devices per platform. The app must be rebuilt from Xcode at least weekly. It cannot go to anyone else's phone. Xcode needs a lot of free disk space on the Mac.
- **Paid route, later:** Apple Developer Program membership (annual fee; check the current price for Nigeria on Apple's site before paying). Needed for TestFlight, ad hoc distribution and the App Store, and for signing iOS builds in CI. No payment without the owner's approval.

Never paste an Apple password, a .p12 certificate, a private key or recovery codes into chat.

## Git commit signing

The maintainer's SSH signing key stays on the maintainer's Windows laptop. It is never copied to CI or to an assistant's container. Assistants do not commit: they hand over a patch, and the maintainer applies it and signs the commit locally. Applying and signing needs only Git, not Flutter.

These four kinds of keys are unrelated: Git SSH signing key, Android app-signing key, Android upload key, Apple certificates with provisioning profiles.

## Website

`web/public/` is plain static files. Cloudflare Pages serves it from a Git connection. The only build step, `node web/build-config.mjs`, writes `config.js` from Pages environment variables.

Cloudflare documents the Free plan with up to 500 builds a month, one build at a time, and 20,000 files per site. Commercial terms for `pages.dev` are not confirmed yet; check them before the pilot. On 2026-11-30, `remindam.pages.dev` had no DNS record. That suggests the name is free but does not prove it; Cloudflare decides when the project is created.

Security headers are in `web/public/_headers`: a strict CSP with no scripts allowed yet, `Referrer-Policy: no-referrer`, and `noindex` plus `no-store` on `/s`.
