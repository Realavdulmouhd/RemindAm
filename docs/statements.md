# Customer statements

A statement link lets a customer see their balance and history without the app or an account.

## How it works

- The phone makes a random 32-byte token (base64url, 43 characters) and sends only its SHA-256 hash to the server. The server never stores the token.
- The link is `https://remindam.pages.dev/s/#<token>`. The part after `#` is never sent to the web server, so it does not appear in Cloudflare's request logs. The page sends it in a request body to the `get_statement` function.
- `get_statement` returns one customer's statement: shop name, customer name, balance, last-updated time and up to 100 entries per page, newest first. It never returns phone numbers, or shop, customer or link IDs. Notes appear only if the owner chose to share them for that link. Unknown, malformed and revoked links all get the same empty answer.
- Paging follows the full sort order: recorded time, then creation time, then entry ID. When more entries exist, the reply holds `nextCursor`, which carries that key for the last entry on the page, and the page sends it back unchanged for the next one. Entries that share a time are neither skipped nor shown twice. The cursor exposes one entry ID per page; an entry ID grants no access. A malformed cursor is refused.
- Links for an archived customer answer like revoked ones while the customer stays archived, and work again if the customer is unarchived (ADR-0008).
- The index `entries_customer_statement (customer_id, recorded_at desc, created_at desc, id desc)` matches the page order. `tool/test_database.sh --explain` prints the plans used inside `get_statement`. On 2026-12-05, with a customer holding 5,100 entries among 25,100, both the first page and a cursor page used `Index Scan using entries_customer_statement` with a limit of 51 rows and no sort.
- Creating a new link for a customer turns off the old one. The owner can also turn off all links for a customer.
- The page shows "Last updated <time>" from the server. Entries still waiting on the phone are not on the server and do not appear.
- Headers: `noindex`, `private, no-store`, `no-referrer`, and a Content-Security-Policy that allows only the page's own script and requests to Supabase. No analytics, and no link-preview image on statement pages.

## Limits

- **Anyone with the link can see the statement.** A customer can forward it. The page says so. If research shows customers need more, a later version can add a short code.
- There is no rate limit on `get_statement` beyond Supabase's own. Guessing a 256-bit token is not practical, but the endpoint can still be called repeatedly.
- Statements depend on sync. Until the owner signs in and sync runs, there is nothing on the server to show.

## Status

Server function, database tests and the web page are built. The page shows "Customer statements are not connected yet" until the Pages build writes the Supabase project URL and publishable key into `config.js` (`docs/cloud-setup.md` section 4). The app creates links once the book has synced.

## Evidence

Database tests (local PostgreSQL, 2026-12-01): token lookup, no phone numbers or IDs in the output, notes hidden unless shared, rotation, revocation, paging, 132 entries (130 sharing one recorded time) read 50 at a time with every entry once and in order, a malformed cursor refused, and owners unable to manage another shop's links. Page tests (Node 22 and jsdom): rendering, names and notes shown as text not markup, the request carries no cookies or referrer, neutral message for unknown links, no request for incomplete links, unconfigured state, network failure, credit and settled wording, the same 132-entry paging case against a fake server that pages like `get_statement`, a failed page retried with the same cursor.
