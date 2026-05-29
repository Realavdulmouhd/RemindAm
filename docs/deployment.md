# Website deployment

**Host:** Cloudflare Pages, project `remindam`, under the maintainer's Cloudflare account.
**Address:** https://remindam.pages.dev (free `pages.dev` subdomain).
**Source:** `Realavdulmouhd/RemindAm`, production branch `main`, build command `exit 0` (to change to `node web/build-config.mjs`, see `docs/cloud-setup.md` section 4), output directory `web/public`. Automatic deployments are on, so every push to `main` deploys.

The statement service is a **stub**. `/s/` serves a static page that reads nothing from the link. Customer statements are not built.

## Checklist

| Check | Result | Evidence |
|---|---|---|
| Latest `main` commit deployed | Pass | Cloudflare Pages check on `e55cf66`: "Deploy successful", preview `9519646e.remindam.pages.dev`. Earlier: `f3a84a0`, preview `ba24be38` |
| Landing page `/` | Pass | 200, title "RemindAm" |
| Privacy `/privacy.html` | Pass | 308 to `/privacy`, then 200 |
| Support `/support.html` | Pass | 308 to `/support`, then 200 |
| Statement `/s` | Pass | 308 to `/s/`, then 200. Both responses carry `Cache-Control: private, no-store` and `X-Robots-Tag: noindex, nofollow` |
| Statement `/s/index.html` | Pass | 308 to `/s/`, same headers |
| Served stub matches the repository | Pass | SHA-256 of served `/s/` equals `web/public/s/index.html` |
| No scripts on the statement stub | Pass | 0 `<script>` tags |
| CSP, `Referrer-Policy: no-referrer`, `nosniff`, HSTS, Permissions-Policy on every route | Pass | Present on all final responses |
| Unknown path returns 404 | Pass on `e55cf66` | `/nonexistent` returns 404 with "Not found · RemindAm" and `Cache-Control: no-store`. `/s/nothing-here` returns 404 with `noindex, nofollow`. (Failed on `f3a84a0`: 200 with the landing page) |
| Preview deployments not indexed | Pass | Cloudflare adds `X-Robots-Tag: noindex` on `ba24be38.remindam.pages.dev` |

Observed 2026-11-30 from the assistant's container with `curl -L`, after the `f3a84a0` and `e55cf66` deployments.

## Notes

- Statement links should use `/s/#<token>` (with the slash) to skip the 308 redirect. Browsers keep the fragment across the redirect, but one fewer hop is simpler.
- Cloudflare adds `Access-Control-Allow-Origin: *` to static files. That is harmless for public static pages. The statement API will not be a static file, so it will set its own CORS rules.
- HSTS is `max-age=31536000` without `includeSubDomains` or `preload`. Cloudflare controls `pages.dev`, so preload is not ours to set.
- Each deployment gets its own preview subdomain that stays reachable. The statement stub contains no data, so this exposes nothing today. Once statements are real, their data must come from an API that checks the token, never from files in a deployment.

## Recheck after each deployment

```bash
for p in / /privacy /support /s /s/ /nonexistent; do
  echo "== $p"; curl -s -o /dev/null -D - -L "https://remindam.pages.dev$p" \
    | grep -i -E '^HTTP|^location|^cache-control|^x-robots-tag'
done
```
