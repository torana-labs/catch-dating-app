---
status: active
---

# Catch Web Data

What the website and Admin must say the same way, in one place. It draws
nothing and knows no page: `@catch/web-ui` draws, and each app keeps its own
routes, screens and page copy ([docs/web_surface_architecture.md](../../docs/web_surface_architecture.md)).

- `@catch/web-data/money` formats an amount in minor units with the market
  catalog's symbol, decimals and grouping, and decides whether a price is free.
  `src/generated/currencies.ts` is written by
  `node tool/contracts/generate_market_catalog.mjs`.
- `@catch/web-data/dates` writes every date and time a person reads, in the
  apps' forms and under the apps' names (`AppTimeFormatters`): "Sat 12 Dec",
  "12 Dec, 6:30 PM". Each function takes the time zone it reads in.
  `src/dates.examples.json` is the list of forms, and both sides' tests read
  it. ESLint refuses a date
  either app writes another way (`oneWayToWriteDates` in
  `packages/web-config/lint/eslint.mjs`).
- `@catch/web-data/errors` turns a failed request into words for the person:
  strict for the public (`publicErrorText`), looser for staff (`staffErrorText`),
  and one answer for each phone-code refusal (`phoneCodeProblem`).
- `@catch/web-data/phone` is what every phone field and code step says, and how
  long a "send again" waits.
- `@catch/web-data/recaptcha` gives each phone-code request its own reCAPTCHA
  element, so a second code can be sent from the same page.

Runs on plain Node too (`--experimental-strip-types`), so relative imports carry
their `.ts` extension. The Firebase bootstrap, the callable client and query
helpers are still to move here.
