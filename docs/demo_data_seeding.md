---
doc_id: demo_data_seeding
owner: recursive_audit_loop
status: active
---

# Demo Data Seeding

Demo data in Catch comes from Suvbot demo worlds. Suvbot gives each enabled
tester a private copy of one fictional world (`tool/demo/demo_seed/scenarios`,
schemaVersion 2) at a chosen moment: before, today, live or after the event.
The world's clock is shifted so that moment is now, and every document it
writes is marked `synthetic`, `demoOps` and a per-tester `seedPrefix`, so
discovery hides it and the tester's reset removes it.

Testers drive Suvbot from its chat thread in the app. Staff use the same
backend code from the internal CLI:

```bash
node tool/demo/demo_ops.mjs
```

It enables Suvbot for testers, runs Suvbot actions for them, and owns a few
smaller operations such as state toggles, readiness checks and launch cleanup.

The shared seed-world CLI and its `Seed environment data` workflow were retired
on 14 Dec 2026 in favour of Suvbot worlds (#1315). Data it wrote earlier still
carries the `demo_beta_2026` seed prefix and `seedEvents/{manifestId}`
manifests; `cleanup-demo-data` removes it.

## What A World Creates

For one tester, starting a world writes:

- the world's cast as synthetic `users/{uid}` and `publicProfiles/{uid}`
  documents, cast from the reviewed persona catalogs;
- the world's organiser, its host's `accessGrants` document and its events,
  with each event's seat ledger, seat records and cohort counts;
- `eventBookings/{eventId_uid}` and `eventAttendees` roster rows for the cast
  and for the tester on the world's main event;
- a completed `guestPayments` row when the main event is paid;
- `savedEvents/{uid_eventId}` for the world's other upcoming events;
- signup and reminder `notifications/{uid}/items/*`;
- at the after moment, up to three mutual catches: both
  `profileDecisions/{uid}/outgoing/{targetUid}` likes, the match, its alert and
  an opener message.

Suvbot validates every write against its Firestore contract before anything
reaches Firestore (`functions/src/surfaces/ops/demoOps/suvbotDocValidation.ts`). Synthetic
users have no Firebase Auth accounts.

## Sales-Grade Synthetic Supply

Sales demos require a canonical synthetic persona catalog with coherent names,
demographics, profile fields, photo sets, storage-owned assets, market-specific
venues, and event-success state. Track that work in
`sales_demo_seed_tracker.md`.

Demo worlds cast reusable personas from that catalog. Live sales-demo writes
must require uploaded assets and full profile photo metadata; draft catalogs can
be validated for internal consistency before image generation and upload are
complete.

Sales persona cohort scope lives in the
[sales demo persona cohorts](https://github.com/torana-labs/catch-knowledge/blob/main/strategy/sales-demo-persona-cohorts.md)
doc in catch-knowledge. The first
production scope is the 24-person New York cohort plus a planned 36-person India
core cohort. Do not create a separate full synthetic user set per Indian city
until there is a product reason to do so; use city overlays and roster subsets
against the reusable India core.

Persona photos are planned against
`tool/demo/demo_seed/personas/photo_activity_taxonomy.json` and
`tool/demo/demo_seed/personas/photo_composition_index.json`. The taxonomy defines
the allowed photo vocabulary; the composition index sets repeatable per-profile,
catalog-wide, city, and cohort ratios before image generation. This keeps prompts
balanced across solo portraits, food/dateable contexts, social proof, culture,
creative/work-adjacent settings, everyday candids, optional active lifestyle
shots, and a small but non-dominant running slice.

The initial New York sales catalog lives at
`tool/demo/demo_seed/personas/us_nyc_sales_personas.draft.json`. It currently
contains 24 coherent synthetic personas and 96 planned photo slots. Assets are
still draft-only until images are generated, reviewed, uploaded, and the live
asset gate passes with `--require-published-assets`.

For image generation, organization, upload, and post-upload validation, follow the
[sales demo image generation runbook](https://github.com/torana-labs/catch-knowledge/blob/main/runbooks/sales-demo-image-generation.md)
in catch-knowledge. The first batch uses the subscription
ChatGPT web UI to avoid additional API spend, one conversation per persona, and
four-person waves. Manual web downloads are still draft assets until normalized,
uploaded to UID-owned `users/{uid}/photos/` Storage paths, projected into
`users/{uid}` and `publicProfiles/{uid}`, and validated with
`--require-published-assets`.

The local API pilot generator is still useful for future provider comparisons
when the user explicitly approves API spend. It is intentionally dry-run-first
and writes generated assets under ignored `build/demo-persona-images/` output.
It does not mutate the catalog or upload storage assets; those steps happen only
after visual review.

## Event Trial

`tool/demo/event_trial.mjs` runs a pickleball tournament and a hackathon on dev
from one message to the last photo: the assistant's plan, the host's approval,
sign-ups, check-in, matches or stage turns, results and photos. It makes its own
host, judges, guests and organizer, marked `synthetic` with the run's name as
`seedPrefix`, and calls what the apps, the website and an assistant call. It can
only reach dev or the local emulators.

```sh
gcloud auth application-default login          # once, with a dev project owner
node tool/demo/event_trial.mjs                 # says what it would do
node tool/demo/event_trial.mjs --apply         # does it, about ten minutes
node tool/demo/event_trial.mjs --remove <run>  # lists what a run made
node tool/demo/event_trial.mjs --remove <run> --apply
```

The host does a day's work in minutes, so the trial waits out per-minute limits
when it lets 60 people in. App Check uses `FIREBASE_APP_CHECK_DEBUG_TOKEN` when it
is set, and otherwise a token from the Admin SDK. A login that can't sign test
people in is told which role it needs and how to give it. `--emulator` runs it on the
Auth, Firestore, Storage and Functions emulators of project `demo-catch`.

## Internal Demo Ops CLI

List commands:

```bash
node tool/demo/demo_ops.mjs list-commands
```

The supported commands are:

| Command | Purpose |
|---|---|
| `suvbot-actions` | Print the backend-owned Suvbot action catalog from `functions/src/surfaces/ops/demoOps/suvbot.ts`. |
| `suvbot` | Run one Suvbot action for a user from the CLI through the compiled Functions implementation. |
| `match-phones` | Resolve two real phone numbers and create a deterministic match without starter messages by default. |
| `warm-user` | Prepare one real account with saved events, event edges, notifications, payments, synthetic matches, and starter messages. |
| `warm-group` | Pairwise-match a small real tester group so they can dogfood chat together. |
| `reset-user-demo-state` | Delete only demo-owned relationship docs for one user while retaining their manually configured profile. |
| `validate-demo-state` | Check whether one or more users have enough state for a realistic demo. |
| `demo-checklist` | Print the screens/flows a given phone number can confidently demonstrate. |
| `cleanup-demo-data` | Pre-launch cleanup plan for all demo/synthetic documents. |
| `cleanup-stale-events` | Delete seeded past/cancelled events and dependent edges while preserving real profiles. |
| `make-event-full` | Fill a event to capacity with synthetic signed-up participants. |
| `mark-attended` | Force one real user into an attended event state for recap/swipe testing. |
| `promote-waitlist` | Move one real user into a signed-up state and create a promotion notification. |
| `create-unread-message` | Add a deterministic demo chat message so the recipient sees unread activity. |
| `create-refund` | Add a refunded payment-history row for one user/event. |
| `create-host-account` | Give one real user a host-owned demo club and event. |
| `create-check-in-event` | Create a near-immediate signed-up event at manual/user coordinates for location-gated check-in. |
| `scenario-info` | List scenario definitions under `tool/demo/demo_seed/scenarios`. |
| `list-golden-accounts` | Read the golden account registry JSON. |
| `validate-persona-catalog` | Validate the sales-grade synthetic persona catalog and optionally require uploaded assets. |
| `persona-photo-plan` | Print approved persona photo scenes and generation prompts before image generation. |
| `persona-image-generate` | Dry-run or generate the first local image pilot from the persona catalog. |

All write/delete commands are dry-run-first. Add `--apply` to mutate data.
Production writes also require `--allow-prod`.

### Suvbot Self-Service Chat

`suvbot-enable` gives a tester a deterministic `Suvbot` thread in Chats. It
writes `demoSelfServiceAccess/{uid}`, `publicProfiles/suvbot`, and
`matches/suvbot_{uid}` with a welcome message, so the app can show button-driven
demo actions inside the normal chat surface:

```bash
node tool/demo/demo_ops.mjs suvbot-enable \
  --env prod \
  --phones +919000000001 \
  --apply \
  --allow-prod
```

The deployed callables are `listSuvbotDemoActions` and
`requestSuvbotDemoOperation`. Both are self-scoped to the signed-in user and
require `demoSelfServiceAccess/{uid}.enabled == true`. The app renders chips
from `listSuvbotDemoActions`, so new actions can be shipped by deploying
Functions instead of requiring another app update.

Current backend-owned actions are:

| Action | Purpose |
|---|---|
| `refreshDemoState` | Destructive two-tap action that deletes the caller's demo-owned state, preserves their real profile and Suvbot thread, then warms all demo surfaces again. |
| `clearDemoState` | Destructive two-tap action that deletes the caller's demo-owned state without writing fresh state. |
| `warmSignupState` | Create saved events plus signed-up/waitlisted event state. |
| `warmPostEventState` | Create attended-event state for recap and swipe-window testing. |
| `warmChatState` | Create seeded match threads for chat testing. |
| `warmPaymentState` | Create demo payment-history state for a paid seeded event. |
| `resetChats` | Destructive two-tap action that deletes demo-owned matches, swipe edges, and chat alerts. |
| `resetBookings` | Destructive two-tap action that deletes demo-owned saved events, bookings, schedule locks, and payments. |
| `resetNotifications` | Destructive two-tap action that deletes demo-owned notifications only. |
| `matchTesterByPhone` | Create a seeded match with another allowlisted tester by typed phone number. |
| `checkDemoState` | Report saved demo events, active/attended demo event states, seeded match threads, and demo payments. |
| `help` | Explain the available Suvbot actions. |
| `message` | Record typed text and route supported shortcuts, such as `match +919999999999`. |

Suvbot intentionally does not expose global world reseeding, another user's
unallowlisted phone number, or arbitrary admin commands to beta users.

Use the same backend code from local tooling:

```bash
node tool/demo/demo_ops.mjs suvbot-actions
node tool/demo/demo_ops.mjs suvbot \
  --env prod \
  --phone +919999999999 \
  --action warmChatState \
  --apply \
  --allow-prod
```

The `suvbot` command builds `functions/` and imports
`functions/lib/surfaces/ops/demoOps/suvbot.js` before running. Add
`--skip-functions-build` only when you already built Functions and want to
reuse the existing compiled output.

### Validate Sales Personas

Use this before a demo world casts from a persona catalog:

```bash
node tool/demo/demo_ops.mjs validate-persona-catalog \
  --persona-catalog tool/demo/demo_seed/personas/us_nyc_sales_personas.draft.json
```

Live sales-demo seeding should require uploaded assets:

```bash
node tool/demo/demo_ops.mjs validate-persona-catalog \
  --persona-catalog tool/demo/demo_seed/personas/us_nyc_sales_personas.draft.json \
  --require-published-assets
```

Before spending on image generation, review the planned photo scenes and prompts:

```bash
node tool/demo/demo_ops.mjs persona-photo-plan \
  --persona-catalog tool/demo/demo_seed/personas/us_nyc_sales_personas.draft.json
```

For a reviewable prompt document:

```bash
node tool/demo/demo_ops.mjs persona-photo-plan \
  --persona-catalog tool/demo/demo_seed/personas/us_nyc_sales_personas.draft.json \
  --format markdown
```

Dry-run the first image-generation pilot:

```bash
node tool/demo/demo_ops.mjs persona-image-generate \
  --persona-catalog tool/demo/demo_seed/personas/us_nyc_sales_personas.draft.json
```

Generate local review images after the dry run looks right:

```bash
node tool/demo/demo_ops.mjs persona-image-generate \
  --persona-catalog tool/demo/demo_seed/personas/us_nyc_sales_personas.draft.json \
  --apply
```

The pilot config is
`tool/demo/demo_seed/personas/image_generation_pilot.json`. Override the pilot
with `--personas <id,...>`, `--image-model <model>`, or
`--image-output-dir <path>` when comparing providers or re-running a smaller
slice.

For the Gemini/Nano Banana provider comparison, use the Gemini pilot config:

```bash
node tool/demo/demo_ops.mjs persona-image-generate \
  --persona-catalog tool/demo/demo_seed/personas/us_nyc_sales_personas.draft.json \
  --image-pilot-config tool/demo/demo_seed/personas/image_generation_pilot.gemini.json \
  --personas nyc_maya_shah_001 \
  --image-output-dir build/demo-persona-images-gemini \
  --apply
```

Gemini generation requires `GEMINI_API_KEY`, `GOOGLE_API_KEY`, or
`GOOGLE_GENAI_API_KEY` in the shell. The default Gemini model is Nano Banana Pro
(`gemini-3-pro-image-preview`) with `gemini-3.1-flash-image-preview` as the
fallback if the primary model is unavailable.

If API limits block the scripted pilot, use ChatGPT web only as a manual
review fallback. Keep downloaded images in ignored `build/demo-persona-images/`
output with a local manifest and do not mutate the persona catalog or storage
URLs until the assets have passed review, normalization, upload, and
`--require-published-assets`.

### Match Two Real Testers

Use this when you want yourself and a friend to appear in each other's chat tab
so you can dogfood Catch instead of moving the conversation to WhatsApp:

```bash
node tool/demo/demo_ops.mjs match-phones \
  --env prod \
  --phone-a +919000000011 \
  --phone-b +919000000012 \
  --apply \
  --allow-prod
```

By default this creates/repairs the match directly and writes match
notifications, but it does not fabricate a chat transcript. It records all
written paths under
`demoOpsEvents/{operationId}` and marks documents with `demoOps: true` so they can
be reset later.

To intentionally create starter messages for a scripted demo, add:

```bash
--with-messages
```

Opt-in starter messages are backdated into the recent past. The command does
not use a Firestore server timestamp for generated chat rows because demo plans
need deterministic dry-run output and repeatable document IDs.

To exercise the actual profile-decision trigger as well, add the legacy-named
option:

```bash
--via-swipes
```

To write only reciprocal profile-decision likes and rely on the deployed trigger
to create the match:

```bash
--via-swipes-only
```

`--via-swipes` requires a shared attended event. The command auto-detects one
from `eventBookings`; if there is no shared attended event, pass
`--event-id` or warm the users first. The option writes
`profileDecisions/{uid}/outgoing/{targetUid}` documents.

### Warm One Account

Use this before handing a TestFlight build to an investor, advisor, or beta
tester who needs the app to feel alive immediately:

```bash
node tool/demo/demo_ops.mjs warm-user \
  --env prod \
  --phone +919000000011 \
  --apply \
  --allow-prod
```

This creates a curated demo state around the real account:

- saved upcoming events;
- signed-up, waitlisted, and attended event participation edges when matching events exist;
- a completed paid-flow payment when a paid upcoming event exists;
- dashboard notifications;
- synthetic matches and starter chat messages.

After applying, the tool recomputes event and event-club aggregate projections from
edge documents so list/detail counts remain consistent.

### Warm A Dogfood Group

Use this for 3-10 real testers who should all be able to chat with each other:

```bash
node tool/demo/demo_ops.mjs warm-group \
  --env prod \
  --phones +919000000011,+919000000012,+919000000013 \
  --apply \
  --allow-prod
```

The command pairwise-matches every phone number in the group and creates starter
messages. It is intentionally deterministic, so rerunning repairs the same
match docs instead of creating duplicate conversations.

### Reset One Account's Demo State

Use this when one tester's seeded state is messy but you want to preserve their
manual onboarding/profile edits:

```bash
node tool/demo/demo_ops.mjs reset-user-demo-state \
  --env prod \
  --phone +919000000014 \
  --apply \
  --allow-prod
```

The reset command deletes only demo-owned relationship/activity docs connected
to that user:

- `eventBookings` by `uid`;
- `savedEvents` by `uid`;
- `payments` by `userId`;
- `profileDecisions/{uid}/outgoing/*` and incoming demo profile decisions;
- demo-owned `matches` involving the user and the entire message subcollection
  under those disposable match threads, including real dogfood messages sent
  inside the seeded relationship;
- `notifications/{uid}/items/*`.

It does not delete `users/{uid}` or `publicProfiles/{uid}`.

### Clean Up Stale Seeded Events

Use this when the seeded world has accumulated cancelled or past events and you
want to remove those stale event docs plus their relationship edges without
touching real user profiles:

```bash
node tool/demo/demo_ops.mjs cleanup-stale-events \
  --env prod \
  --apply \
  --allow-prod
```

The command is dry-run-first if you omit `--apply`. It deletes stale seeded
`events`, `eventBookings`, schedule locks, saved events, payments, reviews,
event-linked profile decisions, demo match threads tied to stale event IDs, and event/match
notifications. It recomputes event and event-club aggregates after apply.

To keep one stale category:

```bash
--keep-past-events
--keep-cancelled-events
```

### Create A Check-In Test Event

Use this when you need to test the location-gated self check-in flow on a real
phone. The event starts five minutes after the command events, so the 10-minute
pre-event check-in window is already open:

```bash
node tool/demo/demo_ops.mjs create-check-in-event \
  --env prod \
  --phone +919000000011 \
  --lat 28.6129 \
  --lng 77.2295 \
  --meeting-point "India Gate" \
  --apply \
  --allow-prod
```

If you omit `--lat` and `--lng`, the command uses the private coordinates on
`users/{uid}`. It creates a demo club, host membership, one signed-up
participation edge for the real tester, schedule locks, and aggregate repairs.

### Validate Demo Readiness

Before a demo, run:

```bash
node tool/demo/demo_ops.mjs validate-demo-state \
  --env prod \
  --phones +919000000011,+919000000012
```

The validator checks for a public profile and enough active matches, messages,
event participations, notifications, saved events, payments, and outgoing
profile decisions to make the app feel warm. It is deliberately product-oriented: it answers “will
this account feel useful in a demo?” rather than merely validating Firestore
schema shape.

## Demo Checklist

Use this before handing someone a phone or TestFlight login:

```bash
node tool/demo/demo_ops.mjs demo-checklist \
  --env prod \
  --phone +919000000011
```

The checklist converts raw counts into capabilities such as profile, event detail,
post-event recap, matches, chat, saved events, payment history, and notifications.

## Live Chats QA Closure

Use this checklist to close `MATCH-CHAT-OWNER-QA-001`. It is intentionally an
owner-operated live-account loop because it depends on a real phone, the active
Firestore project, and real tester accounts.

1. Confirm the target account has enough state for Chats:

   ```bash
   node tool/demo/demo_ops.mjs validate-demo-state \
     --env prod \
     --phone +919000000011
   ```

2. If the account is missing a chat partner, create or repair a deterministic
   live-tester match. First inspect the dry run, then rerun with `--apply` only
   when the proposed paths are expected:

   ```bash
   node tool/demo/demo_ops.mjs match-phones \
     --env prod \
     --phone-a +919000000011 \
     --phone-b +919000000012 \
     --allow-prod

   node tool/demo/demo_ops.mjs match-phones \
     --env prod \
     --phone-a +919000000011 \
     --phone-b +919000000012 \
     --apply \
     --allow-prod
   ```

3. If the chat list has stale or duplicated demo-owned threads for one tester,
   reset only that tester's disposable relationship state, then warm it again:

   ```bash
   node tool/demo/demo_ops.mjs reset-user-demo-state \
     --env prod \
     --phone +919000000011 \
     --apply \
     --allow-prod

   node tool/demo/demo_ops.mjs warm-user \
     --env prod \
     --phone +919000000011 \
     --apply \
     --allow-prod
   ```

4. Create one unread message when the badge, ordering, and opened-thread
   behavior need a deterministic live check:

   ```bash
   node tool/demo/demo_ops.mjs create-unread-message \
     --env prod \
     --from-phone +919000000012 \
     --to-phone +919000000011 \
     --text "Want to try the Saturday route?" \
     --apply \
     --allow-prod
   ```

5. On the live phone, verify the Chats list and thread:

   - the list shows one visible conversation per matched person;
   - unread count and ordering update after the deterministic unread message;
   - opening the thread shows the same match, message, and shared event context;
   - profile images use thumbnails and do not flash full-size source photos;
   - no duplicate synthetic name/photo pairs appear for the active account.

6. If thumbnails are missing on real data, run the profile-thumbnail backfill
   from an authenticated shell targeting the intended Firebase project. Dry-run
   first, review `missing` and `skipped`, then apply only when the plan is
   expected:

   ```bash
   GOOGLE_CLOUD_PROJECT=<firebase-project-id> \
   FIREBASE_STORAGE_BUCKET=<firebase-storage-bucket> \
   npm --prefix functions run backfill:profile-thumbnails

   GOOGLE_CLOUD_PROJECT=<firebase-project-id> \
   FIREBASE_STORAGE_BUCKET=<firebase-storage-bucket> \
   npm --prefix functions run backfill:profile-thumbnails -- --apply
   ```

7. After any writes, rerun both validators:

   ```bash
   node tool/demo/demo_ops.mjs validate-demo-state \
     --env prod \
     --phone +919000000011

   node tool/data/validate_firestore_data.mjs --env prod
   ```

## State Toggles

Use these to force specific screens or edge states without reseeding the whole
world:

```bash
# Fill a event to capacity with synthetic participants.
node tool/demo/demo_ops.mjs make-event-full \
  --env prod \
  --event-id demo_beta_2026_run_mumbai_01_01 \
  --apply \
  --allow-prod

# Mark a real tester as attended so recap/swipe flows unlock.
node tool/demo/demo_ops.mjs mark-attended \
  --env prod \
  --phone +919000000011 \
  --event-id demo_beta_2026_run_mumbai_01_05 \
  --apply \
  --allow-prod

# Promote a waitlisted tester and create the activity item.
node tool/demo/demo_ops.mjs promote-waitlist \
  --env prod \
  --phone +919000000011 \
  --event-id demo_beta_2026_run_mumbai_01_01 \
  --apply \
  --allow-prod

# Add a new chat message from one tester to another.
node tool/demo/demo_ops.mjs create-unread-message \
  --env prod \
  --from-phone +919000000012 \
  --to-phone +919000000011 \
  --text "Want to try the Saturday route?" \
  --apply \
  --allow-prod

# Create a refunded payment row.
node tool/demo/demo_ops.mjs create-refund \
  --env prod \
  --phone +919000000011 \
  --event-id demo_beta_2026_run_mumbai_01_02 \
  --apply \
  --allow-prod

# Create a host-owned club/event for host tools.
node tool/demo/demo_ops.mjs create-host-account \
  --env prod \
  --phone +919000000011 \
  --apply \
  --allow-prod
```

Edge-writing commands mark documents with demo metadata and write manifests.
Commands that change event participation or club membership state also recompute
aggregate projections after apply.

## Scenarios And Golden Accounts

Scenario JSON files live under `tool/demo/demo_seed/scenarios`:

- `investor-demo`
- `dogfood-group`
- `host-demo`
- `payments-demo`
- `empty-state-demo`
- `safety-demo`

Inspect them with:

```bash
node tool/demo/demo_ops.mjs scenario-info
node tool/demo/demo_ops.mjs scenario-info --demo-scenario investor-demo
```

The golden-account registry template is:

```bash
tool/demo/demo_seed/golden_accounts.example.json
```

Read it with:

```bash
node tool/demo/demo_ops.mjs list-golden-accounts
```

Create a local, ignored `tool/demo/demo_seed/golden_accounts.json` later when real
TestFlight accounts are assigned to stable roles.

## Launch Cleanup

Before public launch, run a dry run:

```bash
node tool/demo/demo_ops.mjs cleanup-demo-data \
  --env prod \
  --keep-seed-prefixes cross_paths_mumbai_qa \
  --allow-prod
```

Then apply only after reviewing the path count:

```bash
node tool/demo/demo_ops.mjs cleanup-demo-data \
  --env prod \
  --keep-seed-prefixes cross_paths_mumbai_qa \
  --apply \
  --allow-prod
```

Cleanup scans known top-level and nested demo surfaces for `demoOps`,
`synthetic`, and known `seedPrefix` markers. It scans `organizers` and their
owner seats, deletes match messages before match docs, and
includes `seedEvents` plus `demoOpsEvents` manifests. A keep prefix protects
documents that carry or reference the retained QA seed. Event
`validate-demo-state` and the broader Firestore validator after cleanup to prove
zero demo residue before launch.

## TestFlight Refresh Cadence

For active beta testing, use this rhythm:

- When inviting a new tester: use `suvbot-enable`, then let them start a world
  from the Suvbot thread (or run `warm-user` for them).
- When one tester gets messy: use `reset-user-demo-state`, then `warm-user`.
- When a world's events age out: start the world again; Suvbot shifts its clock
  to the chosen moment and replaces the old copy in place.
- Before any investor/advisor walkthrough: event `demo-checklist` for the exact
  phone number and fix the listed gaps.

## First-Class Demo Tooling Principles

Treat this tooling as product infrastructure:

- **Dry-run first:** every mutation command should show its plan before writes.
- **Prod guard:** prod writes require both `--apply` and `--allow-prod`.
- **Deterministic IDs:** reevents should repair state, not create duplicates.
- **Manifested writes:** each operation writes a `demoOpsEvents/{operationId}`
  manifest with affected users and document paths.
- **Reversible state:** demo-owned documents include `demoOps`, `demoOpsId`, and
  `seedPrefix` markers so single-user reset and future cleanup can find them.
- **Explicit disposal policy:** demo-created match documents are tagged as
  `demoOpsEntityType: "matchThread"` with
  `demoOpsDisposalPolicy: "deleteThreadWithMessages"` because the relationship
  is disposable even when real testers chat inside it.
- **Profile preservation:** never overwrite real `users/{uid}` or
  `publicProfiles/{uid}` from demo tooling.
- **Thumbnail-complete synthetic profiles:** seeded synthetic users and
  `publicProfiles` must include `profilePhotos.thumbnailUrl` values derived
  from their profile photos. Event detail and dashboard hype avatars
  intentionally prefer thumbnail imagery for blurred tiny social-proof circles;
  missing thumbnails degrade back to deterministic color placeholders or
  full-photo fallback paths.
- **Edge-first counts:** when tooling writes relationship edges, recompute parent
  aggregate projections instead of hand-tuning counts.
- **Relationship invariants:** profile decisions and decision-derived matches
  must be backed by attended `eventBookings` for both users on the same
  event. Suvbot writes catches only between guests checked in at the world's
  event.
- **Architecture signal:** if a demo command has to duplicate complicated product
  logic, that is evidence the production mutation should probably move behind a
  callable/repository seam.

## Prerequisites

Install Functions dependencies if needed:

```bash
npm --prefix functions install
```

Live Firebase writes use the Admin SDK, so the shell needs Application Default
Credentials or a service account:

```bash
gcloud auth application-default login
gcloud auth application-default set-quota-project catchdates-dev
```

Alternatively:

```bash
export GOOGLE_APPLICATION_CREDENTIALS=/path/to/service-account.json
```

Emulator events do not need live credentials.

## Cross Paths Internal Fixture

Cross Paths needs more than profile documents. A candidate must be signed up
for an upcoming event, globally opted in, opted in for that event under the
current terms, objectively showcase-ready, and bound to a reviewed profile
fingerprint. The dedicated operation creates that complete chain for exactly
one synthetic viewer and one or two synthetic candidates:

```bash
npm --prefix functions run build
node tool/demo/demo_ops.mjs seed-cross-paths --env dev --json
node tool/demo/demo_ops.mjs seed-cross-paths --env dev --apply
```

The command is dry-run-first. It reads an existing synthetic world under one
seed prefix: its users and at least one event. The default prefix,
`demo_beta_2026`, is the shared world the retired seed CLI wrote, so it works
only where that world still exists; nothing writes a new world under it. Dev
and emulator runs can select any other synthetic seed with `--seed-prefix`.
If an old event has moved
outside the six-hour-to-fourteen-day Cross Paths window, it creates one fresh,
free synthetic event with only the selected viewer and candidates signed up.
The chosen synthetic event is explicitly marked
`crossPathsDiscoveryEnabled: true`; the backend's synthetic-only exception is
also scoped to an identical non-empty `seedPrefix`, preventing data from two
synthetic worlds from mixing. It never opts in a real anchor account or changes
a real event's pilot switch.

Production has one intentionally narrow exception for internal Mumbai QA. It
accepts only `cross_paths_mumbai_qa`, viewer
`cross_paths_mumbai_qa_user_002`, event
`cross_paths_mumbai_qa_run_mumbai_01_01`, hidden organizer `courtside`, exactly
two candidates, and fictional test phone `+16505550101`. The command requires
`--allow-prod`, `--allow-prod-cross-paths-fixture`, test-login configuration,
and all pinned IDs. Synthetic organizers and events remain absent from public
Explore and Host listings; the selected viewer sees the fixture only through
their signed-up participation.

For a repeatable Consumer-app login, use a fictional Firebase test phone and a
six-digit test code. Never use a real person's phone or OTP:

```bash
node tool/demo/demo_ops.mjs seed-cross-paths \
  --env dev \
  --apply \
  --configure-test-login \
  --test-phone +16505550101 \
  --test-code 123456
```

The operation first uses the Firebase Admin credential. If that principal can
manage Auth users but cannot read/update Identity Platform configuration, it
falls back to the active `gcloud` account; that account must have
`firebaseauth.configs.get` and `firebaseauth.configs.update` permission.

Cross Paths is part of the normal Consumer client; its temporary Remote Config
rollout switches have been retired. To exercise a non-production fixture, run
the normal Consumer build:

```bash
./tool/flutter_with_env.sh dev consumer run \
  -d "<device-id>"
```

There is no longer a compile-time preview lab. Eligibility remains bounded by
the synthetic seed prefix, selected event, layered consent, showcase review,
admission policy, and server-owned safety checks in every environment.

## Demo Ops Backlog

Approved and implemented:

- Per-tester demo worlds through Suvbot, which replaced the shared seed-world
  CLI (retired 14 Dec 2026).
- One-command direct matching for two real phone numbers.
- Optional reciprocal swipe writes for match trigger testing.
- One-user warmup for investor/beta demos.
- Real tester group warmup for dogfooding chat.
- One-user demo-state reset that preserves real profile configuration.
- Product-oriented demo-readiness validation.

Recommended next additions:

- **Golden personas:** named internal demo accounts such as founder, host,
  high-activity attendee, new user, paid-event user, and empty-state user.
- **Scenario snapshots:** `investor-demo`, `press-demo`, `host-demo`,
  `payments-demo`, `safety-demo`, and `empty-state-demo` JSON scenario files.
- **Conversation scripts:** deterministic chat transcripts with richer pacing,
  unread/read variants, image-message variants, and moderation-edge examples.
- **State toggles:** commands such as `make-event-full`, `promote-waitlist`,
  `mark-attended`, `create-refund`, `create-unread-message`, and
  `create-host-account`.
- **Demo checklist export:** a command that prints a human checklist for the
  exact screens a given phone number can demonstrate.
- **Launch cleanup:** a hard pre-launch command that deletes all `synthetic`,
  `demoOps`, and `seedPrefix` documents and then validates zero demo residue.
- **Admin UI:** later, wrap the CLI operations in a locked internal admin panel
  or callable-only staff tool once the command semantics stabilize.

Architecture signals to watch:

- If demo tools need to create production-owned documents directly, that is
  acceptable for Admin SDK tooling but should stay visibly marked and audited.
- If direct writes become the only reliable way to create valid app state, move
  the matching/bookings/notifications operation into a callable that both app
  and tooling can invoke.
- Match/message triggers now copy demo metadata through
  `functions/src/platform/records/demoMetadata.ts` so notification projections remain
  cleanup-safe.
- If resetting one user's state requires broad collection scans, add stronger
  ownership indexes or per-operation manifests before beta data volume grows.
  The current reset command intentionally scans `profileDecisions/*/outgoing`
  instead of requiring an indexed collection-group query; this is acceptable for
  small beta data and should be revisited before seeded data becomes large.
- If “warm user” requires too many unrelated writes, consider adding a formal
  onboarding/demo-state service boundary in Functions so network-effect setup
  becomes one backend-owned transaction.
