# Cloud setup checklist

Everything here is free and under your own accounts. Never paste a password, a service-role key or a client secret into chat or into this repository.

How sign-in works in this build: the app asks Google for an ID token on the phone (the `google_sign_in` package) and hands it to Supabase with `signInWithIdToken`. It never opens a browser sign-in page and never calls `signInWithOAuth`. So no OAuth redirect URI, JavaScript origin, Supabase Site URL or Supabase Redirect URL is needed for sign-in. If a dashboard insists on a value before it saves, use `https://remindam.pages.dev`.

These steps were written from the code. The Supabase and Google dashboards change and were not opened while writing them, so a label can differ slightly from what you see.

## 1. Supabase project

1. supabase.com → New project, Free plan. Pick the region closest to Nigeria that the dashboard offers. Free projects pause after a week without use, and the free plan has no automatic backups.
2. SQL Editor → New query → paste all of `supabase/migrations/20261201000100_core.sql` → Run. Expect success with no rows. Then do the same with `20261205000100_recovery_and_statements.sql`. Run each migration once, in date order. A project that already ran the core migration needs only the second file.
3. Project Settings → API: note the **Project URL** and the **publishable key** (called "anon" in older dashboards). Both are public. Never use the service-role or secret key anywhere in this project.

## 2. Google sign-in, Android

1. console.cloud.google.com → create a project.
2. OAuth consent screen → External → app name RemindAm and your support email. Testing mode is enough for the pilot; add each tester's Google address.
3. Credentials → Create credentials → OAuth client ID:
   - **Web application**, named "RemindAm Supabase". Leave redirect URIs and JavaScript origins empty. Note its client ID. Its ID is what Supabase checks tokens against, and the app passes it as `serverClientId`.
   - **Android**, package `io.github.realavdulmouhd.remindam.test`, with the "Certificate SHA-1" from the latest Android CI run summary. This client has no secret, and its ID goes nowhere in the app; Google matches it by package and certificate.
4. Supabase → Authentication → Providers → Google → enable. Put the Web client ID in the client ID field (list the Android client ID there too if the dashboard accepts several). If the dashboard requires a client secret before it saves, paste the Web client's secret there and nowhere else.

## 3. GitHub repository variables

GitHub → RemindAm → Settings → Secrets and variables → Actions → **Variables** → New repository variable.

| Name | Value | Needed |
|---|---|---|
| `SUPABASE_URL` | Project URL, for example `https://abcd.supabase.co` | for sign-in |
| `SUPABASE_PUBLISHABLE_KEY` | publishable key | for sign-in |
| `GOOGLE_WEB_CLIENT_ID` | Web client ID, ends in `.apps.googleusercontent.com` | for sign-in |
| `STATEMENT_BASE_URL` | leave unset; the app uses `https://remindam.pages.dev/s/`. Set it only if the statement page moves. It must start with `https://` and end with `/` | no |
| `GOOGLE_IOS_CLIENT_ID` | leave unset until step 5 is done | iOS only |

Set the first three together. The "Cloud settings" CI step reports only whether each name is set, not its value, and fails if only some of the three are set, if a value has the wrong shape, or if `GOOGLE_IOS_CLIENT_ID` is set before Info.plist has its URL scheme. These values are public, so they go in Variables rather than Secrets. Because of that, GitHub may show them in a step's environment listing. Nothing depends on them appearing in logs.

The next CI run builds the test APK with these settings. The account section in Settings then offers "Sign in with Google".

## 4. Statement page

The statement page reads the Project URL and publishable key from `config.js`. Cloudflare writes that file during each build from two Pages environment variables, so no commit is needed.

1. Cloudflare dashboard → Workers & Pages → `remindam` → Settings → Build: set **Build command** to `node web/build-config.mjs`. Leave the output directory as `web/public`.
2. Settings → Variables and Secrets, for **Production**: add `SUPABASE_URL` (Project URL) and `SUPABASE_PUBLISHABLE_KEY` (publishable key) as plain text. Add them to **Preview** too only if preview deployments should reach the same project.
3. Deployments → retry the latest production deployment, or push to `main`.
4. The build log should say "config.js written with the Supabase project URL and publishable key." Opening `https://remindam.pages.dev/s/` should then show "This statement link is not complete".

The build fails, and the live site keeps its last deployment, if only one variable is set, the URL is not `https://<project>.supabase.co`, or the key is a secret or service-role key. The error names the problem without printing the key. With neither variable set, the build keeps the committed `config.js`, which has empty values, and the page says statements are not connected. Rotate any secret key that was ever pasted into a variable.

Not yet checked on Cloudflare: the build image's Node version and the exact dashboard labels. The script needs Node 18 or later and was tested on Node 22.

## 5. iOS, later

The app turns sign-in off on iOS until all of this is done.

1. Google Cloud → Credentials → OAuth client ID → **iOS**, bundle ID `io.github.realavdulmouhd.remindam`. Note its client ID.
2. Add that ID to the Supabase Google provider's client IDs alongside the Web one.
3. Info.plist needs a `CFBundleURLTypes` entry whose scheme is the reversed client ID (`com.googleusercontent.apps.<id prefix>`). The app passes the iOS client ID to `GoogleSignIn.initialize`, so `GIDClientID` is not needed. This is a repository change; ask for it as a patch once you have the ID.
4. Then set `GOOGLE_IOS_CLIENT_ID`. CI fails if the variable is set before the URL scheme is in Info.plist.
5. The app sends a nonce on both platforms (ADR-0007), so Supabase's "skip nonce check" option should stay off. Unit tests check that Google receives the SHA-256 of a random nonce and Supabase receives the raw value. No real sign-in has been tried on either platform yet; test the first Android and the first iOS sign-in on a phone before relying on them.

## What to send back

Only "Supabase migrations ran", "Google provider enabled" and "Pages variables set". Nothing secret.
