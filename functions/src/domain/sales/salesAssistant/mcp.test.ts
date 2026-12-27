import assert from "node:assert/strict";
import {createHash} from "node:crypto";
import {test} from "node:test";
import Ajv from "ajv";
import type {DoorRequest, DoorResponse} from "../../../platform/agentAccess/oauth";
import {BRAND} from "../../../platform/generated/brand";
import {accessScope} from "./access";
import {ASSISTANT_ACTIONS} from "./actions";
import {merged, owner} from "./assistantDoorTestSupport";
import type {AssistantGatewayDeps} from "./gateway";
import {handleMcp, inToolNames, toolName, toolsFor} from "./mcp";
import {salesAnswer} from "./redact";
import {readFileSync} from "node:fs";
import {dirname, resolve} from "node:path";
import {DEMO_MAPPINGS_SCHEMA, DEMO_PREVIEW_SCHEMA, DEMO_READ_FORM_SCHEMA,
  DEMO_REVIEW_SCHEMA, DEMO_SCHEMAS} from "./demoSchemas";
import {decideConnectionRequest, handleOAuth, readConnectionRequest, type ConnectionDecision} from "./oauth";
import {allowedRedirectUri} from "../../../platform/agentAccess/oauth";

const NOW = new Date("2026-12-21T10:00:00.000Z");
const ISSUER = "https://admin.example.test";
const HOSTS = ["admin.example.test"];

type Data = Record<string, unknown>;

class MemoryDb {
  readonly docs = new Map<string, Data>();
  private ref(path: string) {
    const id = path.split("/").at(-1) as string;
    return {path, id,
      get: async () => this.snap(path),
      create: async (value: Data) => {
        if (this.docs.has(path)) throw new Error("duplicate");
        this.docs.set(path, value);
      },
      set: async (value: Data, options?: {merge?: boolean}) => {
        this.docs.set(path, options?.merge ?
          merged(this.docs.get(path), value) : value);
      },
      update: async (value: Data) => {
        this.docs.set(path, {...this.docs.get(path), ...value});
      }};
  }
  private snap(path: string) {
    return {exists: this.docs.has(path), id: path.split("/").at(-1),
      ref: this.ref(path), data: () => this.docs.get(path)};
  }
  collection(name: string) {
    const query = (filters: Array<[string, unknown]>, max: number) => ({
      where: (field: string, _op: string, value: unknown) =>
        query([...filters, [field, value]], max),
      limit: (count: number) => query(filters, count),
      get: async () => ({docs: [...this.docs.keys()]
        .filter((path) => path.startsWith(`${name}/`) &&
          path.split("/").length === 2 &&
          filters.every(([field, value]) => this.docs.get(path)?.[field] ===
            value))
        .slice(0, max).map((path) => this.snap(path))}),
    });
    return {doc: (id: string) => this.ref(`${name}/${id}`),
      ...query([], 1000)};
  }
  batch() {
    const writes: Array<[string, Data]> = [];
    return {update: (ref: {path: string}, value: Data) => {
      writes.push([ref.path, value]);
    }, commit: async () => {
      for (const [path, value] of writes) {
        this.docs.set(path, {...this.docs.get(path), ...value});
      }
    }};
  }
  async runTransaction<T>(callback: (tx: unknown) => Promise<T>): Promise<T> {
    const pending: Array<() => void> = [];
    let wrote = false;
    const result = await callback({
      get: async (ref: {path?: string; get: () => Promise<unknown>}) => {
        if (wrote) throw new Error("read after write");
        return ref.path ? this.snap(ref.path) : ref.get();
      },
      set: (ref: {path: string}, value: Data) => {
        wrote = true;
        pending.push(() => this.docs.set(ref.path, value));
      },
      create: (ref: {path: string}, value: Data) => {
        wrote = true;
        if (this.docs.has(ref.path)) throw new Error("duplicate");
        pending.push(() => this.docs.set(ref.path, value));
      },
      update: (ref: {path: string}, value: Data) => {
        wrote = true;
        pending.push(() => this.docs.set(ref.path,
          {...this.docs.get(ref.path), ...value}));
      },
    });
    pending.forEach((write) => write());
    return result;
  }
}

interface Reply {
  status: number;
  body: unknown;
  headers: Record<string, string>;
  location?: string;
}

