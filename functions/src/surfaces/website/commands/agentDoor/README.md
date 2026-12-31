# Organizer agent door

The organizer agent door lets a team member connect an AI agent (an MCP
client such as a chat assistant) to one organizer they manage. The agent then
calls Outmore's own commands as that member. It runs on the shared agent-door
code in `functions/src/platform/agentAccess/`. Issue #3132 tracks the build.

The website serves it. Its Hosting rewrites send `/mcp`, `/oauth/**` and the
OAuth `/.well-known/` documents to the `agentDoor` Function.

## Connecting

1. The agent registers itself and sends the member's browser to
   `/oauth/authorize`, asking for some of the catalog's scopes.
2. The authorize step redirects to the website's consent screen,
   `/agents/connect?connect=<requestId>`.
3. The member signs in with a phone code, as in Catch Host.
   `getAgentConnection` shows them the agent's name, the scopes it asked for
   and the organizers they manage. Scopes marked `sensitive` start unticked.
   A member who manages none sets one up there, through the
   `workspace.ensure` command, and carries on with the same request.
4. `decideAgentConnection` approves or denies the request. An approval names
   one organizer the member manages, which is checked in the decision's
   transaction. It also names the scopes the member ticked, which must be
   some of those the agent asked for. Each scope needs one of the host
   permissions `contracts/shared/organizer_permissions.schema.json` names for
   it (`x-agent-scopes`); the page offers a member only the scopes they hold
   that for, and an approval that names another is refused. The same check
   runs on every call, so turning a permission off for a host turns it off for
   their agents at once. The owner can also limit or switch off one host's
   agents (`hostAgentPermissions` on the organizer, the same permission names).
   The limit belongs to the host, not the connection, so it outlasts a new
   connection, and it can only take away from what the host has.
5. The approval's subject is `{memberUid, organizerId, scope, connectedAt}`.
   Every token of the connection carries it.

## Connected agents

`connections.ts` backs the Connected agents screens in Catch Host's settings
and at `/host/agents/` on the website.

- `listAgentConnections` shows each member the agents they connected. The
  organizer's owner sees the whole team's. A connection holds one refresh
  token that still works, so one such token is one row. No token, or hash of
  one, leaves the server.
- `updateAgentConnection` replaces what an agent may do, from its next call,
  without connecting it again. Only the member who connected it may, since it
  acts as them. It may add scopes the agent never asked for. Requests waiting
  for approval end if their scope is taken away. The agent's app may list its
  tools again only when it next starts.
- `disconnectAgent` ends a connection for the member who made it or the
  owner. The agent's next call gets a 401. It revokes in one transaction, so
  an agent that refreshes at the same moment can't keep the new pair.

A member who leaves the team needs no disconnect. Every call checks they
still manage the organizer (`access.ts`), and a projection on `organizers`
then revokes the tokens of the agents they had connected by then
(`revocation.ts`). It goes by the change, not by the team as it is when it
runs, so rejoining never revives an old agent. A suspended or deleted organizer ends every agent it
has the same way. A suspended account stops its agents while it lasts.

## Blocking an app

An Admin Owner can stop one agent app for every organizer at once
(`staffApps.ts`, Admin → Settings → Assistants). `adminListAgentApps` counts
the connections and organizers of each app and says nothing about which
organizers they are or what an agent did. `adminSetAgentAppBlock` takes a
reason and writes the admin audit log.

An agent registers itself again for each connection, so a block can't name a
registration. It names where the app sends people back to: its website's host,
or its own address scheme (`platform/agentAccess/appBlocks.ts`). An app that runs on the person's
computer has neither and is known only by the name it gives itself, which it
could change, so that block is easy to get around.

A blocked app can't connect or refresh, its calls get a 401, and its waiting
approvals can't be approved. Its connections aren't revoked, so unblocking
brings back the ones that haven't expired.

## Activity

