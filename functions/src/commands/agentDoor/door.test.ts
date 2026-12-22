/* eslint-disable max-len */
import assert from "node:assert/strict";
import {createHash} from "node:crypto";
import {readFileSync} from "node:fs";
import path from "node:path";
import Ajv from "ajv";
import {test} from "node:test";
import type {CallableRequest} from "firebase-functions/v2/https";
import {
  handleOAuth, type DoorRequest, type DoorResponse,
} from "../../platform/agentAccess/oauth";
import {AGENT_COMMAND_TOOLS} from "../../shared/generated/agentCommandTools";
import {BRAND} from "../../shared/generated/brand";
import {FakeFirestore} from "../../shared/testing/fakeFirestore";
import {validateCreatePromotionKitCallablePayload} from
  "../../shared/generated/validators/createPromotionKitInput";
import {
  AGENT_OAUTH_DOOR, decideAgentConnection, readAgentConnection,
} from "./door";
import {AGENT_COMMAND_HANDLERS} from "./handlers";
import {
  agentIdempotencyKey, APPLY_DRAFT, handleMcp, type AgentDoorDeps,
} from "./mcp";

// The organizer door end to end: a team member connects an agent for one
// organizer they manage, and the agent's tools run the catalog commands
// through their handlers as that member, on that organizer's events only.

const NOW = new Date("2026-12-21T10:00:00.000Z");
const ISSUER = BRAND.web.origin;
const REDIRECT = "https://agent.example.test/callback";
const VERIFIER = "v".repeat(48);
const CHALLENGE = createHash("sha256").update(VERIFIER).digest("base64url");
const HASH = "a".repeat(64);

type Data = Record<string, unknown>;

function call(method: string, path: string, options: {body?: unknown;
  query?: Data; headers?: Record<string, string>} = {}) {
  const reply: {status: number; body: unknown; location?: string} =
    {status: 200, body: undefined};
  const req = {method, path, body: options.body ?? {},
    query: options.query ?? {}, protocol: "https",
    headers: {"x-forwarded-host": BRAND.web.domain,
      ...(options.headers ?? {})}} as unknown as DoorRequest;
  const res = {
    status(code: number) {
      reply.status = code; return this;
    },
    json(value: unknown) {
      reply.body = value; return this;
    },
    set() {
      return this;
    },
    end() {
      return this;
    },
    redirect(code: number, location: string) {
      reply.status = code; reply.location = location; return this;
    },
  } as unknown as DoorResponse;
  return {req, res, reply};
}

function fixture() {
  const db = new FakeFirestore({
    "organizers/org-one": {hostUserId: "owner-uid", ownerUserId: "owner-uid",
      hostUserIds: ["owner-uid", "member-uid"]},
    "organizers/org-two": {hostUserId: "member-uid",
      ownerUserId: "member-uid", hostUserIds: ["member-uid"]},
    "events/event-one": {organizerId: "org-one"},
    "events/event-two": {organizerId: "org-two"},
  });
  const requests: CallableRequest<unknown>[] = [];
  const handler = async (request: CallableRequest<unknown>) => {
    requests.push(request);
    const data = request.data as {mode: string; input: Data};
    return {commandId: "promotion.create-kit",
      status: data.mode === "apply" ? "applied" : "previewed",
      previewHash: HASH, summary: {headline: "2 links", lines: []},
      effects: [], next: [], receiptId: null, result: {}};
  };
  const deps: AgentDoorDeps = {
    db: db as unknown as FirebaseFirestore.Firestore, now: () => NOW,
    phoneOf: async (uid) => uid === "member-uid" ? "+919800000001" : null,
    handlers: {createPromotionKit: handler, importGuestList: handler},
  };
  return {db, deps, requests};
}

async function authServer(f: ReturnType<typeof fixture>, method: string,
  path: string, options: Parameters<typeof call>[2] = {}) {
  const request = call(method, path, options);
  assert.equal(await handleOAuth(request.req, request.res, f.deps,
    AGENT_OAUTH_DOOR), true);
  return request.reply;
}

async function mcp(f: ReturnType<typeof fixture>, token: string,
  method: string, params?: Data) {
  const request = call("POST", "/mcp", {body: {jsonrpc: "2.0", id: 1, method,
    ...(params ? {params} : {})},
  headers: {authorization: `Bearer ${token}`}});
  assert.equal(await handleMcp(request.req, request.res, f.deps), true);
  return request.reply.body as {result?: Data; error?: {code: number}};
}

