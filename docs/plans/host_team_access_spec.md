---
doc_id: host_team_access_spec
owner: host_tooling
status: approved
---

# Host Team Access: One Number, Several Organisers

Proposed 17 Dec 2026, and approved the same day: the owner answered the open
questions (see [Decisions](#decisions-17-dec-2026)). This compares how Catch
Host handles phone accounts, organiser teams and switching today with the
owner's rules for the new first-run flow. It then sets out one design and a
phased plan. Measured at `origin/main` `96c957eba6`. Every `path:line` is at
that commit.

The redesigned Host first run shows the same phone and code screen as the guest
app. After the code, it shows "How will you host?". That screen offers "Start
your own organiser" and "Join a team", and lists any team that has already
added this number.

## The owner's rules (17 Dec 2026)

1. A number unknown to Host signs in with the same phone and code screen as
   the guest app. Right after sign-in, Host asks whether the person is starting
   a new organiser or joining a team.
2. If an organiser has already added that number to its team, that team shows
   first. The person can still start their own organiser.
3. Someone who is already on another organiser's team can still create their
   own organiser with the same number.
4. One number can belong to several organisers, each with its own
   permissions. The person switches between them in the app.

## Summary

- Rules 3 and 4 already work in the backend. One account can own and manage
  any number of organisers. The Host app hides both, though. "Create
  organiser" only appears when a person has no organiser. The switcher shows
  names only, and it forgets the choice at every launch.
- Rule 2 cannot work today. Adding a team member needs an account that already
  exists *and* has a guest-app profile. Nothing is stored for a number that
  has never signed in. A Host-only account cannot be added at all.
- Rule 1 has no step to attach to. After the code, Host goes straight to
  Today, which shows "Create your first organizer".
- Recommendation: keep `accessGrants` as the only authority. Add one
  `accessInvites` collection: a pending grant bound to a verified phone
  number. The invitee accepts it in Host, and acceptance writes the grant in
  the same transaction. Ship the screens that need no schema change first. Put
  the invite schema in the dedicated schema pass.
- The invitee hears about an invite two ways. The owner's share sheet always
  works. A WhatsApp template from Catch's own number follows. SMS comes only
  once an SMS provider and its Indian DLT registration exist.

## What works today

### One identity across both apps

- The guest app and Host use one Firebase project
  (`packages/platform/lib/firebase/firebase_options_prod.dart`). A phone number
  signs in to the same uid in both apps.
- `users/{uid}` is the guest profile. Only guest onboarding creates it. Rules
  bind its `phoneNumber` to the verified token (`firestore.rules:541`).
- `hostProfiles/{uid}` is the professional profile: name, avatar, title and
  bio, with no phone (`contracts/firestore/host_profiles.schema.json`). Host
  never writes `users/{uid}`.

### Sign-in and routing

- Host has its own sign-in screen (`apps/host/lib/onboarding/sign_in_screen.dart`)
  over the shared `AuthController`. The guest app uses `AuthScreen`. Both run
  the same OTP mutations, but the two screens are separate widgets.
- After sign-in, the shared redirect sends Host to `from` or to Today
  (`lib/pages/frame/routing/router_frame.dart:173`). Host waits on no profile
  and has no post-sign-in step.
- With no organiser, Today, Organizer, Events and Insights each show an empty
  state with "Create organizer" (`apps/host/lib/today/host_today_screen.dart:196`).
  That opens setup (`apps/host/lib/onboarding/setup_screen.dart`). Setup's
  first step asks "Is this you?" for unclaimed pages found by the verified
  phone (`findClaimableOrganizers`, see `docs/shadow_profiles.md`). That
  feature is switched off.

### How organiser membership is modelled

> Since 28 Dec 2026 a host holds only what the owner turned on for them.
> `contracts/shared/organizer_permissions.schema.json` is the one document
> that lists the permissions, what each agent scope needs and what each part
> of the website's owner view needs. The owner's choices are stored on the
> organizer (`hostPermissions`), and the same transaction copies them to
> `accessGrants` for security rules. Nothing else decides what a host or
> their agent can do. The owner can also keep some or all of a host's
> permissions from that host's agents (`hostAgentPermissions`); an agent
> never has more than its host.

There are two roles, `owner` and `manager`. The UI calls a manager a "Host".
The roles live in four places, all written in one transaction by the team
callables:

| Store | What it holds | Who reads it |
|---|---|---|
| `organizers.{hostUserId, ownerUserId, hostUserIds, hostProfiles}` | The canonical manager fields and the team's display snapshots | Callables (`requireOrganizerManager`), and the Host app's organiser list |
| `accessGrants/organizer__{organizerId}__{uid}` | `role` owner or manager, `status` | Security rules, since #2474 step 3 (`functions/src/domain/access/organizerAccessGrants.ts`; `firestore.rules:2809`) |
| `organizerTeamMemberships/{organizerId}_{uid}` | `role`, `status` active or removed | `listMyHostAssignments`, the assignment views, the Admin overview and account deletion. #2474 step 4 deletes it |
| `hostProfiles/{uid}` | Name and avatar | The team list and guest-facing host credits |

The website owner view maps owner to `owner` and manager to `editor`. It
reserves an `analyst` role that no team command grants yet
(`functions/src/domain/insights/organizerInsights/ownerAccess.ts`).

Event and programme staff are narrower grants. They live in `eventStaffGrants`
and `programStaffGrants`, which are mirrored to `accessGrants`, and they never
make someone an organiser manager.

### How a team member is added

`addOrganizerManager` (`functions/src/domain/organizers/manageOrganizerTeam.ts`):

- Only the owner can call it.
- It takes a uid or a phone number. For a phone number, it searches
  `users` for `phoneNumber ==` the number (`:343-374`). It needs exactly one
  match, otherwise it fails with "No profile uses that phone" or "Manager
  profile not found" (`:89`).
- The member is active at once. Nobody asks the invitee. The Host copy says
  "Added to your team".
- The team sees the member's host profile name and photo, never their guest
  profile (phase 0, step 4). A member with no `hostProfiles` doc shows the
  placeholder name until Host's Today asks them for one, and saving it
  updates every team they are on through `syncHostProfile`.
- The phone format is guessed with its own helper: ten digits mean India, and
  anything else is passed through (`:383`). Event and programme staff use the
  shared `normalizeRosterPhone` instead.

The other two staff paths work differently:

- `grantEventStaff` finds the account through Firebase Auth by phone
  (`functions/src/domain/events/eventStaff.ts:249`). The person must have signed in
  once. The grant is active at once.
- `inviteProgramStaff` and `claimProgramStaffInvite`
  (`functions/src/domain/programmes/programStaffInvites.ts`) are the only pending
  invites keyed by phone. Each invite stores `phoneE164`, expires, and can be
  revoked. It is claimed by invite id, and the caller's token phone must
  match. This is the pattern to reuse.

### Switching

- The organiser list joins two live queries: `hostUserId`/`hostUserIds`
  contains me, and `ownerUserId` is me
  (`packages/catch_organizers/lib/data/organizers_repository.dart:147-180, 491`).
  Owned organisers sort first, then by name (`:515`).
- The selection only lasts for the session
  (`apps/host/lib/organizer/selection/host_organizer_selection_controller.dart:15`).
  Each launch opens the first organiser (`:51`).
- The shell offers the switcher only with two or more organisers
  (`apps/host/lib/routing/shell/host_shell_screen.dart:147`). The sheet
  lists names only, with no role, no pending invites and no "Start another".
- Someone with only event or programme duty lands on Today's "Create your
  first organizer". Their work screen (`/host/work`) opens only from a link.

## What is missing, rule by rule

| Rule | Today | Missing |
|---|---|---|
| 1. Ask "new organiser or join a team?" after sign-in | Sign-in goes to Today, whose empty state offers only Create | A post-sign-in chooser route, and a redirect that sends a person with no organiser, invite or duty to it. "Join a team" has nothing to show when no invite exists. The Host and guest sign-in screens are still two widgets (a design task, not a backend one) |
| 2. A team that already added the number shows first | Impossible: an owner can only add an existing account that has a guest profile | Invites stored against a phone before any account exists. Host needs to read them with the verified phone, and accept or decline them |
| 3. A team member can still start their own organiser | Allowed by `createOrganizer`, but "Create organizer" only appears when a person has no organiser | "Start another organiser" in the switcher and on the Organizer tab |
| 4. Several organisers, each with its own permissions, and switching | The backend supports it: one role per organiser in `accessGrants` | The switcher should show the role and pending invites, and remember the last choice. The Host app still reads the manager fields instead of `accessGrants` (#2474 step 4) |

## Edge cases

| Case | Today | Proposed |
|---|---|---|
| The invited number already owns another organiser | Added at once if it has a guest profile, otherwise it fails | Allowed. The invite shows in their switcher and as a Today banner. Once accepted, they have both organisers, with their own one first |
| The owner invites their own number, or someone already on the team | Re-adding is a silent merge | Refused with a plain message ("You already own this organiser", "Already on your team") |
| A revoked invite | No invites exist. Removing a member is `removeOrganizerManager` | The invite leaves the invitee's list live. Accepting after a revoke fails with "This invite was withdrawn". Once accepted, an invite can't be revoked; the owner uses Remove from team |
| Two invites from different organisers | n/a | Both are listed. Each is accepted or declined on its own, and accepting one leaves the other pending |
| Two invites from the same organiser | n/a | At most one pending invite per organiser and number, checked in the transaction as `inviteProgramStaff` does. Sending again refreshes the expiry |
| A guest-app account with the same number | Same uid. Adding it copies the guest name and photo into the organiser's team snapshot without asking | Same uid, and the guest profile stays private. Host asks for the name to show the team when the person accepts or starts. It prefills the name the owner typed, never the guest profile |
| A Host-only account (no guest profile) | Cannot be added ("No profile uses that phone") | Works: the invite is matched on the verified token phone, not on `users` |
| Someone with event or programme duty only | Lands on "Create your first organizer" | Goes straight to their work. "Start your own" and their invites stay reachable from it |
| An unclaimed page found for the number ("Is this you?") and an invite at once | n/a | Invites first (rule 2). The claim prompt stays inside "Start your own" |
| The organiser is archived or deleted while an invite is pending | n/a | Accepting refuses. Archiving revokes the organiser's pending invites |
| The owner transfers ownership | n/a | Invites belong to the organiser, not to the person who sent them. They stay valid, and the new owner can revoke them |
| A recycled number reaches a stranger | n/a | The invite expires, it names the organiser and who it was meant for, and "Not me" declines it |
| The invitee's account was deleted | `deletedUsers` blocks the add | Accepting checks `deletedUsers`. Account deletion scrubs pending invites sent to that number |
| Removed, then invited again | The team doc goes back to active | A new invite. Accepting it makes the grant active again |
| The invited number sent STOP to Catch's WhatsApp | n/a | No WhatsApp message. The owner's share sheet still works, and the invite still shows in Host |
| The invited number is not on WhatsApp | n/a | WhatsApp refuses the send. SMS is tried only when an SMS sender is set up; otherwise the share sheet is the only way |
| An owner sends invites to many strangers | n/a | Invite limits per organiser and per day, one message from Catch per invite, and at most one Catch invite message per number in any 7 days, whichever organiser sends it |

## Recommended design

### Principles

- `accessGrants` stays the only authority, as #2474 decided. An invite grants
  nothing until it is accepted. Acceptance writes the grant and the
  organiser's manager fields in one transaction, never through a trigger.
- The phone number comes only from the caller's verified token, never from the
  request. `findClaimableOrganizers` and `claimProgramStaffInvite` already
  work this way.
- Joining is always explicit, including for people who already have an
  account. This replaces today's silent add.
- One pending-invite shape for every scope. Organisers come first; programme
  staff invites move into it when #2474 step 4 deletes the old collections.

### Data: `accessInvites/{inviteId}`

The id is a random `inv_…`, so the phone never appears in a document path.

| Field | Notes |
|---|---|
| `scopeType`, `scopeId`, `organizerId` | `organizer` for now. Matches `accessGrants` |
| `role` | `manager` for organiser invites. Ownership moves only by transfer |
| `assignments` | Empty for organisers. Programme duties when those move in |
| `phoneE164` | The number the invite is bound to, normalised by `normalizeRosterPhone`. Set to null once the invite is accepted, declined, revoked or expired |
| `phoneLastFour` | Kept after the scrub, so the team list can show "•••• 0015" |
| `inviteeLabel` | The name the owner typed. It prefills the invitee's host name |
| `status` | `pending`, `accepted`, `declined`, `revoked` or `expired` |
| `messageConsent` | Whether the owner confirmed the person expects a message from Catch, with the consent copy's version. A message from Catch is sent only when this is set |
| `notice` | The message from Catch: channel (`whatsapp` or `sms`), state (`claimed`, `accepted`, `failed`, `unknown`, `skipped` and why), provider message id or error code, and when. Server-only. See [Telling the invitee](#telling-the-invitee) |
| `createdBy`, `createdAt`, `expiresAt`, `respondedByUid`, `respondedAt`, `revokedBy`, `revokedAt`, `updatedAt`, `revision` | Lifecycle, as on `programStaffInvites` |

**Why store the number itself rather than a keyed hash.** The phone-lead
index hashes numbers because they come from third-party records
(`docs/shadow_profiles.md`). An invite's number is typed by an owner for
someone they know, and only that owner and that person can read it. Storing
the number lets a security rule compare it with the token. The invitee's app
can then watch its invites live, and a new one appears the moment the owner
sends it. With a hash, rules cannot compute the match, so Host would have to
poll a callable. `programStaffInvites` already stores the number. The number
is cleared as soon as the invite stops being pending.

### Rules and indexes

- The invitee can get and list an invite when `status == 'pending'` and
  `phoneE164 == request.auth.token.phone_number`, unless their account is
  deleted.
- The organiser's owner and managers can list it by `scopeType == 'organizer'`
  and `scopeId`, so the Team screen shows what is pending.
- No client writes.
- Indexes: `(phoneE164, status)` for the invitee,
  `(scopeType, scopeId, status)` for the team list, and `(status, expiresAt)`
  for the expiry sweep. Declare each with a `firestore-index:` comment beside
  its query, as `listMyHostAssignments.ts` does.

### Callables

| Callable | Who | Does |
|---|---|---|
| `inviteToOrganizerTeam {organizerId, phoneNumber, label, messageConsent}` | Owner | Normalises the number. Refuses the owner's own number and current members. Creates or refreshes the one pending invite (a refresh restarts the 30 days). Rate-limited, with up to 50 pending invites per organiser. Takes `messageConsent`; once the invite is saved, it starts the message from Catch, which never fails the invite |
| `revokeAccessInvite {inviteId}` | Owner | Pending to revoked, and scrubs the number |
| `respondToAccessInvite {inviteId, decision, displayName?}` | Invitee | Checks that the invite is pending, not expired, and that its `phoneE164` equals the token phone. Checks the organiser is active and the caller is not deleted. Accept writes what `addOrganizerManagerHandler` writes today, in one transaction: the manager fields and snapshot, `stageOrganizerAccessGrants`, the team doc until step 4, and `hostProfiles` from `displayName`. Decline only closes the invite. A repeat call is a no-op |

- `addOrganizerManager` then loses its phone path. Its uid path has no client
  caller left once the Team screen sends invites. Delete it after the Host
  minimum build is raised past the release that stops calling it.
- `removeOrganizerManager` and `transferOrganizerOwnership` stay unchanged.

### Host app

- **A route after sign-in: "How will you host?"** (`/host/start`). The router
  sends a signed-in person there when all three are empty: their organisers
  (`hostOperableOrganizersProvider`), their duties (`hostWorkAssignmentsProvider`)
  and their pending invites. The screen lists:
  - the pending invites first, each with Join and Not me;
  - Start your own, which opens today's setup with its "Is this you?" step;
  - Join a team, which says "Ask your organiser to add this number", shows
    the person's own number with a share button, and waits for the invite to
    arrive live. There is no way to ask to join without an invite.
  It is a screen to route to, not a lock. Leaving it lands on Today's empty
  state, as now.
- **Switcher.** Each organiser shows its role (Owner or Host). Pending invites
  appear as their own rows. "Start another organiser" sits at the end. The
  last choice is remembered on the device per uid, so the app reopens where
  the person left off. The switcher also opens with one organiser plus a
  pending invite, not only with two organisers.
- **Today.** With organisers, a new invite shows as a banner that opens the
  same Join or Not me sheet.
- **Team screen.** "Add as a host" becomes "Send invite". The form asks for
  the number and the name, and has one checkbox: "They expect a WhatsApp
  from Catch about this". After sending, it always opens the system share
  sheet with a Host link and the invitee's number. Below the sheet it says
  whether Catch is also messaging them ("We'll also send a WhatsApp" or
  "Share this so they know"). The pending section shows the label,
  "•••• last four", the expiry, whether Catch's message was sent, and
  Revoke.

### Telling the invitee

The owner chose both ways: the owner's share sheet, and a message from Catch.
The invite itself never depends on either. It appears in Host the moment it
is saved, for anyone who signs in with that number.

**1. The share sheet (always).** After sending, Host opens the phone's share
sheet with a Host app link and the line "Sign in with {number} to join
{organiser}". It is free, it comes from someone the invitee knows, and it
works whatever Catch's messaging setup is.

**2. WhatsApp from Catch's own number (first).** This is ready to use today:

- Catch's number already sends approved templates in production. The
  `host_app_link`, `host_lead_welcome` and `host_walkthrough_booked`
  templates go out through `catchTemplateSender`
  (`functions/src/domain/messaging/catchMessaging/catchSender.ts`) with
  `CATCH_WHATSAPP_REPLIES_ENABLED` on.
- The existing pattern does the rest:
  - it claims one attempt before calling WhatsApp;
  - it never sends after STOP (`catchWhatsappEndpointStops`);
  - it records the send as Catch's automatic message in the person's Support
    thread;
  - a refused or unconfirmed send is logged and never retried.
  The invite message reuses it as `functions/src/organizers/teamInviteWhatsapp.ts`,
  behind a new `CATCH_WHATSAPP_TEAM_INVITE_ENABLED` gate (default off). The
  gate needs `CATCH_WHATSAPP_REPLIES_ENABLED` too.
- **The template to get approved.** It is a new entry in
  `functions/src/domain/messaging/catchMessaging/catchTemplates.ts`, approved in Meta Business
  Manager on Catch's WhatsApp account before the gate is turned on:
  - Name `host_team_invite`, language `en`, category Utility.
  - Body: "{{1}} added you to their team on {Host app name}. Sign in to
    {Host app name} with this number to accept. The invite lasts 30 days. Not
    expecting this? You can ignore it."
  - `{{1}}` is the organiser's name, cleaned of links and cut to 60
    characters.
  - Two static URL buttons, iPhone and Android, the same as
    `host_app_link`.
  - The owner's name is not in the message, and neither is the inviter's
    label.
  - Meta may re-file an invite to someone who is not yet a customer as
    Marketing. If it does, the template still works, but it costs the
    Marketing rate and Meta's limits on Marketing messages per person apply.
    Submit it as Utility first.
- **Cost.** Meta charges per delivered template message. From Meta's India
  rates as quoted on 17 Dec 2026, a Utility message costs about ₹0.115 and a
  Marketing message about ₹0.86, before GST. Third-party quotes disagree a
  little, so confirm against Meta's own rate card before setting a budget.
  At pilot volumes (a few hundred invites a month) this is well under ₹100 a
  month. A `CATCH_WHATSAPP_TEAM_INVITE_DAILY_CAP` parameter caps the daily
  number.
- **Consent.** Meta's policy is that a business messages someone only after
  that person agreed to hear from it. Here the owner, not the invitee, typed
  the number. So Catch sends only when the owner ticks "They expect a
  WhatsApp from Catch about this" (`messageConsent`, versioned like the lead
  forms' consent). Catch sends one message per invite, with no reminders. A
  STOP reply blocks every later Catch message to that number. Without the
  tick, the share sheet is the only notice.
- **Limits.** Catch sends one message per invite. Sending the invite again
  restarts the 30 days but sends no second message within 7 days. Catch sends
  at most one invite message per number in any 7 days, whichever organiser
  sends the invite. The usual six-hour freshness and internal-test skips
  apply.

**3. SMS (second, later).** No SMS sender is live:

- `GupshupSmsProvider` (`functions/src/domain/live/eventSuccess/operations/`) is a
  dormant adapter. Its account, DLT approvals and delivery reports are
  unconfirmed (`docs/event_success.md`).
- Before any SMS can go to an Indian number, Catch needs four things:
  - a provider account;
  - a DLT principal entity registration;
  - a sender header;
  - an approved "service" content template.
- The link in the SMS must also be on the DLT link allow-list. Expect a few
  weeks of paperwork.
- Cost is roughly ₹0.12 to ₹0.30 for each 160-character part, plus GST and
  any DLT fees. The rate depends on the contract.
- SMS is used only when WhatsApp refused the send (for example, the number
  is not on WhatsApp). It is never used when WhatsApp accepted the message,
  or when the outcome is unknown, so nobody gets two messages. The same
  `messageConsent` tick covers it.

**When neither is set up.** The invite is saved, Host shows it live, and the
Team screen says "Share this so they know". `notice.state` is `skipped` with
the reason (`not_configured`, `no_consent`, `stopped` or `limit`), so
the reason is visible later.

### Other backend work

- An expiry sweep in an existing scheduled function: pending invites past
  `expiresAt` become expired, and their number is scrubbed.
- Account deletion: add an `accessInvites` entry to
  `functions/src/domain/safety/accountDeletionErasure.json`, and scrub invites
  addressed to the deleted number.
- Organiser archive and try-it workspace expiry revoke the organiser's
  pending invites.
- Update `docs/data_contracts.md`, `docs/backend_operation_catalog.md`, and
  the Team actions in `design/features/host_feature_responsibilities.json`.
  Run `./tool/check_data_contract.sh`.
- The new WhatsApp parameters go through
  `tool/firebase/prepare_functions_params_for_deploy.mjs` and
  `tool/firebase/environment_difference_policy.json`, like the other
  `CATCH_WHATSAPP_*` gates. The send is listed in
  `docs/backend_operation_catalog/functions/`.
- Migration: none for data. No invites exist, and every current team member
  is already an active grant. The clean-schema mandate covers the removed
  callable and, in step 4, the deleted `organizerTeamMemberships`.

## Phased plan

### Phase 0: screens with no schema change (fits the redesign)

Phase 0 waits for the sign-in screen rebuild that was in progress on 17 Dec
2026. It routes from the end of that flow, so it starts once that PR lands.

1. Add the `/host/start` chooser and its redirect, using the organiser and
   duty reads Host already has. "Join a team" says "Ask your organiser to add
   this number" and shows the person's number with a share button.
2. Switcher: show the role, add "Start another organiser" there and on the
   Organizer tab, and remember the last choice on the device.
3. Send someone with duties only to `/host/work` instead of the Create empty
   state.
4. `addOrganizerManager`: stop copying the guest name and photo into
   `hostProfiles`. Host asks a member with no host profile for their name the
   next time they open that team. The phone lookup is not widened: Host-only
   accounts join through invites in phase 1, so the add-without-asking path
   does not grow.

Done when rules 3 and 4 hold, rule 1 holds for "Start your own", and the
Host tests cover the chooser, the redirect and the switcher.

### Phase 1: invites and the share sheet (the dedicated schema pass)

1. The `accessInvites` contract, rules, indexes and the three callables, with
   rules tests and handler tests for every edge case above. `messageConsent`
   and `notice` are in the contract from the start, so phase 2 needs no
   schema change.
2. Host: invites in the chooser, the switcher and the Today banner. Join or
   Not me, with a name step prefilled from the owner's label. The Team
   screen sends invites, opens the share sheet every time, and shows the
   pending list with Revoke.
3. Release Host, raise the minimum build, then delete `addOrganizerManager`.

Done when rule 2 holds for a number that has never signed in, and an invited
Host-only account can join, see its role, and switch. The share sheet is the
only notice so far, and `notice.state` records `not_configured`.

### Phase 2: WhatsApp from Catch's number

1. Submit `host_team_invite` to Meta as a Utility template on Catch's
   WhatsApp account. An owner or operator step, because code cannot do it.
2. Add the template to `catchTemplates.ts`, and `teamInviteWhatsapp.ts` on
   the existing claim, STOP and Support-thread pattern. Add the daily cap and
   the 7-day per-number limit. Turn `CATCH_WHATSAPP_TEAM_INVITE_ENABLED` on in
   dev, then prod, once Meta approves the template.

Done when an invite with the consent tick reaches a WhatsApp number once.
STOP, no tick, or the limits must each skip with a recorded reason.

### Phase 3: SMS when WhatsApp refuses (needs a provider)

Start only after the SMS sender exists for any use: a provider account, the
DLT entity, header and an approved service template, plus the link
allow-list. Then add the invite template and send SMS only after WhatsApp
refused the message. This phase is not needed for launch, because the share
sheet covers anyone WhatsApp cannot reach.

### Phase 4: one access read (with #2474 step 4)

1. Host lists organisers, events and programmes from the person's own
   `accessGrants`, instead of the manager-field queries and
   `listMyHostAssignments`.
2. Programme staff invites move into `accessInvites`. Delete
   `programStaffInvites` and `organizerTeamMemberships`.

## Decisions (17 Dec 2026)

The owner answered the open questions on 17 Dec 2026.

1. **Everyone accepts.** Every new member accepts the invite in Host,
   including people who already have an account. Catch stops copying the
   guest name and photo onto the team.
2. **The invitee hears both ways.** The owner's share sheet, with a link and
   the number, is the path that always works. Catch also sends a message:
   WhatsApp first, SMS later. See [Telling the invitee](#telling-the-invitee)
   for the template, cost, consent and fallback.
3. **Invites last 30 days.** Sending one again restarts the 30 days.
4. **Only the owner invites,** as today.
5. **"Join a team" is invite-only.** With no invite, Host shows "Ask your
   organiser to add this number" with the person's number to share. The
   invite appears the moment the owner sends it.
6. **Owner and Host are the only roles at launch.** Check-in staff stay event
   grants. Analyst waits.
7. **A new member's name is asked in Host.** It is prefilled with the name
   the owner typed, and never copied from the guest profile.
8. **No requests to join** without an invite.

One point is left to confirm before phase 2 turns on: the consent tick. Meta
lets a business message only people who agreed to hear from it. This design
relies on the owner confirming that the invitee expects the message. If the
owner prefers no tick, Catch would message only numbers that already opted in
to Catch's WhatsApp, and most invitees would get only the share sheet.

## Out of scope

- The look of the sign-in screen. The design canvas owns it. Sharing one
  widget between the two apps is a design-system task.
- Changing what an organiser manager may do.
- Programme duty inheritance, which stays "setup only" as #2474 decided.
