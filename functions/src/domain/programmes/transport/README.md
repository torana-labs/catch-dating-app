# Live flights

Wedding guests' arrivals are tracked through AeroDataBox's direct API: a sweep
every 15 minutes, and alerts pushed by the provider in the last six hours.
Built and tested against made-up answers; off everywhere, because no provider
account exists. `readyAt` and `manualCurbAt`, set by staff, always win over
anything a provider says.

## What happens when a flight is diverted

- The leg turns `diverted`, by push or by the next sweep. The live board shows
  an urgent "AI847 was diverted" alert, an armed flight disruption message
  goes to dispatchers, and the leg has no pickup time, so no car is planned.
- A diverted record counts even when it already names the other airport, as
  long as the number, origin and scheduled arrival agree. That airport's time
  and terminal are never saved as this pickup's.
- A status is read by name or by number: some pushes carry `11` for
  `Diverted`.
- A diversion stands until the provider gives a new arrival time for a flight
  that is on its way again. "Landed" straight after it does not send a car,
  because it may be the other airport. Staff mark the guest ready or set the
  time by hand.
- AeroDataBox documents no field naming the other airport, so the alert does
  not name one.

One push updates every guest of that wedding on the flight, and the flight has
one paid subscription per wedding. Departures and trains are never looked up,
and a flight two days past its time is dropped.

## Switches

| State | `FLIGHT_PROVIDER_CONFIG_VERSION` | `FLIGHT_PROVIDER_POLICY` | What runs |
| --- | --- | --- | --- |
| Off (now) | Blank | Blank | Nothing: no reads, no secret, no provider. The webhook refuses every request |
| Off, key stored | Pinned version | Blank or expired | Only the release of subscriptions still on record. The key is read only if there is one |
| Trial | Pinned version | `polling-pilot` | Up to five named journeys for up to 24 hours, polling only |
| Live | Pinned version | `alerts` | Sweeps and pushes for named weddings or all of them |

The live policy is one line of JSON with exactly these fields:

```json
{"schema":"catch.flight-policy/v1","mode":"alerts","programIds":"all","startsAt":"2027-02-01T00:00:00Z","expiresAt":"2027-08-01T00:00:00Z","maxRequestsPerDay":1000,"maxAlertsPerDay":500}
```

`programIds` is `"all"` or up to 50 ids. The dates may span a year at most, so
the plan is looked at again. A malformed or expired policy is off.

Limits, all in the server-only `rateLimits` collection:

- every status call is reserved first, one a second and `maxRequestsPerDay` a
  UTC day, and a failed call is not given back;
- every alert delivery is counted. Past `maxAlertsPerDay` the sweep deletes the
  subscriptions and polling carries on, so spending can overrun by about 15
  minutes of deliveries.

These count attempts, not the provider's units, and not use of the same
account elsewhere. AeroDataBox alerts are prepaid credits, and nothing here
refills them.

## Turning it on

The release still refuses any policy
(`tool/firebase/prepare_functions_params_for_deploy.mjs`,
"must remain unconfigured in this milestone"). That refusal stays until the
owner has chosen the provider. Then, in order:

1. The owner opens the account and picks the plan (comparison below), and
   settles the retention question below.
2. Store the key on dev as described in "Secure DEV entry", and set
   `FLIGHT_PROVIDER_CONFIG_VERSION` on the dev GitHub environment.
3. In one reviewed change, replace the refusal with: a policy needs
   `FLIGHT_PROVIDER_CONFIG_VERSION`, must pass the same checks as
   `readFlightProviderPolicy`, and is written instead of the forced `" "`.
   Its tests assert the refusal today and change with it.
4. On dev, run a one-day `polling-pilot` on one real flight, then `alerts` on
   one test wedding. Keep the first real push, and check that its shape and
   status match `pushedFlights` and `normalizeAeroFlight`. A real diversion
   cannot be arranged: replay that push with the status changed.
5. Set the production secret and policy, release, and set `flight-tracking` to
   `on` in `tool/firebase/feature_states.json`.

To turn it off, blank the policy and keep the credential reference until the
sweep has released the subscriptions. Blanking both at once leaves them
running at the provider.

## Secure DEV entry (needs the owner's go-ahead)

This follows the existing Secret Manager authority and the concurrent secrets
architecture audit; it introduces no alternate credential store.

