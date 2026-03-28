# Threat model (short)

Shaped by OWASP MASVS and the OWASP API Security Top 10. This is a working list, not a certification.

| Asset | Threat | Control | Gap |
|---|---|---|---|
| Book on the phone | Someone uses the unlocked phone | Phone lock screen | No app lock yet (backlog) |
| Book on the phone | Phone lost or app deleted | Export; cloud sync once signed in | Export is unencrypted; no independent cloud backup |
| Database file | Other apps read it | App-private storage | Not encrypted at rest beyond the platform's own disk encryption |
| Android backup | Copy lands in a Google backup | ADR-0004 proposal | Platform default until decided |
| Export file | Shared to the wrong place | Plain warning before sharing | Not encrypted |
| CSV | Formula injection in spreadsheets | Leading apostrophe on risky cells | |
| Cloud rows | Another owner reads or changes them | RLS, no write grants, ownership checks in functions | Tested on local PostgreSQL only |
| Cloud rows | Stale or forged writes overwrite records | Append-only entries, version rule for details, idempotent IDs | |
| Session | Token theft from storage | Keystore / Keychain storage | |
| Privileged keys | Leak through app or repo | Only public keys in app and repo; service-role key never used | |
| Statement link | Forwarded or guessed | 256-bit random token, hash stored, revocation, rotation, no-store and noindex | Bearer link can be forwarded |
| Statement page | Script injection through names or notes | textContent only; CSP allows only own script | |
| Statement API | Excess data returned | Narrow function returning approved fields; no phone numbers or shop, customer or link IDs; the paging cursor holds one entry ID | No dedicated rate limit |
| Logs | Customer data in logs | App logs error types only | Provider logs not reviewed |
