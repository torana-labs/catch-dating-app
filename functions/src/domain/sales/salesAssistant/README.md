# Sales assistant HTTPS boundary

`http.ts` answers the versioned HTTP adapter and the MCP endpoint, on
`functions/src/domain/sales/service.ts`; `wiring/http.ts` deploys it.
Private collection rules and schema ownership are integrated in source.
Deployment and a real vendor connection require separate runtime acceptance.

The deployed function serves `GET /v1/openapi.json`. Business requests use
`POST /v1/actions/{action}` with the registered non-admin client Firebase ID
token in `Authorization: Bearer`, and the client and delegation IDs in their
named headers. The employee token is never given to the external assistant.
Each request re-verifies the client token, resolves the delegated employee,
and checks current employee admin claims, the active client binding, the live
delegation, its expiry and scope. The shared service rechecks delegation and
client state inside each mutation transaction, including receipt replay. It
charges transactional minute and daily budgets before calling the shared service.
The service remains responsible for strict action payloads, host/field scope,
revision and idempotency receipts, and safe read projections.

Approving a connection at Settings → Assistants (MCP door, below) creates the
client account and its access in one step. The owner endpoints here do the same
piece by piece.

An Admin Owner uses their own Firebase ID token to register an existing
non-admin Firebase Auth client UID via `PUT /v1/clients/{clientId}` with
`{requestId,expectedRevision,authUid,active}`, issue a delegation via
`POST /v1/delegations` with `requestId` and `expectedRevision: 0`, and revoke
one via `POST /v1/delegations/{delegationId}/revoke` with `requestId` and the
current `expectedRevision`. Exact owner reads are available at
`GET /v1/clients/{clientId}`, `GET /v1/delegations/{delegationId}`, and
`GET /v1/management/receipts/{requestId}`. The owner endpoint rechecks current
owner claims and has a bounded request budget. Every management mutation
atomically writes one immutable issuer-bound receipt and audit event. An exact
retry returns its original result without changing live state; a different
request ID must use the current revision. Issuance is
limited to existing active employees and clients, explicit host/action scopes,
optional field IDs, an expiry within 90 days, and rate and daily ceilings.
Issuing a delegation revokes the client's earlier ones, so a client always has
at most one. These endpoints do not create a client account or obtain its
Firebase credentials.

Gateway collections `assistantClients`, `assistantDelegations`,
`assistantGatewayBudgets`, and `assistantManagementReceipts` are server-owned.
Their source schemas live under `contracts/firestore/assistant_*.schema.json`.
Current Firestore rules explicitly deny client SDK access to these collections,
and the contract registry records their server ownership.
Budget documents include `expiresAt` for the same TTL maintenance process used
by rate-limit counters.
No assistant route can send, publish, approve claims or messages, change
payment state, merge identities, lift a hold, or export a contact list.

## Which hosts a delegation covers

`hostScope: "assigned"` covers the hosts assigned to the Sales person the
assistant acts for, read on every call. It allows only what Sales staff may do
themselves (`domain/sales/staffAccess.ts`).

`hostScope: "all"` covers every Sales host, the ones added later included; it
is what an approval gives unless the Owner names hosts. With
`hostScope: "named"`, `organizerIds` lists at most 30 hosts, and the actions
that find or add others (`hosts.search`, `hosts.add`, `leads.*`) are left out.
A delegation written before `hostScope` existed keeps exactly what it had: its
named organizers or, with none, the outreach queue alone. Nothing widens it
except an Owner's approval, at Settings → Assistants or on reconnecting. An
action added to a permission later waits for that approval too.

The scope is checked before the call and again inside its transaction, with
the delegation re-read. The do-not-list, privacy restrictions, account holds,
request budgets and the daily limit apply whatever the scope.

## Errors

A refusal answers `{error, code, remedy}` (MCP: the same in the tool result,
with `isError`). `code` is stable and `remedy` says what to do next, so an
assistant can act on it or tell the person who can (`failures.ts`; the Sales
services raise theirs through `domain/sales/errors.ts`). Nothing about an
unexpected failure is passed on beyond a generic code.

## Finding and adding hosts

- `hosts.search` finds hosts by name, exact Instagram handle, city, deal stage
  or research status, 25 a page with `nextCursor`. `hosts.get` adds the host's
  holds with why each applies, and which channels exist on record, never the
  address behind one (`domain/sales/hostDirectory.ts`).
- `hosts.add` creates a private host through the CSV import's own identity
  matching, claims and do-not-list check (`prospecting.ts`). A match returns
  the existing host. A possible match or a missing detail is held as an import
  lead with the reason; nothing is merged.
- `leads.list` and `leads.complete` read and finish held leads the same way.
  Dismissing a lead, or picking between possible matches, stays with a person.
- `hosts.get` also takes `organizerIds`, up to ten, and answers for each. Its
  `imported` part is what the latest import said about the host.
