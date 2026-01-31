# WhatsApp reminders

The owner sends every reminder. RemindAm prepares a message and opens WhatsApp; it never sends anything itself, in bulk or on a schedule.

## Flow

Customer page → Remind on WhatsApp:

1. The phone number is converted to international form. Nigerian mobiles are accepted as `0803 123 4567`, `8031234567`, `234…`, `+234…` or `00234…` (ten national digits starting 7, 8 or 9). Other countries need `+` and the country code. Landlines and malformed numbers are refused with an explanation.
2. The draft message uses the confirmed local balance and today's date in Lagos:
   - owes: "Hello Amina, this is Musa Stores. Your balance with us is ₦4,500 as of 30 November 2026. If anything looks wrong, please reply. Thank you."
   - holds credit: says how much credit the customer has; does not ask for money.
   - settled: the sheet says no reminder is needed.
3. The owner can edit the message, then taps Open WhatsApp. The app opens `https://wa.me/<digits>?text=<UTF-8 percent-encoded message>`.
4. If WhatsApp (or a browser) cannot open, the app says so and offers to copy the message. Nothing is recorded.
5. If it opens, the app records "WhatsApp last opened <time>". It does not claim the message was sent or read.

The message never says "overdue": RemindAm has no due dates.

## Statement links

Not included yet. Once statements are live, the draft adds the link and the time the cloud copy was last updated. If the phone has entries that have not reached the cloud, the app will say so before the link is shared.

## Evidence

Automated tests (2026-12-01): number normalisation (accepted and refused forms), message wording for each balance state, exact kobo, Lagos date rollover, URL encoding of ₦, `&`, new lines and links, and the sheet with a fake URL opener (editing, missing number, invalid number, WhatsApp unavailable, settled). Not yet tried on a phone with WhatsApp.