`activity.ts` keeps one entry per call in `agentDoorActivity`: the tool, how
the call ended, and how many people and files it covered. The input and the
answer are never stored. Entries are kept for a year. `listAgentActivity`
shows a connection's last 30 days to the member who connected it and to the
owner. A read whose entry can't be saved isn't answered. Calls over the
minute limit aren't logged, so a loop can't flood the log. The limit counts
refused calls too.

## Limits

`limits.ts` counts these per connection, in `agentDoorBudgets`:

- 60 calls a minute.
- 5,000 people read a day.
- 10 export files a day.
- 20 reports of missing features a day.

The app's own limits on lists and exports are counted apart for agents
(`agentRateLimit`), so a busy agent never locks its member out of the app.

A day is a UTC day. When a connection reads more people in a day than the
organizer has contacts (and more than 200), the owner's Host app gets a push,
once that day.

## Tools

Nobody writes these tools by hand.
`operations/scripts/generate-agent-tools.mjs` writes
`functions/src/platform/generated/agentCommandTools.ts` from
`contracts/commands/catalog.json`. The file holds every command and every
read that lists the `agent` surface, with its scope and input schema.

- Only `organizer_manager` commands may list the agent surface. The catalog
  check enforces this.
- Most agent commands need the input's `eventId`, even where other surfaces
  may leave it out. `events_list` is how an agent finds one.
- A command whose input requires `organizerId` works on the organizer
  instead. Its tool hides `organizerId`: the door fills it in from the
  connection and refuses a call that sends one.
- `tools/list` shows the reads and commands whose scope, and any `alsoNeeds`
  scopes, the grant holds. `groups.sort-answers` also needs `forms:read`, so an
  agent that can't read answers can't try some out. If
  any command makes drafts, it also shows `apply_draft`.

### Reads

The catalog's `reads` change nothing, so they have no preview, receipt or
effect class, and `reads.ts` answers them at once. They follow two rules:

- A read returns what the member sees in Catch Host, for the connected
  organizer only. The organizer comes from the connection, never from the
  agent. `events.list` runs the app's own event queries.
