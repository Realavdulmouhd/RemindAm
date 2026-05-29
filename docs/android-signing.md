# Android signing for test builds

Four kinds of keys exist in this project. They are unrelated:

| Key | Purpose | Where it lives |
|---|---|---|
| Git SSH signing key | Signs the maintainer's commits | Maintainer's laptop only |
| Android **test** key | Signs CI test APKs (`RemindAm Test`) so each one updates the last | Maintainer's PC (with backups) and two GitHub Actions secrets |
| Android upload key and app-signing key | Sign pilot and release builds | Not created yet. ADR-0009 proposes an upload key on the maintainer's PC and a Google-held app-signing key (Play App Signing) |
| Apple certificates and profiles | Sign iOS builds | Not set up. Needs a Mac or a paid Apple account |

## Why test builds need a stable key

Android installs an update only when the new APK is signed by the same key as the installed app. Until now, CI signed each APK with a debug key that GitHub's runner generated fresh for that run. The key disappeared when the run ended, so no two CI APKs could update each other.

The installed M1 app (`io.github.realavdulmouhd.remindam`, version 1.0.0 (2)) was signed that way. Its key is gone. **No future build can install over it.** Android would show "App not installed" or "package conflicts with an existing package".

## What changes

- Test builds now use the app ID `io.github.realavdulmouhd.remindam.test` and show as **RemindAm Test**. They install **next to** the M1 app instead of trying to replace it. Nothing has to be uninstalled, and the M1 app keeps its book.
- CI signs test builds with one stable test key taken from repository secrets. The run summary prints the certificate's SHA-256, so the key can be confirmed identical across runs.
- Without the secrets (for example, a pull request from a fork), CI uses a throwaway key and names the artifact `remindam-test-apk-throwaway-<run>`. Such an APK cannot update a stable install.
- Pilot and release builds will use their own ID and keys, never the test key. ADR-0009 proposes `io.github.realavdulmouhd.remindam.app` with Play App Signing.

## Current test key

Created by the maintainer and stored as repository secrets on 2026-11-30. Certificate SHA-256:

`EE:07:BD:C8:6D:E8:2F:B8:32:F6:15:E4:8E:8E:55:E6:09:C5:0C:DD:60:0F:9E:8C:81:E3:E2:CB:E9:FF:5C:5D`

CI run 46513178561 (commit `e55cf66`) reported `Signing: stable` with this certificate. The workflow now fails if a stable-signed APK carries any other certificate, or if the package name is not `io.github.realavdulmouhd.remindam.test`.

## One-time setup: create the test key (Windows PowerShell)

This uses OpenSSL from Git for Windows. It needs no JDK or Android Studio. The password never appears on screen or in the shell history.

```powershell
$ErrorActionPreference = 'Stop'
$openssl = 'C:\Program Files\Git\usr\bin\openssl.exe'
$dir = "$HOME\remindam-keys"
New-Item -ItemType Directory -Force -Path $dir | Out-Null
Set-Location $dir
if (Test-Path remindam-test.p12) { throw 'remindam-test.p12 already exists. Do not overwrite it.' }

$secure = Read-Host 'Choose a test-key password (16+ characters)' -AsSecureString
$env:RA_PW = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure))
try {
  & $openssl req -x509 -newkey rsa:3072 -sha256 -days 10000 -nodes -keyout test-key.pem -out test-cert.pem -subj '/CN=RemindAm Test'
  if ($LASTEXITCODE -ne 0) { throw 'openssl req failed' }
  & $openssl pkcs12 -export -inkey test-key.pem -in test-cert.pem -name remindam-test -out remindam-test.p12 -passout env:RA_PW
  if ($LASTEXITCODE -ne 0) { throw 'openssl pkcs12 failed' }
} finally {
  Remove-Item Env:RA_PW -ErrorAction SilentlyContinue
  Remove-Item test-key.pem -ErrorAction SilentlyContinue
}
& $openssl x509 -in test-cert.pem -noout -fingerprint -sha256
```

The last line prints the certificate fingerprint. Keep it: CI will print the same value. The recipe was checked in the assistant's container with OpenSSL 3.0.13 and a throwaway key; Java `keytool` read the result as a PKCS12 key entry valid until 2054.

**Back up** `remindam-test.p12` and its password somewhere other than this laptop, for example a USB drive and a password manager. Losing them means the next test build cannot update installed test builds, which costs test data, not customer data.

## One-time setup: add the GitHub secrets

1. Copy the key as base64 to the clipboard (it is not printed):
   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\remindam-keys\remindam-test.p12")) | Set-Clipboard
   ```
2. On GitHub: RemindAm → Settings → Secrets and variables → Actions → **New repository secret**.
   - Name `REMINDAM_TEST_KEYSTORE_B64`, value: paste.
   - Name `REMINDAM_TEST_KEYSTORE_PASSWORD`, value: the password you chose.
3. Clear the clipboard: `Set-Clipboard -Value ' '`.

Secrets are not visible in logs, and GitHub does not pass them to pull requests from forks.

## Moving the M1 Testing book into RemindAm Test (optional)

The book is test data. Re-entering it by hand is the simplest path. To copy it instead, the M1 build being debuggable allows this over USB with Android's `adb` tool (platform-tools, about 15 MB, from developer.android.com/tools/releases/platform-tools). It needs USB debugging enabled on the phone. These steps have not been tried on the maintainer's phone.

1. Install RemindAm Test and open it once, then close it from recent apps. Do not create a book in it.
2. In PowerShell, in the platform-tools folder:
   ```powershell
   .\adb.exe devices
   .\adb.exe shell am force-stop io.github.realavdulmouhd.remindam
   cmd /c ".\adb.exe exec-out run-as io.github.realavdulmouhd.remindam cat files/ledger.sqlite > m1-ledger.sqlite"
   (Get-Item m1-ledger.sqlite).Length
   ```
   The size should be more than 0. `cmd /c` is used because PowerShell 5 redirection corrupts binary files.
3. Copy it into the test app:
   ```powershell
   .\adb.exe push m1-ledger.sqlite /data/local/tmp/m1-ledger.sqlite
   .\adb.exe shell am force-stop io.github.realavdulmouhd.remindam.test
   .\adb.exe shell "cat /data/local/tmp/m1-ledger.sqlite | run-as io.github.realavdulmouhd.remindam.test sh -c 'mkdir -p files && cat > files/ledger.sqlite'"
   .\adb.exe shell rm /data/local/tmp/m1-ledger.sqlite
   ```
4. Open RemindAm Test. It should show the Testing book. Keep the M1 app installed until you have checked every customer and balance.

`m1-ledger.sqlite` holds the book unencrypted. Delete it from the PC when done, and never commit it.
