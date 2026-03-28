# Roadmap

## Promised features, in build order

Status on 2026-12-01: 1 built and tested; 2, 3 and 4 built and tested locally, waiting on the Supabase project; 5 built (the link appears once statements are live).

| # | Feature | Depends on | Why this position |
|---|---|---|---|
| 1 | Portable export (CSV and a versioned full export) and tested restore from that file | Local ledger (done) | Gives every owner a copy of the book now, with no account or server. Also defines the full record format that sync and backup reuse. |
| 2 | Owner sign-in and account recovery (Supabase Auth) | A recovery email sender or Google sign-in decision | Cloud access needs an owner identity. Recovery must work before any record depends on the cloud. |
| 3 | Sync with clear status (outbox, idempotent server writes, server cursor, RLS) | 2 | Uses the outbox already written with every save. Turns "This phone only" into real sync states. |
| 4 | Revocable statement links | 3 | A statement can only show what reached the server. Needs token hashes, a narrow API and the existing `/s/` page. |
| 5 | Owner-sent WhatsApp reminders | 4 for the link; phone normalisation for the number | A reminder without a statement link works earlier, but the promised message includes the link and its "last updated" time. |

Cloud backup that does not depend on sync alone follows 3. The Android backup policy (ADR-0004) is decided before the pilot.

## Later backlog (not scheduled)

Ranked by expected value to owners against cost. None is built until the evidence in the last column exists.

| Rank | Idea | Owner's problem | Proposed behaviour | Benefit | Cost and privacy | Evidence needed first |
|---|---|---|---|---|---|---|
| 1 | App lock (PIN or fingerprint) | Others in the shop can open the book on the owner's phone | Optional lock on open, using the platform's biometric or device PIN | Keeps the book private on a shared or borrowed phone | Small; no new data leaves the phone. Must not be confused with account security | Pilot owners say others use their phone |
| 2 | Agreed payment date per entry | Owners forget when a customer promised to pay | Optional date on a credit; Home shows "due this week" | Reminders can mention a date the customer agreed to | Medium; adds a field to entries and sync | Owners already note promised dates on paper or in notes |
| 3 | Payment receipt sharing | Customers ask for proof they paid | After recording Paid, offer a short WhatsApp message or image receipt | Builds trust; fewer disputes | Medium; must not include other customers' data | Disputes about payments come up in the pilot |
| 4 | Human-reviewed Pidgin, Hausa, Yoruba, Igbo | Some owners read English slowly | Language setting with reviewed translations only | Faster, surer entry | Translation and review cost per language; no privacy cost | Pilot owners who prefer another language, and reviewers found |
| 5 | Optional due dates on the whole balance | Owners want to see overdue customers | Due date per customer, used only if set | Prioritises reminders | Medium; risk of shaming language if handled badly | Owners ask for it after using agreed payment dates |

Out of scope: staff accounts, inventory, payment processing, lending, credit scoring, AI, voice entry, automatic or bulk reminders, social features.