- A read names each field it returns, and `contracts/agent_reads/` closes
  its output. A new field on an event reaches no agent until someone adds it
  here. Counts by gender, pair or cohort stay out (#2493).

The rest follow from these rules:

- Phone numbers and emails need `people.contacts:read`. Without it they are
  null, and they are also removed from the names, notes and answers people
  typed them into. An export file always holds them, so exports need it too
  (`alsoNeeds` in the catalog). A tag whose label holds one is left out.
- `personId` is encrypted (`personIds.ts`). A contact's own id is a hash that
  can be made from a phone number, so it never leaves.
- `attendance.get` and `money.summary` answer from
  `domain/live/eventGuestReport.ts` and `domain/payments/money/organizerSalesReport.ts`. A
  no-show counts only once a host recorded it, a sale counts what was paid,
  and currencies are never added together.
- `billing.get` is the owner's alone, and `money.summary` needs the host's
  "sales" permission, as in the app.
- Withdrawn form answers never leave.
- `groups.answers` counts guests per typed answer and never names one. Without
  `people.contacts:read` it leaves out answers that hold a phone number or
  email.
- People exports go to `agent-exports/` in storage, behind a link that ends
  in ten minutes. Form exports are the app's own, with its 15-minute link; a
  withdrawal makes a new file, so a link never leads to withdrawn answers. The daily commands sweep deletes files a day old
  (`exportFileSweep.ts`).

`events.get` also says what a private draft still needs before it can be
published (`missingToPublish`) and links to its review page. `billing.get`
shows the plan and the last 12 bills and
links to `/host/billing/`, where the Owner pays. It never returns a payment
link.

### Commands

Before every command, the door checks these things (a read skips the last):

- The connection is still live.
- The member still manages the organizer.
- The organizer isn't suspended.
- The member's account isn't disabled and still has a verified phone.
- The event belongs to the connected organizer.

The door then runs the command's own callable handler (`handlers.ts`). The
request it passes names the member and their verified phone. The payload has
`surface: "agent"`. The handler makes the same checks, writes the same
receipt and computes the same preview hash as a tap in Catch Host.

Calling a command always previews. A draft stays private, so the agent may save
it on its own: it calls `apply_draft` with the tool's name, the same input
and the preview's `previewHash`. The command refuses an apply whose preview
has changed since. The idempotency key is derived from the connection, the
command and the input, so an apply reuses its preview's key. Calling apply
again with the same input replays the receipt instead of saving twice.
A command on the organizer adds the preview hash to its apply key, so setting
an earlier value again is a new change and not a replay.

### What a person does

No command that publishes or moves money lists the agent surface. One that
messages guests may, but the agent can only preview it and ask. The door
refuses to apply it, and so does the command (`approval_required`):

1. The agent calls `ask_for_approval` with the preview's `previewHash`. The
   request waits in `agentApprovals` for 24 hours, at most 20 for one agent.
   The member who connected the agent gets a push. The agent gets a link to
   `/host/agents/?approval=<id>` and can follow up with `approvals_status`.
2. Only that member sees the request and may answer it, signed in with their
   phone. They see the command's own summary, with the exact text and count.
3. Asking again while a request waits, or while an approved one hasn't
   finished, gives the same request back.
4. `decideAgentApproval` runs the command as that member with the hash of the
   preview they saw. If anything changed since, nothing runs, and they get
   the new preview to review.
5. The approval's id is the idempotency key, so trying again never sends
   twice. One answer runs at a time (`attemptId`). A request goes back to
   waiting only when the command says nothing was sent; otherwise it stays
   approved, to be finished within 24 hours of the last try. A request ends
   when its agent is disconnected.

A saved `event.plan` is approved the same way. `event.approve-plan` makes the
event public, so it isn't a tool and doesn't list the agent surface: the
catalog names it as `event.plan`'s `approvedBy`. An agent calls
`ask_for_approval` with tool `event_plan` and only the `eventId`. The first
call answers with what approving does and what is still missing; calling again
with that `previewHash` stores the request. The link the agent gets, and the
request in the person's list, open `/host/events/review/`: a whole plan is read,
changed and approved there. Approving on that page answers the person's waiting
requests for the event (`answerPlanRequests`), whichever agent asked.

`event.plan` also ends with a link to `/host/events/review/`, where a
person who manages the organizer:

- picks the exact place. The agent only names the venue: Google's place
  results are shown to people, with Google's attribution, and never go to an
  agent.
- makes the organizer's page public, if they own it and it isn't.
- changes any part of the plan: the event, who takes part and how they are
  grouped, how it runs, the sign-up form, messages and photos. Each part is
  saved through `event.plan` itself (`surface: "website"`), so a person's
  change meets the same checks as an agent's, with the same fixes to take.
- approves it all once with `event.approve-plan`, which publishes the event and
  opens its sign-up form or booking. The page sends the hash of the plan on
  screen, so a plan that changed since has to be read again.

The page's other steps call the Host app's own callables as the signed-in
member. Nothing
an agent sends can start any of these steps.

### Missing features

Every connection also gets `report_missing_feature` (`featureRequests.ts`),
which needs no scope: it reads nothing and changes nothing for the organizer.
An agent uses it when no tool does what the person wants, when one does only
part of it, or when the person turned down how a tool does it.

- The tool asks the agent to tell the person first, to leave out names and
  guests, and not to promise anything.
- The door takes phone numbers and emails out before it saves the report. The
  record names the organizer and the agent, not the member. The activity log
  still holds only that a report was sent.
- The same report from the same organizer is kept once, for a year.
- `adminListAgentFeatureRequests` lists every organizer's reports to an Admin
  Owner (Admin → Settings → Assistants). The text comes from outside, so it is
  shown and never acted on.

## Records

The door keeps its records in eight server-only collections:
`agentOAuthClients`, `agentOAuthRequests`, `agentOAuthGrants`,
`agentDoorBudgets`, `agentDoorActivity`, `agentApprovals`,
`agentAppBlocks` and `agentFeatureRequests`. Each has a contract in `contracts/firestore/`, and the tests
here check every document the door writes against it.
