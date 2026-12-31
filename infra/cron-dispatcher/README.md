---
status: active
---

# On-time cron dispatcher

GitHub starts this repository's scheduled workflows 12-14 hours late, the
hourly watchdog included (#2651). So the prod backend deploy and the mobile
beta, meant for about 02:30 IST, used to land in the Indian afternoon. The
owner decided on 14 Dec 2026 to start the time-sensitive workflows from a
free Cloudflare Worker cron instead.

`catch-cron-dispatcher` is that Worker. At each workflow's own cron time it
calls GitHub's workflow-dispatch API (`POST
/repos/{owner}/{repo}/actions/workflows/{file}/dispatches`, `ref: main`).
Each workflow keeps its `schedule:` as a fallback for a day the Worker
misses, and that late scheduled run skips when the on-time dispatch already
started, so nothing runs twice.

## What it dispatches

| Workflow | Cron (UTC) | IST | Inputs | Why the dispatch equals the scheduled run |
|---|---|---|---|---|
| Firestore Data Validation (`data-validation.yml`) | `13 20 * * *` | 01:43 | `scheduled`, `environment=prod`, `max_docs=5000`, `fail_on_warning=false` | The schedule's own values. `scheduled` titles the run "Firestore Data Validation (scheduled)". |
| Deploy backend (`backend-deploy.yml`) | `13 21 * * *` | 02:43 | `scheduled` | `scheduled` takes the schedule's path: the newest green main commit to dev, then prod. The other inputs are ignored. |
| Mobile Beta (`mobile-beta.yml`) | `37 21 * * *` | 03:07 | `scheduled` | Both apps and platforms, built only when app sources changed since the last build, uploads on. The other inputs are ignored. |
| CI nightly trigger (`ci-nightly.yml`) | `23 2 * * *` | 07:53 | none | Its gate (`tool/ci/ci_nightly.mjs`) treats the dispatch as it treats the cron: it dispatches `ci.yml` with `nightly: true` (titled "CI nightly") once per UTC day, from 02:00. |
| Test read map (`test-read-map.yml`) | `41 3 * * *` | 09:11 | `scheduled` | `scheduled` puts the dispatch through the once-a-day gate (`tool/ci/daily_once_gate.mjs`) like the cron. |
| Proof reuse daily (`proof-reuse-daily.yml`) | `17 5 * * *` | 10:47 | `scheduled` | The same once-a-day gate, from 02:00. |
| App Check watch (`app-check-watch.yml`) | `23 4 * * *` | 09:53 | `scheduled` | The same once-a-day gate. The day's marker (`app-check-watch-day-<date>`) is uploaded only after the check succeeds, so the late fallback still runs if the on-time run failed or never started. |
| Walkthrough booking check (`booking-check.yml`) | `41 4 * * *` | 10:11 | `scheduled` | The same gate and marker (`booking-check-day-<date>`). |
| Scheduled run watchdog (`cron-watchdog.yml`) | `47 * * * *` | hourly | `dry_run=false` | The scheduled watchdog is never a dry run; its other inputs keep their defaults. |

`src/index.mjs` holds this list (`DISPATCHES`). `dispatcher.test.mjs` checks
it against the workflow files, with no network: each cron is the workflow's
own `schedule` cron, each input exists, each `scheduled` run title is the one
the fallback's gate looks for, Data Validation's values are its schedule's,
and the one Cron Trigger in `wrangler.toml` fires at exactly the minutes the
list needs.

How the fallback skips:

- Data Validation, Deploy backend and Mobile Beta give a `scheduled`
  dispatch the run title "<workflow name> (scheduled)". Their scheduled run
  starts with a read-only gate job (`tool/ci/scheduled_dispatch_gate.mjs`)
  that skips everything when a run with that title was dispatched since the
  cron occurrence it stands for (from 10 minutes before it). If it cannot
  read the runs (a rate limit, a GitHub error), it warns and lets the run
  work: a second run is the lesser risk, since the deploy and the beta skip
  unchanged work.
- The CI nightly trigger, Test read map and Proof reuse daily already ran
  once a day through their gates; the Worker's dispatch is one more wake.
- The watchdog is idempotent: its markers and concurrency group make a second
  run in the hour do nothing.

The Scheduled run watchdog counts the on-time dispatch, or a scheduled run,
as the expected run. For Data Validation, Deploy backend and Mobile Beta,
another dispatch (a dev deploy, a run by hand) no longer stands in for it.

## Free plan fit

The Workers free plan allows 100,000 requests a day, five Cron Triggers per
account and 10 ms of CPU per invocation. The Worker uses one Cron Trigger
(`13,17,23,37,41,47 * * * *`), so it wakes 144 times a day and sends at most
one GitHub request per wake; waiting on GitHub does not count as CPU. It has
no `workers.dev` address and no route, so nothing can call it over HTTP.

## Owner setup (once)

Nothing in the repository holds Cloudflare credentials, and the Worker needs
a GitHub token no agent can create, so the owner does these steps.

1. **Create the GitHub token.** Open GitHub, Settings, Developer settings,
   Personal access tokens, Fine-grained tokens, Generate new token:
   - Resource owner: `torana-labs`.
   - Expiration: the longest the organisation allows. Put a reminder a week
     before it expires (see "Rotate the token" below).
   - Repository access: Only select repositories, `catch-dating-app`.
   - Repository permissions: **Actions: Read and write**. Leave everything
     else at No access (Metadata: Read-only is added automatically).

   If the organisation requires approval for fine-grained tokens, approve it
   under the organisation's Settings, Personal access tokens, Pending
   requests. Dispatched runs show the token's owner as their actor.
2. **Sign in to Cloudflare** with the account that holds the joinoutmore.com
   zone. From the repository root:

   ```sh
   cd infra/cron-dispatcher
   npx --yes wrangler@4.173.1 login
   ```

3. **Deploy the Worker and its Cron Trigger:**

   ```sh
   npx --yes wrangler@4.173.1 deploy
   ```

4. **Store the token as a Worker secret.** Paste it when asked; it never goes
   into a file or the repository:

   ```sh
   npx --yes wrangler@4.173.1 secret put GITHUB_DISPATCH_TOKEN
   ```

5. **Check it worked.** After the next :47, a watchdog run dispatched by the
   token's owner appears:

   ```sh
   gh run list --repo torana-labs/catch-dating-app --workflow cron-watchdog.yml \
     --event workflow_dispatch --limit 3
   ```

   Each wake's log (`Dispatched <file> on main`, or the failure) shows in the
   Cloudflare dashboard (Workers & Pages, `catch-cron-dispatcher`, Logs) or
   live with `npx --yes wrangler@4.173.1 tail`. A wake whose dispatch failed
   is marked as an error there.

## Day to day

- **Redeploy** after any change to `src/index.mjs` or `wrangler.toml`, with
  step 3. The test keeps the list in step with the workflows, but not the
  deployed Worker with the repository.
- **Rotate the token** by creating a new one as in step 1 and repeating
  step 4. Until it is replaced, an expired token fails every dispatch, the
  fallback schedules run late again, and the watchdog reports them on
  "Scheduled run missed".
- **Turn it off** with `npx --yes wrangler@4.173.1 delete` from this
  directory. The workflows' own schedules keep running, late.
- **A silent Worker is reported.** While no watchdog run titled "Scheduled
  run watchdog (scheduled)" was created in 2 hours, the watchdog keeps one
  open issue, "On-time cron dispatcher is silent", with these setup steps. It
  closes the issue itself after the next on-time dispatch
  (`tool/ci/cron_dispatcher_alert.mjs`).
- A failed dispatch is never retried: GitHub can accept a dispatch and still
  answer with an error, and a retry would then run it twice. The fallback
  schedule and the watchdog cover the miss.
