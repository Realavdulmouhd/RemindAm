# Design review (from the maintainer's Android screenshots, 2026-11-30)

Source: screenshots of RemindAm Test 1.0.0 (3) and earlier M1 builds on the maintainer's phone. Findings and what changed:

| Finding | Change | Status |
|---|---|---|
| Record floated over the support details on Settings | Android hides Record on Settings; it stays on Home and Customers. The iOS add button stays because it sits in the bar, not over content | In the M2 follow-up patch |
| Diagnostics showed the app version twice | The folded row now reads "Version, platform and sync details"; the version appears once inside | Patch |
| "owes" and "has credit" were short and easy to misread | Rows read "owes you", "has credit" or "settled" with a tick icon; screen readers hear "Owes you ₦…", "Has ₦… credit with you", "Settled" | Patch |
| Very large amounts could push names off a narrow screen | Row amounts get a bounded width and wrap after thousands commas; long names wrap; the customer page title shortens to one line | Patch |
| Total and balances must keep the system text size | Wrapping instead of capping (done in M2) | Shipped in `e55cf66` |

Design slice rendered in the test environment (light and dark): Home, Customer, Add Entry, Settings. Flutter's test renderer draws button shadows as black outlines; that does not appear on phones.

## Applied after the brand choice (direction A)

- Launcher icons (Android legacy, adaptive, themed; iOS), favicon, touch icons and social card from one generator.
- Onboarding shows the mark, explains offline use and offers restore from a book file.
- Loading and start-up error screens show the mark; the error screen gives a next step and the error type only, never file paths.
- Settings gains Export book, Restore from a book file and Undo last restore.

## Still open
- Customer page: consider a "Balance" label above the amount and a short line when the balance is zero.
- iOS glass navigation is still the labelled approximation; not checked on any iPhone.
