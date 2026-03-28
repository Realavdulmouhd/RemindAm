#!/usr/bin/env bash
# Checks the public cloud settings passed to app builds. Reports only
# whether each one is set, never its value. Fails when the settings
# would build an app that cannot sign in.
#
# Reads SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, GOOGLE_WEB_CLIENT_ID,
# GOOGLE_IOS_CLIENT_ID and STATEMENT_BASE_URL from the environment.
# Optional first argument: path to the iOS Info.plist to check for the
# Google URL scheme (default app/ios/Runner/Info.plist).
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
plist="${1:-$here/app/ios/Runner/Info.plist}"
fail=0

state() { if [ -n "${!1:-}" ]; then echo "$1: set"; else echo "$1: not set"; fi; }
for name in SUPABASE_URL SUPABASE_PUBLISHABLE_KEY GOOGLE_WEB_CLIENT_ID GOOGLE_IOS_CLIENT_ID STATEMENT_BASE_URL; do
  state "$name"
done

core=0
for name in SUPABASE_URL SUPABASE_PUBLISHABLE_KEY GOOGLE_WEB_CLIENT_ID; do
  [ -n "${!name:-}" ] && core=$((core + 1))
done
if [ "$core" -ne 0 ] && [ "$core" -ne 3 ]; then
  echo "error: set all of SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY and GOOGLE_WEB_CLIENT_ID, or none. With only some, the app builds as a local book."
  fail=1
fi
if [ -n "${SUPABASE_URL:-}" ] && [[ ! "$SUPABASE_URL" =~ ^https://[A-Za-z0-9.-]+/?$ ]]; then
  echo "error: SUPABASE_URL must be the project URL, https:// and a host name only."
  fail=1
fi
if [ -n "${GOOGLE_WEB_CLIENT_ID:-}" ] && [[ ! "$GOOGLE_WEB_CLIENT_ID" =~ \.apps\.googleusercontent\.com$ ]]; then
  echo "error: GOOGLE_WEB_CLIENT_ID must end in .apps.googleusercontent.com."
  fail=1
fi
if [ -n "${STATEMENT_BASE_URL:-}" ] && [[ ! "$STATEMENT_BASE_URL" =~ ^https://[^#?[:space:]]+/$ ]]; then
  echo "error: STATEMENT_BASE_URL must start with https://, end with /, and have no # or ?."
  fail=1
fi
if [ -n "${GOOGLE_IOS_CLIENT_ID:-}" ]; then
  if [[ ! "$GOOGLE_IOS_CLIENT_ID" =~ ^([A-Za-z0-9-]+)\.apps\.googleusercontent\.com$ ]]; then
    echo "error: GOOGLE_IOS_CLIENT_ID must end in .apps.googleusercontent.com."
    fail=1
  else
    scheme="com.googleusercontent.apps.${BASH_REMATCH[1]}"
    if ! grep -qF "<string>$scheme</string>" "$plist"; then
      echo "error: GOOGLE_IOS_CLIENT_ID is set but Info.plist has no URL scheme for it. Google sign-in on iOS needs the reversed client ID under CFBundleURLTypes. Leave GOOGLE_IOS_CLIENT_ID unset until that change is in the repository."
      fail=1
    fi
  fi
fi
exit "$fail"