async function pending(f: ReturnType<typeof fixture>) {
  const registered = await authServer(f, "POST", "/oauth/register", {body: {
    client_name: "Example Agent", redirect_uris: [REDIRECT]}});
  const clientId = (registered.body as {client_id: string}).client_id;
  const authorized = await authServer(f, "GET", "/oauth/authorize", {query: {
    response_type: "code", client_id: clientId, redirect_uri: REDIRECT,
    code_challenge: CHALLENGE, code_challenge_method: "S256", state: "s"}});
  const location = new URL(authorized.location as string);
  assert.equal(location.origin + location.pathname, `${ISSUER}/agents/connect`);
  return {clientId, requestId: location.searchParams.get("connect") as string};
}

async function connect(f: ReturnType<typeof fixture>) {
  const {clientId, requestId} = await pending(f);
  const {redirectUrl} = await decideAgentConnection(f.deps, "member-uid",
    {requestId, decision: "approve", organizerId: "org-one",
      scopes: ["drafts:write"]});
  const code = new URL(redirectUrl).searchParams.get("code") as string;
  const token = await authServer(f, "POST", "/oauth/token", {body: {
    grant_type: "authorization_code", code, code_verifier: VERIFIER,
    redirect_uri: REDIRECT, client_id: clientId}});
  return token.body as {access_token: string; scope: string};
}

function toolText(reply: {result?: Data}): string {
  return ((reply.result?.content as Array<{text: string}>)[0]).text;
}

test("every agent command has a handler and requires an event", () => {
  assert.ok(AGENT_COMMAND_TOOLS.length > 0);
  for (const tool of AGENT_COMMAND_TOOLS) {
    assert.ok(AGENT_COMMAND_HANDLERS[tool.callable], tool.callable);
    assert.ok((tool.inputSchema.required as string[]).includes("eventId"),
      tool.commandId);
  }
  assert.deepEqual([...AGENT_OAUTH_DOOR.scopes], ["drafts:write"]);
});

test("a team member approves an agent for an organizer they manage, with the scopes they tick", async () => {
  const f = fixture();
  const {requestId} = await pending(f);
  const view = await readAgentConnection(f.deps, requestId);
  assert.equal(view.clientName, "Example Agent");
  assert.deepEqual(view.scopes.map((scope) => scope.id), ["drafts:write"]);
  await assert.rejects(decideAgentConnection(f.deps, "member-uid",
    {requestId, decision: "approve", scopes: ["drafts:write"]}),
  /Choose the organizer/u);
  await assert.rejects(decideAgentConnection(f.deps, "member-uid",
    {requestId, decision: "approve", organizerId: "org-one", scopes: []}),
  /at least one/u);
  await assert.rejects(decideAgentConnection(f.deps, "member-uid",
    {requestId, decision: "approve", organizerId: "org-one",
      scopes: ["money:read"]}), /only what this agent asked for/u);
  await assert.rejects(decideAgentConnection(f.deps, "stranger-uid",
    {requestId, decision: "approve", organizerId: "org-one",
      scopes: ["drafts:write"]}), /owners and managers/u);
  const {redirectUrl} = await decideAgentConnection(f.deps, "member-uid",
    {requestId, decision: "deny"});
  assert.equal(new URL(redirectUrl).searchParams.get("error"),
    "access_denied");
});

test("an agent's tools come from the catalog and run its commands as the member", async () => {
  const f = fixture();
  const tokens = await connect(f);
  assert.equal(tokens.scope, "drafts:write");
  assert.match(tokens.access_token, /^oa_at_/u);
  const listed = await mcp(f, tokens.access_token, "tools/list");
  const tools = listed.result?.tools as Array<{name: string}>;
  assert.deepEqual(tools.map((tool) => tool.name),
    [...AGENT_COMMAND_TOOLS.map((tool) => tool.name), APPLY_DRAFT]);

  const input = {eventId: "event-one", links: [{label: "Instagram"}]};
  const preview = await mcp(f, tokens.access_token, "tools/call",
    {name: "promotion_create_kit", arguments: input});
  const previewed = preview.result?.structuredContent as Data;
  assert.equal(previewed.status, "previewed");
  assert.match(String(previewed.nextStep), /apply_draft/u);
  const [first] = f.requests;
  assert.equal(first.auth?.uid, "member-uid");
  assert.equal(first.auth?.token.phone_number, "+919800000001");
  const data = first.data as Data;
  assert.equal(data.mode, "preview");
  assert.equal(data.surface, "agent");
  assert.deepEqual(data.input, input);
  assert.equal(data.confirm, undefined);
  // The command's own payload contract accepts what the door sends.
  assert.ok(validateCreatePromotionKitCallablePayload(data),
    JSON.stringify(validateCreatePromotionKitCallablePayload.errors));

  const applied = await mcp(f, tokens.access_token, "tools/call",
    {name: APPLY_DRAFT, arguments: {tool: "promotion_create_kit",
      input: {links: [{label: "Instagram"}], eventId: "event-one"},
      previewHash: HASH}});
  assert.equal((applied.result?.structuredContent as Data).status, "applied");
  const second = f.requests[1].data as Data;
  assert.equal(second.mode, "apply");
  // The same input in any key order uses the preview's key.
  assert.equal(second.idempotencyKey, data.idempotencyKey);
  assert.deepEqual(second.confirm, {commandId: "promotion.create-kit",
    previewHash: HASH});
  assert.ok(validateCreatePromotionKitCallablePayload(second));
});

