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
   `getAgentConnection` shows them the agent's name and the scopes it asked
   for.
4. `decideAgentConnection` approves or denies the request. An approval names
   one organizer the member manages, which is checked in the decision's
   transaction. It also names the scopes the member ticked, which must be
   some of those the agent asked for.
5. The approval's subject is `{memberUid, organizerId, scope}`. Every token
   of the connection carries it.

The consent screen and the Connected agents list come in a later PR. Until
then nobody can connect an agent.

## Tools

Nobody writes these tools by hand.
`operations/scripts/generate-agent-tools.mjs` writes
`functions/src/shared/generated/agentCommandTools.ts` from
`contracts/commands/catalog.json`. The file holds every command that lists
the `agent` surface, with its scope, effect and input schema.

- Only `organizer_manager` commands may list the agent surface. The catalog
  check enforces this.
- Every agent tool needs the input's `eventId`, even where other surfaces
  may leave it out.
- `tools/list` shows the commands whose scope the grant holds. If any of
  them makes drafts, it also shows `apply_draft`.

Before every call, the door checks four things:

- The connection is still live.
- The member still manages the organizer.
- The member's account still has a verified phone.
- The event belongs to the connected organizer.

The door then runs the command's own callable handler (`handlers.ts`). The
request it passes names the member and their verified phone. The payload has
`surface: "agent"`. The handler makes the same checks, writes the same
receipt and computes the same preview hash as a tap in Catch Host.

Calling a tool always previews. A draft stays private, so the agent may save
it on its own: it calls `apply_draft` with the tool's name, the same input
and the preview's `previewHash`. The command refuses an apply whose preview
has changed since. The idempotency key is derived from the connection, the
command and the input, so an apply reuses its preview's key. Calling apply
again with the same input replays the receipt instead of saving twice.

Commands that publish, message guests or move money list no agent surface
yet. When they do, a person approves them in Outmore, not in the agent's
chat.

Each connection may make 60 tool calls a minute (`agentDoorBudgets`).

## Records

The door keeps its records in four server-only collections:
`agentOAuthClients`, `agentOAuthRequests`, `agentOAuthGrants` and
`agentDoorBudgets`. Each has a contract in `contracts/firestore/`, and
`door.test.ts` checks every document the door writes against it.
