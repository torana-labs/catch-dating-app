---
doc_id: host_team_access_spec
owner: host_tooling
status: proposed
---

# Host Team Access: One Number, Several Organisers

Proposed 17 Dec 2026. This compares how Catch Host handles phone accounts,
organiser teams and switching today with the owner's rules for the new
first-run flow. It then recommends one design and a phased plan. Measured at
`origin/main` `96c957eba6`. Every `path:line` is at that commit.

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
(`functions/src/organizerInsights/ownerAccess.ts`).

Event and programme staff are narrower grants. They live in `eventStaffGrants`
and `programStaffGrants`, which are mirrored to `accessGrants`, and they never
make someone an organiser manager.

### How a team member is added

`addOrganizerManager` (`functions/src/organizers/manageOrganizerTeam.ts`):

- Only the owner can call it.
- It takes a uid or a phone number. For a phone number, it searches
  `users` for `phoneNumber ==` the number (`:343-374`). It needs exactly one
  match, otherwise it fails with "No profile uses that phone" or "Manager
  profile not found" (`:89`).
- The member is active at once. Nobody asks the invitee. The Host copy says
  "Added to your team".
- If the member has no `hostProfiles` doc, one is created from their guest
  profile's name and photo (`:130`, via `professionalHostSnapshot`).
- The phone format is guessed with its own helper: ten digits mean India, and
  anything else is passed through (`:383`). Event and programme staff use the
  shared `normalizeRosterPhone` instead.

The other two staff paths work differently:

- `grantEventStaff` finds the account through Firebase Auth by phone
  (`functions/src/events/eventStaff.ts:249`). The person must have signed in
  once. The grant is active at once.
- `inviteProgramStaff` and `claimProgramStaffInvite`
  (`functions/src/programs/programStaffInvites.ts`) are the only pending
  invites keyed by phone. Each invite stores `phoneE164`, expires, and can be
  revoked. It is claimed by invite id, and the caller's token phone must
  match. This is the pattern to reuse.

### Switching

- The organiser list joins two live queries: `hostUserId`/`hostUserIds`
  contains me, and `ownerUserId` is me
  (`lib/contexts/organizers/data/organizers_repository.dart:147-180, 491`).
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
| `inviteToOrganizerTeam {organizerId, phoneNumber, label}` | Owner | Normalises the number. Refuses the owner's own number and current members. Creates or refreshes the one pending invite. Rate-limited, with up to 50 pending invites per organiser |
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
  - Join a team, which shows the person's own number to share with the owner
    and waits for the invite to arrive live.
  It is a screen to route to, not a lock. Leaving it lands on Today's empty
  state, as now.
- **Switcher.** Each organiser shows its role (Owner or Host). Pending invites
  appear as their own rows. "Start another organiser" sits at the end. The
  last choice is remembered on the device per uid, so the app reopens where
  the person left off. The switcher also opens with one organiser plus a
  pending invite, not only with two organisers.
- **Today.** With organisers, a new invite shows as a banner that opens the
  same Join or Not me sheet.
- **Team screen.** "Add as a host" becomes "Send invite". It shows a pending
  section with the label, "•••• last four", the expiry, and Revoke. After
  sending, it offers the system share sheet with a Host link and the
  invitee's number.

### Other backend work

- An expiry sweep in an existing scheduled function: pending invites past
  `expiresAt` become expired, and their number is scrubbed.
- Account deletion: add an `accessInvites` entry to
  `functions/src/safety/accountDeletionErasure.json`, and scrub invites
  addressed to the deleted number.
- Organiser archive and try-it workspace expiry revoke the organiser's
  pending invites.
- Update `docs/data_contracts.md`, `docs/backend_operation_catalog.md`, and
  the Team actions in `design/features/host_feature_responsibilities.json`.
  Run `./tool/check_data_contract.sh`.
- Migration: none for data. No invites exist, and every current team member
  is already an active grant. The clean-schema mandate covers the removed
  callable and, in step 4, the deleted `organizerTeamMemberships`.

## Phased plan

### Phase 0: screens with no schema change (fits the redesign)

1. Add the `/host/start` chooser and its redirect, using the organiser and
   duty reads Host already has. "Join a team" explains how to be added and
   shows the person's number.
2. Switcher: show the role, add "Start another organiser" there and on the
   Organizer tab, and remember the last choice on the device.
3. Send someone with duties only to `/host/work` instead of the Create empty
   state.
4. `addOrganizerManager`: look the number up through Firebase Auth, as
   `grantEventStaff` does, and use `normalizeRosterPhone`. A Host-only
   account can then be added. This changes behaviour, not schema. It still
   adds without asking, until phase 1.

Done when rules 1, 3 and 4 hold for people who already have an account, and
the Host tests cover the chooser, the redirect and the switcher.

### Phase 1: invites (the dedicated schema pass)

1. The `accessInvites` contract, rules, indexes and the three callables, with
   rules tests and handler tests for every edge case above.
2. Host: invites in the chooser, the switcher and the Today banner. Join or
   Not me, with a name step. The Team screen's pending list and Revoke.
3. Release Host, raise the minimum build, then delete `addOrganizerManager`.

Done when rule 2 holds for a number that has never signed in, and an invited
Host-only account can join, see its role, and switch.

### Phase 2: one access read (with #2474 step 4)

1. Host lists organisers, events and programmes from the person's own
   `accessGrants`, instead of the manager-field queries and
   `listMyHostAssignments`.
2. Programme staff invites move into `accessInvites`. Delete
   `programStaffInvites` and `organizerTeamMemberships`.

## Open product questions for the owner

1. **Must everyone accept an invite, including people who already have an
   account?** Recommended yes. Today they are added without being asked, and
   their guest name and photo are copied to the team.
2. **How does the invitee hear about it?** Recommended for now: the owner's
   phone share sheet, with a link and the number. It is free, and it comes
   from someone the invitee knows. An SMS or WhatsApp from Catch would cost
   money per message and needs an approved template.
3. **How long does an invite last?** Recommended 30 days. Sending again
   restarts the 30 days.
4. **Which roles at launch?** Recommended owner and Host only. Check-in staff
   stay event grants. Analyst (insights only) waits until someone asks.
5. **Can someone ask to join an organiser without an invite?** Recommended
   no: joining is by invite only. "Join a team" shows your number to share.
6. **What name does a joining member show?** Recommended: ask in Host,
   prefilled with the name the owner typed. Never copy the guest profile.
7. **Can Hosts invite, or only the owner?** Today only the owner manages the
   team. Recommended: keep it that way.

## Out of scope

- The look of the sign-in screen. The design canvas owns it. Sharing one
  widget between the two apps is a design-system task.
- Changing what an organiser manager may do.
- Programme duty inheritance, which stays "setup only" as #2474 decided.