test("an agent works only on its organizer's events, and stops when the member leaves the team", async () => {
  const f = fixture();
  const tokens = await connect(f);
  // The member also manages org-two, but this agent was connected for org-one.
  const elsewhere = await mcp(f, tokens.access_token, "tools/call",
    {name: "promotion_create_kit", arguments: {eventId: "event-two",
      links: [{label: "Instagram"}]}});
  assert.equal(elsewhere.result?.isError, true);
  assert.match(toolText(elsewhere), /isn't one of this organizer's events/u);
  const noEvent = await mcp(f, tokens.access_token, "tools/call",
    {name: "guests_import_list", arguments: {}});
  assert.match(toolText(noEvent), /Name the event/u);
  const badApply = await mcp(f, tokens.access_token, "tools/call",
    {name: APPLY_DRAFT, arguments: {tool: "no_such_tool", input: {},
      previewHash: HASH}});
  assert.match(toolText(badApply), /draft tool/u);
  assert.equal(f.requests.length, 0);

  f.db.put("organizers/org-one", {hostUserId: "owner-uid",
    ownerUserId: "owner-uid", hostUserIds: ["owner-uid"]});
  const removed = await mcp(f, tokens.access_token, "tools/call",
    {name: "promotion_create_kit", arguments: {eventId: "event-one",
      links: [{label: "Instagram"}]}});
  assert.match(toolText(removed), /owners and managers/u);
  assert.equal(f.requests.length, 0);
});

test("one key per connection, command and input", () => {
  const key = agentIdempotencyKey("family-one", "guests.import-list",
    {eventId: "e", excludedRowIds: ["b", "a"]});
  assert.match(key, /^ag_[a-f0-9]{48}$/u);
  assert.equal(key, agentIdempotencyKey("family-one", "guests.import-list",
    {excludedRowIds: ["b", "a"], eventId: "e"}));
  assert.notEqual(key, agentIdempotencyKey("family-two",
    "guests.import-list", {eventId: "e", excludedRowIds: ["b", "a"]}));
});

test("every document the door writes matches its collection's contract", async () => {
  const f = fixture();
  const tokens = await connect(f);
  await mcp(f, tokens.access_token, "tools/call",
    {name: "promotion_create_kit", arguments: {eventId: "event-one",
      links: [{label: "Instagram"}]}});
  const contracts = path.join(__dirname, "../../../../contracts");
  const read = (relative: string) =>
    JSON.parse(readFileSync(path.join(contracts, relative), "utf8"));
  const ajv = new Ajv({allErrors: true, strict: false, validateSchema: false});
  ajv.addSchema(read("shared/profile_common.schema.json"));
  ajv.addSchema(read("shared/event_common.schema.json"));
  const collections: Record<string, string> = {
    agentOAuthClients: "agent_oauth_clients",
    agentOAuthRequests: "agent_oauth_requests",
    agentOAuthGrants: "agent_oauth_grants",
    agentDoorBudgets: "agent_door_budgets",
  };
  for (const [collection, file] of Object.entries(collections)) {
    const validate = ajv.compile(read(`firestore/${file}.schema.json`));
    const docs = (await f.db.collection(collection).get()).docs;
    assert.ok(docs.length > 0, collection);
    for (const doc of docs) {
      const data = JSON.parse(JSON.stringify(doc.data())) as Data;
      assert.ok(validate(data), `${collection}/${doc.id}: ${
        JSON.stringify(validate.errors)}`);
      assert.equal(data[AGENT_ID_FIELDS[collection]], doc.id);
    }
  }
});

const AGENT_ID_FIELDS: Record<string, string> = {
  agentOAuthClients: "oauthClientId", agentOAuthRequests: "requestId",
  agentOAuthGrants: "grantId", agentDoorBudgets: "budgetId",
};
