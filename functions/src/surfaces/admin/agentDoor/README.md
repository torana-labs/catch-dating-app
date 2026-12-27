# Admin agent door

A staff member can connect an agent to the Admin console. The agent then calls
Admin's own actions as MCP tools, at the same address as the Sales tools. The
protocol, the OAuth server, approvals and activity are shared with the
organizer door ([platform/agentAccess](../../../platform/agentAccess/README.md)).

## Where the tools come from

Nothing here lists an Admin action. The [admin action
catalog](../../../../../contracts/admin/README.md) does: each entry names the
permission that covers it and what an agent may do with it.

| Rule | What a call does |
|---|---|
| `look` | Answers, with contact details taken out |
| `do` | Saves a record only staff see |
| `ask` | Leaves a request for the person the agent acts for |
| `people` | Isn't a tool. The entry says why |

`tool/admin/generate_admin_action_catalog.mjs` turns the catalog into tools,
and `check-admin-action-catalog.mjs` fails when an action has no rule. A new
Admin action therefore can't be added without deciding this.
`entries/admin/wiring/agentCallables.ts` maps each tool to its callable;
`door.test.ts` fails when one is missing.

## Who an agent acts as

An assistant account acts as one staff member, under a delegation the Admin
Owner approved. A tool is offered only when both hold, checked on every call:

- the delegation has the tool's permission;
- the person has one of the action's roles now.

The access ends when the delegation expires or is revoked, when the person's
account is disabled, or when their sign-ins are revoked after it was given.
The call runs the action's own callable, so its role check, validation, rate
limit and audit entry apply. It reports the time the access was given as the
sign-in time, so an action that needs a recent sign-in refuses.

## Connecting

Any staff member can connect an assistant, and it acts for them alone
(`connect.ts`). The consent screen offers what their roles allow and no more.

1. The Owner's approval gives the access at once, for 90 days.
2. Anyone else's asks the Owner. The request waits at Admin → Requests for 24
   hours, and nothing is created meanwhile. Asking again replaces it, and an
   approval gives exactly what the Owner saw.
3. After an approval the person starts the connection again from the app and
   chooses that assistant.

Renewing and changing access work the same way. A renewal that today's choices
can't express exactly, such as an older queue-only access, is refused rather
than widened: the person chooses **Change access**. The person and the Owner can
each end it at once. The roles are read again when access is given and on
every call, so a role that ended takes its tools with it.

A Sales person's assistant can only have "Read and update Sales records", on
the hosts assigned to them at the time of each call. In a delegation,
`adminPermissions` holds the permissions outside Sales' own tools and
`hostScope: "assigned"` marks that case.

## One list of tools

`domain/sales/salesAssistant/mcp.ts` serves the Sales tools and joins the ones from here
(`session.ts`) under one address, one token and one request budget. Sales
doesn't import the console: `entries/salesAssistant/wiring/http.ts` deploys the door
and passes these tools in, and the boundary map counts
`connectionCallables.ts` as Admin's.

Every call within the budget is logged with who, which action and how it ended,
never what was sent, whether it came over MCP or plain HTTP. A call over the
budget is refused without an entry, so it can't flood the log. Settings → Assistants → **What it did** shows the last 30 days to the
person and the Owner (`activity.ts`).

The function holds the do-not-list key and no payment key. Actions that need
one only run from a person's approval, in `adminDecideAssistantRequest`.
`connect.test.ts` fails when a tool that runs at once needs a key the
function lacks.

## Asking

An ask stores the action, its input and a hash of the record as it stood
(`preview.ts`). Its `before` in the catalog says where that record is:

| `before` | The record comes from |
|---|---|
| `{action, input}` | One of the console's own reads |
| `{record, id, show}` | The stored document, by its id |
| `"revision"` | Nowhere: the input's revision or hash is enough, and names the record |
| `{none}` | Nowhere, for the reason given |

The person answers at Admin → Requests. They see every field that would be
sent, the ones left out too, with names beside ids and "All organizers" where a
change names none. `show` puts the facts an id hides first, such as whose bill
it is and how much. A request with more than 200 values is refused, never cut
short.

Approving reads the record again. If it changed, nothing runs and the person
sees the new state. Otherwise the callable runs with that person's own sign-in
and checks any revision itself. When the record is gone, or changes in that
same moment, the request waits again and can be declined.

## Contact details

[`redact.ts`](../../../domain/sales/salesAssistant/redact.ts) takes phone numbers and emails out of every answer, whatever field
they are in. Public social handles stay. Sales
answers pass through it too, except a message to send, whose approved words
leave exactly as written. An agent can't send the placeholder
back as a value. Nor can it look people up by phone number, because who matches
a few digits gives the number away.

## Safety work

Reports reach only the Owner and the safety reviewer, under a permission that
starts unticked. The overview isn't a tool, because its queues list reports
beside everything else. The catalog check refuses a read of safety work under
any permission that isn't marked sensitive.
