# Agent doors

An agent door lets an outside AI agent (an MCP client) act in Outmore for a
person who approved it. Every door shares the code in this folder. Each door
supplies its own settings and decides what an approval means.

- `oauth.ts` is the OAuth 2.1 authorization server. A client registers itself
  (RFC 7591, public clients only) and sends the person's browser to
  `/oauth/authorize` with PKCE S256. The door's consent page answers through
  `decideConnection`. The client then exchanges the code at `/oauth/token`
  for a one-hour access token and a 30-day refresh token. The refresh token
  rotates on use. A replayed code or refresh token revokes the whole
  approval, and so does `/oauth/revoke`. Only SHA-256 hashes of codes and
  tokens are stored. The metadata documents (RFC 8414, RFC 9728) list the
  door's scopes.
- `mcp.ts` is the MCP endpoint, `POST /mcp`. It uses Streamable HTTP with JSON
  responses and opens no server stream. It refuses browser origins other
  than the issuer, checks the access token on every request, and answers
  `initialize`, `ping`, `tools/list` and `tools/call`. A client on protocol
  version 2026-07-28, which has no handshake, gets `server/discover`,
  `tools/list` and `tools/call` in that version's form. The server version it
  reports is the running deploy. It logs each refused call as the door, the
  tool and the code, and each fault of ours as an error. It never logs what
  was sent.

- `approvals.ts` keeps what an agent asks a person to approve, and lets each
  one run at most once.
- `activity.ts` records every call: which connection, which action and how it
  ended, never what was sent.
- `budget.ts` counts what a connection uses against its limits. Agents send
  many calls at once, so it adds first and reads back; a transaction there
  made calls that arrive together fail.
- `appBlocks.ts` recognizes an app across its registrations, so staff can stop
  one everywhere.

A door is an `OAuthDoor`, used by `mcp.ts` as part of an `McpDoor`. The
`OAuthDoor` names the door's collections, scopes, hosts, consent page and
token prefix. A token from one door never works at another.

An approval writes the door's subject on the request and on every grant of
that approval. The subject says what the connection acts as. The access
token carries it back as `AccessGrant.subject`. A token carries no authority
of its own: the door opens a session for each request and re-checks the
subject's live authority before every tool call. `current()` re-reads the
token, so a revoked connection stops mid-flight. A client that asks for no
scope asks for all of the door's scopes. The consent page may grant fewer.
A grant that stores `scope` gets that scope back in the token response.

Doors:

- The Admin door (`functions/src/surfaces/admin/agentDoor/`, with Sales' own tools in
  `functions/src/domain/sales/salesAssistant/`) runs on the Admin origin. An approval binds
  one assistant account, which acts for one staff member under a live
  delegation the Admin Owner approved.
- The organizer door (`functions/src/surfaces/website/commands/agentDoor/`, #3132) runs on
  the website origin. An approval binds the team member who connected the
  agent, one organizer, and the scopes they ticked. Its tools come from the
  command catalog.
