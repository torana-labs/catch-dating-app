/* eslint-disable max-len */
import assert from "node:assert/strict";
import {createHash} from "node:crypto";
import {readFileSync} from "node:fs";
import path from "node:path";
import Ajv from "ajv";
import {test} from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {
  handleOAuth, type DoorRequest, type DoorResponse,
} from "../../platform/agentAccess/oauth";
import {
  AGENT_COMMAND_TOOLS, AGENT_READ_TOOLS,
} from "../../shared/generated/agentCommandTools";
import {BRAND} from "../../shared/generated/brand";
import {FakeFirestore} from "../../shared/testing/fakeFirestore";
import {validateCreatePromotionKitCallablePayload} from
  "../../shared/generated/validators/createPromotionKitInput";
import {
  AGENT_OAUTH_DOOR, decideAgentConnection, readAgentConnection,
} from "./door";
import {
  disconnectAgent, listAgentConnections, managedOrganizers,
} from "./connections";
import {AGENT_COMMAND_HANDLERS} from "./handlers";
import {
  agentIdempotencyKey, APPLY_DRAFT, handleMcp, type AgentDoorDeps,
} from "./mcp";
import {AGENT_READ_HANDLERS} from "./reads";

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
      hostUserIds: ["owner-uid", "member-uid"], hostProfiles: []},
    "organizers/org-two": {hostUserId: "member-uid",
      ownerUserId: "member-uid", hostUserIds: ["member-uid"],
      hostProfiles: []},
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
    phoneOf: async (uid) => ({"member-uid": "+919800000001",
      "owner-uid": "+919800000002"})[uid] ?? null,
    handlers: {createPromotionKit: handler, importGuestList: handler,
      draftEvent: handler},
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

async function connect(f: ReturnType<typeof fixture>,
  scopes = ["drafts:write"], member = "member-uid", organizerId = "org-one") {
  const {clientId, requestId} = await pending(f);
  const {redirectUrl} = await decideAgentConnection(f.deps, member,
    {requestId, decision: "approve", organizerId, scopes});
  const code = new URL(redirectUrl).searchParams.get("code") as string;
  const token = await authServer(f, "POST", "/oauth/token", {body: {
    grant_type: "authorization_code", code, code_verifier: VERIFIER,
    redirect_uri: REDIRECT, client_id: clientId}});
  return {clientId, ...token.body as {access_token: string;
    refresh_token: string; scope: string}};
}

function toolText(reply: {result?: Data}): string {
  return ((reply.result?.content as Array<{text: string}>)[0]).text;
}

test("every agent command has a handler and names an event or leaves the organizer to the door", () => {
  assert.ok(AGENT_COMMAND_TOOLS.length > 0);
  for (const tool of AGENT_COMMAND_TOOLS) {
    assert.ok(AGENT_COMMAND_HANDLERS[tool.callable], tool.callable);
    assert.equal((tool.inputSchema.required as string[]).includes("eventId"),
      tool.target === "event", tool.commandId);
    assert.equal((tool.inputSchema.properties as Data).organizerId, undefined,
      tool.commandId);
  }
  for (const tool of AGENT_READ_TOOLS) {
    assert.ok(AGENT_READ_HANDLERS[tool.readId], tool.readId);
  }
  assert.deepEqual([...AGENT_OAUTH_DOOR.scopes],
    ["drafts:write", "events:read", "billing:read"]);
});

