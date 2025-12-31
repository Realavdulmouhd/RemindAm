# Product brief

## Promise

Record what customers owe, record what they pay, remind them politely through WhatsApp, and keep a recoverable copy of the book.

RemindAm is a working brand. Name clearance (stores, domains, trademarks) is checked before public launch and is separate from legal advice.

## Platforms

Android and iOS are built together from one Flutter project from the start. Each core feature is designed, built and checked for both. Results are recorded per platform in [platform-checklist.md](platform-checklist.md) at four levels: implemented, compiled, simulator-tested, physical-device-tested.

## Screens

Four screen types. They are not four tabs.

| Screen | How it is reached |
|---|---|
| Home | Tab. Total owed, customers by balance, search, sync status |
| Customer | Detail page opened from Home or the Customers tab |
| Add Entry | Action button, always visible, opens a sheet |
| Settings | Tab |

The **Customers** tab is a searchable alphabetical directory that opens the Customer screen. It is a second entry point to an existing screen, not a new screen type. Home sorts by money owed, the directory sorts by name, and owners need both. See [ADR-0002](decisions/0002-navigation.md).

Supporting forms, onboarding and dialogs are allowed. There are no Messaging, Explore or feed screens.

## Version 1 scope

Customers; credit and payment entries in integer kobo; linked corrections; offline-first local SQLite; owner sign-in and recovery; sync to Supabase with database-enforced ownership; WhatsApp reminders the owner sends by hand; revocable statement links; CSV and structured export; backup and restore; settings.

## Not in version 1

Staff accounts, automatic or bulk WhatsApp, AI, voice entry, inventory, payment processing, lending, credit scoring, social feed, large analytics dashboards, microservices.

## Ledger rules

- Amounts are integer kobo. ₦1,250.50 = 125050.
- One entry: more than ₦0, at most ₦100,000,000.00 (10,000,000,000 kobo).
- Credit raises what the customer owes. Paid lowers it. Zero is settled. Negative means the customer holds credit with the shop. Balances are never clamped.
- Total owed to the shop = sum of positive balances. Customer credit is shown separately.
- Timestamps are stored in UTC and shown in Africa/Lagos.
- Saved entries are never edited or deleted. Corrections are linked reversals.

## Design

**Direction chosen: "ledger paper".** Warm paper surfaces, navy ink, tabular figures, and two signal colors (rust for Credit, green for Paid) that always appear with a word and an icon. It reads as a book, which is the product, and its high contrast holds up in sunlight.

Alternative considered: "market signage", a bold black and yellow look. It is louder but tiring for repeated entry, and it reads less like a trusted record.

Glass is limited to the floating iOS navigation bar and the add button. Ledger rows and amounts always sit on solid surfaces.

## Statement website

Free address first: `remindam.pages.dev` if Cloudflare accepts it when the project is created. Statement links take the form `https://<site>/s#<token>`. The site origin is a single setting in the app so a later custom domain needs no redesign. Old links keep working because the old address will keep serving, or redirect, the `/s` page.

## Pilot

20 shops through a helper in Nigeria, in small batches. No real shop records until the ledger, authorization, sync and recovery checks pass. Pricing (₦2,000 per month Pro) is a hypothesis to test, not a launch plan.