function call(method: string, path: string, options: {
  body?: unknown; query?: Data; headers?: Record<string, string>;
} = {}) {
  const reply: Reply = {status: 200, body: undefined, headers: {}};
  const req = {method, path, body: options.body ?? {},
    query: options.query ?? {}, protocol: "https",
    headers: {"x-forwarded-host": "admin.example.test",
      ...(options.headers ?? {})}} as unknown as DoorRequest;
  const res = {
    status(code: number) {
      reply.status = code; return this;
    },
    json(value: unknown) {
      reply.body = value; return this;
    },
    set(name: string, value: string) {
      reply.headers[name.toLowerCase()] = value; return this;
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
  const db = new MemoryDb();
  db.docs.set("assistantClients/agent-one", {active: true,
    authUid: "agent-uid", clientId: "agent-one"});
  db.docs.set("assistantDelegations/delegation-old", {actorUid: "owner-uid",
    clientId: "agent-one", allowedActions: ["outreach.status"],
    organizerIds: [], fieldIds: [], expiresAt: "2026-12-20T10:00:00.000Z",
    revoked: false, maxRequestsPerMinute: 10, maxRequestsPerDay: 100});
  db.docs.set("assistantDelegations/delegation-live", {actorUid: "owner-uid",
    clientId: "agent-one",
    allowedActions: ["outreach.status", "outreach.next", "outreach.confirm"],
    organizerIds: [], fieldIds: [], expiresAt: "2026-12-27T10:00:00.000Z",
    revoked: false, maxRequestsPerMinute: 10, maxRequestsPerDay: 100});
  const dispatched: Array<{action: string; clientId: string;
    queueWide: boolean | undefined; payload: Data}> = [];
  const deps: AssistantGatewayDeps & {allowedHosts: string[]} = {
    db: db as unknown as FirebaseFirestore.Firestore,
    verifyIdToken: async () => {
      throw new Error("the MCP door never reads Firebase ID tokens");
    },
    getUser: async (uid) => ({disabled: false,
      customClaims: uid === "owner-uid" ? {adminOwner: true} : {}}),
    executeRead: async (_db, principal, action, payload, authorization) => {
      await authorization.authorizeRead(_db, principal, action, null);
      dispatched.push({action, clientId: principal.clientId,
        queueWide: principal.queueWide, payload});
      return {waiting: 2};
    },
    executeAction: async (_db, principal, action, payload) => {
      dispatched.push({action, clientId: principal.clientId,
        queueWide: principal.queueWide, payload});
      return {items: []};
    },
    now: () => NOW,
    allowedHosts: HOSTS,
  };
  const accounts: Array<{uid: string; displayName: string}> = [];
  const oauthDeps = {db: deps.db, now: () => NOW, allowedHosts: HOSTS,
    getUser: (uid: string) => deps.getUser(uid),
    ensureAccount: async (uid: string, displayName: string) => {
      if (!accounts.some((account) => account.uid === uid)) {
        accounts.push({uid, displayName});
      }
    }};
  return {db, deps, oauthDeps, dispatched, accounts};
}

const VERIFIER = "v".repeat(48);
const CHALLENGE = createHash("sha256").update(VERIFIER).digest("base64url");
const REDIRECT = "https://client.example.test/callback";

async function connect(f: ReturnType<typeof fixture>) {
  const registered = call("POST", "/oauth/register", {body: {
    client_name: "Example Assistant", redirect_uris: [REDIRECT],
    token_endpoint_auth_method: "none"}});
  await handleOAuth(registered.req, registered.res, f.oauthDeps);
  assert.equal(registered.reply.status, 201);
  const clientId = (registered.reply.body as {client_id: string}).client_id;
  const authorized = call("GET", "/oauth/authorize", {query: {
    response_type: "code", client_id: clientId, redirect_uri: REDIRECT,
    code_challenge: CHALLENGE, code_challenge_method: "S256",
    state: "state-1", scope: "sales.assistant",
    resource: `${ISSUER}/mcp`}});
  await handleOAuth(authorized.req, authorized.res, f.oauthDeps);
  assert.equal(authorized.reply.status, 302);
  const consent = new URL(authorized.reply.location as string);
  assert.equal(consent.origin + consent.pathname,
    `${ISSUER}/settings/assistants`);
  const requestId = consent.searchParams.get("connect") as string;
  return {clientId, requestId};
}

async function exchange(f: ReturnType<typeof fixture>, body: Data) {
  const token = call("POST", "/oauth/token", {body});
  await handleOAuth(token.req, token.res, f.oauthDeps);
  return token.reply;
}

async function approvedTokens(f: ReturnType<typeof fixture>) {
  const {clientId, requestId} = await connect(f);
  const {redirectUrl} = await decideConnectionRequest(f.oauthDeps,
    owner(), {requestId, decision: "approve", clientId: "agent-one"});
  const code = new URL(redirectUrl).searchParams.get("code") as string;
  const reply = await exchange(f, {grant_type: "authorization_code", code,
    code_verifier: VERIFIER, redirect_uri: REDIRECT, client_id: clientId});
  assert.equal(reply.status, 200);
  return {clientId, code, ...(reply.body as {access_token: string;
    refresh_token: string})};
}

async function mcp(f: ReturnType<typeof fixture>, token: string | null,
  body: Data, headers: Record<string, string> = {}) {
  const request = call("POST", "/mcp", {body, headers: {
    ...(token ? {authorization: `Bearer ${token}`} : {}), ...headers}});
  assert.equal(await handleMcp(request.req, request.res, f.deps), true);
  return request.reply;
}

test("metadata names the Admin origin as issuer and the MCP resource", async () => {
  const f = fixture();
  const resource = call("GET", "/.well-known/oauth-protected-resource/mcp");
  await handleOAuth(resource.req, resource.res, f.oauthDeps);
  assert.deepEqual((resource.reply.body as Data).authorization_servers,
    [ISSUER]);
  assert.equal((resource.reply.body as Data).resource, `${ISSUER}/mcp`);
  const server = call("GET", "/.well-known/oauth-authorization-server");
  await handleOAuth(server.req, server.res, f.oauthDeps);
  assert.equal((server.reply.body as Data).issuer, ISSUER);
  assert.deepEqual((server.reply.body as Data).code_challenge_methods_supported,
    ["S256"]);
  // A forged host never becomes the issuer.
  const forged = call("GET", "/.well-known/oauth-authorization-server",
    {headers: {"x-forwarded-host": "evil.example"}});
  await handleOAuth(forged.req, forged.res, f.oauthDeps);
  assert.equal((forged.reply.body as Data).issuer, BRAND.web.adminOrigin);
});

test("only https, loopback and app redirect URIs register", () => {
  assert.equal(allowedRedirectUri("https://client.example.test/cb"), true);
  assert.equal(allowedRedirectUri("http://127.0.0.1:8123/cb"), true);
  assert.equal(allowedRedirectUri("exampleapp://oauth/cb"), true);
  assert.equal(allowedRedirectUri("http://client.example.test/cb"), false);
  assert.equal(allowedRedirectUri("javascript:alert(1)"), false);
  assert.equal(allowedRedirectUri("https://client.example.test/cb#x"), false);
});

test("the Owner approves a connection and the client works the queue over MCP", async () => {
  const f = fixture();
  const {requestId} = await connect(f);
  const view = await readConnectionRequest(f.oauthDeps, owner(),
    requestId);
  assert.equal(view.clientName, "Example Assistant");
  assert.equal(view.redirectHost, "client.example.test");
  assert.deepEqual(view.assistants.map((entry) => [entry.clientId,
    entry.delegation?.organizers, entry.delegation?.expiresAt]),
  [["agent-one", "queue", "2026-12-27T10:00:00.000Z"]]);
  const {redirectUrl} = await decideConnectionRequest(f.oauthDeps,
    owner(), {requestId, decision: "approve", clientId: "agent-one"});
  const back = new URL(redirectUrl);
  assert.equal(back.searchParams.get("state"), "state-1");
  assert.equal(back.searchParams.get("iss"), ISSUER);
  // The request is answered once.
  await assert.rejects(decideConnectionRequest(f.oauthDeps, owner(),
    {requestId, decision: "deny"}), /already answered/u);

  const tokens = await (async () => {
    const code = back.searchParams.get("code") as string;
    const clientId = [...f.db.docs.values()].find((doc) =>
      doc.clientName === "Example Assistant" && doc.redirectUris)
      ?.oauthClientId as string;
    const reply = await exchange(f, {grant_type: "authorization_code", code,
      code_verifier: VERIFIER, redirect_uri: REDIRECT, client_id: clientId});
    return reply.body as {access_token: string};
  })();

  const init = await mcp(f, tokens.access_token, {jsonrpc: "2.0", id: 1,
    method: "initialize", params: {protocolVersion: "2025-06-18"}});
  assert.equal((init.body as {result: Data}).result.protocolVersion,
    "2025-06-18");
  const notified = await mcp(f, tokens.access_token, {jsonrpc: "2.0",
    method: "notifications/initialized"});
  assert.equal(notified.status, 202);
  const listed = await mcp(f, tokens.access_token, {jsonrpc: "2.0", id: 2,
    method: "tools/list"});
  assert.deepEqual(((listed.body as {result: {tools: Array<{name: string}>}})
    .result.tools).map((tool) => tool.name),
  ["outreach_status", "outreach_next", "outreach_confirm"]);
  const status = await mcp(f, tokens.access_token, {jsonrpc: "2.0", id: 3,
    method: "tools/call", params: {name: "outreach_status", arguments: {}}});
  assert.deepEqual((status.body as {result: Data}).result.structuredContent,
    {waiting: 2});
  assert.deepEqual(f.dispatched, [{action: "outreach.status",
    clientId: "agent-one", queueWide: true, payload: {}}]);
  // An action outside the live delegation is refused as a tool error.
  const outside = await mcp(f, tokens.access_token, {jsonrpc: "2.0", id: 4,
    method: "tools/call", params: {name: "hosts_get",
      arguments: {organizerId: "host-one"}}});
  assert.equal((outside.body as {result: Data}).result.isError, true);
});

const ajv = new Ajv({strict: false, validateFormats: false,
  validateSchema: false});
function assertMatchesContract(file: string, doc: unknown) {
  const schema = JSON.parse(readFileSync(resolve(__dirname,
    "../../../../../contracts/firestore", file), "utf8"));
  const valid = ajv.validate(schema, doc);
  assert.equal(valid, true, `${file}: ${ajv.errorsText()}`);
}

async function redeem(f: ReturnType<typeof fixture>, redirectUrl: string,
  clientId: string) {
  const code = new URL(redirectUrl).searchParams.get("code") as string;
  const reply = await exchange(f, {grant_type: "authorization_code", code,
    code_verifier: VERIFIER, redirect_uri: REDIRECT, client_id: clientId});
  assert.equal(reply.status, 200);
  return (reply.body as {access_token: string}).access_token;
}

test("with no assistant account, one approval creates it with 90 days of access", async () => {
  const f = fixture();
  for (const path of [...f.db.docs.keys()]) f.db.docs.delete(path);
  const {clientId, requestId} = await connect(f);
  assert.deepEqual((await readConnectionRequest(f.oauthDeps, owner(),
    requestId))
    .assistants, []);
  const {redirectUrl} = await decideConnectionRequest(f.oauthDeps,
    owner(), {requestId, decision: "approve",
      access: {permissions: ["send"]}});
  const [account] = f.accounts;
  assert.equal(account.displayName, "Example Assistant");
  assert.match(account.uid, /^assistant-example-assistant-[a-f0-9]{8}$/u);
  const named = (prefix: string) => [...f.db.docs.entries()]
    .filter(([path]) => path.startsWith(prefix)).map(([, doc]) => doc);
  const [client] = named("assistantClients/");
  const [delegation] = named("assistantDelegations/");
  assert.equal(client.authUid, account.uid);
  assert.equal(delegation.clientId, client.clientId);
  assert.equal(delegation.actorUid, "owner-uid");
  assert.equal(delegation.expiresAt, "2027-03-21T10:00:00.000Z");
  assert.deepEqual([delegation.organizerIds, delegation.hostScope],
    [[], "all"]);
  assertMatchesContract("assistant_clients.schema.json", client);
  assertMatchesContract("assistant_delegations.schema.json", delegation);
  assert.deepEqual(named("adminAuditLogs/").map((doc) => doc.action),
    ["assistant.connections.approve"]);
  // The new connection works straight away, on the queue and its replies.
  const token = await redeem(f, redirectUrl, clientId);
  const listed = await mcp(f, token, {jsonrpc: "2.0", id: 1,
    method: "tools/list"});
  assert.deepEqual(((listed.body as {result: {tools: Array<{name: string}>}})
    .result.tools).map((tool) => tool.name),
  ["outreach_status", "activities_log", "outreach_next", "outreach_confirm"]);
  const status = await mcp(f, token, {jsonrpc: "2.0", id: 2,
    method: "tools/call", params: {name: "outreach_status", arguments: {}}});
  assert.deepEqual((status.body as {result: Data}).result.structuredContent,
    {waiting: 2});
});

test("an approval that can't be granted creates nothing", async () => {
  const f = fixture();
  const {requestId} = await connect(f);
  const before = f.db.docs.size;
  const approve = (rest: Partial<ConnectionDecision>, ownerUid = "owner-uid") =>
    decideConnectionRequest(f.oauthDeps, owner(ownerUid),
      {requestId, decision: "approve", ...rest});
  await assert.rejects(approve({}), /Choose what this assistant may do/u);
  await assert.rejects(approve({access: {permissions: []}}),
    /Tick at least one/u);
  await assert.rejects(approve({clientId: "nobody"}),
    /active assistant account/u);
  assert.equal(f.accounts.length, 0);
  // Someone whose Owner role ended since they signed in.
  await assert.rejects(approve({access: {permissions: ["send"]}}, "former"),
    /Current admin owner required/u);
  // An account that gained an Admin role is no assistant.
  f.deps.getUser = async () => ({disabled: false,
    customClaims: {adminOwner: true}});
  await assert.rejects(approve({access: {permissions: ["send"]}}),
    /no Admin role/u);
  assert.equal(f.db.docs.size, before);
  // The retries asked for one and the same account.
  assert.equal(f.accounts.length, 1);
  await assert.rejects(decideConnectionRequest(f.oauthDeps, owner(),
    {requestId: "expired-request-0000000001", decision: "approve",
      access: {permissions: ["send"]}}), /expired or was already answered/u);
  assert.equal(f.accounts.length, 1);
});

test("new access for an existing account replaces what it had", async () => {
  const f = fixture();
  const {clientId, requestId} = await connect(f);
  const {redirectUrl} = await decideConnectionRequest(f.oauthDeps,
    owner(), {requestId, decision: "approve", clientId: "agent-one",
      access: {permissions: ["send", "draft"], organizerIds: ["host-one"]}});
  assert.equal(f.accounts.length, 0);
  const live = [...f.db.docs.entries()].filter(([path, doc]) =>
    path.startsWith("assistantDelegations/") && doc.revoked === false);
  assert.equal(live.length, 1);
  assert.deepEqual(live[0][1].organizerIds, ["host-one"]);
  assert.equal(f.db.docs.get("assistantDelegations/delegation-live")?.revoked,
    true);
  const token = await redeem(f, redirectUrl, clientId);
  const listed = await mcp(f, token, {jsonrpc: "2.0", id: 1,
    method: "tools/list"});
  assert.deepEqual(((listed.body as {result: {tools: Array<{name: string}>}})
    .result.tools).map((tool) => tool.name),
  ["outreach_status", "drafting_catalog", "drafting_job",
    "drafting_drafts", "activities_log", "outreach_next",
    "outreach_confirm", "outreach_propose", "drafting_saveClause",
    "drafting_generate"]);
});

test("every permission is a set of actions a delegation may hold", () => {
  const permissions = ["send", "draft", "demo", "records"] as const;
  for (const organizerIds of [undefined, ["host-one"]]) {
    const scope = accessScope({permissions: [...permissions], organizerIds},
      ["adminOwner"]);
    assert.ok("allowedActions" in scope);
    assert.ok(scope.allowedActions.length <= 40);
    assert.deepEqual(scope.allowedActions.filter((action) =>
      !ASSISTANT_ACTIONS.includes(action)), []);
    // Approving, exporting, merging and lifting holds stay with people.
    assert.deepEqual(scope.allowedActions.filter((action) =>
      /review|policy|template|suppression|contactability|export|merge|import/iu
        .test(action)), []);
  }
});

test("MCP without a valid token points the client at the OAuth metadata", async () => {
  const f = fixture();
  const missing = await mcp(f, null, {jsonrpc: "2.0", id: 1,
    method: "initialize"});
  assert.equal(missing.status, 401);
  assert.match(missing.headers["www-authenticate"], new RegExp(
    `resource_metadata="${ISSUER}/.well-known/oauth-protected-resource/mcp"`,
    "u"));
  const forged = await mcp(f, `sa_at_${"x".repeat(43)}`, {jsonrpc: "2.0",
    id: 1, method: "initialize"});
  assert.equal(forged.status, 401);
  assert.match(forged.headers["www-authenticate"], /invalid_token/u);
  const tokens = await approvedTokens(f);
  const crossSite = await mcp(f, tokens.access_token, {jsonrpc: "2.0", id: 1,
    method: "initialize"}, {origin: "https://elsewhere.example"});
  assert.equal(crossSite.status, 403);
});

test("a wrong PKCE verifier fails and a replayed code revokes the connection", async () => {
  const f = fixture();
  const {clientId, requestId} = await connect(f);
  const {redirectUrl} = await decideConnectionRequest(f.oauthDeps,
    owner(), {requestId, decision: "approve", clientId: "agent-one"});
  const code = new URL(redirectUrl).searchParams.get("code") as string;
  const wrong = await exchange(f, {grant_type: "authorization_code", code,
    code_verifier: "w".repeat(48), redirect_uri: REDIRECT,
    client_id: clientId});
  assert.equal(wrong.status, 400);
  const right = await exchange(f, {grant_type: "authorization_code", code,
    code_verifier: VERIFIER, redirect_uri: REDIRECT, client_id: clientId});
  assert.equal(right.status, 200);
  const replay = await exchange(f, {grant_type: "authorization_code", code,
    code_verifier: VERIFIER, redirect_uri: REDIRECT, client_id: clientId});
  assert.equal(replay.status, 400);
  const access = (right.body as {access_token: string}).access_token;
  const after = await mcp(f, access, {jsonrpc: "2.0", id: 1,
    method: "ping"});
  assert.equal(after.status, 401);
});

test("refresh tokens rotate, and reuse of an old one ends the connection", async () => {
  const f = fixture();
  const first = await approvedTokens(f);
  const second = await exchange(f, {grant_type: "refresh_token",
    refresh_token: first.refresh_token, client_id: first.clientId});
  assert.equal(second.status, 200);
  const rotated = second.body as {access_token: string};
  const ok = await mcp(f, rotated.access_token, {jsonrpc: "2.0", id: 1,
    method: "ping"});
  assert.equal(ok.status, 200);
  const reuse = await exchange(f, {grant_type: "refresh_token",
    refresh_token: first.refresh_token, client_id: first.clientId});
  assert.equal(reuse.status, 400);
  const revoked = await mcp(f, rotated.access_token, {jsonrpc: "2.0", id: 2,
    method: "ping"});
  assert.equal(revoked.status, 401);
});

test("a denied request returns access_denied, and a deactivated client stops working", async () => {
  const f = fixture();
  const {requestId} = await connect(f);
  const {redirectUrl} = await decideConnectionRequest(f.oauthDeps,
    owner(), {requestId, decision: "deny"});
  assert.equal(new URL(redirectUrl).searchParams.get("error"),
    "access_denied");
  const tokens = await approvedTokens(f);
  f.db.docs.set("assistantClients/agent-one", {active: false,
    authUid: "agent-uid"});
  const call = await mcp(f, tokens.access_token, {jsonrpc: "2.0", id: 1,
    method: "tools/call", params: {name: "outreach_status", arguments: {}}});
  assert.equal((call.body as {result: Data}).result.isError, true);
  assert.equal(f.dispatched.length, 0);
});

test("tool names and schemas follow the delegation", () => {
  assert.equal(toolName("fields.setValue"), "fields_setValue");
  const tools = toolsFor(["outreach.next", "not.an.action"]);
  assert.deepEqual(tools.map((tool) => tool.name), ["outreach_next"]);
  assert.equal((tools[0].inputSchema as {required: string[]}).required
    .includes("requestId"), true);
  assert.equal(tools[0].annotations.readOnlyHint, false);
});

test("drafting tools carry their own input schemas", () => {
  const tools = toolsFor(["drafting.generate", "drafting.job"]);
  assert.deepEqual(tools.map((tool) => [tool.name, tool.annotations.readOnlyHint]),
    [["drafting_job", true], ["drafting_generate", false]]);
  const generate = tools.find((tool) => tool.name === "drafting_generate");
  assert.deepEqual((generate?.inputSchema as {required: string[]}).required,
    ["requestId", "sourceRequest"]);
  assert.match(generate?.description ?? "", /An employee reviews the exact text/u);
});

/** A contract schema with every local and cross-file $ref inlined. */
function inlined(file: string, pointer: string): unknown {
  const read = (path: string) => JSON.parse(readFileSync(path, "utf8"));
  const resolveRef = (from: string, root: unknown, node: unknown): unknown => {
    if (Array.isArray(node)) return node.map((item) => resolveRef(from, root, item));
    if (!node || typeof node !== "object") return node;
    const {$ref: ref, ...rest} = node as Record<string, unknown>;
    if (typeof ref === "string") {
      const [path, fragment] = ref.split("#");
      const target = path ? resolve(dirname(from), path) : from;
      const doc = path ? read(target) : root;
      const found = (fragment ?? "").split("/").filter(Boolean)
        .reduce((value: Record<string, unknown>, key) => value[key] as Record<string, unknown>, doc);
      return resolveRef(target, doc, {...found, ...rest});
    }
    return Object.fromEntries(Object.entries(rest).map(([key, value]) =>
      [key, resolveRef(from, root, value)]));
  };
  const path = resolve(__dirname, "../../../../../contracts", file);
  return resolveRef(path, read(path), {$ref: `#${pointer}`});
}

test("demo tools' input schemas repeat the blueprint contracts", () => {
  const blueprint = "firestore/sales_demo_blueprints.schema.json";
  assert.deepEqual(DEMO_PREVIEW_SCHEMA, inlined(blueprint, "/properties/preview"));
  assert.deepEqual(DEMO_REVIEW_SCHEMA, inlined(blueprint, "/properties/formCapabilityReview"));
  assert.deepEqual(DEMO_MAPPINGS_SCHEMA, inlined(blueprint, "/properties/fieldMappings"));
  assert.deepEqual(DEMO_READ_FORM_SCHEMA,
    inlined("shared/sales_demo_setup_plan.schema.json", "/definitions/readForm"));
  const tools = toolsFor(["demos.capability", "demos.blueprint", "demos.saveBlueprint"]);
  assert.deepEqual(tools.map((tool) => [tool.name, tool.annotations.readOnlyHint]),
    [["demos_capability", true], ["demos_blueprint", true], ["demos_saveBlueprint", false]]);
  const save = tools.find((tool) => tool.name === "demos_saveBlueprint");
  assert.deepEqual(save?.inputSchema, DEMO_SCHEMAS["demos.saveBlueprint"]);
  assert.match(save?.description ?? "", /Admin Owner reviews every draft/u);
});

test("every Sales tool has a name a person can read", () => {
  const titles = toolsFor(ASSISTANT_ACTIONS).map((tool) => tool.title);
  assert.equal(new Set(titles).size, ASSISTANT_ACTIONS.length);
  assert.deepEqual(titles.filter((title) => !/^[A-Z][^.]{3,59}$/u.test(title)), []);
});

test("advice names the tools an MCP client has, and leaves stored words alone", () => {
  assert.deepEqual(inToolNames({next: "Call hosts.get. Then outreach.confirm.",
    holds: [{remedy: "Send it in outreach.propose."}], note: "They run hosts.get"}),
  {next: "Call hosts_get. Then outreach_confirm.",
    holds: [{remedy: "Send it in outreach_propose."}], note: "They run hosts.get"});
  const [propose] = toolsFor(["outreach.propose"]);
  assert.doesNotMatch(JSON.stringify(propose.inputSchema), /hosts\.get|outreach\.status/u);
});

test("a contact written into a Sales note stays with staff, and approved words stay exact", () => {
  const text = "Reach me on +91 98000 00021 or asha@guests.example";
  assert.deepEqual(salesAnswer("tasks.list", {rows: [{title: text, instagramHandle: "asha.walks"}]}),
    {rows: [{title: "Reach me on [hidden] or [hidden]", instagramHandle: "asha.walks"}]});
  assert.deepEqual(salesAnswer("outreach.next", {items: [{text}]}), {items: [{text}]});
});