test("a team member approves an agent for an organizer they manage, with the scopes they tick", async () => {
  const f = fixture();
  const {requestId} = await pending(f);
  const view = await readAgentConnection(f.deps, requestId);
  assert.equal(view.clientName, "Example Agent");
  assert.deepEqual(view.scopes.map((scope) => scope.id),
    ["drafts:write", "events:read", "billing:read"]);
  // Only money starts unticked.
  assert.deepEqual(view.scopes.filter((scope) => scope.sensitive)
    .map((scope) => scope.id), ["billing:read"]);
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

test("an organizer's command gets the connected organizer from the door, never from the agent", async () => {
  const f = fixture();
  const {access_token: token} = await connect(f);
  const draft = (args: Data) => mcp(f, token, "tools/call",
    {name: "event_draft", arguments: args});
  const input = {name: "Harbor Lane Run", localDate: "2027-01-10",
    localStartTime: "07:00"};
  await draft(input);
  const previewed = f.requests[0].data as Data;
  assert.deepEqual(previewed.input, {...input, organizerId: "org-one"});
  assert.equal(f.requests[0].auth?.uid, "member-uid");

  // The member manages org-two as well; the agent can't reach it.
  assert.match(toolText(await draft({...input, organizerId: "org-two"})),
    /Leave out organizerId/u);
  assert.match(toolText(await draft({...input, eventId: "event-two"})),
    /isn't one of this organizer's events/u);
  assert.match(toolText(await draft({...input, eventId: "a/b"})),
    /Name the event/u);
  assert.equal(f.requests.length, 1);

  // Setting an earlier value again is a new action; a retry is not.
  const apply = async (previewHash: string) => {
    await mcp(f, token, "tools/call", {name: APPLY_DRAFT, arguments: {
      tool: "event_draft", input: {eventId: "event-one", capacity: 20},
      previewHash}});
    return (f.requests.at(-1)?.data as Data).idempotencyKey;
  };
  const first = await apply("a".repeat(64));
  assert.equal(await apply("a".repeat(64)), first);
  assert.notEqual(await apply("b".repeat(64)), first);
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

const at = (iso: string) => Timestamp.fromDate(new Date(iso));

/** An organizer's event as Firestore holds it, with fields no agent sees. */
function event(startsAt: string, endsAt: string, extra: Data = {}): Data {
  return {organizerId: "org-one", publicationState: "published",
    status: "active", name: "Harbor Lane Run", startTime: at(startsAt),
    endTime: at(endsAt), eventTimezone: "Asia/Kolkata", capacityLimit: 30,
    meetingLocation: {name: "Harbor Gate", address: "1 Harbor Lane",
      notes: "By the clock", latitude: 18.9, longitude: 72.8},
    description: "An easy 5K.", priceInPaise: 50000, currency: "INR",
    listing: "listed", bookedCount: 12, waitlistedCount: 2, checkedInCount: 0,
    genderCounts: {women: 7, men: 5}, crossPathsPairHeldCount: 1,
    adminSearch: {tokens: ["harbor"]}, ...extra};
}

function withEvents() {
  const f = fixture();
  f.db.put("events/soon", event("2026-12-23T01:00:00Z", "2026-12-23T03:00:00Z"));
  f.db.put("events/now", event("2026-12-21T09:00:00Z", "2026-12-21T11:00:00Z"));
  f.db.put("events/later", event("2026-12-28T01:00:00Z", "2026-12-28T03:00:00Z"));
  f.db.put("events/over", event("2026-12-01T01:00:00Z", "2026-12-01T03:00:00Z"));
  f.db.put("events/off", event("2026-12-24T01:00:00Z", "2026-12-24T03:00:00Z",
    {status: "cancelled", cancellationReason: "Rain"}));
  f.db.put("events/draft", event("2027-01-02T01:00:00Z", "2027-01-02T03:00:00Z",
    {publicationState: "private"}));
  f.db.put("events/demo", event("2026-12-22T01:00:00Z", "2026-12-22T03:00:00Z",
    {synthetic: true}));
  f.db.put("events/theirs", event("2026-12-23T01:00:00Z",
    "2026-12-23T03:00:00Z", {organizerId: "org-two"}));
  return f;
}

/** A tool's structured result, held to its published output contract. */
async function readTool(f: ReturnType<typeof fixture>, token: string,
  name: string, args: Data, file: string): Promise<Data> {
  const reply = await mcp(f, token, "tools/call", {name, arguments: args});
  assert.notEqual(reply.result?.isError, true, JSON.stringify(reply));
  const output = reply.result?.structuredContent as Data;
  const validate = new Ajv({strict: false, validateSchema: false,
    formats: {"date-time": true}}).compile(JSON.parse(readFileSync(path.join(
    __dirname, "../../../../contracts/agent_reads", file), "utf8")));
  assert.ok(validate(output), JSON.stringify(validate.errors));
  return output;
}

test("an agent finds its organizer's events in the app's order, and nobody else's", async () => {
  const f = withEvents();
  const {access_token: token} = await connect(f, ["events:read"]);
  const ids = async (args: Data) => ((await readTool(f, token, "events_list",
    args, "list_events_output.schema.json")).events as Data[])
    .map((item) => `${item.eventId}:${item.state}`);
  assert.deepEqual(await ids({}), ["now:live", "soon:upcoming",
    "later:upcoming"]);
  assert.deepEqual(await ids({when: "past"}), ["over:past"]);
  assert.deepEqual(await ids({when: "cancelled"}), ["off:cancelled"]);
  assert.deepEqual(await ids({when: "drafts"}), ["draft:draft"]);

  const seen: string[] = [];
  let cursor: unknown;
  do {
    const page = await readTool(f, token, "events_list",
      {limit: 1, ...(cursor ? {cursor} : {})},
      "list_events_output.schema.json");
    seen.push(...(page.events as Data[]).map((item) => String(item.eventId)));
    cursor = page.nextCursor;
  } while (cursor);
  assert.deepEqual(seen, ["now", "soon", "later"]);
});

test("an event read names its fields, so counts by gender or pair never leave", async () => {
  const f = withEvents();
  const {access_token: token} = await connect(f, ["events:read"]);
  const {event: found} = await readTool(f, token, "events_get",
    {eventId: "soon"}, "get_event_output.schema.json") as {event: Data};
  assert.equal(found.address, "1 Harbor Lane");
  assert.deepEqual(found.price, {amountMinor: 50000, currency: "INR"});
  assert.equal(found.booked, 12);
  assert.doesNotMatch(JSON.stringify(found), /gender|women|pair|token/iu);
});

test("a draft says what publishing still needs and where a person does it", async () => {
  const f = withEvents();
  const {access_token: token} = await connect(f, ["events:read"]);
  const get = async (eventId: string) => (await readTool(f, token,
    "events_get", {eventId}, "get_event_output.schema.json")).event as Data;
  const draft = await get("draft");
  assert.equal(draft.reviewUrl,
    `${ISSUER}/host/events/review/?eventId=draft`);
  assert.ok((draft.missingToPublish as string[])
    .includes("organizerVisibility"));
  const published = await get("soon");
  assert.equal(published.reviewUrl, null);
  assert.equal(published.missingToPublish, null);
});

test("the owner's agent reads the plan and bills, with no payment link; nobody else's can", async () => {
  const f = fixture();
  f.db.put("organizerBills/bill-one", {billId: "bill-one",
    organizerId: "org-one", organizerName: "Harbor Lane Runners",
    month: "2026-11", periodStartMillis: Date.UTC(2026, 10, 1),
    periodEndMillis: Date.UTC(2026, 11, 1), status: "sent",
    sales: {paymentCount: 4, eventCount: 1, grossMinor: 200000,
      refundedMinor: 0, providerFeeMinor: 4000},
    commission: {amountMinor: 10000, capMinor: 1000000, capped: false,
      trialWaivedMinor: 0},
    gst: {registered: false, amountMinor: 0}, totalMinor: 10000,
    refundCredit: null, invoiceNumber: "INV-1",
    dueAtMillis: Date.UTC(2026, 11, 10),
    paymentLink: {url: "https://pay.example.test/secret"},
    paidAtMillis: null, paidMinor: null});
  f.db.put("organizerBills/bill-two", {organizerId: "org-one",
    status: "toSend"});
  const owner = await connect(f, ["billing:read"], "owner-uid");
  const billing = await readTool(f, owner.access_token, "billing_get", {},
    "get_billing_output.schema.json");
  assert.deepEqual((billing.bills as Data[]).map((bill) => bill.total),
    [{amountMinor: 10000, currency: "INR"}]);
  assert.equal(billing.billingUrl,
    `${ISSUER}/host/billing/?organizerId=org-one`);
  assert.doesNotMatch(JSON.stringify(billing), /pay\.example/u);

  const member = await connect(f, ["billing:read"]);
  const refused = await mcp(f, member.access_token, "tools/call",
    {name: "billing_get", arguments: {}});
  assert.equal(refused.result?.isError, true);
  assert.match(toolText(refused), /owner/u);
  const drafter = await connect(f, ["drafts:write"], "owner-uid");
  assert.equal((await mcp(f, drafter.access_token, "tools/call",
    {name: "billing_get", arguments: {}})).error?.code, -32602);
});

test("event reads refuse other organizers' events, odd input and a missing scope", async () => {
  const f = withEvents();
  const {access_token: token} = await connect(f, ["events:read"]);
  const refused = async (name: string, args: Data) => {
    const reply = await mcp(f, token, "tools/call", {name, arguments: args});
    assert.equal(reply.result?.isError, true, JSON.stringify(args));
    return toolText(reply);
  };
  const theirs = await refused("events_get", {eventId: "theirs"});
  // Another organizer's event and no event at all read the same.
  assert.equal(theirs, await refused("events_get", {eventId: "none"}));
  await refused("events_get", {eventId: "a/b"});
  await refused("events_list", {when: "all"});
  await refused("events_list", {limit: 51});
  await refused("events_list", {cursor: "nonsense"});
  await refused("events_list", {organizerId: "org-two"});
  // This agent wasn't granted drafts, so it has no drafting tools.
  const tools = (await mcp(f, token, "tools/list")).result?.tools as
    Array<{name: string; annotations: {readOnlyHint: boolean}}>;
  assert.deepEqual(tools.map((tool) => tool.name),
    ["events_list", "events_get"]);
  assert.ok(tools.every((tool) => tool.annotations.readOnlyHint));
  const drafter = await connect(f, ["drafts:write"]);
  const denied = await mcp(f, drafter.access_token, "tools/call",
    {name: "events_list", arguments: {}});
  assert.equal(denied.error?.code, -32602);
});

test("members see their own agents, and the owner sees the whole team's", async () => {
  const f = fixture();
  await connect(f, ["events:read"]);
  await connect(f, ["drafts:write"], "owner-uid");
  f.db.put("organizers/org-one", {hostUserId: "owner-uid",
    ownerUserId: "owner-uid", hostUserIds: ["owner-uid", "member-uid"],
    name: "Harbor Lane Runners", hostProfiles: [
      {uid: "member-uid", displayName: "Asha", avatarUrl: null, role: "host"}]});
  assert.deepEqual((await managedOrganizers(f.deps.db, "member-uid"))
    .map((item) => `${item.organizerId}:${item.role}`),
  ["org-two:owner", "org-one:host"]);
  const mine = await listAgentConnections(f.deps, "member-uid", "org-one");
  assert.equal(mine.organizers[0].agents.length, 1);
  assert.equal(mine.organizers[0].agents[0].mine, true);
  assert.equal(mine.organizers[0].agents[0].connectedAt, NOW.toISOString());
  assert.deepEqual(mine.organizers[0].agents[0].scopes.map((s) => s.id),
    ["events:read"]);
  const owner = await listAgentConnections(f.deps, "owner-uid");
  assert.deepEqual(owner.organizers[0].agents.map((agent) =>
    [agent.memberName, agent.mine]).sort(), [["Asha", false], [null, true]]
    .sort());
  await assert.rejects(listAgentConnections(f.deps, "stranger-uid", "org-one"),
    /owners and managers/u);
  // No token or token hash reaches a client.
  assert.doesNotMatch(JSON.stringify(owner), /oa_|grantId|codeChallenge/u);
});

test("disconnecting ends an agent on its next call, by its member or the owner only", async () => {
  const f = fixture();
  const agent = await connect(f, ["events:read"]);
  const others = await connect(f, ["events:read"], "owner-uid");
  const [mine] = (await listAgentConnections(f.deps, "member-uid", "org-one"))
    .organizers[0].agents;
  const ownersId = (await listAgentConnections(f.deps, "owner-uid", "org-one"))
    .organizers[0].agents.find((item) => item.mine)?.connectionId as string;
  // A member can't end the owner's, and org-two can't name org-one's.
  await assert.rejects(disconnectAgent(f.deps, "member-uid",
    {organizerId: "org-one", connectionId: ownersId}), /can't disconnect/u);
  await assert.rejects(disconnectAgent(f.deps, "member-uid",
    {organizerId: "org-two", connectionId: mine.connectionId}),
  /can't disconnect/u);

  const input = {organizerId: "org-one", connectionId: mine.connectionId};
  assert.deepEqual(await disconnectAgent(f.deps, "owner-uid", input),
    {disconnected: true});
  assert.deepEqual(await disconnectAgent(f.deps, "owner-uid", input),
    {disconnected: true});
  const stopped = call("POST", "/mcp", {body: {jsonrpc: "2.0", id: 1,
    method: "tools/list"},
  headers: {authorization: `Bearer ${agent.access_token}`}});
  await handleMcp(stopped.req, stopped.res, f.deps);
  assert.equal(stopped.reply.status, 401);
  const refreshed = await authServer(f, "POST", "/oauth/token", {body: {
    grant_type: "refresh_token", refresh_token: agent.refresh_token,
    client_id: agent.clientId}});
  assert.equal(refreshed.status, 400);
  assert.deepEqual((await listAgentConnections(f.deps, "member-uid",
    "org-one")).organizers[0].agents, []);
  // The owner's own agent still works.
  assert.ok((await mcp(f, others.access_token, "tools/list")).result);
});

test("a connection is still one row, with its first date, after its agent refreshes", async () => {
  const f = fixture();
  const agent = await connect(f, ["events:read"]);
  const later = new Date(NOW.getTime() + 50 * 60_000);
  f.deps.now = () => later;
  const refreshed = await authServer(f, "POST", "/oauth/token", {body: {
    grant_type: "refresh_token", refresh_token: agent.refresh_token,
    client_id: agent.clientId}});
  assert.equal(refreshed.status, 200);
  const {agents} = (await listAgentConnections(f.deps, "member-uid",
    "org-one")).organizers[0];
  assert.equal(agents.length, 1);
  assert.equal(agents[0].connectedAt, NOW.toISOString());
  assert.equal(agents[0].lastActiveAt, later.toISOString());
});