- `hosts.settleDuplicate` with `decision: "flag"` says two hosts look like one
  organizer. An employee then merges them, undoes a merge or records that they
  differ, on the host's page in Admin (`domain/sales/duplicates.ts`). A merged
  host is archived and points at the kept one: nothing moves, and the kept
  host's message history covers both.
- `hosts.update` changes a host's summary and next action only.
  `contacts.list` and `contacts.upsert` read and add people by name and role;
  an assistant can neither read nor write their endpoints.
- `tasks.list` without an organizer lists due tasks across every host.
- `evidence.propose` waits for a person to accept it. Evidence about a person
  is refused (`person_evidence_private`).

## Logging what happened elsewhere

`activities.log` with `outreach_sent_manual` or `reply` records a message that
didn't go through the queue, by a person or an assistant
(`domain/sales/sentMessages.ts`, shared with `outreach.confirm`). In one
transaction a sent message moves a new deal to Contacted, closes the older
follow-ups and opens the next; a reply closes them and moves the deal to In
conversation.

- A new conversation logged for today uses one of the day's places. Logging is
  never refused for the limit, since the message already went out, but the
  queue then hands out fewer. Past days are kept as `backfilled` and use none
  of today's; no date may be in the future.
- A reply needs an earlier message to that host on record, from the queue or
  logged (`no_earlier_message`).
- The same message logged twice returns the first record
  (`alreadyRecorded: true`), under a new request ID too. A message recorded
  before logging moved deals gets its deal and follow-up that way, once.
- While the assistant has a queue message to that host in hand, it reports it
  with `outreach.confirm` (`message_in_hand`).

## The outreach queue

The outreach queue actions (`outreach.status`, `outreach.next`,
`outreach.confirm`) hand out and confirm messages an employee has already
approved; the assistant sends them itself and reports the result. An assistant
with only "Send approved messages" logs messages and replies but no other kind
of activity (`records_access_required`). An older queue-only delegation logs
only a `reply`, without an `opportunityId`, from an organizer that same client
sent a message to before it.

`outreach.status` says how many messages can go out now (`sendable`), why the
rest can't (`blockers`: reason, count and remedy), how many drafts wait or came
back, what this client has in hand, with the words while it may still send
them, and the one thing to do next (`next`). It also gives the evidence each
host needs, with the exact labels (`evidenceRules`), the founding places left in
each open city, and the running version.

Someone marked do not contact stays that way on every host that lists the same
address, checked again when a message is handed out. An assistant learns only
that the person can't be written to.

An approval binds the exact text, the channel and the recipient. When any of
them changes before the message is handed out, the queue holds it and it needs
approving again.

A lease records the client that took it, and no other client can confirm it.
A message whose lease ended without a report is held: that client may still
report it late, or an employee settles it in Admin. Only an employee may
answer `send_again`.
Delegated clients never read contact endpoints, so they get Instagram
messages to an organizer's own handle, not emails. The function binds the
do-not-list key for `outreach.next`.

`catch-admin run <sales action> --assistant-client <id>
--assistant-delegation <id>` calls this API as a registered client. Its ID
token comes from `CATCH_ADMIN_ASSISTANT_ID_TOKEN`, which
`tool/firebase/assistant_id_token.mjs` prints: the script signs in as the
client's own Firebase account through the Admin SDK and refuses an account
that holds any role.

## Drafting

`outreach.propose` prepares a host's first message in one call: its evidence,
the person, the organizer's public handle, an opening line and the Owner's
templates for the rest (`domain/sales/salesIntelligence/outreachProposals.ts`). It
answers `waiting`, or `not_ready` with every problem and its remedy, and then
saves nothing. A refusal over evidence names the rule that wasn't met. When the
saved Instagram handle is wrong, `instagram` gives the right one and
`correctsInstagram` names the wrong one; approving the message saves it. An opening line that repeats a template
comes back as a warning. A template may hold `{city}`, filled in with the host's
own city. The Owner decides once, in Admin at Sales → Messages; approving
runs every ordinary check in order and queues the message. An assistant can't
approve, and one connected before this action existed waits for the Owner's
approval of it, like any action added to a permission later. The calls below are
for follow-ups.

`drafting.catalog`, `drafting.saveClause`, `drafting.generate` and
`drafting.job` (`drafting.ts`) let an agent prepare outreach for the
hosts its delegation covers; an older queue-only delegation can't hold them.
The agent reads an organizer's clauses and evidence, saves clauses, and asks
for a draft built only from approved clauses. A clause in the agent's own
words is saved unapproved; one that repeats an Owner template
(`salesSettings/outreachTemplates`, read through `outreach.status`) word for
word, with its `templateId`, is approved by the template. The agent can't
approve, copy or send a draft: a person reviews the exact text in Admin at
Sales → Messages, beside its recipient, channel and evidence, and approves it,
edits it or sends it back. Only an approved draft enters the outreach queue. An
edit is kept beside the original, takes back an approval that hasn't been
handed out, and needs approving itself. `drafting.drafts` lists what became of
the drafts, with the reason one was sent back.