- Project: `catchdates-dev` (from `.firebaserc`).
- Proposed secret: `FLIGHT_PROVIDER_CONFIG`.
- Proposed first reference:
  `projects/catchdates-dev/secrets/FLIGHT_PROVIDER_CONFIG/versions/1`.
  If the secret already exists, metadata-only review must select the actual
  positive numeric version; never assume 1, use `latest`, or cross projects.
- Payload must have exactly three properties:
  `schema` = `catch.flight-provider/v1`, `apiKey`, `webhookSecret`.
  The webhook secret must be independently generated, random, and at least
  32 non-whitespace characters. The API key is for `api.aerodatabox.com`
  with `X-Api-Key`, not RapidAPI or API.Market.
- Proposed eventual identity:
  `flight-provider@catchdates-dev.iam.gserviceaccount.com`, with
  `roles/secretmanager.secretAccessor` on this secret only. It is not
  provisioned or selected in source. The current default compute identity has
  broader existing secret grants; adding a flight-secret binding alone does
  not isolate it. Runtime Firestore permissions must be
  reviewed separately; no secret admin/version-manager/project-wide accessor
  permission is needed by polling. Deployment/readiness identities need
  metadata, not payload access. Stage/prod use separate project resources.

At a later, specifically approved secure-entry step, the user opens Google
Cloud Console → Secret Manager → **catchdates-dev**, creates or selects the
reviewed secret, and enters the JSON payload themselves in the secret-version
editor. The user supplies the sensitive values locally; do not send them to an
agent, chat, PR, shell command/history, logs, screenshot, dotenv file or source.
An agent may subsequently inspect metadata only. Secret creation/version
addition and runtime IAM each need action-time approval; this text grants none.
Keep the policy blank until the steps above.

## Which provider

Read on 31 Dec 2026. The providers' own sites could not be opened from the
build session, so prices and features below come from search summaries of the
cited pages and from published client code. **Check the price page before
paying.** Estimates are ours: 300 flights a month, 40 status checks and 8
alerts each, before tax.

| | Business price | 300 flights | Push alerts | Diverted | India | Opening an account |
| --- | --- | --- | --- | --- | --- | --- |
| **AeroDataBox** ([price](https://aerodatabox.com/pricing), [alerts](https://aerodatabox.com/flight-alert-api-2026)) | $19 a month, 40,000 units | about $19 (26,400 units) | Yes | Status; other airport not named | Nothing found per airport; its [coverage page](https://aerodatabox.com/data-coverage) must be read | Self-serve dashboard; Indian cards not mentioned |
| **FlightAware AeroAPI** ([page](https://www.flightaware.com/commercial/aeroapi/)) | Standard, $100 a month minimum | about $108 | Yes | Status, and the other airport through a second record | No official figure found | Self-serve account; card terms not found |
| **Cirium FlightStats** ([docs](https://developer.flightstats.com/api-docs/flightstatus/v2/flightstatusresponse)) | Shown only after sign-in | Unknown | Yes | Status and the other airport, when known | Not checked | Trial approved in about a business day |
| **Aviationstack** ([docs](https://aviationstack.com/documentation)) | $49.99, 10,000 calls | about $90 | None found | Status only | Not mentioned | Self-serve, card |
| **AirLabs** ([docs](https://airlabs.co/docs/schedules)) | $49, 25,000 calls | about $49 | Beta | No diverted status found | Not checked | Self-serve |

**Recommendation: AeroDataBox, the $19 plan.** It is the cheapest, it is the
one this code already speaks, and it has both pushes and a diverted status.
Two weddings of 300 flights in one month would pass its 40,000 units; the next
plan is $99. Before paying, read its India coverage. After paying, its free
airport health endpoint says whether live updates work at the airports of the
first wedding.

If live updates are weak there, or the alert must name the other airport,
FlightAware Standard is the one to move to. It needs a new adapter beside
`aeroDataBox.ts`; the policy, sweep, diversion rules and board stay.

## Still the owner's to decide

How long a provider's times and status may be kept. An earlier reading of the
terms (3 Oct 2026) found seven days of caching on the $19 plan and longer
while subscribed on the $99 plan. Today the fields stay on the leg, and the
[R11 policy](../../../../../docs/plans/r11_program_retention_policy.md) keeps
flight fields after a wedding is archived. Either ask AeroDataBox whether a
wedding's own arrival record counts as caching, or clear the provider's fields
a week after landing. Nothing marks who wrote `actualArrivalAt` in old rows, so
a clean-up must not assume it was the provider.
