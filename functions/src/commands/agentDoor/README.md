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
   some of those the agent asked for.
5. The approval's subject is `{memberUid, organizerId, scope, connectedAt}`.
   Every token of the connection carries it.

## Connected agents

`connections.ts` backs the Connected agents screens in Catch Host's settings
and at `/host/agents/` on the website.

- `listAgentConnections` shows each member the agents they connected. The
  organizer's owner sees the whole team's. A connection holds one refresh
  token that still works, so one such token is one row. No token, or hash of
  one, leaves the server.
- `disconnectAgent` ends a connection for the member who made it or the
  owner. The agent's next call gets a 401. It revokes in one transaction, so
  an agent that refreshes at the same moment can't keep the new pair.

A member who leaves the team needs no disconnect: every call checks they
still manage the organizer. Their agents stay on the owner's list until the
owner disconnects them or the refresh token runs out after 30 unused days.

## Tools

Nobody writes these tools by hand.
`operations/scripts/generate-agent-tools.mjs` writes
`functions/src/shared/generated/agentCommandTools.ts` from
`contracts/commands/catalog.json`. The file holds every command and every
read that lists the `agent` surface, with its scope and input schema.

- Only `organizer_manager` commands may list the agent surface. The catalog
  check enforces this.
- Most agent commands need the input's `eventId`, even where other surfaces
  may leave it out. `events_list` is how an agent finds one.
- A command whose input requires `organizerId` works on the organizer
  instead. Its tool hides `organizerId`: the door fills it in from the
  connection and refuses a call that sends one.
- `tools/list` shows the reads and commands whose scope the grant holds. If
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

`events.get` also says what a private draft still needs before it can be
published (`missingToPublish`) and links to its review page. `billing.get` is
the Owner's alone, as in the app: it shows the plan and the last 12 bills and
links to `/host/billing/`, where the Owner pays. It never returns a payment
link.

### Commands

Before every command, the door checks four things (a read skips the last):

- The connection is still live.
- The member still manages the organizer.
- The member's account still has a verified phone.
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

No command that publishes, messages guests or moves money lists the agent
surface. `event.draft` ends with a link to `/host/events/review/`, where a
person who manages the organizer:

- picks the exact place. The agent only names the venue: Google's place
  results are shown to people, with Google's attribution, and never go to an
  agent.
- makes the organizer's page public, if they own it and it isn't.
- publishes, then opens website booking.

The page calls the Host app's own callables as the signed-in member. Nothing
an agent sends can start any of these steps.

Each connection may make 60 tool calls a minute (`agentDoorBudgets`).

## Records

The door keeps its records in four server-only collections:
`agentOAuthClients`, `agentOAuthRequests`, `agentOAuthGrants` and
`agentDoorBudgets`. Each has a contract in `contracts/firestore/`, and
`door.test.ts` checks every document the door writes against it.
