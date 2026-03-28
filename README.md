# RemindAm

A simple credit book for Nigerian shop owners, for Android and iPhone.

Record what customers owe, record what they pay, remind them politely through WhatsApp, and keep a recoverable copy of the book.

**Status:** a local credit book with export and restore and WhatsApp reminders. Owner sign-in, sync and customer statements are built and tested locally and wait on the Supabase project (see `docs/cloud-setup.md`). Not yet ready for real shop records.

**Website:** https://remindam.pages.dev (customer statements are not built yet)

**Maintainer:** Abdulrahman Suleiman

## Layout

| Path | What it is |
|---|---|
| `app/` | Flutter app (Android and iOS) |
| `web/public/` | Static website: landing, privacy, support, statement page |
| `supabase/` | Cloud schema, policies, functions and their tests |
| `docs/` | Product brief, data model, decisions, backup and restore, brand, environment, checklists, journal |
| `design/brand/` | Brand masters and the script that builds every icon |
| `.github/workflows/` | CI |
| `HANDOFF.md` | Where work stands, for the next session |

## Building

There is no local SDK requirement. CI builds every change under `app/`:

- **Linux:** format, analyze, unit and widget tests
- **Linux:** Android debug APK, kept as a download for 3 days
- **macOS:** iOS simulator build and an unsigned device compile

See [docs/environment.md](docs/environment.md) for the full loop and build types.

## Licence

No licence chosen yet. Until one is added, the default copyright rules apply.