The Sales intelligence services take employee principals only, so these
actions run as the delegation's employee, an Owner reduced to an admin, and
the services' authorize hook re-runs the delegation check for the organizer
the request names. `drafting.ts` prefixes each request ID with a digest of
the client ID, so an agent's receipts and draft jobs never meet the
employee's own, and a job is read only under its own organizer. Request IDs
here are at most 80 characters.

## Demo blueprints

`demos.capability`, `demos.blueprint` and `demos.saveBlueprint` (`demos.ts`)
let an agent fill a Sales demo blueprint for a host its delegation covers: the preview copy, the form review, field mappings and a setup plan.
A setup plan can carry the organizer's own form as the agent read it
(`domain/sales/salesDemo/setupPlan.ts`); the Forms reader's own parser and validator
check it on save, and the Forms creator builds it as a private draft when
the host claims.

These call the Admin's own `salesDemo` services with a delegated actor in
place of the Owner check, so the capability and evidence gates, Sales
account and privacy checks, revisions, receipts and audit apply unchanged,
and the actor's authorize hook re-runs the live delegation check before and
inside each transaction. The agent only drafts: it can't change a reviewed
or withdrawn blueprint, review one or issue an invitation. Request IDs are
namespaced by client, as for drafting.

## MCP door

Sales is one area of the Admin agent door
([admin/agentDoor](../../../surfaces/admin/agentDoor/README.md)), which owns who may connect
an assistant and the tools for the rest of Admin. Both lists come from one
address and one token. An assistant with no Sales access sees no Sales tools.

The same delegated actions are MCP tools at `<Admin origin>/mcp` (Streamable
HTTP, JSON responses, no server stream). The Admin site's Hosting rewrites send
`/mcp`, `/oauth/*` and the OAuth discovery documents under `/.well-known/` to
this function, so the issuer is the Admin origin.

The OAuth server and the MCP protocol are shared by every agent door
(`functions/src/platform/agentAccess/`). `oauth.ts` and `mcp.ts` here hold
only the Sales door's settings, its tools and what an approval binds.

A client connects with OAuth 2.1: it registers itself
(`POST /oauth/register`, public clients only), sends the browser to
`/oauth/authorize` with PKCE S256, and a staff member answers at
Settings → Assistants (`adminGetAssistantConnection`,
`adminDecideAssistantConnection`). The code (two minutes, single use) is exchanged at
`/oauth/token` for a one-hour access token and a 30-day refresh token that
rotates on use; a replayed code or refresh token revokes the whole approval,
and `/oauth/revoke` ends it too. Only SHA-256 hashes of codes and tokens are
stored (`assistantOAuthGrants`), beside the registrations
(`assistantOAuthClients`) and pending requests (`assistantOAuthRequests`);
all three are server-only and expire by TTL.

### Connect an assistant

1. In the assistant app, add `<Admin origin>/mcp` as a custom connector. The
   app opens Settings → Assistants in Admin; sign in to Admin. The
   request lasts ten minutes, so start again from the app if it expired.
2. Tick what the assistant may do. In Sales (`access.ts` maps each to its
   actions): send approved messages, draft messages, prepare demos, or read
   and update Sales records. All of it covers every Sales host; "Limit to
   some" names at most 30 instead. A Sales person's assistant gets records
   only, on the hosts assigned to them.
3. Approve, or ask the Owner if you aren't one. One transaction creates the assistant account, its 90-day
   delegation, the audit entry and the connection. The account behind it has
   no password, email or phone, so nobody can sign in to it.
4. In the app, ask for the outreach status. `outreach_status` answers with
   today's limit and how many messages wait; before an outreach policy is
   saved it says there is none, and `outreach_next` hands out nothing.

Choosing an existing assistant instead keeps the access it has, unless the Owner
presses **Change its access** and gives it another.

Settings → Assistants lists every assistant with access (`connections.ts`):
what it may do, on which hosts, when its app last fetched a token, and
when its access ends. **Renew** issues the same access for 90 days from now
and works after it has ended, when the assistant's tools answer that it must
be renewed. **Change access** replaces what it may do, for 90 days from now,
without disconnecting the app; a row says when its access predates something
its permissions now include. An app unused for 30 days is signed out and must
connect again.
**Revoke** ends the account, its delegation and its tokens at once; connecting
the app again creates a new account.

A token carries no authority of its own. Each MCP call resolves the client's
live delegation and runs the HTTP API's checks: current employee and
client users, the delegation's actions and scope, payload rules, budgets, and
the in-transaction recheck, which re-reads the token, so a revoked token or a
deactivated client stops a call mid-flight. `tools/list` returns only the
delegation's actions; tool names replace dots with underscores
(`outreach_next`). Deactivating the assistant client ends every connection
bound to it.

