# Admin agent door

A staff member can connect an agent to the Admin console. The agent then calls
Admin's own actions as MCP tools, at the same address as the Sales tools. The
protocol, the OAuth server, approvals and activity are shared with the
organizer door ([platform/agentAccess](../../platform/agentAccess/README.md)).

## Where the tools come from

Nothing here lists an Admin action. The [admin action
catalog](../../../../contracts/admin/README.md) does: each entry names the
permission that covers it and what an agent may do with it.

| Rule | What a call does |
|---|---|
| `look` | Answers, with contact details taken out |
| `do` | Saves a record only staff see |
| `ask` | Leaves a request for the person the agent acts for |
| `people` | Isn't a tool. The entry says why |

`tool/admin/generate_admin_action_catalog.mjs` turns the catalog into tools,
and `check-admin-action-catalog.mjs` fails when an action has no rule. A new
Admin action therefore can't be added without deciding this. `callables.ts`
maps each tool to its callable; `door.test.ts` fails when one is missing.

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

## Asking

An ask stores the action, its input and a hash of the record as the action's
own lookup shows it (`preview.ts`). The person answers at Admin → Requests.
Approving reads the record again. If it changed, nothing runs and the person
sees the new state. Otherwise the callable runs with that person's own
sign-in. An action whose input carries a revision or a hash is checked by its
callable instead.

## Contact details

`redact.ts` takes phone numbers and emails out of every answer, whatever field
they are in. Public social handles stay. An agent can't send the placeholder
back as a value.
