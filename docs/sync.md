# Sync

Sync copies the phone's book to the owner's cloud account and brings back anything the cloud has that the phone lacks. It is not a backup: a mistake synced to the cloud is a mistake in both places.

## What the owner sees

| Chip on Home | Meaning |
|---|---|
| This phone only | Not signed in, or this version has no cloud settings |
| Waiting to sync (3) | Signed in; 3 changes saved on the phone are not in the cloud yet |
| Syncing… | A sync is running |
| Synced 14:05 | The cloud matched the phone at 14:05 (Lagos) |
| Sync failed | The last attempt failed; records are safe on the phone. Settings shows the reason |

## When it runs

On opening the app when signed in, five seconds after new local changes, from Settings → Sync now, and after a network failure on a backoff of 30 s doubling to 15 minutes, with random spread. Android may stop background work, so sync is not promised at any exact time; it catches up when the app is opened.

## How it works

See ADR-0006 for the server side. On the phone (`app/lib/src/sync/sync_engine.dart`):

1. Link: the first account to sync a book is recorded; another account cannot sync it.
2. Push: shop, then customers (newest version), then entries in batches of up to 200. Entries created at the same moment, such as a correction's reversal and replacement, always travel in one batch. An outbox row is deleted only after the server accepted it.
3. Pull: pages after the saved server cursor. Each page includes the customers its entries refer to, even if those customers changed later, so a fresh phone can insert every entry. Each page and the new cursor are saved in one local transaction. Customer details from the server replace local ones only if newer and not waiting to upload.
4. Nothing local is deleted on any failure.

## Failure cases

| Case | Behaviour | Tested |
|---|---|---|
| Server applied entries but the reply was lost | Retry finds them and skips; one financial effect | Fake server and database tests |
| No network | Retry later; outbox kept | Fake server |
| Session expired | Sign in again; outbox kept | Fake server |
| Signed in as another account | Refused; the book stays linked to its account | Fake server |
| Account already holds another book | Refused; the phone is not linked | Fake server and database tests |
| Pull interrupted | Resumes from the saved cursor without repeats | Fake server and database tests |
| Customer edited in two places | Higher version wins on both sides | Fake server and database tests |
| New phone recovers from the cloud | Every customer, entry and balance returns; nothing waits to upload; a failure leaves the phone empty | Fake server and database tests |
| Old export restored on a new phone, then synced | No duplicate entries; the old customer copy does not win; the phone catches up | Fake server |

"Fake server" means `test/support/fake_sync_server.dart`, which follows the SQL rules in memory. The SQL itself is tested on local PostgreSQL. Nothing here has run against the hosted Supabase project or on a phone yet.
