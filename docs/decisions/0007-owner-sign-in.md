# ADR-0007: Owner sign-in with Google through Supabase

**Status:** Accepted, 2026-12-01

## Context

Cloud copies and statement links need an owner identity, and the owner must be able to recover access without RemindAm handling passwords. Constraints found on 2026-12-01: Supabase's built-in email sender is for testing, not real password resets; free transactional email services need a domain we do not own; phone OTP costs money per message. Most pilot owners use Android phones with a Google account.

## Decision

- Sign in with Google using the native ID-token flow (`google_sign_in` 7, then `signInWithIdToken` in Supabase). Google handles passwords, two-step checks and account recovery. RemindAm never sees a password.
- Sign-in is optional. The book works without it, and existing books keep working offline.
- Every sign-in carries a nonce (added 2026-12-05). The app makes 32 random bytes once per run, passes their SHA-256 hex to `GoogleSignIn.initialize(nonce:)` and the raw value to `signInWithIdToken(nonce:)`. Google puts the hash in the ID token; Supabase hashes the raw value and refuses a mismatch. An ID token copied from elsewhere is then useless without the raw value. One nonce per run, because `initialize` may be called only once; a failed `initialize` is retried with a new one. Supabase's "skip nonce check" stays off.
- Sessions are stored with `flutter_secure_storage` (Android Keystore, iOS Keychain), not SharedPreferences.
- The first account that syncs a book is written to `shops.owner_id`. A book linked to one account never syncs under another; the app explains this instead of mixing books.
- Signing out ends the cloud session only. The book and its unsynced changes stay on the phone and upload after signing in again with the same account.
- Cloud settings come from build-time values (Supabase URL, publishable key, Google client IDs). All are public. Without them, the app says the account is not available in this version.

## Alternatives

- **Email and password**: needs a reliable email sender for resets.
- **Email magic link or OTP**: same sender problem.
- **Phone OTP**: costs per message.
- **Apple sign-in**: needed on iOS if the App Store requires an alternative to Google; add before an iOS release.

## Consequences

Owners without a Google account cannot sign in yet; their book still works on the phone, with export as the copy. iOS sign-in needs an iOS OAuth client ID and a URL scheme in `Info.plist`; until then the account section is unavailable on iOS. Each Android signing key needs its SHA-1 registered in Google Cloud.

## Revisit when

Pilot owners lack Google accounts, a domain and email sender become affordable, or the App Store requires Sign in with Apple.
