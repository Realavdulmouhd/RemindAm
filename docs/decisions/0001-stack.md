# ADR-0001: Flutter, SQLite and Supabase for Android and iOS together

**Status:** Accepted, 2026-11-30

## Context

One developer, no local SDK, little laptop storage, zero budget. Android and iOS must be built together from day one. The app must save offline and sync reliably later.

## Decision

- **Flutter 3.50.1 stable, Dart 3.14.0**, checked against the Flutter release feed on 2026-11-30.
- Flutter 3.50 ships Material and Cupertino widgets as the packages `material_ui` and `cupertino_ui`. The app imports `material_ui`.
- **SQLite through `sqlite3` 3.x**, which bundles SQLite through Dart build hooks. The older `sqlite3_flutter_libs` and `sqlcipher_flutter_libs` packages are end-of-life and are not used.
- **Drift 2.35.x** is the planned typed layer for Milestone 1. It depends on `sqlite3` 3.x and supports Android and iOS. Milestone 0 only proves raw `sqlite3` on both platforms.
- **Riverpod** for state and dependency injection, from Milestone 1.
- **Supabase** Auth and Postgres with Row Level Security, from Milestone 3.
- **Cloudflare Pages** for the static website.

Package checks done on pub.dev on 2026-11-30:

| Package | Version | Android | iOS | Licence |
|---|---|---|---|---|
| sqlite3 | 3.9.2 | yes | yes | MIT |
| drift | 2.35.4 | yes | yes | MIT |
| flutter_riverpod | 3.5.0 | yes | yes | MIT |
| supabase_flutter | 2.18.3 | yes | yes | MIT |
| flutter_secure_storage | 11.2.0 | yes | yes | BSD-3 |
| share_plus | 13.3.1 | yes | yes | BSD-3 |
| url_launcher | 6.3.3 | yes | yes | BSD-3 |
| path_provider | 2.1.6 | yes | yes | BSD-3 |
| package_info_plus | 10.2.2 | yes | yes | BSD-3 |

The pub.dev platform tags are a starting point. A package counts as compatible only after both CI builds pass with it.

## Alternatives

- **Native Kotlin and Swift:** best platform fit, but two codebases for one developer.
- **React Native:** one codebase too, but debugging native modules through CI alone is harder.

## Consequences

- iOS builds need macOS. Hosted macOS runners are free for public repositories, so the repo should stay public. No secrets or customer data may ever live in it.
- Installing on an iPhone still needs Apple signing (see [environment.md](../environment.md)).
- Database encryption (SQLite3MultipleCiphers or SQLCipher through `sqlite3` hook options) is assessed in Milestone 1. The database is not encrypted today.

## Revisit when

A core plugin loses iOS or Android support, Flutter changes how its packages are split, or the repository has to become private.
