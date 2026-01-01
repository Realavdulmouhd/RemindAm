# RemindAm

A simple credit book for Nigerian shop owners, for Android and iPhone.

Record what customers owe, record what they pay, remind them politely through WhatsApp, and keep a recoverable copy of the book.

**Status:** Milestone 1 published: a local credit book that saves on the phone. Device tests are pending. No cloud sync, backup or export yet, so it is not ready for real shop records.

**Website:** https://remindam.pages.dev (customer statements are not built yet)

**Maintainer:** Abdulrahman Suleiman

## Layout

| Path | What it is |
|---|---|
| `app/` | Flutter app (Android and iOS) |
| `web/public/` | Static website: landing, privacy, support, statement page |
| `docs/` | Product brief, data model, decisions, environment, checklists, journal |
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
