# Command tools

Turns `contracts/commands/catalog.json` into AI tool definitions and runs the
preview-then-confirm protocol around them, for an agent client: an
organizer's connected agent through the MCP door (surface `agent`, #3132) or
the later WhatsApp surface. It shares the catalog loader and the effect-class
confirmation policy with the `catch` CLI (`packages/command-client`).

- A tool's input schema is the command's `input` only, with `$ref`s resolved.
  The model cannot set mode, idempotency key, surface or confirm.
- Calling a tool always previews. The model gets the plain-language summary to
  relay and no hash or key.
- `CommandToolSession.confirmPending` applies a pending preview only for a
  confirmation whose `source` is `"person"`, and always sends the reviewed
  `previewHash`. For `messages-guests` and `moves-money` the confirmation must
  also echo that exact hash.
- One idempotency key per action, from preview through apply: a `running`
  preview is refreshed with it, and apply sends it too, because commands that
  read a page find that read by it. A retried confirmation after an unknown
  outcome reuses it, so the server replays instead of applying twice.
- Pending previews expire (15 minutes by default).
- `agentTools()` returns the `{name, description, inputSchema, handler}` shape
  `platform/model/guarded-agent-runner.mjs` takes; `anthropicTool()` gives the
  Messages API shape.
- A command is offered only on the surfaces the catalog lists for it.
- `buildToolDefinitions(catalog, {surface, scopes})` and
  `new CommandToolSession({…, scopes})` offer only the commands whose `scope`
  the grant holds. The `agent` surface refuses to build tools without scopes,
  and an unknown scope is refused.
