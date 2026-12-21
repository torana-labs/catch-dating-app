/* eslint-disable max-len */
import assert from "node:assert/strict";
import {createHash} from "node:crypto";
import {test} from "node:test";
import type {DoorRequest, DoorResponse} from "../platform/agentAccess/oauth";
import {BRAND} from "../shared/generated/brand";
import type {AssistantGatewayDeps} from "./gateway";
import {handleMcp, toolName, toolsFor} from "./mcp";
import {readFileSync} from "node:fs";
import {dirname, resolve} from "node:path";
import {DEMO_MAPPINGS_SCHEMA, DEMO_PREVIEW_SCHEMA, DEMO_READ_FORM_SCHEMA,
  DEMO_REVIEW_SCHEMA, DEMO_SCHEMAS} from "./demoSchemas";
import {
  allowedRedirectUri, decideConnectionRequest, handleOAuth, issuerFor,
  readConnectionRequest,
} from "./oauth";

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
      set: async (value: Data) => {
        this.docs.set(path, value);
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
      get: async (ref: {path: string}) => {
        if (wrote) throw new Error("read after write");
        return this.snap(ref.path);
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
  const oauthDeps = {db: deps.db, now: () => NOW, allowedHosts: HOSTS};
  return {db, deps, oauthDeps, dispatched};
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
    "owner-uid", {requestId, decision: "approve", clientId: "agent-one"});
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
  assert.equal(issuerFor({headers: {"x-forwarded-host": "evil.example"},
    protocol: "https"} as unknown as DoorRequest, HOSTS),
  BRAND.web.adminOrigin);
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
  const view = await readConnectionRequest(f.oauthDeps, requestId);
  assert.equal(view.clientName, "Example Assistant");
  assert.equal(view.redirectHost, "client.example.test");
  assert.deepEqual(view.assistants.map((entry) => [entry.clientId,
    entry.delegation?.organizers, entry.delegation?.expiresAt]),
  [["agent-one", "queue", "2026-12-27T10:00:00.000Z"]]);
  const {redirectUrl} = await decideConnectionRequest(f.oauthDeps,
    "owner-uid", {requestId, decision: "approve", clientId: "agent-one"});
  const back = new URL(redirectUrl);
  assert.equal(back.searchParams.get("state"), "state-1");
  assert.equal(back.searchParams.get("iss"), ISSUER);
  // The request is answered once.
  await assert.rejects(decideConnectionRequest(f.oauthDeps, "owner-uid",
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
    "owner-uid", {requestId, decision: "approve", clientId: "agent-one"});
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
    "owner-uid", {requestId, decision: "deny"});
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
  const path = resolve(__dirname, "../../../contracts", file);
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
  assert.equal(save?.inputSchema, DEMO_SCHEMAS["demos.saveBlueprint"]);
  assert.match(save?.description ?? "", /Admin Owner reviews every draft/u);
});
