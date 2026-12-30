---
status: active
---

# Custom domain Worker

An organizer can show their page on a web address of their own, such as
`www.example-events.test` (#1110). Their DNS points the address at our
Cloudflare for SaaS zone, and this Worker answers every request there. It
serves the organizer's one page and sends everything else to the main site.

| Request | Answer |
|---|---|
| `/` | The website's `/site/<hostname>` page |
| `/_next/*`, `/assets/*`, `/fonts/*`, `/favicon.ico` | The same path on the website |
| `/robots.txt` | Every crawler allowed, no sitemap |
| Any other path | 302 to the same path and query on the main site |
| `http://` | 301 to `https://` |
| Any method but GET and HEAD | 405 |

The Worker holds no list of addresses and no secret. The website looks the
hostname up among the public organizer pages and answers 404 unless exactly
one live page names it. A page is cached for at most 60 seconds, so a
suspended address stops within about a minute.

The hostname comes from the address Cloudflare routed, never from a header.
The website receives six request headers (`FORWARDED_HEADERS` in
`src/index.mjs`) and never a cookie or a sign-in; cookies it sets are dropped.

## Plan limits

- Workers Free: 100,000 requests a day for the whole account, shared with
  `infra/cron-dispatcher`; 10 ms of CPU and 50 subrequests per request. The
  Worker makes at most one subrequest, and waiting for it is not CPU time. One
  first visit is the page plus its scripts, styles, fonts and icons, so the
  limit is a few thousand first visits a day, not 100,000.
- Past the daily limit Cloudflare answers with its own error 1027 until
  midnight UTC. The main site is not affected.
- Cloudflare for SaaS (Free, Pro and Business): 100 custom hostnames
  included, then $0.10 each per month.

## Setup (once, in this order)

1. **Zone.** Add a domain we own to Cloudflare as its own zone, with a neutral
   name and nothing else on it. Do not use the main site's zone. Turn on
   Cloudflare for SaaS under SSL/TLS, Custom Hostnames.
2. **Fallback origin.** In that zone add a proxied `AAAA` record with the value
   `100::`, for example on `edge`, and set it as the fallback origin. The
   address leads nowhere on purpose: the Worker answers first. Organizers'
   `CNAME` records point at this name (`CUSTOM_DOMAINS_CNAME_TARGET`).
3. **Worker and route.** From the repository root:

   ```sh
   npx --yes wrangler@4.173.1 login
   npx --yes wrangler@4.173.1 deploy --config infra/custom-domain-worker/wrangler.toml \
     --var "SITE_ORIGIN:$(node -p 'require("./packages/brand/brand.json").web.origin')" \
     --var "PAGE_ORIGIN:https://catch-dating-app-64e51.web.app"
   ```

   Then add the route `*/*` for this Worker in the zone (Workers Routes), with
   its failure mode set to fail closed. Add it in the dashboard: on 30 December
   2026 the command refused `*/*` even with Cloudflare for SaaS on. Pass both `--var`s on every deploy:
   without them the Worker refuses every request.
4. **API token.** Create a token with the permission **SSL and Certificates:
   Write** on this zone only. Keep it in Secret Manager as
   `CATCH_CUSTOM_DOMAINS_TOKEN`; it never goes into a file. The backend reads
   the version named by `CUSTOM_DOMAINS_TOKEN_VERSION`, with the zone's id in
   `CUSTOM_DOMAINS_ZONE_ID` and step 2's name in `CUSTOM_DOMAINS_CNAME_TARGET`.
   Set these and `CUSTOM_DOMAINS_ENABLED` as GitHub environment variables; the
   next backend release turns the feature on.
5. **Try it** with an address of ours: `/` shows the page, `/explore/` goes to
   the main site, and a suspended address answers 404 within about a minute.

## Bot protection

The main site's zone has Bot Fight Mode on (`tool/cloudflare/edge_policy.json`).
It covers the whole zone, a Skip rule cannot exempt a request from it, and this
Worker is automated traffic. So the Worker reads the same website on Firebase
Hosting (`PAGE_ORIGIN`), which is not behind that zone. There the website
answers only an organizer's page and the files it needs; every other path still
redirects to the main site (`website/src/app/surfaceHostPolicy.ts`).

If a visitor gets a plain 503 and the Worker logs `The website's protection
stopped this Worker`, `PAGE_ORIGIN` points behind bot protection.

## Roll back

- **A bad version:** `npx --yes wrangler@4.173.1 rollback --config
  infra/custom-domain-worker/wrangler.toml`.
- **One organizer:** suspend their address in Admin. Their page on the main
  site keeps working and becomes the one search engines keep again.
- **Everything:** turn the backend's `CUSTOM_DOMAINS_ENABLED` off so no new
  address starts, suspend the live ones, wait a minute, then delete the `*/*`
  route. Suspend first: until then the main site's pages tell search engines to
  use addresses that no longer answer.

## Checks

```sh
node --test infra/custom-domain-worker/worker.test.mjs
```

The test uses no network. The website's side is `website/app/site/` and
`website/src/server/ownDomainPage.ts`.
