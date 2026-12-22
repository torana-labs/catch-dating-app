# Sales assistant HTTPS boundary

`http.ts` exports the versioned HTTP adapter wired directly to
`functions/src/admin/sales/service.ts` and registered in the Functions index.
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
No assistant route can send, publish, approve claims, change payment state,
merge identities, or export a contact list.

The outreach queue actions (`outreach.status`, `outreach.next`,
`outreach.confirm`) hand out and confirm messages an employee has already
approved; the assistant sends them itself and reports the result. A
delegation that holds only those actions, and `activities.log`, may give an
empty `organizerIds`, and then covers the whole queue; any other action needs
named organizers. Across the whole queue `activities.log` takes only a
`reply`, without an `opportunityId`, from an organizer that same client sent a
message to before the reply. Approving "Send approved messages" with no
organizers named includes it; access approved before that needs a new approval.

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

`drafting.catalog`, `drafting.saveClause`, `drafting.generate` and
`drafting.job` (`drafting.ts`) let an agent prepare outreach for the
organizers its delegation names; a queue-wide delegation can't hold them.
The agent reads an organizer's clauses and evidence, saves clauses, and asks
for a draft built only from approved clauses. A clause in the agent's own
words is saved unapproved; one that repeats an Owner template
(`salesSettings/outreachTemplates`, read through `outreach.status`) word for
word, with its `templateId`, is approved by the template. The agent can't
approve, copy or send a draft: an employee reviews the exact text in Admin,
and only an approved draft enters the outreach queue.

The Sales intelligence services take employee principals only, so these
actions run as the delegation's employee with the Owner role removed, and
the services' authorize hook re-runs the delegation check for the organizer
the request names. `drafting.ts` prefixes each request ID with a digest of
the client ID, so an agent's receipts and draft jobs never meet the
employee's own, and a job is read only under its own organizer. Request IDs
here are at most 80 characters.

## Demo blueprints

`demos.capability`, `demos.blueprint` and `demos.saveBlueprint` (`demos.ts`)
let an agent fill a Sales demo blueprint for an organizer its delegation
names: the preview copy, the form review, field mappings and a setup plan.
A setup plan can carry the organizer's own form as the agent read it
(`salesDemo/setupPlan.ts`); the Forms reader's own parser and validator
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

The same delegated actions are MCP tools at `<Admin origin>/mcp` (Streamable
HTTP, JSON responses, no server stream). The Admin site's Hosting rewrites send
`/mcp`, `/oauth/*` and the OAuth discovery documents under `/.well-known/` to
this function, so the issuer is the Admin origin.

The OAuth server and the MCP protocol are shared by every agent door
(`functions/src/platform/agentAccess/`). `oauth.ts` and `mcp.ts` here hold
only the Sales door's settings, its tools and what an approval binds.

A client connects with OAuth 2.1: it registers itself
(`POST /oauth/register`, public clients only), sends the browser to
`/oauth/authorize` with PKCE S256, and the Admin Owner answers at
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
   app opens Settings → Assistants in Admin; sign in as an Admin Owner. The
   request lasts ten minutes, so start again from the app if it expired.
2. Tick what the assistant may do (`access.ts` maps each to its actions):
   send approved messages (`outreach.*`, the whole queue), draft messages,
   prepare demos, or read and update Sales records. Everything but sending
   also needs the organizers it may work on, at most 30, and then limits
   sending to them too.
3. Approve. One transaction creates the assistant account, its 90-day
   delegation, the audit entry and the connection. The account behind it has
   no password, email or phone, so nobody can sign in to it.
4. In the app, ask for the outreach status. `outreach_status` answers with
   today's limit and how many messages wait; before an outreach policy is
   saved it says there is none, and `outreach_next` hands out nothing.

Choosing an existing account instead keeps the access it has.

Settings → Assistants lists every assistant with access (`connections.ts`):
what it may do, on which organizers, when its app last fetched a token, and
when its access ends. **Renew** issues the same access for 90 days from now
and works after it has ended, when the assistant's tools answer that it must
be renewed. An app unused for 30 days is signed out and must connect again.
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

